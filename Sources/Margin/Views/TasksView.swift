import MarginCore
import SwiftUI

struct TasksView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var store: TaskStore
    @ObservedObject var focus: FocusTimer
    @State private var draft = ""
    @State private var expanded: UUID? = isDemo ? Demo.tasks[0].id : nil
    @State private var renaming: UUID?
    @State private var showAll = false
    @State private var showWaiting = false
    @FocusState private var adding: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    private let limit = 5

    var body: some View {
        let tasks = store.arranged
        let waiting = store.waiting
        let shown = showAll ? tasks : Array(tasks.prefix(limit))
        VStack(alignment: .leading, spacing: 1) {
            SectionHeader(section: .tasks, count: tasks.count) {
                if let label = store.undoLabel {
                    HStack(spacing: 6) {
                        Text(label).font(.system(size: 11)).foregroundStyle(Ink.tertiary)
                        Button { withAnimation(.snappy(duration: 0.25)) { store.undo() } } label: { Text("Undo").font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.primary) }.buttonStyle(.plain)
                    }.transition(.opacity)
                }
            }
            addField
            ForEach(shown, content: row)
            HStack(spacing: 14) {
                if tasks.count > limit { more("tasks:more", showAll ? "Show less" : "\(tasks.count - limit) more") { showAll.toggle() } }
                if !waiting.isEmpty { more("tasks:waiting", showWaiting ? "Hide waiting" : "\(waiting.count) waiting") { showWaiting.toggle() } }
            }.padding(.leading, 34)
            if showWaiting { ForEach(waiting, content: row) }
        }
        .animation(.snappy(duration: 0.28), value: tasks.map(\.id))
        .animation(.easeOut(duration: 0.15), value: store.undoLabel)
        .onChange(of: model.addRequest) { adding = true }
        .onChange(of: adding) { _, now in
            Nav.shared.addFieldFocused = now
            if now, Nav.shared.selected != nil { Nav.shared.select(Nav.addID) }
        }
        .onReceive(Nav.shared.addRequests) { typed in
            draft += typed
            if !adding { adding = true }
            // Focusing selects what is in the field. Put the cursor after the typed letter instead.
            if !typed.isEmpty { DispatchQueue.main.async { (NSApp.keyWindow?.firstResponder as? NSTextView)?.moveToEndOfDocument(nil) } }
        }
    }

    private func row(_ task: TaskItem) -> some View {
        TaskRow(task: task, store: store, focus: focus, expanded: expanded == task.id, renaming: renaming == task.id,
                toggle: { withAnimation(.snappy(duration: 0.25)) { expanded = expanded == task.id ? nil : task.id } },
                rename: { renaming = $0 ? task.id : nil })
        .veil(Self.key(task), in: .tasks)
        .contextMenu { if Privacy.shared.hides(Self.key(task), in: .tasks) { VeilButton(key: Self.key(task)) } }
        .transition(still ? .opacity : .opacity.combined(with: .move(edge: .top)))
    }
    static func key(_ task: TaskItem) -> String { "task:\(task.id)" }

    private func more(_ id: String, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy(duration: 0.25), action) } label: {
            Text(title).font(.system(size: 11.5)).monospacedDigit().foregroundStyle(Ink.tertiary).frame(height: 24).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6).hoverRow().padding(.horizontal, -6)
        .navRow(id, primary: { withAnimation(.snappy(duration: 0.25), action) })
    }

    private var addField: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "plus").font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.tertiary).frame(width: 22)
                TextField("", text: $draft, prompt: Text(adding ? "Website: logo, landing page friday" : "Add a task").foregroundStyle(Ink.tertiary))
                    .textFieldStyle(.plain).font(.system(size: 13)).focused($adding).onSubmit(add).accessibilityLabel("Add a task")
                    .focusEffectDisabled()
            }
            .frame(height: 30)
            .keyHint("⌘N", alignment: .trailing)
            if let parsed = QuickAdd.parse(draft), !parsed.steps.isEmpty || parsed.due != nil || parsed.waitUntil != nil {
                HStack(spacing: 5) {
                    if !parsed.steps.isEmpty { ChipLabel(symbol: "list.bullet", text: "\(parsed.steps.count) step\(parsed.steps.count == 1 ? "" : "s")") }
                    if let who = parsed.waitingOn, let until = parsed.waitUntil { ChipLabel(symbol: "hourglass", text: "\(who) · \(Format.due(until))") }
                    if let due = parsed.due { ChipLabel(symbol: "calendar", text: Format.due(due)) }
                }.padding(.leading, 28).padding(.bottom, 6)
            }
        }
        .padding(.horizontal, 6).hoverRow(active: adding)
        .onTapGesture { adding = true }
        .navRow(Nav.addID, primary: { adding = true })
    }

    private func add() {
        withAnimation(.snappy(duration: 0.28)) { _ = store.add(draft) }
        draft = ""
        adding = true
    }
}

