import Foundation
import Observation

enum AppLanguage: String, CaseIterable {
    case system, english = "en", chinese = "zh-Hans"
}

/// The language of the texts. Views that call `tr` are drawn again when it changes.
@MainActor @Observable
final class LocalizationManager {
    static let shared = LocalizationManager()

    var language: AppLanguage {
        didSet {
            guard language != oldValue else { return }
            defaults.set(language.rawValue, forKey: "language")
            // What macOS draws itself, such as the open panel, follows at the next launch.
            if language == .system { defaults.removeObject(forKey: "AppleLanguages") } else { defaults.set([language.rawValue], forKey: "AppleLanguages") }
            bundle = Self.bundle(resolved)
        }
    }
    private var bundle: Bundle
    @ObservationIgnored private let defaults = UserDefaults.standard

    private init() {
        let language = defaults.string(forKey: "language").flatMap(AppLanguage.init) ?? .system
        self.language = language
        bundle = Self.bundle(Self.resolve(language))
    }

    var resolved: String { Self.resolve(language) }
    var locale: Locale { Locale(identifier: resolved) }

    func string(_ key: String) -> String { bundle.localizedString(forKey: key, value: key, table: nil) }

    private static func resolve(_ language: AppLanguage) -> String {
        guard language == .system else { return language.rawValue }
        // The app's own setting would hide what the system is set to.
        let global = UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)
        let preferred = global?["AppleLanguages"] as? [String] ?? Locale.preferredLanguages
        return Bundle.preferredLocalizations(from: ["en", "zh-Hans"], forPreferences: preferred).first ?? "en"
    }

    private static func bundle(_ language: String) -> Bundle {
        Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)) ?? .main
    }
}

@MainActor
func tr(_ key: String, _ arguments: CVarArg...) -> String {
    let manager = LocalizationManager.shared
    let text = manager.string(key)
    return arguments.isEmpty ? text : String(format: text, locale: manager.locale, arguments: arguments)
}

@MainActor
enum Format {
    static func size(_ bytes: Int64?) -> String {
        guard let bytes else { return "—" }
        return bytes.formatted(.byteCount(style: .file, spellsOutZero: false).locale(LocalizationManager.shared.locale))
    }

    static func lastUsed(_ date: Date?) -> String {
        guard let date else { return tr("list.neverUsed") }
        if date.timeIntervalSinceNow > -86400, Calendar.current.isDateInToday(date) { return tr("list.usedToday") }
        return tr("list.used", date.formatted(.relative(presentation: .named).locale(LocalizationManager.shared.locale)))
    }

    /// ~/Library/Caches instead of the full path of the folder.
    static func folder(of url: URL) -> String { (url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath }
}
