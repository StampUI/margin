import AppKit
import Carbon.HIToolbox
import MarginCore
import SwiftUI

/// Puts away what is being typed, in any app, and brings it back later. One shortcut does both.
///
/// It uses the app's own Cut and Paste, so it works in every text field, and hands the clipboard back untouched.
@MainActor
final class DraftStore: ObservableObject {
    @Published private(set) var drafts: [Draft] = isDemo ? Demo.drafts : Drafts.tidy(Disk.load([Draft].self, "drafts.json") ?? [])
    private var busy = false
    private let note = NotePanel()

    /// Cut does nothing in a terminal, so there text can only be put back.
    private static let terminals: Set = ["com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.Warp-Stable", "net.kovidgoyal.kitty", "org.alacritty", "com.github.wez.wezterm"]

    func toggle() {
        guard !busy else { return }
        guard ClockTrigger.isTrusted else {
            // Say why before System Settings comes up, so it does not appear out of nowhere.
            note.show("Allow Accessibility", "Margin needs it to park text")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { Access.ask() }
            return
        }
        busy = true
        Task {
            defer { busy = false }
            await Keys.released()
            let app = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
            if !Self.terminals.contains(app ?? ""), let draft = await take(from: app) {
                drafts = Drafts.tidy([draft] + drafts); save()
                note.show("Parked", Privacy.shared.all ? nil : draft.title)
            } else if let draft = Drafts.next(drafts, app: app) {
                await paste(draft)
            } else { note.show("Nothing to park", nil) }
        }
    }

    func putBack(_ id: UUID, after delay: Double) {
        guard !busy, let draft = drafts.first(where: { $0.id == id }) else { return }
        guard ClockTrigger.isTrusted else { copy(id); return }
        busy = true
        Task {
            defer { busy = false }
            // The panel has to hand the keyboard back first.
            try? await Task.sleep(for: .seconds(delay))
            await paste(draft)
        }
    }

    func copy(_ id: UUID) {
        guard let draft = drafts.first(where: { $0.id == id }) else { return }
        Clipboard.write(draft.payload, to: .general)
    }

    func delete(_ id: UUID) { drafts.removeAll { $0.id == id }; save() }
    /// Brings back parked text deleted a moment ago, for ⌘Z.
    func restore(_ draft: Draft) { guard !drafts.contains(where: { $0.id == draft.id }) else { return }; drafts = Drafts.tidy([draft] + drafts); save() }
    func tidy() { let next = Drafts.tidy(drafts); if next != drafts { drafts = next; save() } }

    /// Anything a password manager marked as secret stays in memory only.
    private func save() {
        Disk.save(drafts.filter { !$0.flavours.contains { $0.keys.contains("org.nspasteboard.ConcealedType") } }, "drafts.json")
    }

    // MARK: Cut and paste

    private func take(from app: String?) async -> Draft? {
        let board = NSPasteboard.general, before = Clipboard.read(board, restoring: true)
        var count = board.changeCount
        // A selection first. Without one, the whole field, unless it is clearly a document.
        Keys.press("x")
        var cut = await changed(board, from: count, within: 0.2)
        if !cut, Field.mayTakeAll() {
            count = board.changeCount
            Keys.press("a")
            try? await Task.sleep(for: .milliseconds(50))
            Keys.press("x")
            cut = await changed(board, from: count, within: 0.35)
        }
        guard cut else { return nil }
        // Some apps write the plain text first and the rest a moment later.
        try? await Task.sleep(for: .milliseconds(30))
        let flavours = Clipboard.read(board), text = board.string(forType: .string)
        Clipboard.write(before, to: board)
        switch Drafts.judge(text: text, flavours: flavours) {
        case .nothing: return nil
        case .park: return Draft(text: text ?? "Picture", flavours: flavours, app: app)
        case .putBack:
            // Only spaces or empty lines, but they already left the field: paste them back where they were.
            Clipboard.write(flavours, to: board, passing: true)
            let count = board.changeCount
            Keys.press("v")
            try? await Task.sleep(for: .milliseconds(450))
            if board.changeCount == count { Clipboard.write(before, to: board) }
            return nil
        }
    }

    private func paste(_ draft: Draft) async {
        let board = NSPasteboard.general, before = Clipboard.read(board, restoring: true)
        Clipboard.write(draft.payload, to: board, passing: true)
        let count = board.changeCount
        Keys.press("v")
        // The app reads the clipboard in its own time.
        try? await Task.sleep(for: .milliseconds(450))
        if board.changeCount == count { Clipboard.write(before, to: board) }
        guard let index = drafts.firstIndex(where: { $0.id == draft.id }) else { return }
        drafts[index].usedAt = Date()
        drafts = Drafts.tidy(drafts); save()
    }

