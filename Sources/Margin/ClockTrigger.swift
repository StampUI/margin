import AppKit
import MarginCore

/// Finds the system clock in the menu bar and turns clicks or hovers on it into a call.
///
/// Hovering needs no permission. Taking over the click needs Accessibility, because the click has to be
/// stopped before Notification Center sees it. ⇧-click opens Notification Center as usual, and ⌥-click keeps
/// its macOS meaning (Focus).
final class ClockTrigger: @unchecked Sendable {
    var onClick: (@MainActor (CGRect) -> Void)?
    var onHover: (@MainActor (CGRect) -> Void)?
    var onTrustChange: (@MainActor (Bool) -> Void)?

    // Shared with the tap thread; read and written only under `lock`.
    private let lock = NSLock()
    private var clickEnabled = false
    private var swallowUp = false
    private var tap: CFMachPort?
    private var tapLoop: CFRunLoop?
    /// Where the clock is on each display, found on the main thread so the tap never waits for the window server.
    private var clocks: [CGRect] = []
    private var clocksAt = Date.distantPast
    private var clocksQueued = false

    // Main thread only.
    private var backstop: Repeater?
    private var setupPoll: Repeater?
    private var trustObserver: Distributed?
    private var observers: [(NotificationCenter, Any)] = []
    private var lastTrust: Bool?
    private var hoverMonitor: Any?
    private var dwell: DispatchWorkItem?

    static var isTrusted: Bool { AXIsProcessTrusted() }
    nonisolated(unsafe) private static var askedAt = Date.distantPast

    static func askForTrust() {
        askedAt = Date()
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        // macOS shows its own prompt only once, so always take the user to the switch as well.
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
        NotificationCenter.default.post(name: trustAsked, object: nil)
    }
    private static let trustAsked = Notification.Name("MarginTrustAsked")

    // MARK: Finding the clock

