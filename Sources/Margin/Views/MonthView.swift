import MarginCore
import SwiftUI

/// The month, one quiet number per day. Dots are events in their calendar's colour, a gray dot is a task due that day.
/// A click on a day lists it below.
struct MonthView: View {
    @ObservedObject var store: CalendarStore
    @ObservedObject var tasks: TaskStore
    var live = true
    @ObservedObject private var privacy = Privacy.shared
    /// The column the keyboard is in, kept while it moves between weeks.
    @State private var column: Int?
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(PanelClock(live: live)) { _ in
            content(today: Calendar.current.startOfDay(for: isDemo ? Demo.now : Date()), due: due())
        }
        .onChange(of: live) { _, open in if !open { store.resetMonth(); column = nil } }
    }

    private func content(today: Date, due: [Date: [TaskItem]]) -> some View {
        let grid = store.month
        return VStack(alignment: .leading, spacing: 1) {
            header(grid, today: today)
            VStack(spacing: 0) {
                weekdays
                ForEach(Array(grid.weeks.enumerated()), id: \.offset) { index, week in row(index, week, grid: grid, today: today, due: due) }
            }
            .padding(.horizontal, 2)
            if let day = store.day { list(day, due: due[day] ?? [], today: today).transition(.opacity) }
        }
    }

    private func row(_ index: Int, _ week: [Date], grid: MonthGrid, today: Date, due: [Date: [TaskItem]]) -> some View {
        // Until an arrow key says otherwise, the keyboard is in today's column.
        let weekday = Calendar.current.component(.weekday, from: today) - Calendar.current.firstWeekday
        let at = column ?? (weekday + 7) % 7
        return WeekRow(days: week, grid: grid, today: today, picked: store.day, column: at,
                       marks: { marks($0, due[$0] ?? []) }, spoken: { spoken($0, due[$0] ?? []) }, pick: pick)
            .navRow("calendar:week:\(index)", primary: { pick(week[at]) }, actions: [
                NavAction(title: "Back a day", key: .leftArrow) { column = max(0, at - 1) },
                NavAction(title: "Forward a day", key: .rightArrow) { column = min(6, at + 1) },
            ])
    }

    private func pick(_ day: Date) { withAnimation(still ? nil : .snappy(duration: 0.22)) { store.pick(day) } }
    private func turn(_ offset: Int) {
        withAnimation(still ? nil : .snappy(duration: 0.22)) { store.day = nil; store.show(MonthGrid.month(store.month.month, offset: offset)) }
    }
    private func back() { withAnimation(still ? nil : .snappy(duration: 0.22)) { store.day = nil; store.show(isDemo ? Demo.now : Date()) } }

    private func header(_ grid: MonthGrid, today: Date) -> some View {
        SectionHeader(section: .calendar, title: grid.month.formatted(.dateTime.month(.wide).year())) {
            HStack(spacing: 0) {
                if !grid.contains(today) {
                    Button(action: back) { Text("Today").font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.secondary).padding(.horizontal, 6).frame(height: 22).contentShape(Rectangle()) }
                        .buttonStyle(.plain).transition(.opacity)
                }
                IconButton(symbol: "chevron.left", label: "Month before", size: 10) { turn(-1) }
                IconButton(symbol: "chevron.right", label: "Month after", size: 10) { turn(1) }
            }
            .padding(.trailing, -6)
        }
        .hoverRow()
        .navRow("calendar:month", primary: back, actions: [
            NavAction(title: "Earlier", key: .leftArrow) { turn(-1) },
            NavAction(title: "Later", key: .rightArrow) { turn(1) },
        ])
    }

    private var weekdays: some View {
        let calendar = Calendar.current, names = calendar.veryShortStandaloneWeekdaySymbols
        return HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { index in
                Text(names[(index + calendar.firstWeekday - 1) % 7]).frame(maxWidth: .infinity)
            }
        }
        .font(.system(size: 9.5, weight: .medium)).foregroundStyle(Ink.tertiary).frame(height: 18).accessibilityHidden(true)
    }

    // MARK: What is on a day

    private func due() -> [Date: [TaskItem]] {
        tasks.tasks.reduce(into: [:]) { days, task in
            if task.doneAt == nil, let day = task.dueStart() { days[Calendar.current.startOfDay(for: day), default: []].append(task) }
        }
    }

    /// What is blurred in Today or Tasks is blurred here too.
    private func section(_ other: PanelSection) -> PanelSection { privacy.isMarked(Privacy.key(other)) ? other : .calendar }

    private func marks(_ day: Date, _ due: [TaskItem]) -> [Color] {
        let events = privacy.hides(section(.today)) ? [] : store.days[day] ?? []
        var seen: [NSColor] = []
        for event in events where !seen.contains(event.color) { seen.append(event.color) }
        let tasks = due.isEmpty || privacy.hides(section(.tasks)) ? [] : [Ink.tertiary]
        return seen.prefix(3 - tasks.count).map { Color(nsColor: $0) } + tasks
    }

    private func spoken(_ day: Date, _ due: [TaskItem]) -> String {
        let events = privacy.hides(section(.today)) ? 0 : store.days[day]?.count ?? 0, tasks = privacy.hides(section(.tasks)) ? 0 : due.count
        return ([day.formatted(.dateTime.weekday(.wide).day().month(.wide))]
            + (events > 0 ? ["\(events) \(events == 1 ? "event" : "events")"] : []) + (tasks > 0 ? ["\(tasks) \(tasks == 1 ? "task" : "tasks")"] : [])).joined(separator: ", ")
    }

    // MARK: The day below

    private func list(_ day: Date, due: [TaskItem], today: Date) -> some View {
        let events = store.days[day] ?? [], shown = events.prefix(6)
        return VStack(alignment: .leading, spacing: 1) {
            Text(day == today ? "Today" : day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(.system(size: 11.5, weight: .medium)).foregroundStyle(Ink.tertiary).padding(.horizontal, 8).frame(height: 26)
                .accessibilityAddTraits(.isHeader)
            ForEach(shown) { item in
                let key = "day:\(item.id)", section = section(.today)
                EventRow(item: item, store: store, tomorrow: day != today, day: day).veiledRow(key, in: section)
                    .navRow("calendar:event:\(item.id)", primary: peekOr(key, in: section) { store.open(item) },
                            actions: [NavAction(title: "Open in Calendar", key: nil) { store.open(item) }, veilAction(key)])
            }
            if events.count > shown.count, let next = events.dropFirst(shown.count).first {
                Button { store.open(next) } label: {
                    Text("\(events.count - shown.count) more in Calendar").font(.system(size: 12)).foregroundStyle(Ink.tertiary)
                        .padding(.leading, 34).frame(maxWidth: .infinity, minHeight: 28, alignment: .leading).hoverRow()
                }
                .buttonStyle(.plain).navRow("calendar:more", primary: { store.open(next) })
            }
            ForEach(due) { task in
                let key = "task:\(task.id)", section = section(.tasks), done = { withAnimation(.snappy(duration: 0.25)) { tasks.complete(task.id) } }
                HStack(spacing: 6) {
                    RingButton(progress: task.progress, label: "Complete \(task.title)", action: done)
                    Text(task.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                    Spacer(minLength: 6)
                }
                .padding(.leading, 6).padding(.trailing, 8).frame(height: 32).hoverRow()
                .accessibilityElement(children: .contain)
                .veiledRow(key, in: section)
                .navRow("calendar:task:\(task.id)", primary: privacy.hides(key, in: section) ? { privacy.peek(key) } : nil, actions: [NavAction(title: "Done", key: .space, run: done), veilAction(key)])
            }
            if events.isEmpty, due.isEmpty {
                Text(store.needsAccess ? "No tasks due" : "Nothing scheduled").font(.system(size: 12.5)).foregroundStyle(Ink.tertiary).padding(.horizontal, 8).frame(height: 28)
            }
        }
        .padding(.top, 2)
    }
}

private struct WeekRow: View {
    var days: [Date]
    var grid: MonthGrid
    var today: Date
    var picked: Date?
    var column: Int
    var marks: (Date) -> [Color]
    var spoken: (Date) -> String
    var pick: (Date) -> Void
    @Environment(\.navSelected) private var selected

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.element) { index, day in
                DayCell(number: Calendar.current.component(.day, from: day), inMonth: grid.contains(day), today: day == today, picked: day == picked,
                        lit: selected && index == column, marks: marks(day)) { pick(day) }
                    .accessibilityLabel(spoken(day))
            }
        }
        .accessibilityElement(children: .contain)
    }
}

private struct DayCell: View {
    var number: Int
    var inMonth: Bool
    var today: Bool
    var picked: Bool
    /// The keyboard is on this day.
    var lit: Bool
    var marks: [Color]
    var action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: -1) {
                Text("\(number)").font(.system(size: 12, weight: today ? .semibold : .regular)).monospacedDigit()
                    .foregroundStyle(today ? Ink.inverse : picked || lit ? Ink.primary : inMonth ? Ink.secondary : Ink.tertiary)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(today ? Ink.primary : Ink.surface(picked ? 0.16 : hovering || lit ? 0.09 : 0)))
                    .overlay { if today, picked || lit { Circle().inset(by: -2.5).strokeBorder(Ink.trace(0.3), lineWidth: 1.2) } }
                HStack(spacing: 2.5) { ForEach(Array(marks.enumerated()), id: \.offset) { Circle().fill($0.element).frame(width: 3.5, height: 3.5) } }.frame(height: 4)
            }
            .opacity(inMonth ? 1 : 0.55)
            .frame(maxWidth: .infinity).frame(height: 33).contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.12), value: hovering || lit)
        .accessibilityAddTraits(picked ? .isSelected : [])
    }
}
