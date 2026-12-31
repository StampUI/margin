import Foundation
import MarginCore

/// Folders where the user lets an agent run. The rules are in `Trust`.
@MainActor
final class TrustStore: ObservableObject {
    @Published private(set) var folders: [TrustedFolder] = isDemo ? Demo.trusted : Disk.load([TrustedFolder].self, "trusted-folders.json") ?? []

    /// Reads the folder again each time, away from the main thread: it may be on a slow disk.
    func check(_ folder: URL, once: TrustedFolder?) async -> TrustCheck {
        let folders = folders, home = Env.userHome.path, path = folder.path
        return await Task.detached(priority: .userInitiated) { Trust.check(path, trusted: folders, once: once, home: home) }.value
    }

    /// Returns the answer for this job alone when the folder may not be remembered.
    func accept(_ question: TrustQuestion) -> TrustedFolder? {
        let (next, once) = Trust.accept(question, trusted: folders, home: Env.userHome.path)
        if next != folders { folders = next; save() }
        return once
    }

    func forget(_ path: String) { folders.removeAll { $0.path == path }; save() }

    private func save() { Disk.save(folders, "trusted-folders.json") }
}