    /// The clock on every display: the rightmost item Control Center draws at the top. Coordinates start at the top left.
    /// A display showing a full-screen window has its menu bar hidden, so it gets no clock and clicks there pass untouched.
    static func findClocks() -> [CGRect] {
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &displays, &count)
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [] }
        let all = windows.compactMap { window -> (layer: Int, rect: CGRect, pid: pid_t)? in
            guard let layer = window[kCGWindowLayer as String] as? Int, let bounds = window[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary), let pid = window[kCGWindowOwnerPID as String] as? pid_t else { return nil }
            return (layer, rect, pid)
        }
        return displays.prefix(Int(count)).compactMap { display -> CGRect? in
            let screen = CGDisplayBounds(display)
            let fullScreen = all.contains { $0.layer == 0 && abs($0.rect.minY - screen.minY) < 1 && abs($0.rect.height - screen.height) < 1 && abs($0.rect.width - screen.width) < 1 && abs($0.rect.minX - screen.minX) < 1 }
            guard !fullScreen else { return nil }
            return all.filter { item in
                item.layer == 25 && abs(item.rect.minY - screen.minY) < 2 && item.rect.height < 60 && item.rect.width > 10
                    && screen.contains(CGPoint(x: item.rect.midX, y: item.rect.midY)) && isControlCenter(item.pid)
            }.map(\.rect).max { $0.maxX < $1.maxX }
        }
    }

    /// Finds the clocks again. Main thread only.
    @MainActor
    private func refreshClocks() {
        let found = Self.findClocks()
        lock.lock(); clocks = found; clocksAt = Date(); clocksQueued = false; lock.unlock()
    }

    private func cachedClock(at point: CGPoint) -> CGRect? {
        lock.lock(); defer { lock.unlock() }
        return clocks.first { $0.contains(point) }
    }

    private static let pidLock = NSLock()
    private static var controlCenter: pid_t = 0
    private static func isControlCenter(_ pid: pid_t) -> Bool {
        pidLock.lock(); defer { pidLock.unlock() }
        if pid == controlCenter { return true }
        guard NSRunningApplication(processIdentifier: pid)?.bundleIdentifier == "com.apple.controlcenter" else { return false }
        controlCenter = pid
        return true
    }

    private static func inMenuBar(_ point: CGPoint) -> Bool {
        var display = CGDirectDisplayID(), count: UInt32 = 0
        CGGetDisplaysWithPoint(point, 1, &display, &count)
        return count > 0 && point.y - CGDisplayBounds(display).minY < 44
    }

    // MARK: Click

    @MainActor
    func setClick(_ enabled: Bool) {
        lock.lock(); clickEnabled = enabled; lock.unlock()
        for (center, token) in observers { center.removeObserver(token) }
        observers = []
        backstop?.stop(); setupPoll?.stop(); trustObserver = nil
        guard enabled else { stopTap(); return }
        refreshClocks()
        startTapIfTrusted()
        // Accessibility can be granted or revoked at any time. A tap left running without it would stall clicks.
        // macOS announces trust changes; the timers only cover a missed announcement and the minutes of setting up.
        backstop = backstop ?? Repeater(Schedule.accessibilityBackstop) { [weak self] in self?.checkTrust() }
        setupPoll = setupPoll ?? Repeater(Schedule.accessibilitySetup) { [weak self] in self?.checkTrust() }
        backstop?.start()
        trustObserver = Distributed.observe("com.apple.accessibility.api") { [weak self] in
            // The switch is saved a moment after the announcement.
            for delay in [0.0, 0.5, 2.0] { DispatchQueue.main.asyncAfter(deadline: .now() + delay) { self?.checkTrust() } }
        }
        let main = NotificationCenter.default, workspace = NSWorkspace.shared.notificationCenter
        func on(_ center: NotificationCenter, _ name: Notification.Name, _ body: @escaping @MainActor (ClockTrigger) -> Void) {
            observers.append((center, center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { if let self { body(self) } }
            }))
        }
        on(main, NSApplication.didChangeScreenParametersNotification) { $0.refreshClocks() }
        on(workspace, NSWorkspace.activeSpaceDidChangeNotification) { trigger in
            trigger.refreshClocks()
            // A full-screen window finishes arriving after the space changes.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak trigger] in trigger?.refreshClocks() }
        }
        on(main, NSWindow.didBecomeKeyNotification) { $0.updateSetupPoll() }
        on(main, NSWindow.willCloseNotification) { trigger in DispatchQueue.main.async { [weak trigger] in trigger?.updateSetupPoll() } }
        // Welcome asks on its own path, so the three minutes start from the notification.
        on(main, Self.trustAsked) { Self.askedAt = Date(); $0.updateSetupPoll() }
        updateSetupPoll()
        checkTrust()
    }

    @MainActor
    private func checkTrust() {
        let trusted = Self.isTrusted
        if trusted { startTapIfTrusted() } else { stopTap() }
        if trusted != lastTrust { lastTrust = trusted; onTrustChange?(trusted) }
        updateSetupPoll()
    }

    /// Quick checks only while Welcome or Settings is open, or for three minutes after asking for Accessibility.
    @MainActor
    private func updateSetupPoll() {
        let setupOpen = NSApp.windows.contains { $0.isVisible && $0.styleMask.contains(.titled) }
        let justAsked = !Self.isTrusted && Date().timeIntervalSince(Self.askedAt) < 180
        if setupOpen || justAsked { setupPoll?.start() } else { setupPoll?.stop() }
    }

    var isTapping: Bool { lock.lock(); defer { lock.unlock() }; return tap != nil }

    @MainActor
    private func startTapIfTrusted() {
        guard !isTapping, Self.isTrusted else { return }
        let mask = CGEventMask(1 << CGEventType.leftMouseDown.rawValue | 1 << CGEventType.leftMouseUp.rawValue)
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, info in
            let trigger = Unmanaged<ClockTrigger>.fromOpaque(info!).takeUnretainedValue()
            return trigger.handle(type, event) ? nil : Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        lock.lock(); tap = port; lock.unlock()
        nonisolated(unsafe) let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        // Its own thread, so a busy interface can never slow down the system's clicks.
        let thread = Thread { [weak self] in
            let loop = CFRunLoopGetCurrent()
            CFRunLoopAddSource(loop, source, .commonModes)
            self?.lock.lock(); self?.tapLoop = loop; self?.lock.unlock()
            CFRunLoopRun()
        }
        thread.qualityOfService = .userInteractive
        thread.name = "Margin clock"
        thread.start()
    }

    @MainActor
    private func stopTap() {
        lock.lock(); let port = tap, loop = tapLoop; tap = nil; tapLoop = nil; lock.unlock()
        guard let port else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        CFMachPortInvalidate(port)
        if let loop { CFRunLoopStop(loop) }
    }

    /// Returns true when the event belongs to Margin and should go no further. Runs on the tap thread: no window server queries here.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            lock.lock(); let port = tap; lock.unlock()
            if let port, Self.isTrusted { CGEvent.tapEnable(tap: port, enable: true) }
            return false
        case .leftMouseDown:
            lock.lock(); defer { lock.unlock() }
            swallowUp = false
            guard clickEnabled, event.flags.isDisjoint(with: [.maskShift, .maskAlternate, .maskControl, .maskCommand]), Self.inMenuBar(event.location) else { return false }
            // A stale map is still used for this click; a fresh one is fetched for the next.
            if !clocksQueued, Date().timeIntervalSince(clocksAt) > 30 {
                clocksQueued = true
                DispatchQueue.main.async { [weak self] in MainActor.assumeIsolated { self?.refreshClocks() } }
            }
            // No known clock, or a hidden menu bar: the click is not ours.
            guard let clock = clocks.first(where: { $0.contains(event.location) }) else { return false }
            swallowUp = true
            DispatchQueue.main.async { [onClick] in MainActor.assumeIsolated { onClick?(clock) } }
            return true
        case .leftMouseUp:
            lock.lock(); defer { lock.unlock() }
            defer { swallowUp = false }
            return swallowUp
        default: return false
        }
    }

    // MARK: Hover

    @MainActor
    func setHover(_ enabled: Bool) {
        if let hoverMonitor { NSEvent.removeMonitor(hoverMonitor) }
        hoverMonitor = nil
        dwell?.cancel(); dwell = nil
        guard enabled else { return }
        hoverMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            MainActor.assumeIsolated { self?.moved() }
        }
    }

    @MainActor
    private func moved() {
        guard let point = CGEvent(source: nil)?.location else { return }
        guard Self.inMenuBar(point) else { dwell?.cancel(); dwell = nil; return }
        lock.lock(); let age = Date().timeIntervalSince(clocksAt); lock.unlock()
        if age > 2, cachedClock(at: point) == nil || age > 30 { refreshClocks() }
        guard let clock = cachedClock(at: point) else { dwell?.cancel(); dwell = nil; return }
        guard dwell == nil else { return }
        // A short wait separates "on my way somewhere" from "open this".
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.onHover?(clock) } }
        dwell = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
    }
}
