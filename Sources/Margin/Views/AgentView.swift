import MarginCore
import SwiftUI

struct AgentView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var agent: AgentRunner
    @ObservedObject var usage: UsageStore
    @State private var prompt = ""
    @State private var expanded = false
    @FocusState private var typing: Bool
    @Environment(\.accessibilityReduceMotion) private var still

    private var ready: Bool { !agent.isRunning && agent.question == nil && agent.folder != nil && !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let question = agent.question {
                TrustPrompt(question: question, trust: agent.trustAndRun, cancel: agent.decline).padding(4)
                    .transition(still ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
            } else if agent.phase != .idle { status.haze().padding(4).transition(still ? .opacity : .opacity.combined(with: .move(edge: .bottom))) }
            TextField("", text: $prompt, prompt: Text(agent.phase == .idle ? "Hand off a small job" : "Follow up").foregroundStyle(Ink.tertiary), axis: .vertical)
                .textFieldStyle(.plain).font(.system(size: 13)).lineLimit(1...6).focused($typing).onSubmit(send).focusEffectDisabled()
                .disabled(agent.question != nil).opacity(agent.question == nil ? 1 : 0.6)
                .padding(.horizontal, 12).padding(.top, 11).padding(.bottom, 9).accessibilityLabel("Job for the agent")
            HStack(spacing: 5) {
                folderMenu.haze(); accountMenu.haze(); accessMenu
                Spacer(minLength: 0)
                Button(action: send) {
                    Image(systemName: "arrow.up").font(.system(size: 12, weight: .bold)).foregroundStyle(ready ? Ink.inverse : Ink.tertiary)
                        .frame(width: 26, height: 26).background(Circle().fill(ready ? Ink.primary : Ink.trace(0.1)))
                }.buttonStyle(.plain).disabled(!ready).accessibilityLabel("Send")
            }
            .padding(.horizontal, 8).padding(.bottom, 8)
        }
        .modifier(Selectable(radius: PanelSurface.radius - 10))
        .onTapGesture { typing = true }
        .navRow("agent:composer", primary: { if agent.question == nil { typing = true } }, actions: actions)
        // The text leaves the field only once its job is let through.
        .onChange(of: agent.startedAt) { prompt = ""; expanded = false }
        .onChange(of: agent.question, initial: true) { old, question in
            if question != nil {
                prompt = agent.waitingPrompt ?? prompt
                typing = false
                // On the question, not on a button: the Return that sent the job must not answer it.
                Nav.shared.ask(TrustPrompt.id)
            } else if old != nil { typing = true }
        }
        .animation(.snappy(duration: 0.25), value: agent.isRunning)
        .animation(.snappy(duration: 0.25), value: agent.phase == .idle)
        .animation(.snappy(duration: 0.25), value: agent.question)
    }

    /// The chips and buttons, for Ctrl Return and VoiceOver.
    private var actions: [NavAction] {
        if agent.question != nil { return TrustPrompt.actions(trust: agent.trustAndRun, cancel: agent.decline) }
        var list = [NavAction(title: "Write a job", key: nil) { typing = true }]
        switch agent.phase {
        case .running: list.append(NavAction(title: "Stop", key: nil) { agent.stop() })
        case .finished(let text, _):
            list.append(NavAction(title: "Copy answer", key: nil) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(text, forType: .string) })
            list.append(NavAction(title: "Clear", key: nil) { agent.clear() })
        case .idle: break
        }
        guard !agent.isRunning else { return list }
        list += agent.recentFolders.map { url in NavAction(title: "Folder: \(url.lastPathComponent)", key: nil) { agent.folder = url } }
        list.append(NavAction(title: "Choose folder…", key: nil) { agent.chooseFolder() })
        list.append(NavAction(title: "Account: Auto, most quota left", key: nil) { agent.accountID = nil })
        list += usage.accounts.filter { $0.provider != .antigravity }.map { account in
            NavAction(title: "Account: \(account.provider.title) \(usage.name(account))", key: nil) { agent.accountID = account.id }
        }
        list += AgentAccess.allCases.map { access in NavAction(title: access.detail, key: nil) { agent.access = access } }
        return list
    }

    private func send() {
        guard ready else { return }
        agent.send(prompt)
    }

    @ViewBuilder private var status: some View {
        VStack(alignment: .leading, spacing: 6) {
            switch agent.phase {
            case .idle: EmptyView()
            case .running(let what):
                HStack(spacing: 9) {
                    WorkGlyph(status: what, live: model.isOpen).frame(width: 18)
                    VStack(alignment: .leading, spacing: 1) {
                        WorkingText(text: what, live: model.isOpen)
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
        .background(RoundedRectangle(cornerRadius: PanelSurface.radius - 14, style: .continuous).fill(Ink.surface(0.06)))
    }

    private func answer(_ text: String) -> some View {
        Text(AgentStream.answer(text)).font(.system(size: 12.5)).lineSpacing(2).foregroundStyle(Ink.primary).textSelection(.enabled)
    }

    private var folderMenu: some View {
        menu(symbol: "folder", text: agent.folder?.lastPathComponent ?? "Folder", context: "Folder") {
            ForEach(agent.recentFolders, id: \.self) { url in Button(url.lastPathComponent) { agent.folder = url } }
            Divider()
            Button("Choose…") { agent.chooseFolder() }
        }.layoutPriority(1)
    }

    private var accountMenu: some View {
        let chosen = usage.accounts.first { $0.id == agent.accountID }
        return menu(symbol: "sparkle", text: chosen.map { usage.name($0).components(separatedBy: "@")[0] } ?? "Auto", context: "Account") {
            Button("Auto, most quota left") { agent.accountID = nil }
            Divider()
            ForEach(usage.accounts.filter { $0.provider != .antigravity }) { account in
                Button("\(account.provider.title)  \(usage.name(account))  \(Int((account.left() ?? 0) * 100))%") { agent.accountID = account.id }
            }
        }
    }

    private var accessMenu: some View {
        menu(symbol: agent.access.symbol, text: agent.access.rawValue, context: "Access", color: agent.access == .full ? Ink.orange : Ink.secondary) {
            ForEach(AgentAccess.allCases) { access in Button(access.detail) { agent.access = access } }
        }
    }

    private func menu<Content: View>(symbol: String, text: String, context: String, color: Color = Ink.secondary, @ViewBuilder content: () -> Content) -> some View {
        Menu(content: content) { ChipLabel(symbol: symbol, text: text, color: color) }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).disabled(agent.isRunning || agent.question != nil).accessibilityLabel("\(context): \(text)")
            .focusEffectDisabled()
    }
}

/// Asks before the first job in a folder. Nothing has started yet.
private struct TrustPrompt: View {
    static let id = Nav.choice + "trust"
    var question: TrustQuestion
    var trust: () -> Void
    var cancel: () -> Void

    static func actions(trust: @escaping () -> Void, cancel: @escaping () -> Void) -> [NavAction] {
        [NavAction(title: "Trust and run", key: nil, run: trust), NavAction(title: "Cancel", key: nil, run: cancel)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(question.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Ink.primary).lineLimit(1).truncationMode(.middle).haze()
                Text(question.reason).font(.system(size: 12)).lineSpacing(1.5).foregroundStyle(Ink.secondary).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .navRow(Self.id, actions: Self.actions(trust: trust, cancel: cancel)).navSection(Self.id)
            HStack(spacing: 6) { choice("Trust and run", fill: 0.16, run: trust); choice("Cancel", fill: 0.07, run: cancel) }
        }
        .padding(.horizontal, 11).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: PanelSurface.radius - 14, style: .continuous).fill(Ink.surface(0.06)))
        .onAppear { AccessibilityNotification.Announcement("\(question.title) \(question.reason)").post() }
    }

    private func choice(_ title: String, fill: Double, run: @escaping () -> Void) -> some View {
        Button(action: run) { ChoiceLabel(title: title, fill: fill) }.buttonStyle(.plain)
            .navRow("\(Self.id):\(title)", primary: run).navSection("\(Self.id):\(title)")
    }

    /// Filled only while the keyboard is on it.
    private struct ChoiceLabel: View {
        var title: String
        var fill: Double
        @Environment(\.navSelected) private var selected
        var body: some View {
            Text(title).font(.system(size: 11.5, weight: .medium)).foregroundStyle(selected ? Ink.inverse : Ink.primary)
                .padding(.horizontal, 11).frame(height: 26)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(selected ? Ink.primary : Ink.surface(fill)))
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }
}

