import AppKit

/// Finds the system clock in the menu bar and turns clicks or hovers on it into a call.
///
/// Hovering needs no permission. Taking over the click needs Accessibility, because the click has to be
/// stopped before Notification Center sees it. ⇧-click opens Notification Center as usual, and ⌥-click keeps
/// its macOS meaning (Focus).
final class ClockTrigger: @unchecked Sendable {
    var onClick: (@MainActor (CGRect) -> Void)?
    var onHover: (@MainActor (CGRect) -> Void)?
    var onTrustChange: (@MainActor (Bool) -> Void)?

    private let lock = NSLock()
    private var clickEnabled = false
    private var swallowUp = false
    private var tap: CFMachPort?
    private var tapLoop: CFRunLoop?
    private var watchdog: Timer?
    private var hoverMonitor: Any?
    private var dwell: DispatchWorkItem?
    private var cachedClock: (rect: CGRect, at: Date)?

    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func askForTrust() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        // macOS shows its own prompt only once, so always take the user to the switch as well.
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    // MARK: Finding the clock

    /// The clock is always the rightmost item Control Center draws in a menu bar. Coordinates start at the top left.
    static func clock(near point: CGPoint) -> CGRect? {
        var display = CGDirectDisplayID(), count: UInt32 = 0
        CGGetDisplaysWithPoint(point, 1, &display, &count)
        guard count > 0 else { return nil }
        let screen = CGDisplayBounds(display)
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else { return nil }
        let items = windows.compactMap { window -> CGRect? in
            guard window[kCGWindowLayer as String] as? Int == 25, let bounds = window[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: bounds as CFDictionary),
                  abs(rect.minY - screen.minY) < 2, rect.height < 60, rect.width > 10, screen.contains(CGPoint(x: rect.midX, y: rect.midY)),
                  let pid = window[kCGWindowOwnerPID as String] as? pid_t, isControlCenter(pid) else { return nil }
            return rect
        }
        return items.max { $0.maxX < $1.maxX }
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
        watchdog?.invalidate(); watchdog = nil
        if enabled {
            startTapIfTrusted()
            // Accessibility can be granted or revoked at any time. A tap left running without it would stall clicks.
            watchdog = .scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                let trusted = Self.isTrusted
                if trusted { self?.startTapIfTrusted() } else { self?.stopTap() }
                MainActor.assumeIsolated { self?.onTrustChange?(trusted) }
            }
            watchdog?.tolerance = 0.5
        } else { stopTap() }
    }

    var isTapping: Bool { tap != nil }

    private func startTapIfTrusted() {
        guard tap == nil, Self.isTrusted else { return }
        let mask = CGEventMask(1 << CGEventType.leftMouseDown.rawValue | 1 << CGEventType.leftMouseUp.rawValue)
        guard let port = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, info in
            let trigger = Unmanaged<ClockTrigger>.fromOpaque(info!).takeUnretainedValue()
            return trigger.handle(type, event) ? nil : Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return }
        tap = port
        // Its own thread, so a busy interface can never slow down the system's clicks.
        let thread = Thread { [weak self] in
            let loop = CFRunLoopGetCurrent()
            CFRunLoopAddSource(loop, CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
            self?.lock.lock(); self?.tapLoop = loop; self?.lock.unlock()
            CFRunLoopRun()
        }
        thread.qualityOfService = .userInteractive
        thread.name = "Margin clock"
        thread.start()
    }

    private func stopTap() {
        guard let port = tap else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        CFMachPortInvalidate(port)
        lock.lock(); let loop = tapLoop; tapLoop = nil; lock.unlock()
        if let loop { CFRunLoopStop(loop) }
        tap = nil
    }

    /// Returns true when the event belongs to Margin and should go no further.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if Self.isTrusted, let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        case .leftMouseDown:
            lock.lock(); defer { lock.unlock() }
            swallowUp = false
            guard clickEnabled, event.flags.isDisjoint(with: [.maskShift, .maskAlternate, .maskControl, .maskCommand]), Self.inMenuBar(event.location),
                  let clock = Self.clock(near: event.location), clock.contains(event.location) else { return false }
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
        if cachedClock == nil || cachedClock!.at.timeIntervalSinceNow < -2 || !cachedClock!.rect.insetBy(dx: -400, dy: 0).contains(point) {
            cachedClock = Self.clock(near: point).map { ($0, Date()) }
        }
        guard let clock = cachedClock?.rect, clock.contains(point) else { dwell?.cancel(); dwell = nil; return }
        guard dwell == nil else { return }
        // A short wait separates "on my way somewhere" from "open this".
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.onHover?(clock) } }
        dwell = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
    }
}
