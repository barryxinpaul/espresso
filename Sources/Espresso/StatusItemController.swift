import AppKit
import SwiftUI
import Combine

/// The cup in the menu bar. Left-click toggles; right-click (or Option-click) opens the menu.
final class StatusItemController: NSObject, NSMenuDelegate {
    static let presetMinutes = [0, 5, 15, 30, 60, 120, 300]

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let awake: AwakeController
    private let prefs: Preferences
    private let openSettings: () -> Void
    private let menu = NSMenu()
    private var cancellables = Set<AnyCancellable>()

    // Items we update each time the menu opens or the timer ticks.
    private let statusLine = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let toggleItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let displayItem = NSMenuItem(title: "Allow Display to Sleep", action: nil, keyEquivalent: "")
    private var presetItems: [NSMenuItem] = []

    init(awake: AwakeController, prefs: Preferences, openSettings: @escaping () -> Void) {
        self.awake = awake
        self.prefs = prefs
        self.openSettings = openSettings
        super.init()

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(handleClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        buildMenu()
        updateIcon()

        awake.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] in
                DispatchQueue.main.async {
                    self?.updateIcon()
                    self?.refreshMenu()
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Clicks

    @objc private func handleClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        let wantsMenu = event.type == .rightMouseUp
            || event.modifierFlags.contains(.option)
            || event.modifierFlags.contains(.control)
        if wantsMenu {
            refreshMenu()
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil // so the next left-click toggles again
        } else {
            awake.toggle()
        }
    }

    // MARK: - Icon

    private func updateIcon() {
        guard let button = statusItem.button else { return }
        let name = awake.isActive ? "cup.and.saucer.fill" : "cup.and.saucer"
        let image = NSImage(systemSymbolName: name, accessibilityDescription: awake.isActive ? "Espresso on" : "Espresso off")
        image?.isTemplate = true
        button.image = image
        button.appearsDisabled = !awake.isActive
        button.toolTip = tooltip()
    }

    private func tooltip() -> String {
        guard awake.isActive else { return "Espresso is off. Click to keep your Mac awake." }
        if let r = awake.remaining { return "Espresso is on: \(TimeFormat.short(r)) left" }
        return "Espresso is on indefinitely"
    }

    // MARK: - Menu

    private func buildMenu() {
        menu.delegate = self
        menu.autoenablesItems = false

        statusLine.isEnabled = false
        menu.addItem(statusLine)

        toggleItem.target = self
        toggleItem.action = #selector(toggleFromMenu)
        menu.addItem(toggleItem)
        menu.addItem(.separator())

        let header = NSMenuItem(title: "Keep Awake For", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        for minutes in Self.presetMinutes {
            let item = NSMenuItem(title: TimeFormat.label(minutes: minutes), action: #selector(startPreset(_:)), keyEquivalent: "")
            item.target = self
            item.tag = minutes
            item.indentationLevel = 1
            presetItems.append(item)
            menu.addItem(item)
        }

        // Custom duration slider
        let sliderItem = NSMenuItem()
        let host = NSHostingView(rootView: DurationSlider(prefs: prefs) { [weak self] minutes in
            self?.menu.cancelTracking()
            self?.awake.activate(for: TimeInterval(minutes * 60))
        })
        host.frame = NSRect(x: 0, y: 0, width: 260, height: 64)
        sliderItem.view = host
        menu.addItem(sliderItem)
        menu.addItem(.separator())

        displayItem.target = self
        displayItem.action = #selector(toggleDisplaySleep)
        menu.addItem(displayItem)
        menu.addItem(.separator())

        let settings = NSMenuItem(title: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        let quit = NSMenuItem(title: "Quit Espresso", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
    }

    private func refreshMenu() {
        if awake.isActive {
            if let r = awake.remaining {
                statusLine.title = "On · \(TimeFormat.short(r)) left"
            } else if awake.source == .watchedApp {
                statusLine.title = "On · while a watched app runs"
            } else {
                statusLine.title = "On · indefinitely"
            }
            toggleItem.title = "Turn Off"
        } else {
            statusLine.title = "Off"
            toggleItem.title = "Turn On (\(TimeFormat.label(minutes: prefs.defaultMinutes)))"
        }
        displayItem.state = prefs.allowDisplaySleep ? .on : .off
    }

    func menuWillOpen(_ menu: NSMenu) { refreshMenu() }

    // MARK: - Actions

    @objc private func toggleFromMenu() { awake.toggle() }

    @objc private func startPreset(_ sender: NSMenuItem) {
        let minutes = sender.tag
        awake.activate(for: minutes == 0 ? nil : TimeInterval(minutes * 60))
    }

    @objc private func toggleDisplaySleep() { prefs.allowDisplaySleep.toggle() }

    @objc private func showSettings() { openSettings() }
}

/// Slider for any duration from 5 minutes to 12 hours, embedded in the menu.
private struct DurationSlider: View {
    @ObservedObject var prefs: Preferences
    let start: (Int) -> Void

    private var minutes: Int { Int(prefs.lastCustomMinutes / 5) * 5 }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Custom")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(TimeFormat.label(minutes: minutes))
                    .monospacedDigit()
            }
            .font(.system(size: 12))
            HStack(spacing: 8) {
                Slider(value: $prefs.lastCustomMinutes, in: 5...720)
                    .controlSize(.small)
                Button("Start") { start(minutes) }
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }
}
