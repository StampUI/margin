import MarginCore
import SwiftUI

struct TodayView: View {
    @ObservedObject var store: CalendarStore

    var body: some View {
        TimelineView(.everyMinute) { _ in
            VStack(alignment: .leading, spacing: 1) {
                SectionHeader(section: .today, title: store.showsTomorrow && !store.events.isEmpty ? "Tomorrow" : nil) { EmptyView() }
                if store.needsAccess {
                    Button { store.requestAccess() } label: {
                        HStack { Text("Connect Calendar").font(.system(size: 13)); Spacer(); Image(systemName: "arrow.right").font(.system(size: 10, weight: .medium)) }
                            .foregroundStyle(Ink.secondary).padding(.horizontal, 8).frame(height: 32).hoverRow()
                    }.buttonStyle(.plain)
                } else {
                    ForEach(store.reminders.prefix(3)) { item in ReminderRow(item: item, store: store).veiledRow("day:\(item.id)", in: .today) }
                    ForEach(store.events.prefix(4)) { item in EventRow(item: item, store: store, tomorrow: store.showsTomorrow).veiledRow("day:\(item.id)", in: .today) }
                    if store.events.isEmpty, store.reminders.isEmpty {
                        Text("Nothing scheduled").font(.system(size: 12.5)).foregroundStyle(Ink.tertiary).padding(.horizontal, 8).frame(height: 28)
                    }
                }
            }
        }
    }
}

private struct EventRow: View {
    var item: AgendaItem
    var store: CalendarStore
    var tomorrow: Bool
    @State private var hovering = false

    var body: some View {
        let wait = item.start.timeIntervalSinceNow, live = !item.allDay && wait <= 0, soon = !item.allDay && wait < 900
        HStack(spacing: 6) {
            Capsule().fill(Color(nsColor: item.color)).frame(width: 3, height: 16).frame(width: 22)
            Text(item.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            Spacer(minLength: 6)
            if let link = item.link, !tomorrow, soon || hovering {
                Button { NSWorkspace.shared.open(link) } label: {
                    Text("Join").font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.inverse).padding(.horizontal, 9).frame(height: 20).background(Capsule().fill(Ink.primary))
                }.buttonStyle(.plain)
            }
            Text(item.allDay ? "All day" : live ? "Now" : item.start.formatted(date: .omitted, time: .shortened))
                .font(.system(size: 11.5)).monospacedDigit().foregroundStyle(live ? Ink.green : Ink.tertiary)
        }
        .padding(.leading, 6).padding(.trailing, 8).frame(height: 32).hoverRow()
        .onHover { hovering = $0 }
        .onTapGesture { store.open(item) }
        .accessibilityElement(children: .contain)
    }
}

private struct ReminderRow: View {
    var item: AgendaItem
    var store: CalendarStore
    var body: some View {
        HStack(spacing: 6) {
            RingButton(label: "Complete \(item.title)") { withAnimation(.snappy(duration: 0.25)) { store.complete(item) } }
            Text(item.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            Spacer(minLength: 6)
            let late = item.start < Calendar.current.startOfDay(for: Date())
            Text(late || item.allDay ? Format.due(item.start) : item.start.formatted(date: .omitted, time: .shortened)).font(.system(size: 11)).monospacedDigit().foregroundStyle(late ? Ink.orange : Ink.tertiary)
        }
        .padding(.leading, 6).padding(.trailing, 8).frame(height: 32).hoverRow()
        .onTapGesture { store.open(item) }
    }
}
