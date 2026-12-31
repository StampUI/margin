import MarginCore
import SwiftUI

/// The day in one sentence. Quiet words stay gray, facts stand out.
struct SummaryView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var tasks: TaskStore
    @ObservedObject var calendar: CalendarStore
    @ObservedObject var focus: FocusTimer
    @ObservedObject var preferences = Preferences.shared
    @ObservedObject private var privacy = Privacy.shared

    var body: some View {
        TimelineView(PanelClock(live: model.isOpen)) { context in
            let now = isDemo ? Demo.now : context.date
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 0) {
                    Text(Date().formatted(.dateTime.weekday(.wide))).foregroundStyle(Ink.primary)
                    Text(" " + Date().formatted(.dateTime.day().month(.wide))).foregroundStyle(Ink.tertiary)
                    Spacer()
                    IconButton(symbol: privacy.all ? "eye.slash" : "eye", label: privacy.all ? privacy.inCall ? "Blurred during your call. Show all" : "Show all" : "Blur everything", color: privacy.all ? Ink.primary : Ink.tertiary) { privacy.toggleAll() }
                    IconButton(symbol: model.pinned ? "pin.fill" : "pin", label: "Keep open", color: model.pinned ? Ink.primary : Ink.tertiary) { model.pinned.toggle() }
                    IconButton(symbol: "slider.horizontal.3", label: "Settings") { model.openSettings() }
                }
                .font(.system(size: 12, weight: .medium)).frame(height: 22)
                let closing = closing(now)
                VStack(alignment: .leading, spacing: 8) {
                    sentence(now, closing: closing).font(.system(size: 20, weight: .semibold)).tracking(-0.45).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                    if closing { moveAction(now) }
                }
                if focus.isRunning { FocusBar(focus: focus, live: model.isOpen).veil(focus.taskID.map { "task:\($0)" } ?? "focus", in: .tasks) }
            }
        }
        .padding(.leading, 8)
    }

    private func dim(_ text: String) -> Text { Text(text).foregroundStyle(Ink.tertiary) }
    private func fact(_ symbol: String, _ text: String) -> Text {
        Text(Image(systemName: symbol)).font(.system(size: 16, weight: .semibold)).foregroundStyle(Ink.primary) + Text("\u{00A0}\(text)").foregroundStyle(Ink.primary)
    }
    private func render(_ parts: [DayClose.Part]) -> Text {
        parts.reduce(Text("")) { text, part in
            switch part {
            case .words(let words): text + dim(words)
            case .fact(let symbol, let value): text + fact(symbol, value)
            }
        }
    }

    /// `MARGIN_DAYCLOSE=1` in demo: the day's meetings are over and a few tasks and some focus are done, to draw the evening.
    private static let demoClose = isDemo && ProcessInfo.processInfo.environment["MARGIN_DAYCLOSE"] == "1"

    private func meetingsLeft(_ now: Date) -> [AgendaItem] {
        if Self.demoClose { return [] }
        return isDemo ? calendar.events.filter { !$0.allDay && $0.end > now } : calendar.meetingsLeft
    }

    private func closing(_ now: Date) -> Bool { DayClose.isClosing(now: now, meetingsLeft: meetingsLeft(now).count) }

    private func facts(_ now: Date) -> DayClose.Facts {
        if Self.demoClose { return .init(closed: 4, focus: 4_800, steps: Int(model.activity.agentGrid.total(day: 6))) }
        return .init(closed: DayClose.closedToday(tasks.tasks, now: now), focus: focus.seconds(on: now), steps: Int(model.activity.agentGrid.total(day: 6)))
    }

    private func greeting(_ now: Date) -> Text {
        dim(DayClose.greeting(now: now)) + (preferences.name.isEmpty ? dim(". ") : dim(", ") + Text(preferences.name).foregroundStyle(Ink.primary) + dim(". "))
    }

    private func sentence(_ now: Date, closing: Bool) -> Text {
        if closing, let result = DayClose.result(facts(now)) { return greeting(now) + render(result) }
        let open = tasks.arranged
        let meetings = meetingsLeft(now)
        var text = greeting(now) + render(DayClose.plan(meetings: meetings.count, open: open.count, due: DayClose.dueByToday(open, now: now).count, calendarOff: calendar.needsAccess))
        if let next = meetings.first {
            let wait = next.start.timeIntervalSince(now)
            let title = privacy.hides("day:\(next.id)", in: .today) ? "Your next one" : next.title
            if wait <= 0 { text = text + dim(" ") + Text(title).foregroundStyle(Ink.primary) + dim(" is on now.") }
            else if wait < 3_600 { text = text + dim(" ") + Text(title).foregroundStyle(Ink.primary) + dim(" starts in \(max(1, Int((wait / 60).rounded())))\u{00A0}min.") }
        }
        return text
    }

    /// The evening's one action: what is due by today moves to tomorrow, as one undo step.
    @ViewBuilder private func moveAction(_ now: Date) -> some View {
        let due = DayClose.dueByToday(tasks.arranged, now: now).map(\.id)
        if !due.isEmpty {
            let move = {
                guard let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now)) else { return }
                withAnimation(.snappy(duration: 0.22)) { tasks.moveDue(due, to: tomorrow) }
            }
            MoveLink(title: DayClose.moveLabel(due.count), action: move)
                .navRow("summary:move", primary: move)
        }
    }
}

