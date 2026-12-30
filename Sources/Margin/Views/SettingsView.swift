import MarginCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var preferences = Preferences.shared
    @ObservedObject var model: AppModel
    @State private var trusted = ClockTrigger.isTrusted
    @State private var confirmClear = false
    private let tick = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section("Open") {
                Toggle(isOn: $preferences.openOnClick) {
                    Text("Click the clock")
                    Text("⇧-click still opens Notification Center.")
                }
                if preferences.openOnClick, !trusted {
                    LabeledContent { Button("Allow") { ClockTrigger.askForTrust() } } label: { Text("Needs Accessibility"); Text("macOS asks for this before an app may take over a click.") }
                }
                Toggle("Hover over the clock", isOn: $preferences.openOnHover)
                Picker("Shortcut", selection: $preferences.shortcut) { ForEach(Shortcut.allCases) { Text($0.rawValue).tag($0) } }
                Toggle("Menu bar icon", isOn: $preferences.menuBarIcon)
                Toggle("Open at login", isOn: Binding { preferences.launchAtLogin } set: { preferences.launchAtLogin = $0 })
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
            }
            Section("Park text") {
                Picker(selection: $preferences.parkShortcut) { ForEach(ParkShortcut.allCases) { Text($0.rawValue).tag($0) } } label: {
                    Text("Shortcut")
                    Text("Puts away what you are typing, in any app. Press it in an empty field to get it back. Your clipboard stays as it was.")
                }
            }
            Section("Focus") {
                Picker("Length", selection: $preferences.focusMinutes) { ForEach([15, 25, 45, 60, 90], id: \.self) { Text("\($0) min").tag($0) } }
            }
            Section("Privacy") {
                Toggle(isOn: $preferences.blurInCalls) {
                    Text("Blur during calls")
                    Text("When a call app or browser uses the microphone. The eye in the panel shows everything again.")
                }
                Toggle(isOn: $preferences.trackApps) {
                    Text("Count time in apps")
                    Text("App names and minutes, kept on this Mac.")
                }
                LabeledContent("Your data") {
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([Disk.folder]) }
                    Button("Clear activity") { confirmClear = true }
                }
            }
        }
        .formStyle(.grouped).frame(width: 460, height: 620)
        .onReceive(tick) { _ in trusted = ClockTrigger.isTrusted }
        .confirmationDialog("Clear all activity?", isPresented: $confirmClear) { Button("Clear", role: .destructive) { model.activity.clear() } }
    }

    private func move(_ section: PanelSection, _ offset: Int) {
        guard let index = preferences.order.firstIndex(of: section), preferences.order.indices.contains(index + offset) else { return }
        preferences.order.swapAt(index, index + offset)
    }
}
