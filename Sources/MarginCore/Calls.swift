import Foundation

/// Apps that people hold calls in. Browsers count, because Meet and most others run there.
public enum CallApps {
    static let prefixes = [
        "us.zoom.", "com.microsoft.teams", "com.apple.FaceTime", "com.apple.avconferenced", "com.tinyspeck.slackmacgap", "com.hnc.Discord",
        "Cisco-Systems.Spark", "com.cisco.webex", "net.whatsapp.WhatsApp", "ru.keepcoder.Telegram", "org.telegram.desktop",
        "com.google.Chrome", "com.apple.Safari", "com.apple.WebKit.GPU", "company.thebrowser.", "org.mozilla.firefox", "com.brave.Browser",
        "com.microsoft.edgemac", "com.operasoftware.Opera", "com.vivaldi.Vivaldi",
    ]

    /// `microphone` holds the bundle identifiers of everything that listens right now. Dictation and recorders do not count.
    public static func inCall(microphone: [String]) -> Bool {
        microphone.contains { id in prefixes.contains { id.lowercased().hasPrefix($0.lowercased()) } }
    }
}
