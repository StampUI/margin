import AppKit
import Combine
import SwiftUI

private final class GlassPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Flush with the right edge of the screen. Only the left side is an edge, so only it is rounded.
struct PanelSurface: View {
    static let radius: CGFloat = 24
    let model: AppModel
    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: Self.radius, bottomLeadingRadius: Self.radius, style: .continuous)
        PanelView(model: model)
            .clipShape(shape)
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.13), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom)).padding(.trailing, -1).allowsHitTesting(false))
    }
}

/// The panel itself: where it sits, how it arrives, and when it leaves.
@MainActor
final class PanelController {
    static let width: CGFloat = 360
    private let model: AppModel
    private let panel: GlassPanel
    private let tint = NSView()
    private var outside: Any?
    private var hoverWatch: Timer?
    private var closedAt = Date.distantPast
    private var anchor: CGRect?
    private var openedByHover = false
    private var bag = Set<AnyCancellable>()

    init(model: AppModel) {
        self.model = model
        panel = GlassPanel(contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 800), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.title = "Margin"

        let glass = NSVisualEffectView()
        glass.material = .hudWindow
        glass.blendingMode = .behindWindow
        glass.state = .active
        glass.maskImage = Self.mask
        tint.wantsLayer = true
        let host = NSHostingView(rootView: PanelSurface(model: model))
        host.sizingOptions = []
        for view in [tint, host] {
            view.frame = glass.bounds
            view.autoresizingMask = [.width, .height]
            glass.addSubview(view)
        }
        tint.layer?.cornerRadius = PanelSurface.radius
        tint.layer?.cornerCurve = .continuous
        tint.layer?.maskedCorners = [.layerMinXMinYCorner, .layerMinXMaxYCorner]
        panel.contentView = glass

        model.close = { [weak self] in self?.close() }
        Preferences.shared.$tint.sink { [weak self] value in
            self?.tint.layer?.backgroundColor = NSColor(red: 0.03, green: 0.03, blue: 0.045, alpha: value).cgColor
        }.store(in: &bag)
    }

    /// Rounded on the left, square where it meets the edge of the screen.
    private static let mask: NSImage = {
        let radius = PanelSurface.radius
        let image = NSImage(size: NSSize(width: radius + 1, height: radius * 2 + 1), flipped: false) { rect in
            NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: rect.width + radius, height: rect.height), xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: 0)
        image.resizingMode = .stretch
        return image
    }()

    func toggle(at clock: CGRect? = nil) {
        // The same click may already have closed the panel from outside.
        if model.isOpen { close() } else if Date().timeIntervalSince(closedAt) > 0.3 { open(at: clock) }
    }

    func open(at clock: CGRect? = nil, hover: Bool = false) {
        guard !model.isOpen else { return }
        anchor = clock
        openedByHover = hover
        model.isOpen = true
        model.refresh()

        // Ends above the Dock: it reacts to the pointer even through a window that covers it.
        let screen = screen(for: clock), full = screen.frame, visible = screen.visibleFrame
        let frame = NSRect(x: full.maxX - Self.width, y: visible.minY, width: Self.width, height: visible.height)
        let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        panel.setFrame(still ? frame : frame.offsetBy(dx: 28, dy: 0), display: true)
        panel.alphaValue = 0
        // A hover must not steal the keyboard from whatever is being typed.
        if hover { panel.orderFrontRegardless() } else { panel.makeKeyAndOrderFront(nil) }
        panel.makeFirstResponder(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.24
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
            panel.animator().alphaValue = 1
            panel.animator().setFrame(frame, display: true)
        }
        outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { if let self, !self.model.pinned { self.close() } }
        }
        if hover { watchHover(frame) }
    }

    func close() {
        guard model.isOpen else { return }
        model.isOpen = false
        model.pinned = false
        closedAt = Date()
        if let outside { NSEvent.removeMonitor(outside) }
        outside = nil
        hoverWatch?.invalidate(); hoverWatch = nil
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { panel.animator().setFrame(panel.frame.offsetBy(dx: 16, dy: 0), display: true) }
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated { if let self, !self.model.isOpen { self.panel.orderOut(nil) } }
        })
    }

    /// Opened by hovering: leave when the pointer leaves, unless the panel is in use.
    private func watchHover(_ frame: NSRect) {
        var away = 0
        let safe = frame.insetBy(dx: -14, dy: -14)
        hoverWatch = .scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let mouse = NSEvent.mouseLocation, busy = self.model.pinned || self.panel.isKeyWindow
                let top = (NSScreen.screens.first?.frame.maxY ?? 0) - mouse.y
                let onClock = self.anchor?.insetBy(dx: -6, dy: -6).contains(CGPoint(x: mouse.x, y: top)) ?? false
                away = busy || onClock || safe.contains(mouse) ? 0 : away + 1
                if away >= 4 { self.close() }
            }
        }
    }

    /// `clock` uses Core Graphics coordinates, measured down from the top of the main display.
    private func screen(for clock: CGRect?) -> NSScreen {
        let height = NSScreen.screens.first?.frame.maxY ?? 0
        let point = clock.map { CGPoint(x: $0.midX, y: height - $0.midY) } ?? NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main ?? NSScreen.screens[0]
    }
}
