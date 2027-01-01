import AppKit
import MarginCore
import SwiftUI

enum Demo {
    /// `MARGIN_NOW=2026-12-31T18:30:00` draws the panel at another time of day, in the local time zone.
    static let now: Date = {
        guard let text = ProcessInfo.processInfo.environment["MARGIN_NOW"] else { return Date() }
        let format = ISO8601DateFormatter()
        format.formatOptions = [.withFullDate, .withFullTime]
        if let date = format.date(from: text) { return date }
        format.timeZone = .current
        format.formatOptions = [.withFullDate, .withTime, .withColonSeparatorInTime, .withDashSeparatorInDate]
        return format.date(from: text) ?? Date()
    }()
    static func ago(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }
    static func at(_ minutes: Double) -> Date { now.addingTimeInterval(minutes * 60) }

    static let tasks: [TaskItem] = [
        TaskItem(title: "Northwind website", steps: [
            Step(title: "Logo", done: true), Step(title: "Landing page"), Step(title: "Brand kit"),
        ], due: Calendar.current.startOfDay(for: now), createdAt: ago(3)),
        TaskItem(title: "Logo for Halo", createdAt: ago(12)),
        TaskItem(title: "Conference talk", steps: [Step(title: "Outline", done: true), Step(title: "Slides", done: true), Step(title: "Rehearse")], due: ago(-5), createdAt: ago(2)),
        TaskItem(title: "Renew domains", due: ago(-1), createdAt: ago(1)),
        TaskItem(title: "Portfolio refresh", steps: [Step(title: "Pick projects"), Step(title: "Write cases"), Step(title: "Photos")], due: TaskOrder.addWorkingDays(2, to: now), createdAt: ago(1)),
        TaskItem(title: "Try the new camera", createdAt: ago(1)),
        {
            var task = TaskItem(title: "Brand guide feedback", createdAt: ago(1))
            task.waitingOn = "Ada"; task.waitUntil = TaskOrder.addWorkingDays(2, to: now)
            return task
        }(),
    ]

    static let drafts = [Draft(text: "Rewrite the checkout copy, shorter and calmer", flavours: [], app: "com.apple.Notes", at: ago(6.0 / 1_440))]
    static let trusted = ["northwind", "halo-shop"].map { TrustedFolder(path: NSHomeDirectory() + "/Developer/" + $0) }
    static func question(_ kind: String) -> TrustQuestion? {
        let why = "Files in this folder can make the agent run commands."
        func ask(_ name: String, _ title: String, _ reason: String) -> TrustQuestion {
            TrustQuestion(folder: NSHomeDirectory() + "/" + name, findings: [], remembers: true, title: title, reason: "\(why) \(reason)")
        }
        return switch kind {
        case "idle": nil
        case "changed": ask("Developer/northwind", "Trust northwind again?", "It now has an MCP server.")
        case "every": ask("Downloads", "Trust Downloads?", "Margin asks every time here.")
        default: ask("Developer/northwind", "Trust northwind?", "It has hooks and an MCP server.")
        }
    }
    static let waiting = [SessionStore.Item(session: AgentSession(pid: 1, folder: "/halo-shop", waitingFor: "permission prompt"), since: ago(4.0 / 1_440), app: "com.apple.Terminal")]

    static let accounts: [AccountUsage] = [
        AccountUsage(id: "1", provider: .claude, name: "alex@northwind.co", plan: "Max 20x", windows: [
            UsageWindow(label: "5h", used: 0.12, resetsAt: at(204)), UsageWindow(label: "Week", used: 0.08, resetsAt: at(7_400))], readAt: now),
        AccountUsage(id: "2", provider: .claude, name: "studio@halo.dev", plan: "Team", windows: [
            UsageWindow(label: "5h", used: 0.61, resetsAt: at(204)), UsageWindow(label: "Week", used: 0.3, resetsAt: at(4_300))], readAt: now),
        AccountUsage(id: "3", provider: .codex, name: "alex@northwind.co", plan: "Plus", windows: [
            UsageWindow(label: "5h", used: 0.07, resetsAt: at(70)), UsageWindow(label: "Week", used: 0.24, resetsAt: at(9_000))], readAt: now),
        AccountUsage(id: "4", provider: .antigravity, name: "Gemini", plan: "Antigravity", windows: [
            UsageWindow(label: "5h", used: 0.9, resetsAt: at(42)), UsageWindow(label: "Week", used: 0.3, resetsAt: at(8_000))], readAt: now),
    ]

