import MarginCore
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var preferences = Preferences.shared
    @ObservedObject var model: AppModel
    @ObservedObject private var hotKeys = HotKeyStatus.shared
    @ObservedObject private var updates = Updates.shared
    @State private var trusted = ClockTrigger.isTrusted
    @State private var login = LoginItem.status
    @State private var confirmClear = false
    private let tick = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
        Form {
            Section("Open") {
                Toggle(isOn: $preferences.openOnClick) {
                    Text("Click the clock")
                    Text("⇧-click still opens Notification Center.")
                }
                if preferences.openOnClick, !trusted {
                    LabeledContent { Button("Allow") { Access.ask() } } label: { Text("Needs Accessibility"); Text("macOS asks for this before an app may take over a click.") }
                }
                Toggle("Hover over the clock", isOn: $preferences.openOnHover)
                Picker(selection: $preferences.shortcut) { ForEach(Shortcut.allCases) { Text($0.rawValue).tag($0) } } label: {
                    Text("Shortcut")
                    if hotKeys.taken.contains(HotKey.panelID) { taken }
                }
                Toggle("Menu bar icon", isOn: $preferences.menuBarIcon)
                Toggle(isOn: Binding { login == .enabled || login == .requiresApproval } set: { LoginItem.set($0); login = LoginItem.status }) {
                    Text("Open at login")
                    if login == .requiresApproval {
                        HStack(spacing: 4) {
                            Text("Needs approval in")
                            Button("System Settings") { SMAppService.openSystemSettingsLoginItems() }.buttonStyle(.link)
                        }
                    }
                }
            }
            Section("Panel") {
                TextField("Your name", text: $preferences.name)
                Picker("Appearance", selection: $preferences.appearance) { ForEach(Appearance.allCases) { Text($0.rawValue).tag($0) } }
                LabeledContent("Glass") {
                    HStack { Text("Clear").foregroundStyle(.secondary); Slider(value: $preferences.tint, in: 0.15...0.85); Text("Solid").foregroundStyle(.secondary) }
                }
                LabeledContent("Light") {
                    HStack { Text("Off").foregroundStyle(.secondary); Slider(value: $preferences.glow, in: 0...1); Text("Full").foregroundStyle(.secondary) }
                }
                ForEach(preferences.order) { section in
                    HStack {
                        Toggle(section.title, isOn: Binding { !preferences.hidden.contains(section) } set: { if $0 { preferences.hidden.remove(section) } else { preferences.hidden.insert(section) } }).toggleStyle(.checkbox)
                        Spacer()
                        Button { move(section, -1) } label: { Image(systemName: "chevron.up") }.disabled(preferences.order.first == section).accessibilityLabel("Move \(section.title) up")
                        Button { move(section, 1) } label: { Image(systemName: "chevron.down") }.disabled(preferences.order.last == section).accessibilityLabel("Move \(section.title) down")
                    }.buttonStyle(.borderless)
                }
                Toggle("Agent", isOn: $preferences.agentEnabled).toggleStyle(.checkbox)
                Toggle("Agents waiting for you", isOn: $preferences.watchAgents).toggleStyle(.checkbox)
            }
            Section("iPhone") {
                Toggle(isOn: $preferences.syncReminders) {
                    Text("Sync tasks with Apple Reminders")
                    Text("Uses a list named Margin. Steps stay on this Mac.")
                }
                SyncProblem(bridge: model.reminders)
            }
            Section("Park text") {
                Picker(selection: $preferences.parkShortcut) { ForEach(ParkShortcut.allCases) { Text($0.rawValue).tag($0) } } label: {
                    Text("Shortcut")
                    if hotKeys.taken.contains(HotKey.parkID) { taken }
                    Text("Puts away what you are typing, in any app. Press it in an empty field to get it back. Your clipboard stays as it was.")
                }
            }
            Section("Focus") {
                Picker("Length", selection: $preferences.focusMinutes) { ForEach([15, 25, 45, 60, 90], id: \.self) { Text("\($0) min").tag($0) } }
            }
            Section("Privacy") {
                // Knowing which app holds the microphone needs macOS 14.2.
                if #available(macOS 14.2, *) {
                    Toggle(isOn: $preferences.blurInCalls) {
                        Text("Blur during calls")
                        Text("When a call app or browser uses the microphone. The eye in the panel shows everything again.")
                    }
                }
                Toggle(isOn: $preferences.trackApps) {
                    Text("Count time in apps")
                    Text("App names and minutes, kept on this Mac.")
                }
                TrustedFolders(store: model.agent.trust)
                LabeledContent("Your data") {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([Disk.folder]) }
                    Button("Clear activity") { confirmClear = true }
                }
            }
            if updates.available {
                Section("Updates") {
                    Toggle(isOn: $updates.automatic) {
                        Text("Check for updates")
                        Text("Once a day, on GitHub. You decide when to install.")
                    }
                    LabeledContent("Margin \(AppInfo.version)") { Button("Check now") { updates.check() } }
                }
            }
            Section("Keys") {
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 7) {
                    ForEach(0..<(Self.keys.count + 1) / 2, id: \.self) { row in
                        GridRow {
                            ForEach(Self.keys[(row * 2)..<min(row * 2 + 2, Self.keys.count)], id: \.0) { key, meaning in
                                Text(key).font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                                    .padding(.horizontal, 5).frame(minWidth: 30, minHeight: 18)
                                    .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(.quaternary.opacity(0.6)))
                                    .gridColumnAlignment(.center)
                                Text(meaning).frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
                .font(.system(size: 12)).padding(.vertical, 2)
                .accessibilityElement(children: .combine)
            }
        }
        .formStyle(.grouped)
        Text("Margin \(AppInfo.version)").font(.system(size: 11)).foregroundStyle(.tertiary).padding(.bottom, 10)
        }
        .frame(width: 460, height: 640)
        .onReceive(tick) { _ in trusted = ClockTrigger.isTrusted; login = LoginItem.status }
        .confirmationDialog("Clear all activity?", isPresented: $confirmClear) { Button("Clear", role: .destructive) { model.activity.clear() } }
    }

    private var taken: some View { Text("Taken by another app").foregroundStyle(.orange) }

    /// What the panel's keys do. Read only.
    private static let keys: [(String, String)] = [
        ("↑↓←→", "Move, open steps"), ("↩", "Open"), ("Space", "Done"), ("⌃↩", "More actions"), ("⌘N", "New task"),
        ("⌘J", "Join meeting"), ("⌘B", "Blur all"), ("⌘P", "Keep open"), ("⌘Z", "Undo"), ("Esc", "Close"),
    ]

    private func move(_ section: PanelSection, _ offset: Int) {
        guard let index = preferences.order.firstIndex(of: section), preferences.order.indices.contains(index + offset) else { return }
        preferences.order.swapAt(index, index + offset)
    }
}

/// Folders where an agent may run. Nothing until there is one.
struct TrustedFolders: View {
    @ObservedObject var store: TrustStore
    @State var open = false
    var body: some View {
        if !store.folders.isEmpty {
            LabeledContent("Trusted folders") { Button(open ? "Hide" : "Show") { open.toggle() } }
            if open {
                ForEach(store.folders, id: \.path) { folder in
                    LabeledContent {
                        Button("Forget") { store.forget(folder.path) }.accessibilityLabel("Forget \(Trust.name(folder.path))")
                    } label: {
                        Text(Trust.name(folder.path))
                        Text((folder.path as NSString).abbreviatingWithTildeInPath).lineLimit(1).truncationMode(.middle)
                    }
                }
            }
        }
    }
}

/// The last Reminders sync problem, in the bridge's own words. Nothing when sync is fine.
private struct SyncProblem: View {
    @ObservedObject var bridge: RemindersBridge
    var body: some View {
        if let problem = bridge.problem { Text(problem).font(.callout).foregroundStyle(.secondary) }
    }
}
