import AppKit
import Combine
import SwiftUI

private final class GlassPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    /// A text field being edited keeps ⌘Z and ⇧⌘Z for its own typing.
    private var editing: Bool { firstResponder is NSText }

    // NSWindow answers undo: itself, which would stop ⌘Z here. Outside a text field it goes on to the app delegate,
    // the end of the responder chain, which undoes the last task change.
    @objc func undo(_ sender: Any?) {
        if editing { undoManager?.undo() } else if !Nav.shared.undoDraft() { NSApp.sendAction(#selector(undo(_:)), to: NSApp.delegate, from: sender) }
    }

    @objc func redo(_ sender: Any?) { if editing { undoManager?.redo() } }

    override func validateUserInterfaceItem(_ item: NSValidatedUserInterfaceItem) -> Bool {
        switch item.action {
        case #selector(undo(_:)):
            if editing { return undoManager?.canUndo == true }
            if Nav.shared.canUndoDraft { return true }
            guard let menuItem = item as? NSMenuItem, let app = NSApp.delegate as? NSMenuItemValidation else { return true }
            return app.validateMenuItem(menuItem)
        case #selector(redo(_:)): return editing && undoManager?.canRedo == true
        default: return super.validateUserInterfaceItem(item)
        }
    }
}

/// Flush with the right edge of the screen. Only the left side is an edge, so only it is rounded.
struct PanelSurface: View {
    static let radius: CGFloat = 24
    @ObservedObject var model: AppModel
    @ObservedObject private var preferences = Preferences.shared
    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: Self.radius, bottomLeadingRadius: Self.radius, style: .continuous)
        PanelView(model: model)
            .background { TimelineView(PanelClock(live: model.isOpen)) { Atmosphere(hour: Calendar.current.component(.hour, from: $0.date), strength: preferences.glow) } }
            .clipShape(shape)
    }
}

/// A soft shadow in its own window. The system's window shadow draws a hard bright line around dark windows,
/// and this one also lets clicks through.
private final class ShadowPanel: NSPanel {
    static let reach: CGFloat = 70
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false; backgroundColor = .clear; hasShadow = false; ignoresMouseEvents = true; animationBehavior = .none
        contentView = NSHostingView(rootView: LinearGradient(stops: [
            .init(color: .clear, location: 0), .init(color: .black.opacity(0.05), location: 0.35), .init(color: .black.opacity(0.16), location: 0.7), .init(color: .black.opacity(0.34), location: 1),
        ], startPoint: .leading, endPoint: .trailing).mask(LinearGradient(stops: [
            .init(color: .clear, location: 0), .init(color: .black, location: 0.09), .init(color: .black, location: 0.91), .init(color: .clear, location: 1),
        ], startPoint: .top, endPoint: .bottom)))
    }
}

/// The panel itself: where it sits, how it arrives, and when it leaves.
@MainActor
final class PanelController: NSObject {
    static let width: CGFloat = 360
    private let model: AppModel
    private let panel: GlassPanel
    private let tint = NSView()
    private let shadow = ShadowPanel()
    /// Everything visible. The window itself never moves: Core Animation slides this layer in the render server,
    /// so the motion stays smooth even while the app is busy reading calendars or quotas.
    private let stage = NSView()
    private var outside: Any?
    private var hoverWatch: Timer?
    private var closedAt = Date.distantPast
    private var anchor: CGRect?
    private var openedByHover = false
    private var bag = Set<AnyCancellable>()

