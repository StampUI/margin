import AppKit
import EventKit
import MarginCore
import ServiceManagement
import SwiftUI
import UserNotifications

/// True inside Margin.app. A bare `swift build` binary has no bundle, and asking macOS for notifications or calendars there crashes.
let isBundled = Bundle.main.bundleIdentifier != nil

/// What Margin may ask macOS for. Everything is optional.
enum Permission: String, CaseIterable, Identifiable {
    case clock, calendar, notifications, reminders
    enum State { case unasked, granted, denied }

    var id: String { rawValue }
    var title: String {
        switch self {
        case .clock: "Accessibility"
        case .calendar: "Calendar"
        case .reminders: "Reminders"
        case .notifications: "Notifications"
        }
    }
    var reason: String {
        switch self {
        case .clock: "For the clock click and parking text"
        case .calendar: "Today's meetings"
        case .reminders: "Only needed for iPhone sync"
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
    fileprivate var pane: String {
        switch self {
        case .clock: Access.pane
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
            guard isBundled else { return .unasked }
            switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
            case .notDetermined: return .unasked
            case .denied: return .denied
            default: return .granted
            }
        }
    }

    private static func state(_ status: EKAuthorizationStatus) -> State { status == .fullAccess ? .granted : status == .notDetermined ? .unasked : .denied }

    /// Asks for this one thing only. After a "no", macOS never asks again, so this opens its switch instead.
    @MainActor
    func ask(_ store: EKEventStore) async {
        guard isBundled, !isDemo else { return }
        let state = await state()
        guard state != .granted else { return }
        if self == .clock { return Access.ask() }
        guard state == .unasked else { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:" + pane)!); return }
        switch self {
        case .calendar: _ = try? await store.requestFullAccessToEvents()
        case .reminders: _ = try? await store.requestFullAccessToReminders()
        case .notifications: _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        case .clock: break
        }
    }
}

/// Accessibility, which the clock click and parking text need.
@MainActor
enum Access {
    nonisolated static let pane = "com.apple.preference.security?Privacy_Accessibility"

    /// One thing at a time: the system's question the first time, which also puts Margin in the list, and only its switch after that.
    static func ask() {
        guard !ClockTrigger.isTrusted else { return }
        if appDefaults.bool(forKey: "accessibilityPrompted") {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:" + pane)!)
        } else {
            appDefaults.set(true, forKey: "accessibilityPrompted")
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        }
        // Lets the clock watch for the switch while the question is open.
        NotificationCenter.default.post(name: Notification.Name("MarginTrustAsked"), object: nil)
    }
}

/// Open at login, without a beep when macOS says no.
@MainActor
enum LoginItem {
    static var status: SMAppService.Status { isBundled ? SMAppService.mainApp.status : .notFound }
    /// On, or asked for and waiting for the user in System Settings.
    static var requested: Bool { status == .enabled || status == .requiresApproval }

    static func set(_ on: Bool) {
        guard isBundled, !isDemo, on != requested else { return }
        do { on ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() } catch {}
    }
}

/// "⌥⇧Space" as people say it: "Option Shift Space".
func spoken(_ shortcut: String) -> String {
    let names: [Character: String] = ["⌃": "Control", "⌥": "Option", "⇧": "Shift", "⌘": "Command"]
    var words: [String] = [], rest = ""
    for character in shortcut { if let name = names[character] { words.append(name) } else { rest.append(character) } }
    return (words + [rest]).filter { !$0.isEmpty }.joined(separator: " ")
}

/// The first window: what clicking the clock now does, the two shortcuts, and permissions that are each optional.
struct WelcomeView: View {
    let model: AppModel
    let done: () -> Void
    @ObservedObject private var preferences = Preferences.shared
    @State private var states: [Permission: Permission.State] = [:]
    @State private var asking: Permission?
    @State private var openAtLogin = true
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    /// Notifications cannot be asked for outside the app bundle, so that row only shows where it can work.
    private var permissions: [Permission] { Permission.allCases.filter { $0 != .notifications || isBundled || isDemo } }

    var body: some View {
        VStack(spacing: 0) {
            Text("Your day, behind the clock").font(.system(size: 19, weight: .semibold)).tracking(-0.4)
            ClockDrawing().padding(.top, 18)
            VStack(alignment: .leading, spacing: 11) {
                if preferences.openOnClick {
                    line(Image(systemName: "cursorarrow.click").font(.system(size: 12, weight: .medium)),
                         "Click the clock to open Margin.", "Shift click still opens Notification Center.")
                }
                if preferences.shortcut != .none {
                    line(KeyGlyph(text: preferences.shortcut.rawValue), "\(spoken(preferences.shortcut.rawValue)) opens it from anywhere.")
                }
                if preferences.parkShortcut != .none {
                    line(KeyGlyph(text: preferences.parkShortcut.rawValue), "\(spoken(preferences.parkShortcut.rawValue)) parks what you are typing.")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 20)

            Text("Optional").font(.system(size: 11, weight: .medium)).foregroundStyle(Ink.tertiary)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 14).padding(.top, 22).padding(.bottom, 6)
            VStack(spacing: 0) {
                ForEach(permissions, content: row)
                HStack(spacing: 12) {
                    Image(systemName: "power").font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.secondary).frame(width: 22)
                    Text("Open at login").font(.system(size: 13, weight: .medium))
                    Spacer()
                    Toggle("Open at login", isOn: $openAtLogin).labelsHidden().toggleStyle(.switch).controlSize(.mini)
                }.padding(.horizontal, 14).frame(height: 44)
            }
            .glass(14)

            Button(action: start) {
                Text("Start").font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Ink.inverse)
                    .frame(maxWidth: .infinity).frame(height: 36).background(Capsule().fill(Ink.primary)).contentShape(Capsule())
            }.buttonStyle(.plain).keyboardShortcut(.defaultAction).padding(.top, 18)
        }
        .foregroundStyle(Ink.primary)
        .padding(.horizontal, 26).padding(.top, 30).padding(.bottom, 22).frame(width: 400)
        .background { Atmosphere(hour: 11, strength: 0.9).ignoresSafeArea() }
        .task { openAtLogin = isDemo || LoginItem.status == .notRegistered || LoginItem.requested; await read() }
        .onReceive(tick) { _ in Task { await read() } }
    }

