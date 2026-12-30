import MarginCore
import SwiftUI

/// Agents that stopped to ask something, in any app. Takes no space when nobody waits.
struct WaitingView: View {
    @ObservedObject var store: SessionStore
    var body: some View {
        if !store.waiting.isEmpty {
            TimelineView(.everyMinute) { _ in
                VStack(spacing: 0) { ForEach(store.waiting) { row($0) } }
            }
            .glass(12).transition(.opacity)
        }
    }

    private func row(_ item: SessionStore.Item) -> some View {
        let minutes = Date().timeIntervalSince(item.since)
        return HStack(spacing: 7) {
            AppIcon(id: item.app)
            Text(item.session.name).font(.system(size: 13, weight: .medium)).lineLimit(1).truncationMode(.middle).layoutPriority(1)
            Text(item.session.reason).font(.system(size: 12.5)).foregroundStyle(Ink.tertiary).lineLimit(1)
            Spacer(minLength: 6)
            Text(minutes < 60 ? "now" : Format.duration(minutes)).font(.system(size: 11)).monospacedDigit().foregroundStyle(Ink.orange)
        }
        .padding(.leading, 7).padding(.trailing, 10).frame(height: 38).hoverRow()
        .onTapGesture { store.open(item) }
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton)
        .veiledRow("agent:\(item.session.folder)")
    }
}

/// What waits for the user, close together. Takes no room when nothing does.
struct SetAside: View {
    let model: AppModel
    @ObservedObject var sessions: SessionStore
    @ObservedObject var drafts: DraftStore
    var body: some View {
        if !sessions.waiting.isEmpty || !drafts.drafts.isEmpty {
            VStack(spacing: 6) { WaitingView(store: sessions); DraftsView(model: model, store: drafts) }
        }
    }
}

/// Text that was put away in the middle of typing. A click puts it back where the cursor is.
struct DraftsView: View {
    let model: AppModel
    @ObservedObject var store: DraftStore
    var body: some View {
        if !store.drafts.isEmpty {
            TimelineView(.everyMinute) { _ in
                VStack(spacing: 0) { ForEach(store.drafts.prefix(4)) { DraftRow(draft: $0, model: model, store: store) } }
            }
            .glass(12).transition(.opacity)
        }
    }
}

private struct DraftRow: View {
    var draft: Draft
    let model: AppModel
    let store: DraftStore
    @State private var hovering = false

    var body: some View {
        let used = draft.usedAt != nil
        HStack(spacing: 7) {
            AppIcon(id: draft.app)
            Text(draft.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            Spacer(minLength: 6)
            if hovering { IconButton(symbol: "xmark", label: "Delete", size: 9) { withAnimation(.snappy(duration: 0.2)) { store.delete(draft.id) } } }
            else { Text(used ? "put back" : "parked").font(.system(size: 11)).foregroundStyle(Ink.tertiary) }
        }
        .padding(.leading, 7).padding(.trailing, hovering ? 5 : 10).frame(height: 38).opacity(used ? 0.55 : 1).hoverRow()
        .onHover { hovering = $0 }
        .onTapGesture { model.close(); store.putBack(draft.id, after: 0.35) }
        .contextMenu {
            Button("Put back") { model.close(); store.putBack(draft.id, after: 0.35) }
            Button("Copy") { store.copy(draft.id) }
            VeilButton(key: "park:\(draft.id)")
            Button("Make it a task") { if model.tasks.add(draft.title) != nil { store.delete(draft.id) } }
            Divider()
            Button("Delete", role: .destructive) { store.delete(draft.id) }
        }
        .help(String(draft.text.prefix(600)))
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityLabel("Parked text: \(draft.title)")
        .veil("park:\(draft.id)")
    }
}

private struct AppIcon: View {
    var id: String?
    @ObservedObject private var icons = AppIcons.shared
    var body: some View {
        if let id, let icon = icons[id]?.icon { Image(decorative: icon, scale: 2).resizable().interpolation(.high).frame(width: 20, height: 20) }
        else { ProviderIcon(provider: .claude) }
    }
}