    init(model: AppModel) {
        self.model = model
        panel = GlassPanel(contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 800), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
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
        let container = NSView()
        container.wantsLayer = true
        container.layer?.masksToBounds = true
        stage.wantsLayer = true
        glass.frame = stage.bounds
        glass.autoresizingMask = [.width, .height]
        stage.addSubview(glass)
        stage.autoresizingMask = [.width, .height]
        stage.frame = container.bounds
        container.addSubview(stage)
        panel.contentView = container

        model.close = { [weak self] in self?.close() }
        Nav.shared.model = model
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.paint() }
        }
        Preferences.shared.$appearance.sink { [weak self] in self?.panel.appearance = $0.appearance }.store(in: &bag)
        Preferences.shared.$tint.map { _ in () }.merge(with: panel.publisher(for: \.effectiveAppearance).map { _ in () })
            .receive(on: DispatchQueue.main).sink { [weak self] in self?.paint() }.store(in: &bag)
        paint()
    }

    private func paint() {
        // Reduce Transparency: the glass becomes a solid near-black or near-white.
        let solid = Display.reducedTransparency
        tint.layer?.backgroundColor = Self.tint(panel.effectiveAppearance, solid ? 1 : Preferences.shared.tint, solid: solid).cgColor
    }

    /// How solid the glass is. Light glass starts out brighter, so the same setting needs less.
    static func tint(_ appearance: NSAppearance, _ value: Double, solid: Bool = false) -> NSColor {
        let dark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        if solid { return dark ? NSColor(red: 0.075, green: 0.075, blue: 0.085, alpha: 1) : NSColor(red: 0.965, green: 0.968, blue: 0.975, alpha: 1) }
        return dark ? NSColor(red: 0.03, green: 0.03, blue: 0.045, alpha: value) : NSColor(red: 0.95, green: 0.97, blue: 1, alpha: value)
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
        // The hotkey or the status item on a panel opened by hover: take the keyboard instead of closing.
        if model.isOpen, clock == nil, openedByHover, !panel.isKeyWindow { return focus() }
        // The same click may already have closed the panel from outside.
        if model.isOpen { close() } else if Date().timeIntervalSince(closedAt) > 0.3 { open(at: clock) }
    }

    /// Becomes the key window without activating Margin, so the app behind keeps its place.
    private func focus() {
        openedByHover = false
        hoverWatch?.invalidate(); hoverWatch = nil
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(nil)
    }

    func open(at clock: CGRect? = nil, hover: Bool = false) {
        guard !model.isOpen else { return }
        // Before anything shows: a call may have started a second ago.
        Privacy.shared.checkCall()
        // No display at all, for a moment while displays change: nothing to open on.
        guard let screen = screen(for: clock) else { return }
        anchor = clock
        openedByHover = hover
        // Clear of the Dock on any edge: it reacts to the pointer even through a window that covers it.
        let visible = screen.visibleFrame
        let frame = NSRect(x: visible.maxX - Self.width, y: visible.minY, width: Self.width, height: visible.height)
        panel.setFrame(frame, display: true)
        shadow.setFrame(NSRect(x: frame.minX - ShadowPanel.reach + 14, y: frame.minY, width: ShadowPanel.reach, height: frame.height), display: true)
        shadow.alphaValue = 0
        slide(opening: true, distance: travel(on: screen))
        // A hover must not steal the keyboard from whatever is being typed.
        if hover { panel.orderFrontRegardless() } else { panel.makeKeyAndOrderFront(nil) }
        if shadow.parent == nil { panel.addChildWindow(shadow, ordered: .below) }
        panel.makeFirstResponder(nil)
        Nav.shared.attach(panel)
        model.isOpen = true
        // Fresh data can wait until the panel has landed.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in if self?.model.isOpen == true { self?.model.refresh() } }
        outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { if let self, !self.model.pinned { self.close() } }
        }
        if hover { watchHover(frame) }
    }

    func close() {
        guard model.isOpen else { return }
        model.isOpen = false
        Nav.shared.reset()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in if self?.model.isOpen == false { Privacy.shared.panelClosed() } }
        model.pinned = false
        closedAt = Date()
        if let outside { NSEvent.removeMonitor(outside) }
        outside = nil
        hoverWatch?.invalidate(); hoverWatch = nil
        slide(opening: false, distance: panel.screen.map(travel) ?? 60)
    }

    // MARK: Motion

    /// Slides in from the edge of the screen. The window ends there, so nothing shows on a display beside it.
    private func travel(on screen: NSScreen) -> CGFloat {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : Self.width * 0.7
    }

    private func slide(opening: Bool, distance: CGFloat) {
        guard let layer = stage.layer else { return }
        let running = layer.animation(forKey: "slide") != nil ? layer.presentation() : nil
        let from = running?.value(forKeyPath: "transform.translation.x") as? CGFloat ?? (opening ? distance : 0)
        let alpha = running?.opacity ?? (opening ? 0 : 1)

        let move: CABasicAnimation
        if opening {
            // Critically damped: quick off the mark and no overshoot, which would open a gap at the edge.
            let spring = CASpringAnimation(keyPath: "transform.translation.x")
            spring.mass = 1; spring.stiffness = 210; spring.damping = 29
            spring.duration = spring.settlingDuration
            move = spring
        } else {
            move = CABasicAnimation(keyPath: "transform.translation.x")
            move.duration = 0.2
            move.timingFunction = CAMediaTimingFunction(controlPoints: 0.5, 0, 0.9, 0.5)
        }
        move.fromValue = from
        move.toValue = opening ? 0 : distance
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = alpha
        fade.toValue = opening ? 1 : 0
        fade.duration = opening ? 0.16 : 0.2

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        CATransaction.setCompletionBlock { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !opening, !self.model.isOpen else { return }
                self.panel.removeChildWindow(self.shadow)
                self.shadow.orderOut(nil)
                self.panel.orderOut(nil)
            }
        }
        layer.setValue(opening ? 0 : distance, forKeyPath: "transform.translation.x")
        layer.opacity = opening ? 1 : 0
        layer.add(move, forKey: "slide")
        layer.add(fade, forKey: "fade")
        CATransaction.commit()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = opening ? 0.35 : 0.12
            shadow.animator().alphaValue = opening ? 1 : 0
        }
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
    private func screen(for clock: CGRect?) -> NSScreen? {
        let height = NSScreen.screens.first?.frame.maxY ?? 0
        let point = clock.map { CGPoint(x: $0.midX, y: height - $0.midY) } ?? NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(point) } ?? NSScreen.main ?? NSScreen.screens.first
    }
}
