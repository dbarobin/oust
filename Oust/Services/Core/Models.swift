import Foundation

/// An installed application, as far as its bundle describes it.
struct AppInfo: Identifiable, Hashable, Sendable {
    let url: URL
    let bundleID: String?
    /// The name people see, which is that of the file.
    let name: String
    /// Every name the app goes by: file, bundle, display and executable name.
    let aliases: Set<String>
    let version: String?
    /// A website that Chrome or one of its relatives keeps as an app. Its files belong to the browser.
    let isWebApp: Bool

    var id: URL { url }

    init(url: URL, bundleID: String?, name: String, aliases: Set<String> = [], version: String? = nil, isWebApp: Bool = false) {
        self.url = url
        self.bundleID = bundleID
        self.name = name
        self.aliases = aliases.union([name])
        self.version = version
        self.isWebApp = isWebApp
    }

    /// Reads `Contents/Info.plist` itself, because `Bundle` caches what it has read once.
    init?(bundleAt url: URL) {
        guard url.pathExtension.lowercased() == "app" else { return nil }
        // Apps for iPhone and iPad keep the real bundle one level down.
        let candidates = [url.appending(path: "Contents/Info.plist"), url.appending(path: "WrappedBundle/Info.plist")]
        guard let data = candidates.lazy.compactMap({ try? Data(contentsOf: $0) }).first,
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else { return nil }
        let file = url.deletingPathExtension().lastPathComponent
        let names = ["CFBundleName", "CFBundleDisplayName", "CFBundleExecutable"].compactMap { info[$0] as? String }
        self.init(url: DataVolume.visible(url.standardizedFileURL).standardizedFileURL,
                  bundleID: (info["CFBundleIdentifier"] as? String).flatMap { $0.isEmpty ? nil : $0 },
                  name: file,
                  aliases: Set(names.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }),
                  version: (info["CFBundleShortVersionString"] ?? info["CFBundleVersion"]) as? String,
                  isWebApp: info["CrAppModeShortcutID"] != nil)
    }

    var isApple: Bool { bundleID?.lowercased().hasPrefix("com.apple.") == true }

    /// "google" in com.google.Chrome.
    var vendor: String? {
        guard let parts = bundleID?.lowercased().split(separator: "."), parts.count >= 3 else { return nil }
        let vendor = String(parts[1])
        return vendor.count >= 3 && !Self.sharedHosts.contains(vendor) ? vendor : nil
    }

    /// Second parts of bundle identifiers that say nothing about the developer.
    private static let sharedHosts: Set = ["apple", "github", "gitlab", "electron", "app", "apps", "mac", "macos", "www"]
}

/// macOS keeps /Applications, /Users and more on a second volume, and shows them at the top of the disk.
/// So /System/Volumes/Data/Applications/A.app and /Applications/A.app are the same app.
enum DataVolume {
    private static let mount = "/System/Volumes/Data/"

    /// The path without the mount point, or `nil` if it is not on the data volume.
    static func shortened(_ path: String) -> String? {
        path.hasPrefix(mount) ? "/" + path.dropFirst(mount.count) : nil
    }

    /// The path people know, as long as it leads to the same file.
    static func visible(_ url: URL) -> URL {
        guard let short = shortened(url.path), let file = identity(url.path), file == identity(short) else { return url }
        return URL(filePath: short)
    }

    private static func identity(_ path: String) -> [UInt64]? {
        var info = stat()
        return lstat(path, &info) == 0 ? [UInt64(bitPattern: Int64(info.st_dev)), info.st_ino] : nil
    }
}

/// Where a file belongs; also the four parts of the size bar.
enum FileCategory: String, CaseIterable, Sendable { case app, data, caches, settings }

/// The folders that are searched.
enum Location: String, CaseIterable, Sendable {
    case application
    case applicationSupport, sharedApplicationSupport
    case containers, groupContainers
    case caches, httpStorages, webKit, cookies, logs
    case preferences, preferencesByHost, savedState, applicationScripts, launchAgents

    var category: FileCategory {
        switch self {
        case .application: .app
        case .applicationSupport, .sharedApplicationSupport, .containers, .groupContainers: .data
        case .caches, .httpStorages, .webKit, .cookies, .logs: .caches
        case .preferences, .preferencesByHost, .savedState, .applicationScripts, .launchAgents: .settings
        }
    }

    /// The folder relative to the home folder, or to the disk for the shared one.
    var path: String? {
        switch self {
        case .application: nil
        case .applicationSupport, .sharedApplicationSupport: "Library/Application Support"
        case .containers: "Library/Containers"
        case .groupContainers: "Library/Group Containers"
        case .caches: "Library/Caches"
        case .httpStorages: "Library/HTTPStorages"
        case .webKit: "Library/WebKit"
        case .cookies: "Library/Cookies"
        case .logs: "Library/Logs"
        case .preferences: "Library/Preferences"
        case .preferencesByHost: "Library/Preferences/ByHost"
        case .savedState: "Library/Saved Application State"
        case .applicationScripts: "Library/Application Scripts"
        case .launchAgents: "Library/LaunchAgents"
        }
    }

    /// macOS guards these folders separately: permission to manage apps does not cover them.
    var needsFullDiskAccess: Bool { self == .containers || self == .groupContainers }

    /// Only here do apps name their files after themselves instead of their identifier.
    var allowsNames: Bool {
        switch self {
        case .applicationSupport, .sharedApplicationSupport, .caches, .logs: true
        default: false
        }
    }
}

/// The two folders everything is relative to. Tests use temporary ones.
struct Roots: Sendable {
    var home: URL
    var disk: URL

    static let system = Roots(home: FileManager.default.homeDirectoryForCurrentUser, disk: URL(filePath: "/"))

    func url(_ location: Location) -> URL? {
        guard let path = location.path else { return nil }
        return (location == .sharedApplicationSupport ? disk : home).appending(path: path, directoryHint: .isDirectory)
    }

    var applicationFolders: [URL] {
        [disk.appending(path: "Applications", directoryHint: .isDirectory), home.appending(path: "Applications", directoryHint: .isDirectory)]
    }
}

struct FoundFile: Identifiable, Hashable, Sendable {
    /// Why the file is thought to belong to the app.
    enum Reason: Hashable, Sendable {
        case application, identifier, launchAgent, name
        /// It belongs to this app, but another one that stays installed uses it too.
        case shared(with: String)
    }

    let url: URL
    let location: Location
    let reason: Reason
    /// `nil` when macOS does not let Oust look inside.
    var size: Int64?
    /// Set by `ResidualScanner`; the user has the last word.
    let isSuggested: Bool

    var id: URL { url }
}

/// An app with everything that belongs to it.
struct Target: Identifiable, Hashable, Sendable {
    let app: AppInfo
    var files: [FoundFile]
    var id: URL { app.url }
}