private struct TaskRow: View {
    var task: TaskItem
    @ObservedObject var store: TaskStore
    @ObservedObject var focus: FocusTimer
    var expanded: Bool
    var renaming: Bool
    var toggle: () -> Void
    var rename: (Bool) -> Void
    @State private var hovering = false
    @State private var checked = false
    @State private var step = ""
    @State private var title = ""
    @FocusState private var editing: Bool
    @FocusState private var addingStep: Bool

    private var key: String { TasksView.key(task) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                RingButton(progress: task.progress, done: checked, label: "Finish \(task.title)", action: finish)
                if renaming {
                    TextField("", text: $title).textFieldStyle(.plain).font(.system(size: 13, weight: .medium)).focused($editing)
                        .onSubmit { store.rename(task.id, title); rename(false) }
                        .onExitCommand { rename(false) }
                        .onAppear { title = task.title; editing = true }
                        // Esc, or a click elsewhere, ends the rename without saving.
                        .onChange(of: editing) { was, now in if was, !now { rename(false) } }
                } else {
                    Text(task.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                        .strikethrough(checked, color: Ink.tertiary).foregroundStyle(checked ? Ink.tertiary : Ink.primary)
                }
                Spacer(minLength: 6)
                if !renaming { meta }
                WhenSelected(also: !task.steps.isEmpty || hovering || expanded) {
                    Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(Ink.tertiary)
                        .rotationEffect(.degrees(expanded ? 90 : 0)).frame(width: 12)
                }
            }
            .padding(.horizontal, 6).frame(height: 32).contentShape(Rectangle())
            .onTapGesture { if !renaming { toggle() } }
            if expanded { steps.transition(.opacity) }
        }
        .hoverRow(active: expanded)
        .onHover { hovering = $0 }
        .contextMenu { menu }
        .accessibilityElement(children: expanded ? .contain : .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isButton)
        .navRow(key, primary: peekOr(key, in: .tasks, toggle), actions: actions)
    }

    /// Read out as one sentence: "Northwind website, 1 of 3 steps, due today".
    private var spoken: String {
        var parts = [task.title]
        if !task.steps.isEmpty { parts.append("\(task.steps.filter(\.done).count) of \(task.steps.count) steps") }
        if let until = task.waitUntil {
            parts.append(task.isBack() ? "waiting\(task.waitingOn.map { " on \($0)" } ?? ""), time to ask again" : "waiting\(task.waitingOn.map { " on \($0)" } ?? "") until \(until.formatted(.dateTime.weekday(.wide)))")
        } else if let due = task.due {
            parts.append(Spoken.due(due))
        } else if task.isStale(now: Date()) {
            parts.append("untouched for \(Int(Date().timeIntervalSince(task.touchedAt) / 86_400)) days")
        }
        if focus.taskID == task.id { parts.append("in focus") }
        return parts.joined(separator: ", ")
    }

    @ViewBuilder private var meta: some View {
        if let until = task.waitUntil {
            let back = task.isBack()
            Text([task.waitingOn, back ? "ask again" : Format.due(until)].compactMap { $0 }.joined(separator: " · "))
                .foregroundStyle(back ? Ink.orange : Ink.tertiary).font(.system(size: 11)).monospacedDigit().lineLimit(1)
        } else if let due = task.due, task.isPressing() {
            Text("\(task.openSteps) left · \(Format.due(due))").foregroundStyle(Ink.orange).font(.system(size: 11)).monospacedDigit()
                .help("One step for every working day that is left.")
        } else if let due = task.due {
            // A calendar day, not 24 hours: the day a clock change happens is 23 or 25 hours long.
            let today = Calendar.current.startOfDay(for: Date())
            let late = due < (Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today.addingTimeInterval(86_400))
            Text(Format.due(due)).foregroundStyle(late ? Ink.orange : Ink.tertiary).font(.system(size: 11)).monospacedDigit()
        } else if task.isStale(now: Date()) {
            Text(Format.duration((Date().timeIntervalSince(task.touchedAt) / 86_400).rounded(.down) * 86_400)).foregroundStyle(Ink.orange).font(.system(size: 11)).monospacedDigit()
                .help("Untouched for this long. Right-click, Still on it, to let it rest.")
        } else if !task.steps.isEmpty {
            Text("\(task.steps.filter(\.done).count)/\(task.steps.count)").foregroundStyle(Ink.tertiary).font(.system(size: 11)).monospacedDigit()
        }
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(task.steps.enumerated()), id: \.element.id) { index, item in
                let flip = { withAnimation(.snappy(duration: 0.2)) { store.toggleStep(task.id, item.id) } }
                HStack(spacing: 4) {
                    RingButton(done: item.done, size: 12, label: "Finish \(item.title)", action: flip)
                    Text(item.title).font(.system(size: 12.5)).lineLimit(2).strikethrough(item.done, color: Ink.tertiary).foregroundStyle(item.done ? Ink.tertiary : Ink.secondary)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 25)
                .padding(.horizontal, 4).hoverRow().padding(.horizontal, -4)
                .contextMenu { Button("Delete step", role: .destructive) { store.deleteStep(task.id, item.id) } }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(item.title), step \(index + 1) of \(task.steps.count)\(item.done ? ", done" : "")")
                .accessibilityAddTraits(item.done ? [.isButton, .isSelected] : .isButton)
                .navRow("step:\(task.id):\(item.id)", primary: flip, actions: [
                    NavAction(title: item.done ? "Not done" : "Done", key: .space, run: flip),
                    NavAction(title: "Hide steps", key: .leftArrow, run: toggle),
                    NavAction(title: "Delete step", key: .delete) { withAnimation(.snappy(duration: 0.2)) { store.deleteStep(task.id, item.id) } },
                ])
            }
            HStack(spacing: 4) {
                Image(systemName: "plus").font(.system(size: 9, weight: .medium)).foregroundStyle(Ink.tertiary).frame(width: 22)
                TextField("", text: $step, prompt: Text("Add a step").foregroundStyle(Ink.tertiary)).textFieldStyle(.plain).font(.system(size: 12.5))
                    .focused($addingStep).focusEffectDisabled()
                    .onSubmit { withAnimation(.snappy(duration: 0.2)) { store.addStep(task.id, step) }; step = "" }
            }
            .frame(height: 25)
            .padding(.horizontal, 4).hoverRow(active: addingStep).padding(.horizontal, -4)
            .navRow("stepadd:\(task.id)", primary: { addingStep = true }, actions: [NavAction(title: "Hide steps", key: .leftArrow, run: toggle)])
        }
        .padding(.leading, 11)
        .overlay(alignment: .leading) { Rectangle().fill(Ink.faint).frame(width: 1).padding(.vertical, 3) }
        .padding(.leading, 16.5).padding(.trailing, 8).padding(.bottom, 7)
    }

    /// Everything the right-click menu offers, for the keyboard and VoiceOver. Ctrl Return shows it as a menu.
    private var actions: [NavAction] {
        let minutes = Preferences.shared.focusMinutes, today = Calendar.current.startOfDay(for: Date())
        func due(_ title: String, _ date: Date?) -> NavAction { NavAction(title: title, key: nil) { store.setDue(task.id, date) } }
        var list = [
            expanded ? NavAction(title: "Hide steps", key: .leftArrow, run: toggle) : NavAction(title: "Show steps", key: .rightArrow, run: toggle),
            NavAction(title: "Complete", key: .space, run: finish),
            focus.taskID == task.id
                ? NavAction(title: "Stop focus", key: "f") { focus.stop() }
                : NavAction(title: "Focus for \(minutes) min", key: "f") { focus.start(task, minutes: minutes) },
        ]
        if task.isStale(now: Date()) { list.append(NavAction(title: "Still on it", key: nil) { store.touch(task.id) }) }
        if task.waitUntil != nil { list.append(NavAction(title: task.waitingOn.map { "\($0) answered" } ?? "Stop waiting", key: nil) { store.wait(task.id, days: nil) }) }
        let wait = task.isBack() ? "Wait longer" : "Wait"
        list += [
            NavAction(title: "\(wait), 1 day", key: nil) { store.wait(task.id, days: 1) },
            NavAction(title: "\(wait), 3 days", key: nil) { store.wait(task.id, days: 3) },
            NavAction(title: "\(wait), a week", key: nil) { store.wait(task.id, days: 5) },
            NavAction(title: "Move to top", key: nil) { store.moveToTop(task.id) },
            NavAction(title: "Rename", key: nil) { rename(true) },
            due("Due today", today),
            due("Due tomorrow", Calendar.current.date(byAdding: .day, value: 1, to: today)),
            due("Due in a week", Calendar.current.date(byAdding: .day, value: 7, to: today)),
            due("Due in a month", Calendar.current.date(byAdding: .month, value: 1, to: today)),
            due("No due date", nil),
            veilAction(key),
            NavAction(title: "Delete", key: .delete) { withAnimation(.snappy(duration: 0.28)) { store.delete(task.id) } },
        ]
        return list
    }

    @ViewBuilder private var menu: some View {
        if focus.taskID == task.id { Button("Stop focus") { focus.stop() } }
        else { Button("Focus for \(Preferences.shared.focusMinutes) min") { focus.start(task, minutes: Preferences.shared.focusMinutes) } }
        if task.isStale(now: Date()) { Button("Still on it") { store.touch(task.id) } }
        if task.waitUntil != nil { Button(task.waitingOn.map { "\($0) answered" } ?? "Stop waiting") { store.wait(task.id, days: nil) } }
        Menu(task.isBack() ? "Wait longer" : "Wait for someone") {
            Button("1 day") { store.wait(task.id, days: 1) }
            Button("3 days") { store.wait(task.id, days: 3) }
            Button("A week") { store.wait(task.id, days: 5) }
        }
        Button("Move to top") { store.moveToTop(task.id) }
        Button("Rename") { rename(true) }
        Menu("Due") {
            let today = Calendar.current.startOfDay(for: Date())
            Button("Today") { store.setDue(task.id, today) }
            Button("Tomorrow") { store.setDue(task.id, Calendar.current.date(byAdding: .day, value: 1, to: today)) }
            Button("In a week") { store.setDue(task.id, Calendar.current.date(byAdding: .day, value: 7, to: today)) }
            Button("In a month") { store.setDue(task.id, Calendar.current.date(byAdding: .month, value: 1, to: today)) }
            Button("No date") { store.setDue(task.id, nil) }
        }
        if task.focusSeconds >= 60 { Text("Focused \(Format.duration(task.focusSeconds))") }
        VeilButton(key: key)
        Divider()
        Button("Delete", role: .destructive) { store.delete(task.id) }
    }

    private func finish() {
        guard !checked else { return }
        withAnimation(.snappy(duration: 0.2)) { checked = true }
        if focus.taskID == task.id { focus.stop() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            withAnimation(.snappy(duration: 0.28)) { store.complete(task.id) }
            checked = false
        }
    }
}
