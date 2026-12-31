import AppKit
import Combine
import MarginCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation {
    private let model = AppModel()
    private let clock = ClockTrigger()
    private let hotKey = HotKey(id: 1)
    private let parkKey = HotKey(id: 2)
    private var panel: PanelController!
    private var statusItem: NSStatusItem?
    private var settings: NSWindow?
    private var welcome: NSWindow?
    private var bag = Set<AnyCancellable>()
    /// The meeting ring on the mark: one timer to fifteen minutes before, then every 30 s until two minutes after the start.
    private var meetingTimer: Timer?
    private var meetingPhase = MeetingArc.Phase.none
    private var meetingFade: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if isDemo, let path = ProcessInfo.processInfo.environment["MARGIN_SNAPSHOT"] { return Snapshot.write(model, to: path) }
        NSApp.mainMenu = Self.menu()
        DispatchQueue.global(qos: .utility).async { _ = Shell.path }
        watchTheDay()
        model.sessions.$waiting.map(\.count).removeDuplicates().receive(on: DispatchQueue.main).sink { [weak self] _ in self?.mark() }.store(in: &bag)
        model.calendar.$events.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.scheduleMeeting() }.store(in: &bag)
        if Env.headless {
            // Stores and timers run; nothing is shown, registered or asked for.
            Privacy.shared.start()
            if appDefaults.bool(forKey: "launched") { model.usage.refresh() }
            appDefaults.set(true, forKey: "launched")
            return
        }
        AppIcons.shared.warm(model.activity.log.topApps().map(\.app))
        panel = PanelController(model: model)
        model.openSettings = { [weak self] in self?.showSettings() }
        model.agent.onFinish = { [weak self] text, ok in
            // A banner shows on a shared screen too, so a blurred panel keeps the answer out of it.
            if self?.model.isOpen == false { Notify.send(ok ? "Agent finished" : "Agent stopped", Privacy.shared.all ? "" : String(text.prefix(160))) }
        }
        model.agent.onAsk = { [weak self] question in
            if self?.model.isOpen == false { Notify.send("Agent waiting for you", Privacy.shared.all ? "" : question.title) }
        }
        clock.onClick = { [weak self] in self?.panel.toggle(at: $0) }
        clock.onHover = { [weak self] in self?.panel.open(at: $0, hover: true) }
        clock.onTrustChange = { [weak self] trusted in
            guard let self else { return }
            if model.needsTrust == trusted { model.needsTrust = !trusted }
            if trusted {
                appDefaults.set(true, forKey: "hadTrust")
                model.lostTrust = false
            } else if appDefaults.bool(forKey: "hadTrust") {
                // The clock worked and now opens Notification Center instead. Say so once, where the fix is.
                appDefaults.set(false, forKey: "hadTrust")
                model.lostTrust = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                    if let self, model.lostTrust, !model.isOpen { panel.open() }
                }
            }
        }
        hotKey.action = { [weak self] in self?.panel.toggle() }
        Privacy.shared.start()
        parkKey.action = { [weak self] in self?.model.drafts.toggle() }

        let preferences = Preferences.shared
        preferences.$openOnClick.sink { [weak self] in self?.clock.setClick($0 && !isDemo) }.store(in: &bag)
        preferences.$openOnHover.sink { [weak self] in self?.clock.setHover($0) }.store(in: &bag)
        preferences.$shortcut.sink { [weak self] in self?.hotKey.set($0) }.store(in: &bag)
        preferences.$parkShortcut.sink { [weak self] in self?.parkKey.set($0) }.store(in: &bag)
        preferences.$menuBarIcon.sink { [weak self] in self?.setStatusItem($0) }.store(in: &bag)

        let first = !appDefaults.bool(forKey: "launched")
        if isDemo { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.panel.open() } } else {
            appDefaults.set(true, forKey: "launched")
            if !appDefaults.bool(forKey: "welcomed") { showWelcome() }
        }
        if !first { model.usage.refresh() }
        Updates.shared.start()
    }

    /// A new day, a new time zone or a wake from sleep: what the panel says about "today" is stale.
    private func watchTheDay() {
        let center = NotificationCenter.default
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.model.dayChanged(); self?.scheduleMeeting() } }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.dayChanged(); self?.scheduleMeeting() }
        }
    }

    /// Hidden, as Margin has no menu bar of its own, yet it gives text fields Cut, Copy, Paste, Select All and Undo.
    private static func menu() -> NSMenu {
        let main = NSMenu()
        let app = NSMenu(title: "Margin")
        app.addItem(withTitle: "Quit Margin", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: #selector(AppDelegate.undo(_:)), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        for menu in [app, edit] {
            let item = NSMenuItem(title: menu.title, action: nil, keyEquivalent: "")
            item.submenu = menu
            main.addItem(item)
        }
        return main
    }

    /// The end of the responder chain: ⌘Z reaches here only when no text field took it, and undoes the last task change.
    @objc func undo(_ sender: Any?) { model.tasks.undo() }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        menuItem.action == #selector(AppDelegate.undo(_:)) ? model.tasks.canUndo : true
    }

    /// Opening Margin again from Finder or Raycast shows the panel, so it is reachable even with every trigger off.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool { panel?.open(); return false }

    func applicationWillTerminate(_ notification: Notification) {
        model.focus.stop()
        model.agent.quit()
        model.activity.save()
    }

    private func setStatusItem(_ visible: Bool) {
        guard visible else { statusItem.map(NSStatusBar.system.removeStatusItem); statusItem = nil; return }
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.target = self
        item.button?.action = #selector(statusClicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = item
        mark()
    }

    /// The slice of the menu bar mark turns orange while an agent waits. Otherwise a ring grows before the next meeting.
    private func mark(fade: Double = 1) {
        let count = model.sessions.waiting.count
        var label = count == 0 ? "Margin" : "Margin, \(count) waiting for you"
        if count == 0, meetingPhase != .none, let next = nextMeeting() {
            label = Mark.meetingLabel(Privacy.shared.hides("day:\(next.id)", in: .today) ? nil : next.title, start: next.start)
        }
        let image = Mark.menuBar(lit: count > 0, meeting: meetingPhase.progress, fade: fade)
        image.accessibilityDescription = label
        statusItem?.button?.image = image
        statusItem?.button?.toolTip = label
    }

    private func meetingSlots() -> [MeetingArc.Slot] { model.calendar.events.map { MeetingArc.Slot(start: $0.start, allDay: $0.allDay) } }

    private func nextMeeting() -> AgendaItem? {
        MeetingArc.pick(meetingSlots(), now: Date()).map { model.calendar.events[$0] }
    }

    /// Redraws the ring for now and sets one timer for the next moment it changes. Called on calendar changes, a new day and wake.
    private func scheduleMeeting() {
        meetingTimer?.invalidate()
        meetingTimer = nil
        let now = Date(), slots = meetingSlots(), phase = MeetingArc.phase(slots, now: now)
        if phase != meetingPhase {
            let closing = meetingPhase == .closed && phase == .none
            meetingFade?.invalidate()
            meetingFade = nil
            if closing, statusItem != nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { fadeRing() } else { meetingPhase = phase; mark() }
        } else if phase != .none { mark() }
        guard let fire = MeetingArc.nextFire(slots, now: now) else { return }
        let timer = Timer(fire: max(fire, now.addingTimeInterval(1)), interval: 0, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleMeeting() }
        }
        timer.tolerance = phase == .none ? 5 : 1
        RunLoop.main.add(timer, forMode: .common)
        meetingTimer = timer
    }

    /// The closed ring goes away in one quick fade: eight frames over a quarter second.
    private func fadeRing() {
        var frame = 0
        meetingFade = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self else { return timer.invalidate() }
                frame += 1
                if frame >= 8 {
                    timer.invalidate()
                    self.meetingFade = nil
                    self.meetingPhase = .none
                    self.mark()
                } else { self.mark(fade: 1 - Double(frame) / 8) }
            }
        }
    }

    @objc private func statusClicked() {
        guard NSApp.currentEvent?.type == .rightMouseUp, let button = statusItem?.button else { panel.toggle(); return }
        let menu = NSMenu()
        menu.addItem(withTitle: "Open Margin", action: #selector(openPanel), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        if Updates.shared.available { menu.addItem(withTitle: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "").target = self }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Margin", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY + 4), in: button)
    }

    private func showWelcome() {
        let window = NSWindow(contentViewController: NSHostingController(rootView: WelcomeView(model: model) { [weak self] in
            self?.welcome?.close()
            self?.panel.open()
        }))
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.title = "Margin"
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.appearance = Preferences.shared.appearance.appearance
        window.delegate = self
        window.center()
        welcome = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func openPanel() { panel.open() }

    @objc private func checkForUpdates() { Updates.shared.check() }

    @objc private func showSettings() {
        panel.close()
        if settings == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
            window.title = "Margin"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            settings = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settings?.makeKeyAndOrderFront(nil)
    }

    /// Closing either window by any means lets it go. Closing Welcome, even with the red button, counts as seen.
    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === welcome {
            if !isDemo { appDefaults.set(true, forKey: "welcomed") }
            welcome = nil
        } else if window === settings {
            settings = nil
        }
    }
}

if Env.headless, Env.home == nil || Env.defaultsSuite == nil {
    FileHandle.standardError.write(Data("Headless mode needs MARGIN_HOME (a folder for Margin's files) and MARGIN_DEFAULTS (a preferences suite name).\n".utf8))
    exit(2)
}
let delegate = MainActor.assumeIsolated { AppDelegate() }
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.delegate = delegate
NSApplication.shared.run()
