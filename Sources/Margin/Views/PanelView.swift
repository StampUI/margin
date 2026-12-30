import MarginCore
import SwiftUI

struct PanelView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var preferences = Preferences.shared

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    SummaryView(model: model, tasks: model.tasks, calendar: model.calendar, focus: model.focus).arrive(0)
                    if model.needsTrust { TrustCard().arrive(1) }
                    SetAside(model: model, sessions: model.sessions, drafts: model.drafts)
                    ForEach(Array(preferences.visible.enumerated()), id: \.element) { index, section in
                        Group { switch section {
                        case .tasks: TasksView(model: model, store: model.tasks, focus: model.focus)
                        case .today: TodayView(store: model.calendar)
                        case .accounts: AccountsView(store: model.usage, agent: model.agent)
                        case .activity: ActivityView(store: model.activity)
                        } }.arrive(index + 1)
                    }
                }
                .padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 24)
            }
            .mask(VStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 24) })
            if preferences.agentEnabled {
                AgentView(model: model, agent: model.agent, usage: model.usage).padding(10).arrive(5)
            }
        }
        .foregroundStyle(Ink.primary)
        .environment(\.revealed, model.isOpen)
        .background { shortcuts }
        .onExitCommand { model.close() }
    }

    private var shortcuts: some View {
        ZStack {
            Button("Add a task") { model.addRequest += 1 }.keyboardShortcut("n")
            Button("Undo") { model.tasks.undo() }.keyboardShortcut("z")
            Button("Settings") { model.openSettings() }.keyboardShortcut(",")
            Button("Close") { model.close() }.keyboardShortcut("w")
            Button("Blur everything") { Privacy.shared.toggleAll() }.keyboardShortcut("b")
            Button("Keep open") { model.pinned.toggle() }.keyboardShortcut("p")
        }
        .opacity(0).accessibilityHidden(true)
    }
}
