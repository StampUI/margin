import AppKit
import Combine
import MarginCore
import SwiftUI

/// One thing a row can do from the keyboard, besides its main action.
struct NavAction {
    let title: String
    /// Pressed while the row is selected, if the row offers a key for it.
    let key: KeyEquivalent?
    let run: () -> Void
}

extension View {
    /// Makes a row reachable with the arrow keys. Return runs primary. Ctrl Return shows actions; VoiceOver gets them as custom actions.
    ///
    /// `id` must be unique and stable across redraws, for example `"task:\(task.id)"`.
    func navRow(_ id: String, primary: (() -> Void)? = nil, actions: [NavAction] = []) -> some View {
        modifier(NavRow(id: id, primary: primary, actions: actions))
    }

    /// Which part of the panel the rows inside belong to. Tab jumps from one part to the next.
    func navSection(_ name: String) -> some View { environment(\.navSection, name) }
}

// MARK: Environment

private struct NavSelectedKey: EnvironmentKey { static let defaultValue = false }
private struct NavSectionKey: EnvironmentKey { static let defaultValue = "" }
private struct NavParentKey: EnvironmentKey { static let defaultValue: String? = nil }

extension EnvironmentValues {
    /// True inside the row the keyboard has selected. `HoverRow` draws it like a hover.
    var navSelected: Bool {
        get { self[NavSelectedKey.self] }
        set { self[NavSelectedKey.self] = newValue }
    }
    var navSection: String {
        get { self[NavSectionKey.self] }
        set { self[NavSectionKey.self] = newValue }
    }
    fileprivate var navParent: String? {
        get { self[NavParentKey.self] }
        set { self[NavParentKey.self] = newValue }
    }
}

// MARK: Layout

/// Where a row sits. Collected through a preference, so the order is the order on screen.
struct NavEntry: Equatable {
    var id: String
    var section: String
    var parent: String?
    /// In the scroll content, so scrolling does not reorder anything.
    var frame: CGRect
    /// In the window, for the menu Ctrl Return opens.
    var window: CGRect
}

struct NavRowsKey: PreferenceKey {
    static let defaultValue: [NavEntry] = []
    static func reduce(value: inout [NavEntry], nextValue: () -> [NavEntry]) { value.append(contentsOf: nextValue()) }
}

/// Rows below the scrolling list, such as the agent composer. They always come last.
struct NavFooterKey: PreferenceKey {
    static let defaultValue: [NavEntry] = []
    static func reduce(value: inout [NavEntry], nextValue: () -> [NavEntry]) { value.append(contentsOf: nextValue()) }
}

private struct NavFooterFlag: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var navFooter: Bool {
        get { self[NavFooterFlag.self] }
        set { self[NavFooterFlag.self] = newValue }
    }
}

private struct NavRow: ViewModifier {
    let id: String
    let primary: (() -> Void)?
    let actions: [NavAction]
    @ObservedObject private var nav = Nav.shared
    @Environment(\.navSection) private var section
    @Environment(\.navParent) private var parent
    @Environment(\.navFooter) private var footer

    func body(content: Content) -> some View {
        let selected = nav.selected == id
        let _ = nav.register(id, primary: primary, actions: actions)
        content
            .environment(\.navSelected, selected)
            .environment(\.navParent, id)
            .background {
                GeometryReader { proxy in
                    let entry = NavEntry(id: id, section: section, parent: parent, frame: proxy.frame(in: .named(Nav.space)), window: proxy.frame(in: .global))
                    if footer { Color.clear.preference(key: NavFooterKey.self, value: [entry]) }
                    else { Color.clear.preference(key: NavRowsKey.self, value: [entry]) }
                }
            }
            .overlay(alignment: .top) {
                // On the row's first line, so a task with its steps open keeps the keys next to its title.
                if selected, nav.hints {
                    GeometryReader { proxy in
                        RowKeys(primary: primary != nil, actions: actions).padding(.trailing, 6)
                            .frame(width: proxy.size.width, height: min(proxy.size.height, 40), alignment: .trailing)
                    }
                    .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.12), value: selected && nav.hints)
            .id(id)
            .focusEffectDisabled()
            .accessibilityActions {
                ForEach(Array(actions.enumerated()), id: \.offset) { _, action in Button(action.title, action: action.run) }
            }
            .modifier(DefaultAction(run: primary))
    }
}

