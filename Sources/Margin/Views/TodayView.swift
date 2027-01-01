import MarginCore
import SwiftUI

struct TodayView: View {
    @ObservedObject var store: CalendarStore
    var live = true

    var body: some View {
        TimelineView(PanelClock(live: live)) { _ in
            // The meeting ⌘J joins, so its key shows next to it.
            let joinable = store.meetingsLeft.filter { $0.link != nil }.min { $0.start < $1.start }?.id
            VStack(alignment: .leading, spacing: 1) {
                SectionHeader(section: .today, title: store.showsTomorrow && !store.events.isEmpty ? "Tomorrow" : nil) { EmptyView() }
                if store.needsAccess {
                    Button { store.requestAccess() } label: {
                        HStack { Text("Connect Calendar").font(.system(size: 13)); Spacer(); Image(systemName: "arrow.right").font(.system(size: 10, weight: .medium)) }
                            .foregroundStyle(Ink.secondary).padding(.horizontal, 8).frame(height: 32).hoverRow()
                    }
                    .buttonStyle(.plain)
                    .navRow("today:connect", primary: { store.requestAccess() })
                } else {
                    ForEach(store.reminders.prefix(3)) { item in
                        let key = "day:\(item.id)"
                        ReminderRow(item: item, store: store).veiledRow(key, in: .today)
                            .navRow("reminder:\(item.id)", primary: peekOr(key, in: .today) { store.open(item) }, actions: [
                                NavAction(title: "Complete", key: .space) { withAnimation(.snappy(duration: 0.25)) { store.complete(item) } },
                                NavAction(title: "Open in Reminders", key: nil) { store.open(item) },
                                veilAction(key),
                            ])
                    }
                    ForEach(store.events.prefix(4)) { item in
                        let key = "day:\(item.id)", link = store.showsTomorrow ? nil : item.link
                        EventRow(item: item, store: store, tomorrow: store.showsTomorrow, joinKey: joinable == item.id).veiledRow(key, in: .today)
                            .navRow("event:\(item.id)", primary: peekOr(key, in: .today) { if let link { NSWorkspace.shared.open(link) } else { store.open(item) } },
                                    actions: (link.map { link in [NavAction(title: "Join", key: nil) { NSWorkspace.shared.open(link) }] } ?? [])
                                        + [NavAction(title: "Open in Calendar", key: nil) { store.open(item) }, veilAction(key)])
                    }
                    if store.events.isEmpty, store.reminders.isEmpty {
                        Text("Nothing scheduled").font(.system(size: 12.5)).foregroundStyle(Ink.tertiary).padding(.horizontal, 8).frame(height: 28)
                    }
                }
            }
        }
    }
}

struct EventRow: View {
    var item: AgendaItem
    var store: CalendarStore
    var tomorrow = false
    /// In the month: the day the row is listed under. An event can have begun before it and end after it.
    var day: Date?
    var joinKey = false
    @State private var hovering = false
    @Environment(\.navSelected) private var selected

    var body: some View {
        let wait = item.start.timeIntervalSinceNow, over = item.end.timeIntervalSinceNow <= 0, live = !item.allDay && wait <= 0 && !over, soon = !item.allDay && wait < 900 && !over
        let link = tomorrow || over ? nil : item.link
        HStack(spacing: 6) {
            Capsule().fill(Color(nsColor: item.color)).frame(width: 3, height: 16).frame(width: 22)
            Text(item.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            Spacer(minLength: 6)
            if let link, soon || hovering || selected {
                Button { NSWorkspace.shared.open(link) } label: {
                    Text("Join").font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.inverse).padding(.horizontal, 9).frame(height: 20).background(Capsule().fill(Ink.primary))
                }
                .buttonStyle(.plain)
                .background(alignment: .leading) { joinCap }
            }
            Text(when(live: live))
                .font(.system(size: 11.5)).monospacedDigit().foregroundStyle(live ? Ink.green : Ink.tertiary)
                .background(alignment: .leading) { if link == nil || !(soon || hovering || selected) { joinCap } }
        }
        .padding(.leading, 6).padding(.trailing, 8).frame(height: 32).hoverRow()
        .onHover { hovering = $0 }
        .onTapGesture { store.open(item) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label(live: live))
        .accessibilityAddTraits(.isButton)
    }

    /// Held Command: ⌘J just left of where it applies, without moving anything.
    @ViewBuilder private var joinCap: some View {
        if joinKey { Color.clear.frame(width: 0, height: 20).keyHint("⌘J", alignment: .trailing).offset(x: -6) }
    }

    private func when(live: Bool) -> String {
        if item.allDay { return "All day" }
        if let day, item.start < day {
            let next = Calendar.current.date(byAdding: .day, value: 1, to: day) ?? day
            return item.end >= next ? "All day" : "Until " + item.end.formatted(date: .omitted, time: .shortened)
        }
        return live ? "Now" : item.start.formatted(date: .omitted, time: .shortened)
    }

    private func label(live: Bool) -> String {
        let time = when(live: live)
        let when = time == "All day" ? "all day" : time == "Now" ? "on now" : time.hasPrefix("Until") ? time.lowercased() : "at " + time
        return "\(item.title), \(tomorrow ? "tomorrow " : "")\(when)\(item.link != nil && !tomorrow ? ", has a call link" : "")"
    }
}

private struct ReminderRow: View {
    var item: AgendaItem
    var store: CalendarStore
    var body: some View {
        let late = item.start < Calendar.current.startOfDay(for: Date())
        HStack(spacing: 6) {
            RingButton(label: "Complete \(item.title)") { withAnimation(.snappy(duration: 0.25)) { store.complete(item) } }
            Text(item.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            Spacer(minLength: 6)
            Text(late || item.allDay ? Format.due(item.start) : item.start.formatted(date: .omitted, time: .shortened)).font(.system(size: 11)).monospacedDigit().foregroundStyle(late ? Ink.orange : Ink.tertiary)
        }
        .padding(.leading, 6).padding(.trailing, 8).frame(height: 32).hoverRow()
        .onTapGesture { store.open(item) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Reminder: \(item.title), \(late || item.allDay ? Spoken.due(item.start) : "at " + item.start.formatted(date: .omitted, time: .shortened))")
        .accessibilityAddTraits(.isButton)
    }
}
