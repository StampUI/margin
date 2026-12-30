import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private let clock = ClockTrigger()
    private let hotKey = HotKey(id: 1)
    private let parkKey = HotKey(id: 2)
    private var panel: PanelController!
    private var statusItem: NSStatusItem?
    private var settings: NSWindow?
    private var welcome: NSWindow?
    private var bag = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        if isDemo, let path = ProcessInfo.processInfo.environment["MARGIN_SNAPSHOT"] { return Snapshot.write(model, to: path) }
        DispatchQueue.global(qos: .utility).async { _ = Shell.path }
        AppIcons.shared.warm(model.activity.log.topApps().map(\.app))
        panel = PanelController(model: model)
        model.openSettings = { [weak self] in self?.showSettings() }
        model.agent.onFinish = { [weak self] text, ok in
            if self?.model.isOpen == false { Notify.send(ok ? "Agent finished" : "Agent stopped", String(text.prefix(160))) }
        }
        clock.onClick = { [weak self] in self?.panel.toggle(at: $0) }
        clock.onHover = { [weak self] in self?.panel.open(at: $0, hover: true) }
        clock.onTrustChange = { [weak self] trusted in
            if let model = self?.model, model.needsTrust == trusted { model.needsTrust = !trusted }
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

        model.sessions.$waiting.map(\.count).removeDuplicates().receive(on: DispatchQueue.main).sink { [weak self] in self?.mark($0) }.store(in: &bag)

        let first = !UserDefaults.standard.bool(forKey: "launched")
        UserDefaults.standard.set(true, forKey: "launched")
        if isDemo { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.panel.open() } } else if !UserDefaults.standard.bool(forKey: "welcomed") {
            // On from the start, with its switch in the same window: a panel that is gone after a restart is a forgotten panel.
            if !preferences.launchAtLogin { preferences.launchAtLogin = true }
            showWelcome()
        }
        if !first { model.usage.refresh() }
    }

    /// Opening Margin again from Finder or Raycast shows the panel, so it is reachable even with every trigger off.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool { panel.open(); return false }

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
        mark(model.sessions.waiting.count)
    }

    /// The slice of the menu bar mark turns orange while an agent waits.
    private func mark(_ count: Int) {
        let label = count == 0 ? "Margin" : "Margin, \(count) waiting for you"
        let image = Mark.menuBar(lit: count > 0)
        image.accessibilityDescription = label
        statusItem?.button?.image = image
        statusItem?.button?.toolTip = label
    }

    @objc private func statusClicked() {
        guard NSApp.currentEvent?.type == .rightMouseUp, let button = statusItem?.button else { panel.toggle(); return }
        let menu = NSMenu()
        menu.addItem(withTitle: "Open Margin", action: #selector(openPanel), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Margin", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.maxY + 4), in: button)
    }

    private func showWelcome() {
        let window = NSWindow(contentViewController: NSHostingController(rootView: WelcomeView(model: model) { [weak self] in
            UserDefaults.standard.set(true, forKey: "welcomed")
            self?.welcome?.close(); self?.welcome = nil
            self?.panel.open()
        }))
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.title = "Margin"
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.appearance = Preferences.shared.appearance.appearance
        window.center()
        welcome = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    @objc private func openPanel() { panel.open() }

    @objc private func showSettings() {
        panel.close()
        if settings == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: model)))
            window.title = "Margin"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            settings = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settings?.makeKeyAndOrderFront(nil)
    }
}

let delegate = MainActor.assumeIsolated { AppDelegate() }
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.delegate = delegate
NSApplication.shared.run()