    /// With MARGIN_DAYCLOSE=1 the day's meetings are over, and Margin drops meetings that have ended.
    static let events: [AgendaItem] = ProcessInfo.processInfo.environment["MARGIN_DAYCLOSE"] == "1" ? [] : [
        AgendaItem(id: "a", title: "Design review", start: at(9), end: at(39), color: .systemPurple, link: URL(string: "https://meet.google.com/abc")),
        AgendaItem(id: "b", title: "Call with Halo", start: at(75), end: at(105), color: .systemOrange),
    ]

    /// A month with some weight to it. Weekends stay quiet.
    static let month: [AgendaItem] = {
        let calendar = Calendar.current, today = calendar.startOfDay(for: now)
        func item(_ day: Int, _ hour: Double, _ hours: Double, _ title: String, _ color: NSColor, allDay: Bool = false) -> AgendaItem? {
            guard let date = calendar.date(byAdding: .day, value: day, to: today), allDay || !calendar.isDateInWeekend(date) else { return nil }
            let start = date.addingTimeInterval(hour * 3_600)
            return AgendaItem(id: "m\(day)\(title)", title: title, start: start, end: start.addingTimeInterval(hours * 3_600), allDay: allDay, color: color)
        }
        let planned = (-5...5).flatMap { week in [
            item(week * 7 + 1, 10, 0.5, "Weekly planning", .systemPurple), item(week * 7 + 1, 14, 1, "Call with Halo", .systemOrange),
            item(week * 7 + 4, 16, 1, "Design review", .systemPurple), week % 2 == 0 ? item(week * 7 + 3, 9.5, 0.75, "Dentist", .systemTeal) : nil,
        ] }
        return (events + planned + [item(8, 0, 72, "Studio week", .systemGreen, allDay: true)]).compactMap { $0 }
            .sorted { ($0.allDay ? 0 : 1, $0.start) < ($1.allDay ? 0 : 1, $1.start) }
    }()

    static func pattern(_ scale: Double) -> WeekGrid {
        var grid = WeekGrid(), seed: UInt64 = scale > 100 ? 11 : 4
        for day in 0..<7 {
            for hour in 9..<24 {
                seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                let roll = Double(seed >> 40) / Double(1 << 24)
                let shape = hour < 13 ? 0.6 : hour < 19 ? 1.0 : 0.7
                if roll > 0.35, day != 5 || roll > 0.8 { grid.cells[day][hour] = roll * shape * scale }
            }
        }
        return grid
    }

    static let agentGrid = pattern(90)
    static let activity: ActivityLog = {
        var log = ActivityLog()
        let grid = pattern(3_600), apps = ["com.apple.dt.Xcode", "com.apple.Safari", "com.apple.mail"]
        for day in 0..<7 {
            guard let date = Calendar.current.date(byAdding: .day, value: day - 6, to: Calendar.current.startOfDay(for: now)) else { continue }
            for hour in 0..<24 where grid.cells[day][hour] > 0 {
                for (app, share) in zip(apps, [0.55, 0.3, 0.15]) {
                    log.record(app: app, seconds: grid.cells[day][hour] * share, at: date.addingTimeInterval(Double(hour) * 3_600 + 60))
                }
            }
        }
        return log
    }()
}

