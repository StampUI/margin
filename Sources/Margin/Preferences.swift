import AppKit
import MarginCore
import ServiceManagement

enum PanelSection: String, CaseIterable, Codable, Identifiable {
    case tasks, today, calendar, accounts, activity
    var id: String { rawValue }
    var title: String {
        switch self {
        case .tasks: "Tasks"
        case .today: "Today"
        case .calendar: "Calendar"
        case .accounts: "AI accounts"
        case .activity: "Activity"
        }
    }
    var symbol: String {
        switch self {
        case .tasks: "checkmark.circle"
        case .today: "sun.max"
        case .calendar: "calendar"
        case .accounts: "sparkle"
        case .activity: "square.grid.3x3"
        }
    }
}

enum Shortcut: String, CaseIterable, Identifiable {
    case optionShiftSpace = "⌥⇧Space", controlOptionSpace = "⌃⌥Space", commandShiftM = "⌘⇧M", none = "Off"
    var id: String { rawValue }
}

enum Appearance: String, CaseIterable, Identifiable {
    case auto = "Match Mac", light = "Light", dark = "Dark"
    var id: String { rawValue }
    /// `nil` follows the system.
    var appearance: NSAppearance? {
        switch self {
        case .auto: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

enum ParkShortcut: String, CaseIterable, Identifiable {
    case optionShiftX = "⌥⇧X", controlOptionX = "⌃⌥X", commandShiftX = "⌘⇧X", none = "Off"
    var id: String { rawValue }
}

@MainActor
final class Preferences: ObservableObject {
    static let shared = Preferences()
    private let store = appDefaults

    @Published var openOnClick: Bool { didSet { store.set(openOnClick, forKey: "openOnClick") } }
    @Published var openOnHover: Bool { didSet { store.set(openOnHover, forKey: "openOnHover") } }
    @Published var menuBarIcon: Bool { didSet { store.set(menuBarIcon, forKey: "menuBarIcon") } }
    @Published var trackApps: Bool { didSet { store.set(trackApps, forKey: "trackApps") } }
    @Published var agentEnabled: Bool { didSet { store.set(agentEnabled, forKey: "agentEnabled") } }
    /// Look for Claude Code sessions that wait for the user.
    @Published var watchAgents: Bool { didSet { store.set(watchAgents, forKey: "watchAgents") } }
    @Published var syncReminders: Bool { didSet { store.set(syncReminders, forKey: "syncReminders") } }
    var remindersList: String { get { store.string(forKey: "remindersList") ?? "" } set { store.set(newValue, forKey: "remindersList") } }
    @Published var appearance: Appearance { didSet { store.set(appearance.rawValue, forKey: "appearance") } }
    @Published var tint: Double { didSet { store.set(tint, forKey: "tint") } }
    @Published var glow: Double { didSet { store.set(glow, forKey: "glow") } }
    @Published var focusMinutes: Int { didSet { store.set(focusMinutes, forKey: "focusMinutes") } }
    @Published var shortcut: Shortcut { didSet { store.set(shortcut.rawValue, forKey: "shortcut") } }
    @Published var parkShortcut: ParkShortcut { didSet { store.set(parkShortcut.rawValue, forKey: "parkShortcut") } }
    /// Put everything out of focus while a call is on.
    @Published var blurInCalls: Bool { didSet { store.set(blurInCalls, forKey: "blurInCalls") } }
    @Published var name: String { didSet { store.set(name, forKey: "name") } }
    @Published var order: [PanelSection] { didSet { store.set(order.map(\.rawValue), forKey: "order") } }
    @Published var hidden: Set<PanelSection> { didSet { store.set(hidden.map(\.rawValue), forKey: "hidden") } }

    private init() {
        store.register(defaults: ["openOnClick": true, "openOnHover": false, "menuBarIcon": true, "trackApps": true,
                                  "agentEnabled": true, "watchAgents": true, "blurInCalls": true, "tint": 0.5, "glow": 0.8, "focusMinutes": 25])
        openOnClick = store.bool(forKey: "openOnClick")
        openOnHover = store.bool(forKey: "openOnHover")
        menuBarIcon = store.bool(forKey: "menuBarIcon")
        trackApps = store.bool(forKey: "trackApps")
        agentEnabled = store.bool(forKey: "agentEnabled")
        watchAgents = store.bool(forKey: "watchAgents")
        blurInCalls = store.bool(forKey: "blurInCalls")
        syncReminders = store.bool(forKey: "syncReminders")
        appearance = Appearance(rawValue: store.string(forKey: "appearance") ?? "") ?? .auto
        tint = store.double(forKey: "tint")
        glow = store.double(forKey: "glow")
        focusMinutes = store.integer(forKey: "focusMinutes")
        shortcut = Shortcut(rawValue: store.string(forKey: "shortcut") ?? "") ?? .optionShiftSpace
        parkShortcut = ParkShortcut(rawValue: store.string(forKey: "parkShortcut") ?? "") ?? .optionShiftX
        let fullName = isDemo ? "Alex" : NSFullUserName()
        name = store.string(forKey: "name") ?? fullName.split(separator: " ").first.map(String.init) ?? ""
        let saved = (store.stringArray(forKey: "order") ?? []).compactMap(PanelSection.init)
        // A section that is new in this version goes after the one it follows by default, not to the end.
        order = PanelSection.allCases.enumerated().reduce(into: saved) { order, entry in
            guard !order.contains(entry.element) else { return }
            let before = entry.offset > 0 ? order.firstIndex(of: PanelSection.allCases[entry.offset - 1]) : nil
            order.insert(entry.element, at: before.map { $0 + 1 } ?? (entry.offset == 0 ? 0 : order.endIndex))
        }
        hidden = Set((store.stringArray(forKey: "hidden") ?? []).compactMap(PanelSection.init))
    }

    var visible: [PanelSection] { order.filter { !hidden.contains($0) } }

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send()
            do { newValue ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() } catch { NSSound.beep() }
        }
    }
}
