import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var prefs: Preferences
    @State private var loginError: String?

    var body: some View {
        TabView {
            general
                .tabItem { Label("General", systemImage: "gearshape") }
            WatchedAppsView(prefs: prefs)
                .tabItem { Label("Apps", systemImage: "app.badge") }
        }
        .padding(20)
        .frame(width: 440, height: 340)
        .onAppear { prefs.refreshLaunchAtLogin() }
    }

    private var general: some View {
        Form {
            Picker("Clicking the cup keeps awake for", selection: $prefs.defaultMinutes) {
                ForEach(StatusItemController.presetMinutes, id: \.self) { m in
                    Text(TimeFormat.label(minutes: m)).tag(m)
                }
            }

            Toggle("Allow display to sleep (keep the Mac awake only)", isOn: $prefs.allowDisplaySleep)

            Toggle("Turn on when Espresso launches", isOn: $prefs.activateOnLaunch)

            Toggle("Launch Espresso at login", isOn: Binding(
                get: { prefs.launchAtLogin },
                set: { loginError = prefs.setLaunchAtLogin($0) }
            ))
            if let loginError {
                Text(loginError).font(.caption).foregroundStyle(.red)
            }

            Text("Closing a MacBook's lid still puts it to sleep. That's a macOS safety rule no app can override without an external display.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct WatchedAppsView: View {
    @ObservedObject var prefs: Preferences
    @State private var selection: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Espresso turns on while any of these apps are running.")
                .font(.callout)
                .foregroundStyle(.secondary)

            List(prefs.watchedApps, id: \.self, selection: $selection) { id in
                AppRow(bundleID: id)
            }
            .border(Color(nsColor: .separatorColor))

            HStack(spacing: 4) {
                Button { addFromFinder() } label: { Image(systemName: "plus") }
                Button {
                    if let s = selection { prefs.watchedApps.removeAll { $0 == s } }
                } label: { Image(systemName: "minus") }
                .disabled(selection == nil)

                Spacer()

                Menu("Add Running App") {
                    ForEach(runningApps, id: \.bundleIdentifier) { app in
                        Button(app.localizedName ?? app.bundleIdentifier ?? "") {
                            add(app.bundleIdentifier)
                        }
                    }
                }
                .fixedSize()
            }
        }
    }

    private var runningApps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != nil && $0.bundleIdentifier != Bundle.main.bundleIdentifier }
            .filter { !prefs.watchedApps.contains($0.bundleIdentifier!) }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }

    private func add(_ id: String?) {
        guard let id, !prefs.watchedApps.contains(id) else { return }
        prefs.watchedApps.append(id)
    }

    private func addFromFinder() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.prompt = "Add"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            add(Bundle(url: url)?.bundleIdentifier)
        }
    }
}

private struct AppRow: View {
    let bundleID: String

    var body: some View {
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        HStack(spacing: 8) {
            if let url {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .frame(width: 18, height: 18)
            }
            Text(url.map { FileManager.default.displayName(atPath: $0.path) } ?? bundleID)
        }
    }
}
