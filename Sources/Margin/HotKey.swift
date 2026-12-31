import Carbon.HIToolbox
import Combine

/// Which global shortcuts another app already holds, for Settings to say so.
@MainActor
final class HotKeyStatus: ObservableObject {
    static let shared = HotKeyStatus()
    /// The ids of the shortcuts that could not be registered.
    @Published private(set) var taken: Set<UInt32> = []
    fileprivate func set(_ id: UInt32, taken: Bool) {
        guard self.taken.contains(id) != taken else { return }
        if taken { self.taken.insert(id) } else { self.taken.remove(id) }
    }
}

/// A system-wide shortcut. Carbon is still the only API for this that needs no permission.
@MainActor
final class HotKey {
    var action: (() -> Void)?
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let id: UInt32

    /// The ids main.swift gives the two shortcuts.
    static let panelID: UInt32 = 1, parkID: UInt32 = 2

    init(id: UInt32) { self.id = id }

    /// False when another app holds the combination. Settings shows that through `HotKeyStatus`.
    @discardableResult
    func set(_ shortcut: Shortcut) -> Bool {
        switch shortcut {
        case .none: set(nil)
        case .optionShiftSpace: set((kVK_Space, optionKey | shiftKey))
        case .controlOptionSpace: set((kVK_Space, controlKey | optionKey))
        case .commandShiftM: set((kVK_ANSI_M, cmdKey | shiftKey))
        }
    }

    @discardableResult
    func set(_ shortcut: ParkShortcut) -> Bool {
        switch shortcut {
        case .none: set(nil)
        case .optionShiftX: set((kVK_ANSI_X, optionKey | shiftKey))
        case .controlOptionX: set((kVK_ANSI_X, controlKey | optionKey))
        case .commandShiftX: set((kVK_ANSI_X, cmdKey | shiftKey))
        }
    }

    private func set(_ combination: (key: Int, modifiers: Int)?) -> Bool {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
        guard let combination else { HotKeyStatus.shared.set(id, taken: false); return true }
        if handler == nil {
            var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, event, info in
                let hotKey = Unmanaged<HotKey>.fromOpaque(info!).takeUnretainedValue()
                var pressed = EventHotKeyID()
                GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &pressed)
                // Every handler hears every shortcut. Let the others have theirs.
                guard pressed.id == hotKey.id else { return OSStatus(eventNotHandledErr) }
                MainActor.assumeIsolated { hotKey.action?() }
                return noErr
            }, 1, &kind, Unmanaged.passUnretained(self).toOpaque(), &handler)
        }
        let status = RegisterEventHotKey(UInt32(combination.key), UInt32(combination.modifiers), EventHotKeyID(signature: 0x4D52_474E, id: id), GetApplicationEventTarget(), 0, &reference)
        let ok = status == noErr && reference != nil
        if !ok { reference = nil }
        HotKeyStatus.shared.set(id, taken: !ok)
        return ok
    }
}
