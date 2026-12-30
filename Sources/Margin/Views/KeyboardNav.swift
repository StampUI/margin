import SwiftUI

/// One thing a row can do from the keyboard, besides its main action.
struct NavAction {
    let title: String
    /// Pressed while the row is selected, if the row offers a key for it.
    let key: KeyEquivalent?
    let run: () -> Void
}

extension View {
    /// Makes a row reachable with the arrow keys. Return runs primary. Ctrl Return shows actions; VoiceOver gets them as custom actions.
    ///
    /// `id` must be unique and stable across redraws, for example `"task:\(task.id)"`.
    /// For now this returns the row unchanged; the keyboard work fills it in, so views can already call it.
    func navRow(_ id: String, primary: (() -> Void)? = nil, actions: [NavAction] = []) -> some View { self }
}
