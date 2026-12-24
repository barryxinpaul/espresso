import Foundation
import Combine
import IOKit.pwr_mgt

/// Holds the macOS power assertion that keeps the Mac (and optionally the display) awake.
/// Same mechanism as the built-in `caffeinate` command.
final class AwakeController: NSObject, ObservableObject {
    enum Source { case manual, watchedApp }

    @Published private(set) var isActive = false
    @Published private(set) var endDate: Date?
    @Published private(set) var source: Source = .manual
    /// Ticks once a second while a timer runs, so menus can show time left.
    @Published private(set) var now = Date()

    /// Called after Espresso goes off, with the reason.
    var onOff: ((OffReason) -> Void)?

    private let prefs: Preferences
    private var assertionID: IOPMAssertionID = 0
    private var activityID: IOPMAssertionID = 0
    private var ticker: Timer?
    private var cancellables = Set<AnyCancellable>()

    init(prefs: Preferences) {
        self.prefs = prefs
        super.init()
        // If the display option changes while active, swap the assertion type.
        // (@Published fires before the value is stored, so hop to the next run loop pass.)
        prefs.$allowDisplaySleep
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self, self.isActive else { return }
                self.releaseAssertion()
                if !self.createAssertion() { self.deactivate(.user) }
            }
            .store(in: &cancellables)
    }

    var remaining: TimeInterval? {
        guard let endDate else { return nil }
        return max(0, endDate.timeIntervalSince(now))
    }

    func toggle() {
        isActive ? deactivate() : activate(for: prefs.defaultDuration)
    }

    func activate(for duration: KeepAwakeDuration, source: Source = .manual) {
        releaseAssertion()
        // If macOS refuses, stay off: a filled cup must mean the Mac really is being kept awake.
        guard createAssertion() else {
            if isActive { deactivate(.user) }
            return
        }
        self.source = source
        isActive = true
        now = Date()
        endDate = duration.map { Date().addingTimeInterval($0) }
        startTicker()
    }

    func deactivate(_ reason: OffReason = .user) {
        let wasActive = isActive
        releaseAssertion()
        ticker?.invalidate()
        ticker = nil
        isActive = false
        endDate = nil
        source = .manual
        if wasActive { onOff?(reason) }
    }

    // MARK: - Assertions

    private func createAssertion() -> Bool {
        // "PreventUserIdleDisplaySleep" keeps the screen on (and the system awake).
        // "PreventUserIdleSystemSleep" keeps only the system awake.
        let type = prefs.allowDisplaySleep ? "PreventUserIdleSystemSleep" : "PreventUserIdleDisplaySleep"
        let result = IOPMAssertionCreateWithName(
            type as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Espresso is keeping your Mac awake" as CFString,
            &assertionID
        )
        if result != kIOReturnSuccess {
            NSLog("Espresso: failed to create power assertion (\(result))")
            assertionID = 0
            return false
        }
        declareActivityIfNeeded()
        return true
    }

    private func releaseAssertion() {
        if assertionID != 0 {
            IOPMAssertionRelease(assertionID)
            assertionID = 0
        }
        if activityID != 0 {
            IOPMAssertionRelease(activityID)
            activityID = 0
        }
    }

    /// Resets the idle timer so the screensaver doesn't start while the display is meant to stay on.
    private func declareActivityIfNeeded() {
        guard !prefs.allowDisplaySleep else { return }
        IOPMAssertionDeclareUserActivity(
            "Espresso keeping display on" as CFString,
            kIOPMUserActiveLocal,
            &activityID
        )
    }

    // MARK: - Timer

    private var tickCount = 0

    private func startTicker() {
        ticker?.invalidate()
        tickCount = 0
        let timer = Timer(timeInterval: 1, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common) // keep ticking while menus are open
        ticker = timer
    }

    @objc private func tick() {
        now = Date()
        tickCount += 1
        if tickCount % 30 == 0 { declareActivityIfNeeded() }
        if let end = endDate, now >= end {
            deactivate(.timerEnded)
        }
    }
}

enum TimeFormat {
    static func short(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
    }

    static func label(minutes: Int) -> String {
        if minutes == 0 { return "Indefinitely" }
        if minutes < 60 { return "\(minutes) minutes" }
        let h = minutes / 60, m = minutes % 60
        let hours = h == 1 ? "1 hour" : "\(h) hours"
        return m == 0 ? hours : "\(hours) \(m) min"
    }
}