/// The composer's glass, a little lighter while the keyboard has it selected.
private struct Selectable: ViewModifier {
    var radius: CGFloat
    @Environment(\.navSelected) private var selected
    func body(content: Content) -> some View {
        content.glass(radius, fill: selected ? 0.09 : 0.06).animation(.easeOut(duration: 0.12), value: selected)
    }
}

/// A small grid of light that shows the kind of work going on, a relative of the activity map below it.
struct WorkGlyph: View {
    var status: String
    var live: Bool
    var size: CGFloat = 15
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let pattern = WorkPattern(status: status)
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !live || still)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, canvas in
                let dot = canvas.width * 0.24, step = (canvas.width - dot) / 2
                for index in 0..<9 {
                    let light = still ? 0.6 : pattern.light(dot: index, time: time)
                    let path = Path(roundedRect: CGRect(x: CGFloat(index % 3) * step, y: CGFloat(index / 3) * step, width: dot, height: dot), cornerRadius: dot / 3)
                    context.fill(path, with: .color(Ink.trace(0.14)))
                    context.fill(path, with: .color(Ink.violet.opacity(light)))
                }
            }
        }
        .frame(width: size, height: size).accessibilityHidden(true)
    }
}

/// Status text with a band of light passing over it. A new status pushes the old one out of focus.
private struct WorkingText: View {
    var text: String
    var live: Bool
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        ZStack(alignment: .leading) {
            Text(text).lineLimit(1).truncationMode(.middle)
                .foregroundStyle(still ? AnyShapeStyle(Ink.primary) : AnyShapeStyle(Ink.tertiary))
                .overlay { if !still { sweep.mask(alignment: .leading) { Text(text).lineLimit(1).truncationMode(.middle) } } }
                .id(text)
                .transition(still ? .opacity : .asymmetric(insertion: .modifier(active: Focus(y: 9, blur: 4, opacity: 0), identity: Focus()),
                                                           removal: .modifier(active: Focus(y: -9, blur: 4, opacity: 0), identity: Focus())))
        }
        .font(.system(size: 12.5, weight: .medium))
        .animation(.easeOut(duration: 0.22), value: text)
    }

    private var sweep: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !live)) { timeline in
            let phase = (timeline.date.timeIntervalSinceReferenceDate / 1.9).truncatingRemainder(dividingBy: 1)
            GeometryReader { proxy in
                let band = max(60, proxy.size.width * 0.5)
                LinearGradient(colors: [Ink.shine.opacity(0), Ink.shine, Ink.shine.opacity(0)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: band).offset(x: -band + (proxy.size.width + band * 2) * phase)
            }
        }
    }

    private struct Focus: ViewModifier {
        var y: CGFloat = 0, blur: CGFloat = 0, opacity: Double = 1
        func body(content: Content) -> some View { content.offset(y: y).blur(radius: blur).opacity(opacity) }
    }
}
