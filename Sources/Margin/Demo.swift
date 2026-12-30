import AppKit
import MarginCore

enum Demo {
    static let now = Date()
    static func ago(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }
    static func at(_ minutes: Double) -> Date { now.addingTimeInterval(minutes * 60) }

    static let tasks: [TaskItem] = [
        TaskItem(title: "Northwind website", steps: [
            Step(title: "Logo", done: true), Step(title: "Landing page"), Step(title: "Brand kit"),
        ], due: Calendar.current.startOfDay(for: now), createdAt: ago(3)),
        TaskItem(title: "Logo for Halo", createdAt: ago(12)),
        TaskItem(title: "Conference talk", steps: [Step(title: "Outline", done: true), Step(title: "Slides", done: true), Step(title: "Rehearse")], due: ago(-5), createdAt: ago(2)),
        TaskItem(title: "Renew domains", due: ago(-1), createdAt: ago(1)),
        TaskItem(title: "Portfolio refresh", steps: [Step(title: "Pick projects"), Step(title: "Write cases")], createdAt: ago(1)),
        TaskItem(title: "Try the new camera", createdAt: ago(1)),
    ]

    static let accounts: [AccountUsage] = [
        AccountUsage(id: "1", provider: .claude, name: "alex@northwind.co", plan: "Max 20x", windows: [
            UsageWindow(label: "5h", used: 0.12, resetsAt: at(204)), UsageWindow(label: "Week", used: 0.08, resetsAt: at(7_400))], readAt: now),
        AccountUsage(id: "2", provider: .claude, name: "studio@halo.dev", plan: "Team", windows: [
            UsageWindow(label: "5h", used: 0.2, resetsAt: at(96)), UsageWindow(label: "Week", used: 0.61, resetsAt: at(4_300))], readAt: now),
        AccountUsage(id: "3", provider: .codex, name: "alex@northwind.co", plan: "Plus", windows: [
            UsageWindow(label: "5h", used: 0.07, resetsAt: at(70)), UsageWindow(label: "Week", used: 0.24, resetsAt: at(9_000))], readAt: now),
        AccountUsage(id: "4", provider: .antigravity, name: "Gemini", plan: "Antigravity", windows: [
            UsageWindow(label: "5h", used: 0.9, resetsAt: at(42)), UsageWindow(label: "Week", used: 0.3, resetsAt: at(8_000))], readAt: now),
    ]

    static let events: [AgendaItem] = [
        AgendaItem(id: "a", title: "Design review", start: at(9), end: at(39), color: .systemPurple, link: URL(string: "https://meet.google.com/abc")),
        AgendaItem(id: "b", title: "Call with Halo", start: at(75), end: at(105), color: .systemOrange),
    ]

    static func pattern(_ scale: Double) -> WeekGrid {
        var grid = WeekGrid(), seed: UInt64 = scale > 100 ? 11 : 4
        for day in 0..<7 {
            for hour in 9..<24 {
                seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                let roll = Double(seed >> 40) / Double(1 << 24)
                let shape = hour < 13 ? 0.6 : hour < 19 ? 1.0 : 0.7
                if roll > 0.35, day < 5 || roll > 0.7 { grid.cells[day][hour] = roll * shape * scale }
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
