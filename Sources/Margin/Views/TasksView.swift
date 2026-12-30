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
    @FocusState private var adding: Bool
    private let limit = 5

    var body: some View {
        let tasks = store.arranged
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
            ForEach(shown) { task in
                TaskRow(task: task, store: store, focus: focus, expanded: expanded == task.id, renaming: renaming == task.id,
                        toggle: { withAnimation(.snappy(duration: 0.25)) { expanded = expanded == task.id ? nil : task.id } },
                        rename: { renaming = $0 ? task.id : nil })
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
            if tasks.count > limit {
                Button { withAnimation(.snappy(duration: 0.25)) { showAll.toggle() } } label: {
                    Text(showAll ? "Show less" : "\(tasks.count - limit) more").font(.system(size: 11.5)).foregroundStyle(Ink.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 34).frame(height: 24).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }
        .animation(.snappy(duration: 0.28), value: tasks.map(\.id))
        .animation(.easeOut(duration: 0.15), value: store.undoLabel)
        .onChange(of: model.addRequest) { adding = true }
    }

    private var addField: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "plus").font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.tertiary).frame(width: 22)
                TextField("", text: $draft, prompt: Text(adding ? "Website: logo, landing page friday" : "Add a task").foregroundStyle(Ink.tertiary))
                    .textFieldStyle(.plain).font(.system(size: 13)).focused($adding).onSubmit(add).accessibilityLabel("Add a task")
            }
            .frame(height: 30)
            if let parsed = QuickAdd.parse(draft), !parsed.steps.isEmpty || parsed.due != nil {
                HStack(spacing: 5) {
                    if !parsed.steps.isEmpty { ChipLabel(symbol: "list.bullet", text: "\(parsed.steps.count) step\(parsed.steps.count == 1 ? "" : "s")") }
                    if let due = parsed.due { ChipLabel(symbol: "calendar", text: Format.due(due)) }
                }.padding(.leading, 28).padding(.bottom, 6)
            }
        }
        .padding(.horizontal, 6).hoverRow(active: adding)
        .onTapGesture { adding = true }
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

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                RingButton(progress: task.progress, done: checked, label: "Finish \(task.title)", action: finish)
                if renaming {
                    TextField("", text: $title).textFieldStyle(.plain).font(.system(size: 13, weight: .medium)).focused($editing)
                        .onSubmit { store.rename(task.id, title); rename(false) }
                        .onExitCommand { rename(false) }
                        .onAppear { title = task.title; editing = true }
                } else {
                    Text(task.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
                        .strikethrough(checked, color: Ink.tertiary).foregroundStyle(checked ? Ink.tertiary : Ink.primary)
                }
                Spacer(minLength: 6)
                if hovering, !renaming {
                    IconButton(symbol: focus.taskID == task.id ? "stop.fill" : "play.fill", label: focus.taskID == task.id ? "Stop focus" : "Focus on this", size: 9) {
                        focus.taskID == task.id ? focus.stop() : focus.start(task, minutes: Preferences.shared.focusMinutes)
                    }
                } else { meta }
                Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(Ink.tertiary)
                    .rotationEffect(.degrees(expanded ? 90 : 0)).frame(width: 12)
                    .opacity(!task.steps.isEmpty || hovering || expanded ? 1 : 0)
            }
            .padding(.horizontal, 6).frame(height: 32).contentShape(Rectangle())
            .onTapGesture { if !renaming { toggle() } }
            .accessibilityElement(children: .contain)
            .accessibilityAction(named: expanded ? "Hide steps" : "Show steps", toggle)
            if expanded { steps.transition(.opacity) }
        }
        .hoverRow(active: expanded)
        .onHover { hovering = $0 }
        .contextMenu { menu }
    }

    @ViewBuilder private var meta: some View {
        if let due = task.due {
            let late = due < Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400)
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
            ForEach(task.steps) { item in
                HStack(spacing: 4) {
                    RingButton(done: item.done, size: 12, label: "Finish \(item.title)") { withAnimation(.snappy(duration: 0.2)) { store.toggleStep(task.id, item.id) } }
                    Text(item.title).font(.system(size: 12.5)).lineLimit(2).strikethrough(item.done, color: Ink.tertiary).foregroundStyle(item.done ? Ink.tertiary : Ink.secondary)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 25)
                .contextMenu { Button("Delete step", role: .destructive) { store.deleteStep(task.id, item.id) } }
            }
            HStack(spacing: 4) {
                Image(systemName: "plus").font(.system(size: 9, weight: .medium)).foregroundStyle(Ink.tertiary).frame(width: 22)
                TextField("", text: $step, prompt: Text("Add a step").foregroundStyle(Ink.tertiary)).textFieldStyle(.plain).font(.system(size: 12.5))
                    .onSubmit { withAnimation(.snappy(duration: 0.2)) { store.addStep(task.id, step) }; step = "" }
            }.frame(height: 25)
        }
        .padding(.leading, 11)
        .overlay(alignment: .leading) { Rectangle().fill(Ink.faint).frame(width: 1).padding(.vertical, 3) }
        .padding(.leading, 16.5).padding(.trailing, 8).padding(.bottom, 7)
    }

    @ViewBuilder private var menu: some View {
        Button("Focus for \(Preferences.shared.focusMinutes) min") { focus.start(task, minutes: Preferences.shared.focusMinutes) }
        if task.isStale(now: Date()) { Button("Still on it") { store.touch(task.id) } }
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
