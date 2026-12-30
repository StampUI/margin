import Carbon.HIToolbox

/// A system-wide shortcut. Carbon is still the only API for this that needs no permission.
@MainActor
final class HotKey {
    var action: (() -> Void)?
    private var reference: EventHotKeyRef?
    private var handler: EventHandlerRef?

    func set(_ shortcut: Shortcut) {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
        let key: Int, modifiers: Int
        switch shortcut {
        case .none: return
        case .optionShiftSpace: (key, modifiers) = (kVK_Space, optionKey | shiftKey)
        case .controlOptionSpace: (key, modifiers) = (kVK_Space, controlKey | optionKey)
        case .commandShiftM: (key, modifiers) = (kVK_ANSI_M, cmdKey | shiftKey)
        }
        if handler == nil {
            var kind = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, _, info in
                let hotKey = Unmanaged<HotKey>.fromOpaque(info!).takeUnretainedValue()
                MainActor.assumeIsolated { hotKey.action?() }
                return noErr
            }, 1, &kind, Unmanaged.passUnretained(self).toOpaque(), &handler)
        }
        RegisterEventHotKey(UInt32(key), UInt32(modifiers), EventHotKeyID(signature: 0x4D52_474E, id: 1), GetApplicationEventTarget(), 0, &reference)
    }
}
