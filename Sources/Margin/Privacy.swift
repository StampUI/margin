import CoreAudio
import MarginCore
import SwiftUI

/// What is out of focus, so the panel can be open while others see the screen.
///
/// Three ways in: the eye at the top blurs everything, the eye on a section blurs that section, and a right-click blurs one row.
/// A click on something blurred shows it until the panel closes.
@MainActor
final class Privacy: ObservableObject {
    static let shared = Privacy()

    @Published private var manual = appDefaults.bool(forKey: "privacyAll") && !isDemo { didSet { if !isDemo { appDefaults.set(manual, forKey: "privacyAll") } } }
    @Published private var marked = Set(isDemo ? [] : appDefaults.stringArray(forKey: "privacyMarked") ?? []) { didSet { if !isDemo { appDefaults.set(Array(marked), forKey: "privacyMarked") } } }
    @Published private var peeked = Set<String>()
    @Published private(set) var inCall = false
    /// The user asked to see everything during this call.
    @Published private var shownInCall = false
    private var microphone: MicrophoneWatch?

    /// Everything is blurred, by hand or because of a call.
    var all: Bool { manual || inCall && !shownInCall }

    func toggleAll() {
        if all { manual = false; shownInCall = inCall } else { manual = true }
        peeked = []
    }

    func isMarked(_ key: String) -> Bool { marked.contains(key) }
    func toggle(_ key: String) { peeked.remove(key); marked.formSymmetricDifference([key]) }
    func toggle(_ section: PanelSection) { peeked = []; toggle(Self.key(section)) }
    func peek(_ key: String) { peeked.insert(key) }
    func panelClosed() { if !peeked.isEmpty { peeked = [] } }

    static func key(_ section: PanelSection) -> String { "section:\(section.rawValue)" }
    func hides(_ section: PanelSection?) -> Bool { all || section.map { marked.contains(Self.key($0)) } ?? false }
    func hides(_ key: String, in section: PanelSection?) -> Bool { !peeked.contains(key) && (hides(section) || marked.contains(key)) }

    // MARK: Calls

    /// Listens for the microphone starting or stopping instead of asking every few seconds.
    /// The list of apps behind it is read only then, and when the panel opens.
    func start() {
        guard !isDemo, microphone == nil else { return }
        checkCall()
        // Before macOS 14.2 there is no way to tell which app listens, so there is nothing to watch.
        guard #available(macOS 14.2, *) else { return }
        microphone = MicrophoneWatch { [weak self] running in
            guard let self else { return }
            if running { self.checkCall() } else if self.inCall { self.inCall = false; self.shownInCall = false; self.peeked = [] }
        }
    }

    func checkCall() {
        let now = Preferences.shared.blurInCalls && CallApps.inCall(microphone: Microphone.listeners())
        guard now != inCall else { return }
        inCall = now; shownInCall = false; peeked = []
    }
}

/// Calls back on the main thread when the default input device starts or stops being used by anyone,
/// and follows the default device when it changes. Hears nothing and needs no permission.
@MainActor
final class MicrophoneWatch {
    private let changed: @MainActor (Bool) -> Void
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var running: AudioObjectPropertyListenerBlock?
    private var defaultDevice: AudioObjectPropertyListenerBlock?
    private static var runningAddress = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    private static var defaultAddress = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)

    init(_ changed: @escaping @MainActor (Bool) -> Void) {
        self.changed = changed
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in MainActor.assumeIsolated { self?.attach(notify: true) } }
        defaultDevice = block
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &Self.defaultAddress, .main, block)
        attach(notify: false)
    }

    private func attach(notify: Bool) {
        var id = AudioObjectID(kAudioObjectUnknown), size = UInt32(MemoryLayout<AudioObjectID>.size)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &Self.defaultAddress, 0, nil, &size, &id)
        if id != device {
            if let running, device != kAudioObjectUnknown { AudioObjectRemovePropertyListenerBlock(device, &Self.runningAddress, .main, running) }
            running = nil
            device = id
            if id != kAudioObjectUnknown {
                let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in MainActor.assumeIsolated { self?.report() } }
                running = block
                AudioObjectAddPropertyListenerBlock(id, &Self.runningAddress, .main, block)
            }
        }
        if notify { report() }
    }

    private func report() {
        var value: UInt32 = 0, size = UInt32(MemoryLayout<UInt32>.size)
        guard device != kAudioObjectUnknown, AudioObjectGetPropertyData(device, &Self.runningAddress, 0, nil, &size, &value) == noErr else { return changed(false) }
        changed(value != 0)
    }
}

