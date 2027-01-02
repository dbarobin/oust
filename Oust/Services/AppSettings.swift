import AppKit
import Observation

enum AppAppearance: String, CaseIterable {
    case system, light, dark

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

@MainActor @Observable
final class AppSettings {
    @ObservationIgnored private let defaults: UserDefaults

    var appearance: AppAppearance { didSet { defaults.set(appearance.rawValue, forKey: "appearance") } }
    var checksForUpdates: Bool { didSet { defaults.set(checksForUpdates, forKey: "checksForUpdates") } }
    var protectsAppleApps: Bool { didSet { defaults.set(protectsAppleApps, forKey: "protectsAppleApps") } }
    var playsEffects: Bool { didSet { defaults.set(playsEffects, forKey: "playsEffects") } }
    var lastUpdateCheck: Date? { didSet { defaults.set(lastUpdateCheck, forKey: "lastUpdateCheck") } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: ["checksForUpdates": true, "protectsAppleApps": true, "playsEffects": true])
        appearance = defaults.string(forKey: "appearance").flatMap(AppAppearance.init) ?? .system
        checksForUpdates = defaults.bool(forKey: "checksForUpdates")
        protectsAppleApps = defaults.bool(forKey: "protectsAppleApps")
        playsEffects = defaults.bool(forKey: "playsEffects")
        lastUpdateCheck = defaults.object(forKey: "lastUpdateCheck") as? Date
    }
}

enum Links {
    static let repository = URL(string: "https://github.com/dbarobin/oust")!
    static let issues = URL(string: "https://github.com/dbarobin/oust/issues")!
    static let latestRelease = URL(string: "https://api.github.com/repos/dbarobin/oust/releases/latest")!
    static let sponsors = URL(string: "https://github.com/sponsors/dbarobin")!
    static let donation = URL(string: "https://ko-fi.com/robinwen")!
    /// Privacy & Security > App Management
    static let appManagement = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles")!
    /// Privacy & Security > Full Disk Access. macOS 27.3 only scrolls to its row, and no other link does better.
    static let fullDiskAccess = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!
    static let upgradeCommand = "brew upgrade --cask oust"
}
