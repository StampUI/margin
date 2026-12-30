import MarginCore
import SwiftUI

struct AgentView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var agent: AgentRunner
    @ObservedObject var usage: UsageStore
    @State private var prompt = ""
    @State private var expanded = false
    @FocusState private var typing: Bool

    private var ready: Bool { !agent.isRunning && agent.folder != nil && !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if agent.phase != .idle { status.padding(4).transition(.opacity.combined(with: .move(edge: .bottom))) }
            TextField("", text: $prompt, prompt: Text(agent.phase == .idle ? "Hand off a small job" : "Follow up").foregroundStyle(Ink.tertiary), axis: .vertical)
                .textFieldStyle(.plain).font(.system(size: 13)).lineLimit(1...6).focused($typing).onSubmit(send)
                .padding(.horizontal, 12).padding(.top, 11).padding(.bottom, 9).accessibilityLabel("Job for the agent")
            HStack(spacing: 5) {
                folderMenu; accountMenu; accessMenu
                Spacer(minLength: 0)
                Button(action: send) {
                    Image(systemName: "arrow.up").font(.system(size: 12, weight: .bold)).foregroundStyle(ready ? .black : Ink.tertiary)
                        .frame(width: 26, height: 26).background(Circle().fill(ready ? .white : .white.opacity(0.1)))
                }.buttonStyle(.plain).disabled(!ready).accessibilityLabel("Send")
            }
            .padding(.horizontal, 8).padding(.bottom, 8)
        }
        .glass(PanelSurface.radius - 10, fill: 0.06)
        .onTapGesture { typing = true }
        .animation(.snappy(duration: 0.25), value: agent.phase)
    }

    private func send() {
        guard ready else { return }
        let text = prompt
        prompt = ""; expanded = false
        agent.send(text)
    }

    @ViewBuilder private var status: some View {
        VStack(alignment: .leading, spacing: 6) {
            switch agent.phase {
            case .idle: EmptyView()
            case .running(let what):
                HStack(spacing: 9) {
                    PulseDot(live: model.isOpen)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(what).font(.system(size: 12.5, weight: .medium)).lineLimit(1).truncationMode(.middle).contentTransition(.opacity)
                        TimelineView(.periodic(from: agent.startedAt, by: model.isOpen ? 1 : 60)) { _ in
                            let seconds = Int(Date().timeIntervalSince(agent.startedAt))
                            Text(([agent.usedAccount, String(format: "%d:%02d", seconds / 60, seconds % 60)].compactMap { $0 }).joined(separator: " · ")).font(.system(size: 10.5)).monospacedDigit().foregroundStyle(Ink.tertiary).lineLimit(1).truncationMode(.middle)
                        }
                    }
                    Spacer(minLength: 6)
                    Button { agent.stop() } label: { Text("Stop").font(.system(size: 11.5, weight: .medium)).padding(.horizontal, 10).frame(height: 24).glass(8, fill: 0.12) }.buttonStyle(.plain)
                }
            case .finished(let text, let ok):
                HStack(spacing: 6) {
                    Image(systemName: ok ? "checkmark" : "exclamationmark").font(.system(size: 10, weight: .bold)).foregroundStyle(ok ? Ink.green : Ink.orange).frame(width: 14)
                    Text(agent.lastPrompt).font(.system(size: 12, weight: .medium)).foregroundStyle(Ink.secondary).lineLimit(1)
                    Spacer(minLength: 4)
                    IconButton(symbol: "doc.on.doc", label: "Copy answer", size: 10) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string) }
                    IconButton(symbol: "xmark", label: "Clear", size: 10) { agent.clear() }
                }.frame(height: 20)
                if expanded {
                    ScrollView { answer(text).frame(maxWidth: .infinity, alignment: .leading) }.frame(maxHeight: 280)
                } else {
                    answer(text).lineLimit(4).onTapGesture { withAnimation(.snappy(duration: 0.25)) { expanded = true } }
                }
            }
        }
        .padding(.leading, 11).padding(.trailing, 7).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: PanelSurface.radius - 14, style: .continuous).fill(.white.opacity(0.06)))
    }

    private func answer(_ text: String) -> some View {
        let rich = (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
        return Text(rich).font(.system(size: 12.5)).lineSpacing(2).foregroundStyle(Ink.primary).textSelection(.enabled)
    }

    private var folderMenu: some View {
        menu(symbol: "folder", text: agent.folder?.lastPathComponent ?? "Folder") {
            ForEach(agent.recentFolders, id: \.self) { url in Button(url.lastPathComponent) { agent.folder = url } }
            Divider()
            Button("Choose…") { agent.chooseFolder() }
        }.layoutPriority(1)
    }

    private var accountMenu: some View {
        let chosen = usage.accounts.first { $0.id == agent.accountID }
        return menu(symbol: "sparkle", text: chosen.map { usage.name($0).components(separatedBy: "@")[0] } ?? "Auto") {
            Button("Auto, most quota left") { agent.accountID = nil }
            Divider()
            ForEach(usage.accounts.filter { $0.provider != .antigravity }) { account in
                Button("\(account.provider.title)  \(usage.name(account))  \(Int((account.left() ?? 0) * 100))%") { agent.accountID = account.id }
            }
        }
    }

    private var accessMenu: some View {
        menu(symbol: agent.access.symbol, text: agent.access.rawValue, color: agent.access == .full ? Ink.orange : Ink.secondary) {
            ForEach(AgentAccess.allCases) { access in Button(access.detail) { agent.access = access } }
        }
    }

    private func menu<Content: View>(symbol: String, text: String, color: Color = Ink.secondary, @ViewBuilder content: () -> Content) -> some View {
        Menu(content: content) { ChipLabel(symbol: symbol, text: text, color: color) }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).disabled(agent.isRunning).accessibilityLabel(text)
    }
}

private struct PulseDot: View {
    var live: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !live || still)) { context in
            let phase = still ? 1 : (sin(context.date.timeIntervalSinceReferenceDate * 3.2) + 1) / 2
            Circle().fill(Ink.violet).frame(width: 7, height: 7).opacity(0.45 + 0.55 * phase)
                .background(Circle().fill(Ink.violet.opacity(0.35 * phase)).frame(width: 15, height: 15))
        }.frame(width: 16, height: 16)
    }
}
