import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    let prefs = Preferences.shared
    lazy var awake = AwakeController(prefs: prefs)
    private var statusItem: StatusItemController?
    private var appWatcher: AppWatcher?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = StatusItemController(awake: awake, prefs: prefs, openSettings: { [weak self] in
            self?.showSettings()
        })
        appWatcher = AppWatcher(awake: awake, prefs: prefs)

        if prefs.activateOnLaunch {
            awake.activate(for: prefs.defaultDuration)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        awake.deactivate()
    }

    func showSettings() {
        if settingsWindow == nil {
            let view = SettingsView(prefs: prefs)
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "Espresso Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
