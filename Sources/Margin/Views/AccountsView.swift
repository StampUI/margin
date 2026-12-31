import AppKit
import MarginCore
import SwiftUI

struct AccountsView: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var agent: AgentRunner
    @State private var expanded: String?
    @State private var showAll = false

    /// Most room first. Spent and signed-out accounts wait behind "more".
    private var ranked: [AccountUsage] {
        store.accounts.enumerated().sorted { (rank($0.element), -$0.offset) > (rank($1.element), -$1.offset) }.map(\.element)
    }
    private func rank(_ account: AccountUsage) -> Double { ((account.left() ?? -1) * 100).rounded() }

    var body: some View {
        TimelineView(.everyMinute) { _ in
            let all = ranked, ready = all.filter { ($0.left() ?? 0) > 0.005 }.prefix(4), rest = all.count - ready.count
            VStack(alignment: .leading, spacing: 1) {
                SectionHeader(section: .accounts) {
                    if store.isRefreshing { ProgressView().controlSize(.mini).scaleEffect(0.7).frame(width: 14, height: 14) }
                    else { IconButton(symbol: "arrow.clockwise", label: "Refresh", size: 10) { store.refresh(ifOlderThan: 0) } }
                }
                if store.accounts.isEmpty {
                    Text(store.isRefreshing ? "Looking for accounts" : "No Claude Code, Codex or Antigravity found").font(.system(size: 12.5)).foregroundStyle(Ink.tertiary).padding(.horizontal, 8).frame(height: 28)
                }
                ForEach(showAll ? all : Array(ready)) { account in row(account).veil("account:\(account.id)", in: .accounts).transition(.opacity) }
                if rest > 0 {
                    Button { withAnimation(.snappy(duration: 0.25)) { showAll.toggle() } } label: {
                        Text(showAll ? "Show less" : "\(rest) more").font(.system(size: 11.5)).foregroundStyle(Ink.tertiary)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 34).frame(height: 24).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    private func row(_ account: AccountUsage) -> some View {
        let left = account.left(), open = expanded == account.id, stale = staleness(account)
        let toggle = { withAnimation(.snappy(duration: 0.22)) { expanded = open ? nil : account.id } }
        var actions = [NavAction(title: "Rename", key: nil) { rename(account) }]
        if account.provider != .antigravity { actions.append(NavAction(title: "Use for agent", key: nil) { agent.accountID = account.id }) }
        return VStack(spacing: 0) {
            HStack(spacing: 7) {
                ProviderIcon(provider: account.provider)
                VStack(alignment: .leading, spacing: 1) {
                    Text(store.name(account)).font(.system(size: 12.5, weight: .medium)).lineLimit(1).truncationMode(.middle)
                        .foregroundStyle(stale == nil ? Ink.primary : Ink.tertiary)
                    Text(detail(account)).font(.system(size: 10.5)).monospacedDigit().foregroundStyle(runsOut(account) == nil || stale != nil ? Ink.tertiary : Ink.orange).lineLimit(1)
                }
                Spacer(minLength: 8)
                TickBar(value: left ?? 0, color: Ink.of(account.provider).opacity(stale == nil ? 1 : 0.5), pace: account.tightest().flatMap { Forecast.pace($0, now: now) })
                    .frame(width: 112, height: 15)
                Text(left.map { "\(Int(($0 * 100).rounded(.down)))%" } ?? "–").font(.system(size: 11.5, weight: .medium)).monospacedDigit()
                    .foregroundStyle((left ?? 0) > 0.1 && stale == nil ? Ink.secondary : Ink.tertiary).frame(width: 34, alignment: .trailing)
            }
            .padding(.horizontal, 7).frame(height: 40).opacity((left ?? 0) > 0.005 ? 1 : 0.6)
            if open {
                VStack(alignment: .leading, spacing: 7) {
                    if !account.plan.isEmpty { Text("\(account.provider.title == account.plan ? "" : account.provider.title + " ")\(account.plan)").foregroundStyle(Ink.secondary) }
                    ForEach(account.windows, id: \.label) { window in
                        HStack(spacing: 8) {
                            Text(window.label).foregroundStyle(Ink.secondary).frame(width: 34, alignment: .leading)
                            Text(window.resetsAt.map { $0 > now ? "resets in \(Format.duration($0.timeIntervalSince(now)))" : "" } ?? "").foregroundStyle(Ink.tertiary)
                            Spacer()
                            TickBar(value: window.left(), color: Ink.of(account.provider).opacity(0.75), pace: Forecast.pace(window, now: now)).frame(width: 104, height: 8)
                            Text("\(Int((window.left() * 100).rounded(.down)))%").foregroundStyle(Ink.tertiary).frame(width: 34, alignment: .trailing)
                        }
                    }
                }
                .font(.system(size: 11)).monospacedDigit().padding(.leading, 34).padding(.trailing, 7).padding(.top, 2).padding(.bottom, 9).transition(.opacity)
            }
        }
        .hoverRow(active: open)
        .onTapGesture(perform: toggle)
        .contextMenu {
            if account.provider != .antigravity { Button("Use for agent") { agent.accountID = account.id } }
            Button("Rename") { rename(account) }
            VeilButton(key: "account:\(account.id)")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(account.provider.title), \(store.name(account)), \(left.map { "\(Int($0 * 100)) percent left" } ?? "no reading"), \(detail(account))\(stale.map { ", read \(Spoken.minutes($0)) ago" } ?? "")")
        .accessibilityAddTraits(.isButton)
        .navRow("account:\(account.id)", primary: toggle, actions: actions)
    }

    /// Seconds since the last reading, when that is more than half an hour: the numbers may be out of date.
    private func staleness(_ account: AccountUsage) -> TimeInterval? {
        guard let read = account.readAt else { return nil }
        let age = now.timeIntervalSince(read)
        return age > 1_800 ? age : nil
    }

    /// The short window's recent readings first; then, for a week or a day, the pace of the window so far.
    private func runsOut(_ account: AccountUsage) -> Date? {
        store.runsOut(account) ?? account.windows.compactMap { Forecast.runsOut($0, now: now) }.min()
    }

    /// The demo clock in demo mode, so its readings line up.
    private var now: Date { isDemo ? Demo.now : Date() }

    private func detail(_ account: AccountUsage) -> String {
        guard let window = account.tightest() else { return account.signedOut == true ? "Sign in again" : "No reading yet" }
        let left = window.left()
        let wait = window.resetsAt.flatMap { $0 > now ? Format.duration($0.timeIntervalSince(now)) : nil }
        if let end = runsOut(account) {
            // A weekly window can run out on another day: say which.
            let time = clock(end)
            return Calendar.current.isDate(end, inSameDayAs: now) ? "Runs out around \(time)" : "Runs out \(end.formatted(.dateTime.weekday(.abbreviated))) \(time)"
        }
        if left > 0.995 { return "Full" }
        if left < 0.005 { return "Back in \(wait ?? "a while")" }
        return "\(window.label)\(wait.map { " resets in \($0)" } ?? " limit")"
    }

    /// Rounded to ten minutes: it is an estimate.
    private func clock(_ date: Date) -> String {
        Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / 600).rounded() * 600).formatted(date: .omitted, time: .shortened)
    }

    private func rename(_ account: AccountUsage) {
        let alert = NSAlert(), field = NSTextField(string: store.name(account))
        alert.messageText = "Name this account"
        field.frame = NSRect(x: 0, y: 0, width: 220, height: 24)
        alert.accessoryView = field
        alert.addButton(withTitle: "Save"); alert.addButton(withTitle: "Cancel"); alert.addButton(withTitle: "Use original")
        alert.window.level = .screenSaver
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        switch alert.runModal() {
        case .alertFirstButtonReturn: store.rename(account.id, field.stringValue)
        case .alertThirdButtonReturn: store.rename(account.id, "")
        default: break
        }
    }
}