/// Which apps use the microphone right now. It hears nothing and needs no permission.
enum Microphone {
    static func listeners() -> [String] {
        guard #available(macOS 14.2, *) else { return [] }
        return list(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList).filter { number($0, kAudioProcessPropertyIsRunningInput) != 0 }.compactMap { bundle($0) }
    }

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        .init(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }
    private static func list(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> [AudioObjectID] {
        var address = address(selector), size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var found = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(object, &address, 0, nil, &size, &found) == noErr else { return [] }
        return Array(found.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }
    private static func number(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector) -> UInt32 {
        var address = address(selector), size = UInt32(MemoryLayout<UInt32>.size), value: UInt32 = 0
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value : 0
    }
    @available(macOS 14.2, *)
    private static func bundle(_ object: AudioObjectID) -> String? {
        var address = address(kAudioProcessPropertyBundleID), size = UInt32(MemoryLayout<CFString?>.size)
        var value: Unmanaged<CFString>?
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &value) == noErr ? value?.takeRetainedValue() as String? : nil
    }
}

/// Puts one row out of focus. A click brings it back until the panel closes.
private struct Veil: ViewModifier {
    var key: String
    var section: PanelSection?
    @ObservedObject private var privacy = Privacy.shared
    func body(content: Content) -> some View {
        let hidden = privacy.hides(key, in: section)
        // The text is swapped for plain bars before it is blurred, so no blur has to be strong enough to hide it.
        content
            .redacted(reason: hidden ? .placeholder : [])
            .blur(radius: hidden ? 4.5 : 0)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous).inset(by: hidden ? 0 : -20))
            .accessibilityHidden(hidden)
            .overlay {
                if hidden {
                    Color.clear.contentShape(Rectangle()).onTapGesture { privacy.peek(key) }.help("Click to show").accessibilityElement().accessibilityLabel("Hidden").accessibilityAddTraits(.isButton)
                }
            }
            .animation(.easeOut(duration: 0.28), value: hidden)
    }
}

/// Blurs without taking the clicks, for controls that have to keep working.
private struct Haze: ViewModifier {
    @ObservedObject private var privacy = Privacy.shared
    func body(content: Content) -> some View { content.redacted(reason: privacy.all ? .placeholder : []).blur(radius: privacy.all ? 4 : 0).animation(.easeOut(duration: 0.28), value: privacy.all) }
}

extension View {
    func veil(_ key: String, in section: PanelSection? = nil) -> some View { modifier(Veil(key: key, section: section)) }
    func haze() -> some View { modifier(Haze()) }
    /// A row with no menu of its own: right-click blurs it.
    func veiledRow(_ key: String, in section: PanelSection? = nil) -> some View { veil(key, in: section).contextMenu { VeilButton(key: key) } }
}

/// The menu line that blurs one row, or stops.
struct VeilButton: View {
    var key: String
    @ObservedObject private var privacy = Privacy.shared
    var body: some View { Button(privacy.isMarked(key) ? "Stop blurring" : "Blur") { privacy.toggle(key) } }
}

/// On a section header: shows up on hover, stays while the section is blurred.
struct SectionEye: View {
    var section: PanelSection
    var hovering: Bool
    @ObservedObject private var privacy = Privacy.shared
    var body: some View {
        let on = privacy.isMarked(Privacy.key(section))
        if on || hovering && !privacy.all {
            IconButton(symbol: on ? "eye.slash" : "eye", label: on ? "Show \(section.title)" : "Blur \(section.title)", size: 10, color: on ? Ink.primary : Ink.tertiary) { privacy.toggle(section) }
        }
    }
}
