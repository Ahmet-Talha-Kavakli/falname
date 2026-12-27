import Foundation

/// Reads build-time secrets injected via Config/Secrets.xcconfig → Info.plist.
/// The key is kept out of git (gitignored xcconfig) but still ships in the binary —
/// acceptable for a test/prototype build only. Move behind a proxy before release.
enum Secrets {
    static var geminiAPIKey: String {
        let key = Bundle.main.object(forInfoDictionaryKey: "GEMINI_API_KEY") as? String ?? ""
        return key.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static var hasGeminiKey: Bool {
        let k = geminiAPIKey
        return !k.isEmpty && k != "YOUR_GEMINI_API_KEY_HERE"
    }
}
