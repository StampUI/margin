import AppKit
import Sparkle

/// New versions, through Sparkle. Once a day it reads one small file on GitHub, and nothing about the user is sent.
///
/// Only a release has a feed (see scripts/build-app.sh). A copy built from source never checks and is never replaced.
@MainActor
final class Updates: NSObject, ObservableObject {
    static let shared = Updates()
    /// A newer version that waits for the user. The panel says so in one line, no window opens on its own.
    @Published private(set) var ready: String?
    private var controller: SPUStandardUpdaterController?

    var available: Bool { controller != nil }

    var automatic: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? false }
        set { objectWillChange.send(); controller?.updater.automaticallyChecksForUpdates = newValue }
    }

    func start() {
        guard !isDemo, !Env.headless, controller == nil, Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
        objectWillChange.send()
    }

    /// Opens Sparkle's window: what is new, and Install. Also for a version that already waits.
    func check() {
        NSApp.activate(ignoringOtherApps: true)
        controller?.checkForUpdates(nil)
    }

    /// For screenshots.
    func show(demo version: String) { if isDemo { ready = version } }
}

extension Updates: @preconcurrency SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool { false }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        if !handleShowingUpdate { ready = update.displayVersionString }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) { ready = nil }

    func standardUserDriverWillFinishUpdateSession() { ready = nil }
}
