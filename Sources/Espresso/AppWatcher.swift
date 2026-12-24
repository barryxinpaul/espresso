import AppKit
import Combine

/// Switches Espresso on while any of the watched apps (Zoom, Keynote, ...) is running,
/// and off again once they've all quit — unless you turned it on yourself.
final class AppWatcher {
    private let awake: AwakeController
    private let prefs: Preferences
    private var observers: [NSObjectProtocol] = []
    private var cancellables = Set<AnyCancellable>()
    private var rule = WatchRule()

    init(awake: AwakeController, prefs: Preferences) {
        self.awake = awake
        self.prefs = prefs

        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.evaluate()
            })
        }

        prefs.$watchedApps
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in DispatchQueue.main.async { self?.evaluate() } }
            .store(in: &cancellables)

        awake.onOff = { [weak self] reason in
            self?.rule.wentOff(reason)
            // A timer that ends while a watched app is open hands over to that app.
            if reason == .timerEnded { self?.evaluate() }
        }

        evaluate()
    }

    deinit {
        observers.forEach { NSWorkspace.shared.notificationCenter.removeObserver($0) }
    }

    private func evaluate() {
        let watched = Set(prefs.watchedApps)
        let running = NSWorkspace.shared.runningApplications.contains {
            guard let id = $0.bundleIdentifier else { return false }
            return watched.contains(id)
        }

        switch rule.update(running: running, isActive: awake.isActive, startedByWatcher: awake.source == .watchedApp) {
        case .turnOn: awake.activate(for: nil, source: .watchedApp)
        case .turnOff: awake.deactivate(.watchedAppsQuit)
        case .none: break
        }
    }
}
