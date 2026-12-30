import Carbon.HIToolbox

/// A system-wide shortcut. Carbon is still the only API for this that needs no permission.
@MainActor
final class HotKey {
    var action: (() -> Void)?
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let id: UInt32

    init(id: UInt32) { self.id = id }

    func set(_ shortcut: Shortcut) {
        switch shortcut {
        case .none: set(nil)
        case .optionShiftSpace: set((kVK_Space, optionKey | shiftKey))
        case .controlOptionSpace: set((kVK_Space, controlKey | optionKey))
        case .commandShiftM: set((kVK_ANSI_M, cmdKey | shiftKey))
        }
    }

    func set(_ shortcut: ParkShortcut) {
        switch shortcut {
        case .none: set(nil)
        case .optionShiftX: set((kVK_ANSI_X, optionKey | shiftKey))
        case .controlOptionX: set((kVK_ANSI_X, controlKey | optionKey))
        case .commandShiftX: set((kVK_ANSI_X, cmdKey | shiftKey))
        }
    }

    private func set(_ combination: (key: Int, modifiers: Int)?) {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
        guard let combination else { return }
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
        RegisterEventHotKey(UInt32(combination.key), UInt32(combination.modifiers), EventHotKeyID(signature: 0x4D52_474E, id: id), GetApplicationEventTarget(), 0, &reference)
    }
}