    private func line(_ glyph: some View, _ text: String, _ aside: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            glyph.foregroundStyle(Ink.secondary).frame(width: 46, alignment: .center)
            (Text(text).foregroundStyle(Ink.primary) + Text(aside.map { " " + $0 } ?? "").foregroundStyle(Ink.tertiary))
                .font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func row(_ permission: Permission) -> some View {
        let state = states[permission] ?? .unasked
        return HStack(spacing: 12) {
            Image(systemName: permission.symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(Ink.secondary).frame(width: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(permission.title).font(.system(size: 13, weight: .medium))
                Text(permission.reason).font(.system(size: 11)).foregroundStyle(Ink.tertiary)
            }
            Spacer()
            ZStack {
                if state == .granted {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Ink.green)
                        .transition(.scale(scale: 0.6).combined(with: .opacity)).accessibilityLabel("Allowed")
                } else if asking == permission {
                    ProgressView().controlSize(.mini)
                } else {
                    Button("Allow") { allow(permission) }.buttonStyle(.plain)
                        .font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Ink.primary)
                        .padding(.horizontal, 11).frame(height: 22).background(Capsule().fill(Ink.surface(0.1))).contentShape(Capsule())
                        .accessibilityLabel("Allow \(permission.title)")
                }
            }.frame(minWidth: 52, alignment: .trailing)
        }
        .padding(.horizontal, 14).frame(height: 44).accessibilityElement(children: .combine)
    }

    private func allow(_ permission: Permission) {
        asking = permission
        Task {
            await permission.ask(model.calendar.store)
            if permission == .calendar || permission == .reminders { model.calendar.reload() }
            await read()
            asking = nil
        }
    }

    private func start() {
        LoginItem.set(openAtLogin)
        done()
    }

    private func read() async {
        guard !isDemo else { states = [.calendar: .granted, .reminders: .granted]; return }
        var next: [Permission: Permission.State] = [:]
        for permission in Permission.allCases { next[permission] = await permission.state() }
        if next != states { withAnimation(.snappy(duration: 0.25)) { states = next } }
    }
}

/// A shortcut as a small key, no outline.
private struct KeyGlyph: View {
    var text: String
    var body: some View {
        Text(text.replacingOccurrences(of: "Space", with: "␣"))
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .padding(.horizontal, 6).frame(height: 19)
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Ink.surface(0.1)))
            .fixedSize()
    }
}

/// The menu bar, its clock, and Margin sliding out below it. Shapes only.
private struct ClockDrawing: View {
    @State private var open = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .trailing, spacing: 7) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Ink.trace(0.45)).frame(width: 11, height: 11)
                ForEach([24.0, 18, 28], id: \.self) { width in Capsule().fill(Ink.trace(0.22)).frame(width: width, height: 5) }
                Spacer()
                ForEach([12.0, 10, 16], id: \.self) { width in RoundedRectangle(cornerRadius: 2, style: .continuous).fill(Ink.trace(0.35)).frame(width: width, height: 8) }
                Text(clock).font(.system(size: 11, weight: .medium)).monospacedDigit().lineLimit(1).fixedSize()
                    .padding(.horizontal, 7).frame(height: 18)
                    .background(Capsule().fill(Ink.surface(open ? 0.16 : 0.06)))
                    .overlay(alignment: .bottom) {
                        Image(systemName: "cursorarrow").font(.system(size: 13, weight: .regular)).foregroundStyle(Ink.primary)
                            .shadow(color: .black.opacity(0.3), radius: 1.5, y: 1).offset(x: 6, y: 12)
                    }
            }
            .padding(.horizontal, 10).frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Ink.surface(0.05)))
            MiniPanel()
                .frame(width: 150)
                .padding(.trailing, 4)
                .opacity(open ? 1 : 0)
                .offset(y: open ? 0 : -12)
                .scaleEffect(open ? 1 : 0.96, anchor: .topTrailing)
        }
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { open = true; return }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.86).delay(0.35)) { open = true }
        }
    }

    private var clock: String {
        let now = isDemo ? Demo.now : Date()
        return now.formatted(.dateTime.weekday(.abbreviated)) + "  " + now.formatted(date: .omitted, time: .shortened)
    }
}

/// A sketch of the panel: two tasks, a meeting and a waiting agent.
private struct MiniPanel: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Capsule().fill(Ink.trace(0.55)).frame(width: 58, height: 6).padding(.bottom, 2)
            item(Circle().fill(Ink.green).overlay(Image(systemName: "checkmark").font(.system(size: 5.5, weight: .heavy)).foregroundStyle(Ink.inverse)), 62)
            item(Circle().strokeBorder(Ink.trace(0.45), lineWidth: 1.2), 84)
            item(RoundedRectangle(cornerRadius: 2.5, style: .continuous).fill(Ink.violet), 70)
            item(Circle().fill(Ink.orange), 52)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Ink.surface(0.1)).shadow(color: .black.opacity(0.28), radius: 14, y: 7))
    }

    private func item(_ mark: some View, _ width: CGFloat) -> some View {
        HStack(spacing: 7) {
            mark.frame(width: 10, height: 10)
            Capsule().fill(Ink.trace(0.3)).frame(width: width, height: 5)
        }
    }
}
