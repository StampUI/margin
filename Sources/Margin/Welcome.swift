import AppKit
import EventKit
import MarginCore
import SwiftUI
import UserNotifications

/// What Margin may ask macOS for. Everything is optional.
enum Permission: String, CaseIterable, Identifiable {
    case calendar, reminders, notifications, clock
    enum State { case unasked, granted, denied }

    var id: String { rawValue }
    var title: String {
        switch self {
        case .clock: "Clock"
        case .calendar: "Calendar"
        case .reminders: "Reminders"
        case .notifications: "Notifications"
        }
    }
    var reason: String {
        switch self {
        case .clock: "Open Margin when you click it"
        case .calendar: "Today's meetings"
        case .reminders: "What is due, and tasks on your iPhone"
        case .notifications: "When an agent finishes"
        }
    }
    var symbol: String {
        switch self {
        case .clock: "cursorarrow.click"
        case .calendar: "calendar"
        case .reminders: "checklist"
        case .notifications: "bell"
        }
    }
    private var pane: String {
        switch self {
        case .clock: "com.apple.preference.security?Privacy_Accessibility"
        case .calendar: "com.apple.preference.security?Privacy_Calendars"
        case .reminders: "com.apple.preference.security?Privacy_Reminders"
        case .notifications: "com.apple.Notifications-Settings.extension"
        }
    }

    func state() async -> State {
        switch self {
        case .clock: return ClockTrigger.isTrusted ? .granted : .unasked
        case .calendar: return Self.state(EKEventStore.authorizationStatus(for: .event))
        case .reminders: return Self.state(EKEventStore.authorizationStatus(for: .reminder))
        case .notifications:
            switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
            case .notDetermined: return .unasked
            case .denied: return .denied
            default: return .granted
            }
        }
    }

    private static func state(_ status: EKAuthorizationStatus) -> State { status == .fullAccess ? .granted : status == .notDetermined ? .unasked : .denied }

    /// Shows the system's question. After a "no", macOS never asks again, so this opens the switch instead.
    @MainActor
    func ask(_ store: EKEventStore) async {
        let state = await state()
        guard state != .granted else { return }
        if self == .clock { return ClockTrigger.askForTrust() }
        guard state == .unasked else { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:" + pane)!); return }
        switch self {
        case .calendar: _ = try? await store.requestFullAccessToEvents()
        case .reminders: _ = try? await store.requestFullAccessToReminders()
        case .notifications: _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        case .clock: break
        }
    }
}

/// The first window. One button asks for everything, one question after another.
struct WelcomeView: View {
    let model: AppModel
    let done: () -> Void
    @ObservedObject private var preferences = Preferences.shared
    @State private var states: [Permission: Permission.State] = [:]
    @State private var asking = false
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var finished: Bool { Permission.allCases.allSatisfy { states[$0] == .granted } }

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 92, height: 92).accessibilityHidden(true)
            Text("Click the clock. See your day.").font(.system(size: 20, weight: .semibold)).tracking(-0.4).padding(.top, 10)
            VStack(spacing: 0) {
                ForEach(Permission.allCases, content: row)
                HStack(spacing: 12) {
                    Image(systemName: "power").font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.secondary).frame(width: 24)
                    Text("Open at login").font(.system(size: 13, weight: .medium))
                    Spacer()
                    Toggle("Open at login", isOn: Binding { preferences.launchAtLogin } set: { preferences.launchAtLogin = $0 }).labelsHidden().toggleStyle(.switch).controlSize(.mini)
                }.padding(.horizontal, 14).frame(height: 48)
            }
            .glass(16).padding(.top, 22)
            Button(action: main) {
                Text(finished ? "Open Margin" : asking ? "Waiting for macOS" : "Allow").font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Ink.inverse)
                    .frame(maxWidth: .infinity).frame(height: 38).background(Capsule().fill(Ink.primary)).contentShape(Capsule())
            }.buttonStyle(.plain).keyboardShortcut(.defaultAction).disabled(asking).opacity(asking ? 0.5 : 1).padding(.top, 18)
            Button("Not now", action: done).buttonStyle(.plain).font(.system(size: 12)).foregroundStyle(Ink.tertiary).padding(.top, 12).opacity(finished ? 0 : 1).disabled(finished)
        }
        .foregroundStyle(Ink.primary)
        .padding(.horizontal, 28).padding(.top, 34).padding(.bottom, 20).frame(width: 380)
        .background { Atmosphere(hour: 11, strength: 0.9).ignoresSafeArea() }
        .task { await read() }
        .onReceive(tick) { _ in Task { await read() } }
    }

    private func row(_ permission: Permission) -> some View {
        let state = states[permission] ?? .unasked
        return HStack(spacing: 12) {
            Image(systemName: permission.symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(Ink.secondary).frame(width: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(permission.title).font(.system(size: 13, weight: .medium))
                Text(permission.reason).font(.system(size: 11)).foregroundStyle(Ink.tertiary)
            }
            Spacer()
            if state == .granted { Image(systemName: "checkmark.circle.fill").font(.system(size: 16)).foregroundStyle(Ink.green).transition(.scale.combined(with: .opacity)).accessibilityLabel("Allowed") }
            else if state == .denied || permission == .clock {
                Button("Settings") { Task { await permission.ask(model.calendar.store) } }.buttonStyle(.plain).font(.system(size: 11.5, weight: .medium)).foregroundStyle(Ink.secondary)
            }
        }
        .padding(.horizontal, 14).frame(height: 48).accessibilityElement(children: .combine)
    }

    private func main() {
        if finished { return done() }
        asking = true
        Task {
            // The clock comes last: it leaves the app for System Settings.
            for permission in Permission.allCases where await permission.state() != .granted {
                await permission.ask(model.calendar.store)
                await read()
            }
            model.calendar.reload()
            asking = false
        }
    }

    private func read() async {
        guard !isDemo else { states = [.calendar: .granted, .reminders: .granted]; return }
        var next: [Permission: Permission.State] = [:]
        for permission in Permission.allCases { next[permission] = await permission.state() }
        if next != states { withAnimation(.snappy(duration: 0.3)) { states = next } }
    }
}
