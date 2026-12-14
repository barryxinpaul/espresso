import Foundation
import ServiceManagement

/// Durations are in seconds. `nil` means "indefinitely".
typealias KeepAwakeDuration = TimeInterval?

final class Preferences: ObservableObject {
    static let shared = Preferences()
    private let defaults = UserDefaults.standard

    private enum Key {
        static let defaultMinutes = "defaultMinutes"        // 0 = indefinitely
        static let allowDisplaySleep = "allowDisplaySleep"
        static let activateOnLaunch = "activateOnLaunch"
        static let watchedApps = "watchedApps"              // [bundle identifier]
        static let lastCustomMinutes = "lastCustomMinutes"
    }

    /// Duration used when you left-click the cup. 0 = indefinitely.
    @Published var defaultMinutes: Int {
        didSet { defaults.set(defaultMinutes, forKey: Key.defaultMinutes) }
    }

    /// Keep the Mac awake but let the display turn off.
    @Published var allowDisplaySleep: Bool {
        didSet { defaults.set(allowDisplaySleep, forKey: Key.allowDisplaySleep) }
    }

    @Published var activateOnLaunch: Bool {
        didSet { defaults.set(activateOnLaunch, forKey: Key.activateOnLaunch) }
    }

    /// Bundle identifiers of apps that switch Espresso on while they run.
    @Published var watchedApps: [String] {
        didSet { defaults.set(watchedApps, forKey: Key.watchedApps) }
    }

    @Published var lastCustomMinutes: Double {
        didSet { defaults.set(lastCustomMinutes, forKey: Key.lastCustomMinutes) }
    }

    @Published private(set) var launchAtLogin: Bool = false

    var defaultDuration: KeepAwakeDuration {
        defaultMinutes == 0 ? nil : TimeInterval(defaultMinutes * 60)
    }

    private init() {
        defaults.register(defaults: [
            Key.defaultMinutes: 0,
            Key.allowDisplaySleep: false,
            Key.activateOnLaunch: false,
            Key.watchedApps: [String](),
            Key.lastCustomMinutes: 90.0
        ])
        defaultMinutes = defaults.integer(forKey: Key.defaultMinutes)
        allowDisplaySleep = defaults.bool(forKey: Key.allowDisplaySleep)
        activateOnLaunch = defaults.bool(forKey: Key.activateOnLaunch)
        watchedApps = defaults.stringArray(forKey: Key.watchedApps) ?? []
        lastCustomMinutes = defaults.double(forKey: Key.lastCustomMinutes)
        refreshLaunchAtLogin()
    }

    func refreshLaunchAtLogin() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    /// Returns an error message if macOS refused the change.
    @discardableResult
    func setLaunchAtLogin(_ enabled: Bool) -> String? {
        defer { refreshLaunchAtLogin() }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}