private struct DefaultAction: ViewModifier {
    var run: (() -> Void)?
    func body(content: Content) -> some View {
        if let run { content.accessibilityAction(.default, run) } else { content }
    }
}

// MARK: The keyboard

/// Selection and keys for the panel. One per app: there is one panel.
@MainActor
final class Nav: NSObject, ObservableObject {
    static let shared = Nav()
    static let space = "nav"

    /// Nil until the first arrow key: a panel opened from the mouse shows no selection.
    @Published private(set) var selected: String?
    /// Command held for a moment: key caps show next to everything that has a key.
    @Published private(set) var hints = isDemo && ProcessInfo.processInfo.environment["MARGIN_HINTS"] == "1"
    /// "" asks the add field for the keyboard; anything else is also typed into it.
    let addRequests = PassthroughSubject<String, Never>()
    /// The add field has the keyboard. Up and Down then leave it for the list.
    var addFieldFocused = false
    weak var model: AppModel?

    private var selection = Selection()
    private var rows: [NavEntry] = [], footer: [NavEntry] = []
    private var handlers: [String: (primary: (() -> Void)?, actions: [NavAction])] = [:]
    private weak var window: NSWindow?
    private var monitor: Any?
    private var hintTimer: Timer?
    private var resign: NSObjectProtocol?
    private var draftUndo: (draft: Draft, tasks: [TaskItem])?
    /// MARGIN_SELECT=<row index> draws the selection in a demo snapshot.
    private var demoSelect = isDemo ? ProcessInfo.processInfo.environment["MARGIN_SELECT"].flatMap(Int.init) : nil

    static let addID = "tasks:add"
    /// Rows whose id starts with this belong to a question: buttons side by side, and a held key never answers.
    static let choice = "choice:"
    /// A row to select as soon as it is on screen.
    private var wanted: String?
    private var choosing: Bool { selection.selected?.hasPrefix(Self.choice) == true }

    var selectedSection: String? { selection.current?.section }

    fileprivate func register(_ id: String, primary: (() -> Void)?, actions: [NavAction]) {
        handlers[id] = (primary, actions)
    }

    func layout(rows: [NavEntry]) { self.rows = rows; reorder() }
    func layout(footer: [NavEntry]) { self.footer = footer; reorder() }

