import MarginCore
import SwiftUI

/// Agents that stopped to ask something, in any app. Takes no space when nobody waits.
struct WaitingView: View {
    @ObservedObject var store: SessionStore
    var live = true
    var body: some View {
        if !store.waiting.isEmpty {
            TimelineView(PanelClock(live: live)) { _ in
                VStack(spacing: 0) { ForEach(store.waiting) { row($0) } }
            }
            .glass(12).transition(.opacity)
            .navSection("waiting")
        }
    }

    private func row(_ item: SessionStore.Item) -> some View {
        let minutes = Date().timeIntervalSince(item.since), key = "agent:\(item.session.folder)"
        let name = item.session.name
        return HStack(spacing: 7) {
            AppIcon(id: item.app)
            Text(name).font(.system(size: 13, weight: .medium)).lineLimit(1).truncationMode(.middle).layoutPriority(1)
            Text(item.session.reason).font(.system(size: 12.5)).foregroundStyle(Ink.tertiary).lineLimit(1)
            Spacer(minLength: 6)
            Text(minutes < 60 ? "now" : Format.duration(minutes)).font(.system(size: 11)).monospacedDigit().foregroundStyle(Ink.orange)
        }
        .padding(.leading, 7).padding(.trailing, 10).frame(height: 38).hoverRow()
        .onTapGesture { store.open(item) }
        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(name) is waiting for you, \(item.session.reason), \(minutes < 60 ? "just now" : "for " + Spoken.minutes(minutes))")
        .veiledRow(key)
        .navRow("waiting:\(item.id)", primary: peekOr(key, in: nil) { store.open(item) },
                actions: [NavAction(title: "Go to \(name)", key: nil) { store.open(item) }, veilAction(key)])
    }
}

/// What waits for the user, close together. Takes no room when nothing does.
struct SetAside: View {
    let model: AppModel
    @ObservedObject var sessions: SessionStore
    @ObservedObject var drafts: DraftStore
    var live = true
    var body: some View {
        if !sessions.waiting.isEmpty || !drafts.drafts.isEmpty {
            VStack(spacing: 6) { WaitingView(store: sessions, live: live); DraftsView(model: model, store: drafts, live: live) }
        }
    }
}

/// Text that was put away in the middle of typing. A click puts it back where the cursor is.
struct DraftsView: View {
    let model: AppModel
    @ObservedObject var store: DraftStore
    var live = true
    var body: some View {
        if !store.drafts.isEmpty {
            TimelineView(PanelClock(live: live)) { _ in
                VStack(spacing: 0) { ForEach(store.drafts.prefix(4)) { row($0) } }
            }
            .glass(12).transition(.opacity)
            .navSection("drafts")
        }
    }

    private func row(_ draft: Draft) -> some View {
        let key = "park:\(draft.id)"
        let putBack = { model.close(); store.putBack(draft.id, after: 0.35) }
        return DraftRow(draft: draft, model: model, store: store, putBack: putBack)
            .navRow("draft:\(draft.id)", primary: peekOr(key, in: nil, putBack), actions: [
                NavAction(title: "Put back", key: nil, run: putBack),
                NavAction(title: "Copy", key: nil) { store.copy(draft.id) },
                veilAction(key),
                NavAction(title: "Make it a task", key: nil) { if model.tasks.add(draft.title) != nil { store.delete(draft.id) } },
                NavAction(title: "Delete", key: .delete) { Nav.shared.delete(draft, from: store) },
            ])
    }
}

private struct DraftRow: View {
    var draft: Draft
    let model: AppModel
    let store: DraftStore
    var putBack: () -> Void
    @ObservedObject private var privacy = Privacy.shared
    @State private var hovering = false
    @Environment(\.navSelected) private var selected

    var body: some View {
        let used = draft.usedAt != nil, open = hovering || selected
        HStack(spacing: 7) {
            AppIcon(id: draft.app)
            Text(draft.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            Spacer(minLength: 6)
            if open { IconButton(symbol: "xmark", label: "Delete", size: 9) { Nav.shared.delete(draft, from: store) } }
            else { Text(used ? "put back" : "parked").font(.system(size: 11)).foregroundStyle(Ink.tertiary) }
        }
        .padding(.leading, 7).padding(.trailing, open ? 5 : 10).frame(height: 38).opacity(used ? 0.55 : 1).hoverRow()
        .onHover { hovering = $0 }
        .onTapGesture(perform: putBack)
        .contextMenu {
            Button("Put back", action: putBack)
            Button("Copy") { store.copy(draft.id) }
            VeilButton(key: "park:\(draft.id)")
            Button("Make it a task") { if model.tasks.add(draft.title) != nil { store.delete(draft.id) } }
            Divider()
            Button("Delete", role: .destructive) { Nav.shared.delete(draft, from: store) }
        }
        // Blurred, the row must not hand its words to a tooltip either.
        .help(privacy.hides("park:\(draft.id)", in: nil) ? "" : String(draft.text.prefix(600)))
        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
        .accessibilityLabel("Parked text\(appName.map { " from \($0)" } ?? ""): \(draft.title)\(used ? ", put back" : "")")
        .veil("park:\(draft.id)")
    }

    private var appName: String? { draft.app.flatMap { AppIcons.shared[$0]?.name } }
}

private struct AppIcon: View {
    var id: String?
    @ObservedObject private var icons = AppIcons.shared
    var body: some View {
        if let id, let icon = icons[id]?.icon { Image(decorative: icon, scale: 2).resizable().interpolation(.high).frame(width: 20, height: 20) }
        else { ProviderIcon(provider: .claude) }
    }
}