    private func changed(_ board: NSPasteboard, from count: Int, within limit: Double) async -> Bool {
        let end = Date().addingTimeInterval(limit)
        while Date() < end {
            if board.changeCount != count { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return board.changeCount != count
    }
}

enum Clipboard {
    /// Types that only promise a file. Reading them asks the source app to make that file, which can be slow or fail.
    private static let promises: Set<String> = [
        "com.apple.NSFilePromiseItemMetaData", "com.apple.pasteboard.promised-file-url", "com.apple.pasteboard.promised-file-content-type",
        "com.apple.pasteboard.promised-suggested-file-name", "NSPromiseContentsPboardType", "Apple files promise pasteboard type",
    ]
    /// Above this, one flavour is not worth holding in memory just to hand it back.
    private static let largest = 10 * 1_024 * 1_024

    /// `restoring` is for the copy kept only to put the user's clipboard back afterwards. It skips file promises and
    /// any flavour over 10 MB, so the restore stays quick; those flavours are lost from the clipboard after parking.
    static func read(_ board: NSPasteboard, restoring: Bool = false) -> [[String: Data]] {
        (board.pasteboardItems ?? []).map { item in
            Dictionary(item.types.compactMap { type -> (String, Data)? in
                if restoring, promises.contains(type.rawValue) { return nil }
                guard let data = item.data(forType: type), !restoring || data.count <= largest else { return nil }
                return (type.rawValue, data)
            }, uniquingKeysWith: { a, _ in a })
        }.filter { !$0.isEmpty }
    }

    /// `passing` marks it as short-lived, which clipboard managers respect by not recording it.
    static func write(_ flavours: [[String: Data]], to board: NSPasteboard, passing: Bool = false) {
        board.clearContents()
        let items = flavours.map { flavour in
            let item = NSPasteboardItem()
            for (type, data) in flavour { item.setData(data, forType: .init(type)) }
            if passing { item.setData(Data(), forType: .init("org.nspasteboard.TransientType")) }
            return item
        }
        if !items.isEmpty { board.writeObjects(items) }
    }
}

private enum Field {
    /// False when the keyboard is in something that is not a text field, or in a long document.
    static func mayTakeAll() -> Bool {
        guard let app = NSWorkspace.shared.frontmostApplication else { return false }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.15)
        func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
            var found: CFTypeRef?
            return AXUIElementCopyAttributeValue(element, name as CFString, &found) == .success ? found : nil
        }
        // Electron apps often say nothing about the focus. Cut is harmless outside a text field, so go ahead.
        guard let focus = value(element, kAXFocusedUIElementAttribute), CFGetTypeID(focus) == AXUIElementGetTypeID() else { return app.bundleIdentifier != "com.apple.finder" }
        let field = focus as! AXUIElement
        guard let role = value(field, kAXRoleAttribute) as? String else { return true }
        // A web area or a group is often a whole document, such as a Google Doc: Select All there would cut all of it.
        guard [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role) else { return false }
        return ((value(field, kAXNumberOfCharactersAttribute) as? Int) ?? 0) < 20_000
    }
}

private enum Keys {
    /// Wait for the shortcut's own keys to come up, or they would join the ones we send.
    static func released() async {
        let held: CGEventFlags = [.maskShift, .maskAlternate, .maskControl, .maskCommand], end = Date().addingTimeInterval(1.5)
        while !CGEventSource.flagsState(.combinedSessionState).isDisjoint(with: held), Date() < end { try? await Task.sleep(for: .milliseconds(15)) }
    }

    /// Command and a letter, wherever the current keyboard layout has that letter.
    static func press(_ letter: String) {
        let source = CGEventSource(stateID: .privateState), key = code(letter)
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down)
            event?.flags = .maskCommand
            event?.post(tap: .cgSessionEventTap)
        }
    }

    private static func code(_ letter: String) -> CGKeyCode {
        let usual: [String: Int] = ["a": kVK_ANSI_A, "x": kVK_ANSI_X, "v": kVK_ANSI_V]
        let guess = CGKeyCode(usual[letter]!)
        func types(_ key: CGKeyCode) -> Bool {
            CGEvent(keyboardEventSource: nil, virtualKey: key, keyDown: true).flatMap { $0.flags = []; return NSEvent(cgEvent: $0) }?.charactersIgnoringModifiers?.lowercased() == letter
        }
        return types(guess) ? guess : (0..<50).first(where: types) ?? guess
    }
}

/// A word below the clock that says what happened, then leaves.
@MainActor
private final class NotePanel {
    private var panel: NSPanel?
    private var leave: DispatchWorkItem?

    func show(_ title: String, _ detail: String?) {
        leave?.cancel(); panel?.orderOut(nil)
        let host = NSHostingView(rootView: HStack(spacing: 7) {
            Image(nsImage: Mark.menuBar(lit: false)).foregroundStyle(.primary)
            Text(title).font(.system(size: 13, weight: .semibold))
            if let detail { Text(detail).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1).frame(maxWidth: 220, alignment: .leading).fixedSize(horizontal: true, vertical: false) }
        }.padding(.horizontal, 14).frame(height: 36).background(.regularMaterial, in: Capsule()).padding(12))
        let size = host.fittingSize, screen = NSScreen.main?.visibleFrame ?? .zero
        let panel = NSPanel(contentRect: NSRect(x: screen.maxX - size.width, y: screen.maxY - size.height, width: size.width, height: size.height), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar; panel.isOpaque = false; panel.backgroundColor = .clear; panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.appearance = Preferences.shared.appearance.appearance
        panel.contentView = host
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.15; panel.animator().alphaValue = 1 }
        self.panel = panel
        let work = DispatchWorkItem { NSAnimationContext.runAnimationGroup({ $0.duration = 0.25; panel.animator().alphaValue = 0 }) { panel.orderOut(nil) } }
        leave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: work)
    }
}