    private func reorder() {
        let ordered = rows.sorted { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) } + footer
        let next = ordered.map { SelectionRow($0.id, section: $0.section, parent: $0.parent) }
        guard next != selection.rows || demoSelect != nil else { return }
        selection.update(next)
        if let id = wanted, next.contains(where: { $0.id == id }) { selection.select(id); wanted = nil }
        if let index = demoSelect, next.indices.contains(index) { selection.select(next[index].id); demoSelect = nil }
        publish()
    }

    /// Hands the keyboard to a question that is about to show.
    func ask(_ id: String) {
        window?.makeFirstResponder(nil)
        wanted = id
        if selection.rows.contains(where: { $0.id == id }) { wanted = nil; select(id) }
    }

    func select(_ id: String?) { selection.select(id); publish() }

    private func publish() {
        if selected != selection.selected { selected = selection.selected }
    }

    /// The panel closed: nothing is selected next time.
    func reset() {
        selection.clear(); publish()
        wanted = nil
        hide()
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if let resign { NotificationCenter.default.removeObserver(resign) }
        resign = nil
    }

    /// Starts listening to keys aimed at the panel while it is open.
    func attach(_ window: NSWindow) {
        self.window = window
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            let used = MainActor.assumeIsolated { self?.handle(event) == true }
            return used ? nil : event
        }
        resign = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.hide() }
        }
    }

    // MARK: Keys

    /// True when the key was used here.
    private func handle(_ event: NSEvent) -> Bool {
        guard let window, event.window === window, window.isKeyWindow else { return false }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask).subtracting([.capsLock, .numericPad, .function])
        if event.type == .flagsChanged { holdCommand(flags == .command); return false }
        hide()
        let editing = window.firstResponder is NSText
        let code = Int(event.keyCode)

        if code == Key.escape {
            if editing { window.makeFirstResponder(nil) } else if model?.agent.question != nil { model?.agent.decline() } else { model?.close() }
            return true
        }
        if editing {
            // Down from the add field enters the list, Up goes to whatever sits above it.
            guard addFieldFocused, flags.isEmpty, code == Key.down || code == Key.up else { return false }
            window.makeFirstResponder(nil)
            addFieldFocused = false
            selection.select(Self.addID)
            if code == Key.down { selection.next() } else { selection.previous() }
            if selection.selected == Self.addID { selection.clear() }
            land()
            return true
        }
        if flags.contains(.command) || flags.contains(.option) { return false }
        if flags.contains(.control) {
            guard code == Key.return || code == Key.enter else { return false }
            showMenu()
            return true
        }

        if choosing {
            switch code {
            case Key.return, Key.enter, Key.space:
                if !event.isARepeat, let id = selection.selected { handlers[id]?.primary?() }
                return true
            case Key.right: selection.next(); land(); return true
            case Key.left: selection.previous(); land(); return true
            default: break
            }
        }
        switch code {
        case Key.down: selection.next(); land()
        case Key.up: selection.previous(); land()
        case Key.home: selection.first(); land()
        case Key.end: selection.last(); land()
        case Key.tab: if flags.contains(.shift) { selection.previousSection() } else { selection.nextSection() }; land()
        case Key.return, Key.enter:
            guard let id = selection.selected, let primary = handlers[id]?.primary else { return false }
            primary()
        case Key.space: run(KeyEquivalent.space.character)
        case Key.right: run(KeyEquivalent.rightArrow.character)
        case Key.left: run(KeyEquivalent.leftArrow.character)
        case Key.delete, Key.forwardDelete: run(KeyEquivalent.delete.character)
        default:
            guard let text = event.characters, let scalar = text.unicodeScalars.first,
                  !CharacterSet.controlCharacters.contains(scalar), !(0xF700...0xF8FF).contains(scalar.value) else { return false }
            if !flags.contains(.shift), let key = text.lowercased().first, run(key) { return true }
            // Anything else typed starts a new task.
            if !text.trimmingCharacters(in: .whitespaces).isEmpty { addRequests.send(text) }
        }
        return true
    }

    /// Runs the selected row's action for `key`, if it has one.
    @discardableResult
    private func run(_ key: Character) -> Bool {
        guard let id = selection.selected, let action = handlers[id]?.actions.first(where: { $0.key?.character == key }) else { return false }
        action.run()
        return true
    }

    /// After a move: show it, and hand the keyboard to the add field when it is the row.
    private func land() {
        publish()
        if selection.selected == Self.addID { addRequests.send("") }
    }

    // MARK: Menu

    private final class Box: NSObject { let run: () -> Void; init(_ run: @escaping () -> Void) { self.run = run } }

    /// Ctrl Return: every action of the row, under the row.
    private func showMenu() {
        guard let id = selection.selected, let actions = handlers[id]?.actions, !actions.isEmpty, let view = window?.contentView,
              let entry = (rows + footer).first(where: { $0.id == id }) else { NSSound.beep(); return }
        let menu = NSMenu()
        menu.autoenablesItems = false
        for action in actions {
            let item = NSMenuItem(title: action.title, action: #selector(choose(_:)), keyEquivalent: action.key.map(Self.menuKey) ?? "")
            item.keyEquivalentModifierMask = []
            item.target = self
            item.representedObject = Box(action.run)
            menu.addItem(item)
        }
        let point = NSPoint(x: entry.window.minX + 28, y: view.isFlipped ? entry.window.maxY : view.bounds.height - entry.window.maxY)
        menu.popUp(positioning: nil, at: point, in: view)
    }

    @objc private func choose(_ item: NSMenuItem) { (item.representedObject as? Box)?.run() }

    private static func menuKey(_ key: KeyEquivalent) -> String {
        key.character == KeyEquivalent.delete.character ? String(UnicodeScalar(UInt8(NSBackspaceCharacter))) : String(key.character)
    }

    // MARK: Hints

    private func holdCommand(_ held: Bool) {
        guard held else { hide(); return }
        guard hintTimer == nil, !hints else { return }
        hintTimer = .scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.hintTimer = nil; withAnimation(.easeOut(duration: 0.12)) { self?.hints = true } }
        }
    }

    private func hide() {
        hintTimer?.invalidate(); hintTimer = nil
        if hints { withAnimation(.easeOut(duration: 0.15)) { hints = false } }
    }

    // MARK: Undo for parked text

    /// Deletes parked text so ⌘Z can bring it back, as long as no task changed since.
    func delete(_ draft: Draft, from store: DraftStore) {
        draftUndo = (draft, model?.tasks.tasks ?? [])
        withAnimation(.snappy(duration: 0.2)) { store.delete(draft.id) }
    }

    var canUndoDraft: Bool { draftUndo.map { $0.tasks == model?.tasks.tasks } ?? false }

    /// True when ⌘Z brought parked text back.
    func undoDraft() -> Bool {
        guard canUndoDraft, let undo = draftUndo, let model else { draftUndo = nil; return false }
        draftUndo = nil
        withAnimation(.snappy(duration: 0.2)) { model.drafts.restore(undo.draft) }
        return true
    }

    // MARK: Joining

    /// ⌘J: the next meeting with a link today, or a short sound when there is none.
    func joinNext() {
        guard let calendar = model?.calendar else { return }
        let next = calendar.meetingsLeft.filter { $0.link != nil }.min { $0.start < $1.start }
        if let link = next?.link { NSWorkspace.shared.open(link) } else { NSSound.beep() }
    }
}

