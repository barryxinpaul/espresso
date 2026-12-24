import Foundation

/// Why Espresso went off. A timer running out isn't the same as you switching it off.
enum OffReason { case user, timerEnded, watchedAppsQuit }

/// Decides when watched apps switch Espresso on or off. No macOS calls, so it can be tested.
struct WatchRule {
    enum Action { case none, turnOn, turnOff }

    /// True once you've switched Espresso off by hand while a watched app is running.
    private(set) var userOverride = false
    private var wasRunning = false

    mutating func update(running: Bool, isActive: Bool, startedByWatcher: Bool) -> Action {
        if running && !wasRunning { userOverride = false } // a fresh launch resets the override
        wasRunning = running
        if running { return !isActive && !userOverride ? .turnOn : .none }
        userOverride = false
        return isActive && startedByWatcher ? .turnOff : .none
    }

    mutating func wentOff(_ reason: OffReason) {
        // Only your own "off" counts. If a timer ends mid-call, the next check turns Espresso back on for the open app.
        if reason == .user && wasRunning { userOverride = true }
    }
}