/// A quiet line of text that acts. It brightens under the pointer.
private struct MoveLink: View {
    var title: String
    var action: () -> Void
    @State private var hover = false
    @Environment(\.navSelected) private var selected
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(title)
                Image(systemName: "arrow.right").font(.system(size: 10, weight: .semibold)).offset(x: hover || selected ? 2 : 0)
            }
            .font(.system(size: 12.5, weight: .medium)).foregroundStyle(hover || selected ? Ink.primary : Ink.secondary)
            .frame(height: 22).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .animation(.snappy(duration: 0.16), value: hover)
        .accessibilityLabel(title)
    }
}

struct FocusBar: View {
    @ObservedObject var focus: FocusTimer
    var live: Bool
    var body: some View {
        TimelineView(.periodic(from: .now, by: live ? 1 : 60)) { _ in
            let left = max(0, focus.endsAt.timeIntervalSinceNow)
            HStack(spacing: 8) {
                ProgressRing(progress: focus.length > 0 ? 1 - left / focus.length : 0)
                Text(focus.title).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                Spacer()
                Text(String(format: "%d:%02d", Int(left) / 60, Int(left) % 60)).font(.system(size: 12.5, weight: .medium)).monospacedDigit().foregroundStyle(Ink.secondary)
                IconButton(symbol: "stop.fill", label: "Stop focus", size: 9) { focus.stop() }
            }
            .padding(.leading, 10).padding(.trailing, 6).frame(height: 36).glass(11)
        }
        .padding(.trailing, 8)
    }
}

struct TrustCard: View {
    /// It was allowed before, so the clock just stopped opening Margin.
    var lost = false
    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(lost ? "The clock stopped opening Margin" : "Open Margin from the clock").font(.system(size: 12.5, weight: .medium))
                Text(lost ? "Turn it on again under Accessibility." : "Turn on Margin under Accessibility.").font(.system(size: 11)).foregroundStyle(Ink.secondary)
            }
            Spacer()
            Button { ClockTrigger.askForTrust() } label: {
                Text("Allow").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Ink.inverse).padding(.horizontal, 11).frame(height: 24).background(Capsule().fill(Ink.primary))
            }.buttonStyle(.plain)
        }
        .padding(10).glass(12).padding(.horizontal, 4)
        .navRow("trust:allow", primary: { ClockTrigger.askForTrust() })
    }
}
