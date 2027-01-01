import MarginCore
import SwiftUI

struct PanelView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var preferences = Preferences.shared
    @ObservedObject private var disk = DiskStatus.shared
    @ObservedObject private var updates = Updates.shared
    @ObservedObject private var nav = Nav.shared
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let strong = contrast == .increased || Display.increasedContrast()
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        if let problem = disk.problem { DiskProblem(text: problem).navSection("disk") }
                        if let version = updates.ready { UpdateReady(version: version) { model.close(); updates.check() }.navSection("update") }
                        SummaryView(model: model, tasks: model.tasks, calendar: model.calendar, focus: model.focus).arrive(0)
                            .overlay(alignment: .topTrailing) { summaryKeys }
                            .navSection("summary")
                        if model.needsTrust { TrustCard(lost: model.lostTrust).arrive(1).navSection("trust") }
                        SetAside(model: model, sessions: model.sessions, drafts: model.drafts, live: model.isOpen)
                        ForEach(Array(preferences.visible.enumerated()), id: \.element) { index, section in
                            Group { switch section {
                            case .tasks: TasksView(model: model, store: model.tasks, focus: model.focus)
                            case .today: TodayView(store: model.calendar, live: model.isOpen)
                            case .calendar: MonthView(store: model.calendar, tasks: model.tasks, live: model.isOpen)
                            case .accounts: AccountsView(store: model.usage, agent: model.agent)
                            case .activity: ActivityView(store: model.activity)
                            } }
                            .navSection(section.rawValue)
                            // Increase Contrast: a faint line between sections, and only then.
                            .overlay(alignment: .top) { if strong { Rectangle().fill(Ink.trace(0.16)).frame(height: 1).padding(.horizontal, 8).offset(y: -9).accessibilityHidden(true) } }
                            .arrive(index + 1)
                        }
                    }
                    .padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 24)
                    .coordinateSpace(name: Nav.space)
                    .onPreferenceChange(NavRowsKey.self) { nav.layout(rows: $0) }
                }
                .onChange(of: nav.selected) { _, id in
                    guard let id else { return }
                    withAnimation(still ? nil : .easeOut(duration: 0.15)) { proxy.scrollTo(id) }
                }
            }
            .mask(VStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 24) })
            if preferences.agentEnabled {
                AgentView(model: model, agent: model.agent, usage: model.usage).padding(10).arrive(5)
                    .navSection("agent").environment(\.navFooter, true)
                    .onPreferenceChange(NavFooterKey.self) { nav.layout(footer: $0) }
            }
        }
        .foregroundStyle(Ink.primary)
        // With Reduce Motion the panel arrives already filled in: no wave over the map, no growing bars or ticks.
        .environment(\.revealed, model.isOpen || still)
        .background { shortcuts }
        .focusEffectDisabled()
        .onExitCommand { model.close() }
    }

    /// Held Command: the keys of the three buttons at the top, just under them.
    private var summaryKeys: some View {
        HStack(spacing: 0) {
            ForEach(["⌘B", "⌘P", "⌘,"], id: \.self) { key in Color.clear.frame(width: 22, height: 1).keyHint(key, alignment: .center) }
        }
        .offset(y: 30)
    }

    private var shortcuts: some View {
        ZStack {
            Button("Add a task") { model.addRequest += 1 }.keyboardShortcut("n")
            Button("Settings") { model.openSettings() }.keyboardShortcut(",")
            Button("Close") { model.close() }.keyboardShortcut("w")
            Button("Blur everything") { Privacy.shared.toggleAll() }.keyboardShortcut("b")
            Button("Keep open") { model.pinned.toggle() }.keyboardShortcut("p")
            Button("Join the next meeting") { nav.joinNext() }.keyboardShortcut("j")
        }
        .opacity(0).accessibilityHidden(true)
    }
}

/// Minute ticks while the panel is open, none while it is away.
struct PanelClock: TimelineSchedule {
    var live: Bool
    func entries(from start: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        guard live else { return AnyIterator { nil } }
        var next = Calendar.current.dateInterval(of: .minute, for: start)?.start ?? start
        return AnyIterator {
            defer { next = next.addingTimeInterval(60) }
            return next
        }
    }
}

/// A newer Margin, in one line. "See what is new" opens the window with the notes and Install.
private struct UpdateReady: View {
    var version: String
    var open: () -> Void
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.down.circle.fill").font(.system(size: 11, weight: .semibold)).foregroundStyle(Ink.secondary)
            Text("Margin \(version) is ready").foregroundStyle(Ink.secondary).lineLimit(1)
            Spacer(minLength: 6)
            Button(action: open) {
                Text("See what is new").font(.system(size: 11.5, weight: .medium)).foregroundStyle(Ink.primary).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        .font(.system(size: 11.5)).padding(.horizontal, 8)
        .accessibilityElement(children: .combine)
        .padding(.vertical, 4).hoverRow().padding(.vertical, -4)
        .navRow("update:ready", primary: open, actions: [NavAction(title: "See what is new", key: nil, run: open)])
    }
}

/// A file Margin could not save or read, said once and quietly. "Show" opens the folder.
private struct DiskProblem: View {
    var text: String
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 10, weight: .semibold)).foregroundStyle(Ink.orange)
            Text(text).foregroundStyle(Ink.secondary).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            Button { NSWorkspace.shared.activateFileViewerSelecting([Disk.folder]) } label: {
                Text("Show").font(.system(size: 11.5, weight: .medium)).foregroundStyle(Ink.primary).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }
        .font(.system(size: 11.5)).padding(.horizontal, 8)
        .accessibilityElement(children: .combine)
        .padding(.vertical, 4).hoverRow().padding(.vertical, -4)
        .navRow("disk:problem", primary: { NSWorkspace.shared.activateFileViewerSelecting([Disk.folder]) },
                actions: [NavAction(title: "Show in Finder", key: nil) { NSWorkspace.shared.activateFileViewerSelecting([Disk.folder]) }])
    }
}
