import AppKit
import Combine

/// Switches Espresso on while any of the watched apps (Zoom, Keynote, ...) is running,
/// and off again once they've all quit — unless you turned it on yourself.
final class AppWatcher {
    private let awake: AwakeController
    private let prefs: Preferences
    private var observers: [NSObjectProtocol] = []
    private var cancellables = Set<AnyCancellable>()
    /// Set when you switch Espresso off by hand while a watched app is running,
    /// so it doesn't immediately switch itself back on.
    private var userOverride = false
    private var lastWatchedRunning = false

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

        // Notice a manual "off" while a watched app is running.
        awake.$isActive
            .dropFirst()
            .sink { [weak self] active in
                guard let self else { return }
                if !active && self.lastWatchedRunning { self.userOverride = true }
            }
            .store(in: &cancellables)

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

        if running && !lastWatchedRunning {
            userOverride = false // a fresh launch resets the override
        }
        lastWatchedRunning = running

        if running {
            if !awake.isActive && !userOverride {
                awake.activate(for: nil, source: .watchedApp)
            }
        } else {
            userOverride = false
            if awake.isActive && awake.source == .watchedApp {
                awake.deactivate()
            }
        }
    }
}