private enum Key {
    static let `return` = 36, enter = 76, tab = 48, space = 49, delete = 51, escape = 53, forwardDelete = 117
    static let home = 115, end = 119, left = 123, right = 124, down = 125, up = 126
}

// MARK: Helpers for rows

/// Return on a blurred row shows it first.
@MainActor
func peekOr(_ key: String, in section: PanelSection?, _ run: @escaping () -> Void) -> () -> Void {
    { Privacy.shared.hides(key, in: section) ? Privacy.shared.peek(key) : run() }
}

/// The menu line that blurs one row, as a keyboard action.
@MainActor
func veilAction(_ key: String) -> NavAction {
    NavAction(title: Privacy.shared.isMarked(key) ? "Stop blurring" : "Blur", key: nil) { Privacy.shared.toggle(key) }
}

/// Dates said the way a person would, for VoiceOver.
enum Spoken {
    static func due(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        switch days {
        case ..<(-1): return "\(-days) days late"
        case -1: return "1 day late"
        case 0: return "due today"
        case 1: return "due tomorrow"
        case 2..<7: return "due " + date.formatted(.dateTime.weekday(.wide))
        default: return "due " + date.formatted(.dateTime.day().month(.wide))
        }
    }

    static func minutes(_ seconds: Double) -> String {
        let minutes = max(1, Int(seconds / 60))
        if minutes < 60 { return minutes == 1 ? "1 minute" : "\(minutes) minutes" }
        let hours = minutes / 60
        return hours == 1 ? "1 hour" : "\(hours) hours"
    }
}

/// Shown only for the row the mouse is on or the keyboard has selected.
struct WhenSelected<Content: View>: View {
    var also: Bool
    @ViewBuilder var content: Content
    @Environment(\.navSelected) private var selected
    var body: some View { content.opacity(also || selected ? 1 : 0) }
}