/// Draws the demo panel over a plain blue scene, straight to a PNG and without showing a window.
///
///     TZ=Asia/Tokyo MARGIN_DEMO=1 MARGIN_SNAPSHOT=panel.png MARGIN_SIZE=360x1160 swift run
///
/// `TZ` picks a presentable time of day.
@MainActor
enum Snapshot {
    static func write(_ model: AppModel, to path: String) {
        let size = (ProcessInfo.processInfo.environment["MARGIN_SIZE"] ?? "360x1160").split(separator: "x").compactMap { Double($0) }
        let canvas = NSSize(width: size[0], height: size[1])
        // Wide snapshots also get a menu bar, to show where the panel comes from.
        let bar: CGFloat = canvas.width > 800 ? 34 : 0
        // MARGIN_VIEW=welcome draws the first window on its own, MARGIN_VIEW=mark the menu bar mark, MARGIN_VIEW=trusted the trusted folders in Settings.
        if ProcessInfo.processInfo.environment["MARGIN_VIEW"] == "welcome" { return welcome(model, to: path) }
        if ProcessInfo.processInfo.environment["MARGIN_VIEW"] == "trusted" { return draw(Form { Section { TrustedFolders(store: model.agent.trust, open: true) } }.formStyle(.grouped).frame(width: 460, height: 190), to: path) }
        if ProcessInfo.processInfo.environment["MARGIN_VIEW"] == "mark" { MarkSnapshot.write(to: path); exit(0) }
        let panel = NSRect(x: canvas.width - PanelController.width, y: 0, width: PanelController.width, height: canvas.height - bar)
        model.isOpen = true
        let window = NSWindow(contentRect: NSRect(origin: NSPoint(x: -20_000, y: -20_000), size: panel.size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        // MARGIN_BLUR=all or MARGIN_BLUR=tasks,accounts shows the privacy mode.
        for part in (ProcessInfo.processInfo.environment["MARGIN_BLUR"] ?? "").split(separator: ",").map(String.init) {
            if part == "all" { Privacy.shared.toggleAll() } else if let section = PanelSection(rawValue: part) { Privacy.shared.toggle(section) }
        }
        // MARGIN_PROBLEM=1 shows the line Margin draws when it cannot save or read a file.
        if ProcessInfo.processInfo.environment["MARGIN_PROBLEM"] == "1" { DiskStatus.shared.problem = "Margin could not save your tasks. Is the disk full?" }
        // MARGIN_TRUST=ask or lost shows the card about Accessibility.
        if let trust = ProcessInfo.processInfo.environment["MARGIN_TRUST"] { model.needsTrust = true; model.lostTrust = trust == "lost" }
        // MARGIN_DAY=1 lists tomorrow under the month.
        if let day = ProcessInfo.processInfo.environment["MARGIN_DAY"].flatMap(Int.init),
           let date = Calendar.current.date(byAdding: .day, value: day, to: Calendar.current.startOfDay(for: Demo.now)) { model.calendar.pick(date) }
        // MARGIN_UPDATE=0.2.0 shows the line for a new version.
        if let version = ProcessInfo.processInfo.environment["MARGIN_UPDATE"] { Updates.shared.show(demo: version) }
        // MARGIN_THEME=light draws the light panel.
        let light = ProcessInfo.processInfo.environment["MARGIN_THEME"] == "light"
        window.appearance = NSAppearance(named: light ? .aqua : .darkAqua)
        let host = NSHostingView(rootView: PanelSurface(model: model))
        host.sizingOptions = []
        window.contentView = host
        host.frame = NSRect(origin: .zero, size: panel.size)
        // MARGIN_COMPOSITED=1 reads the window back from macOS, with live blurs, instead of drawing it. It sits below the desktop meanwhile.
        let composited = ProcessInfo.processInfo.environment["MARGIN_COMPOSITED"] == "1"
        if composited, let screen = NSScreen.main {
            window.level = .init(Int(CGWindowLevelForKey(.desktopWindow)) - 1)
            window.setFrameOrigin(screen.frame.origin)
        }
        window.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            if composited {
                typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
                if let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage"),
                   let image = unsafeBitCast(symbol, to: Capture.self)(.null, CGWindowListOption.optionIncludingWindow.rawValue, UInt32(window.windowNumber), CGWindowImageOption.boundsIgnoreFraming.rawValue)?.takeRetainedValue() {
                    try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
                }
                exit(0)
            }
            func bitmap(_ size: NSSize) -> NSBitmapImageRep {
                let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8, samplesPerPixel: 4,
                                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
                rep.size = size
                return rep
            }
            let content = bitmap(panel.size), out = bitmap(canvas)
            host.cacheDisplay(in: host.bounds, to: content)
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: out)
            // MARGIN_DARK=1 checks the worst case: a black window behind the glass.
            let dark = ProcessInfo.processInfo.environment["MARGIN_DARK"] == "1"
            scene(NSRect(origin: .zero, size: canvas))
            let radius = PanelSurface.radius
            NSGraphicsContext.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = .black.withAlphaComponent(0.35); shadow.shadowBlurRadius = 60
            shadow.set()
            (light ? NSColor(red: 0.93, green: 0.95, blue: 0.98, alpha: dark ? 1 : 0.74) : dark ? NSColor(white: 0.06, alpha: 1) : NSColor(red: 0.05, green: 0.07, blue: 0.11, alpha: 0.72)).setFill()
            NSBezierPath(roundedRect: NSRect(x: panel.minX, y: 0, width: panel.width + radius, height: panel.height), xRadius: radius, yRadius: radius).fill()
            NSGraphicsContext.restoreGraphicsState()
            content.draw(in: panel, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
            if bar > 0 {
                let title = NSMutableAttributedString(string: "Click the clock.\n", attributes: [.foregroundColor: NSColor.white])
                title.append(NSAttributedString(string: "See your day.", attributes: [.foregroundColor: NSColor.white.withAlphaComponent(0.62)]))
                title.addAttributes([.font: NSFont.systemFont(ofSize: 60, weight: .semibold), .kern: -1.8], range: NSRange(location: 0, length: title.length))
                title.draw(at: NSPoint(x: 84, y: (canvas.height - title.size().height) / 2))
                menuBar(NSRect(x: 0, y: canvas.height - bar, width: canvas.width, height: bar))
            }
            try? out.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            exit(0)
        }
    }

    private static func welcome(_ model: AppModel, to path: String) {
        draw(WelcomeView(model: model) {}, to: path)
    }

    private static func draw(_ view: some View, to path: String) {
        let light = ProcessInfo.processInfo.environment["MARGIN_THEME"] == "light"
        let host = NSHostingView(rootView: view.background(light ? Color(white: 0.95) : Color(white: 0.13)))
        host.appearance = NSAppearance(named: light ? .aqua : .darkAqua)
        host.frame = NSRect(origin: .zero, size: host.fittingSize)
        let window = NSWindow(contentRect: host.frame.offsetBy(dx: -20_000, dy: -20_000), styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = host
        window.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { exit(1) }
            host.cacheDisplay(in: host.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            exit(0)
        }
    }

    private static func menuBar(_ rect: NSRect) {
        NSColor.black.withAlphaComponent(0.12).setFill()
        rect.fill(using: .sourceOver)
        let clock = NSAttributedString(string: Demo.now.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) + "  " + Demo.now.formatted(date: .omitted, time: .shortened),
                                       attributes: [.font: NSFont.systemFont(ofSize: 13.5, weight: .medium), .foregroundColor: NSColor.white])
        let size = clock.size(), origin = NSPoint(x: rect.maxX - size.width - 18, y: rect.midY - size.height / 2)
        NSColor.white.withAlphaComponent(0.24).setFill()
        NSBezierPath(roundedRect: NSRect(x: origin.x - 9, y: rect.minY + 5, width: size.width + 18, height: rect.height - 10), xRadius: 12, yRadius: 12).fill()
        clock.draw(at: origin)
        var x = origin.x - 40
        for symbol in ["switch.2", "wifi", "battery.75percent"] {
            guard let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
                .withSymbolConfiguration(.init(pointSize: 13.5, weight: .medium).applying(.init(paletteColors: [.white]))) else { continue }
            image.draw(at: NSPoint(x: x - image.size.width / 2, y: rect.midY - image.size.height / 2), from: .zero, operation: .sourceOver, fraction: 1)
            x -= 36
        }
    }

    private static func scene(_ rect: NSRect) {
        let blue = { (r: CGFloat, g: CGFloat, b: CGFloat) in NSColor(red: r, green: g, blue: b, alpha: 1) }
        NSGradient(colors: [blue(0.13, 0.27, 0.47), blue(0.23, 0.46, 0.68), blue(0.42, 0.65, 0.82), blue(0.62, 0.79, 0.90)])!.draw(in: rect, angle: 75)
        for (x, y, size, alpha) in [(0.8, 0.9, 0.7, 0.45), (0.95, 0.45, 0.5, 0.3), (0.55, 0.2, 0.6, 0.2)] {
            let radius = max(rect.width, rect.height) * size / 2, center = NSPoint(x: rect.width * x, y: rect.height * y)
            NSGradient(starting: NSColor.white.withAlphaComponent(alpha), ending: .clear)!.draw(fromCenter: center, radius: 0, toCenter: center, radius: radius, options: [])
        }
    }
}
