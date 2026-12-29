import Foundation

/// Decides whether a file name belongs to an app. Names are compared as a whole, never as a part of
/// one another: "Notion" must not find "Notion Calendar", and "Go" must not find "Google".
struct NameMatcher: Sendable {
    /// The identifiers of the app and of the helpers and extensions inside its bundle.
    let identifiers: Set<String>
    let groups: Set<String>
    let team: String?
    /// In the form `normalize` gives them.
    let names: Set<String>
    let vendor: String?
    /// Identifiers of all other installed apps.
    let others: Set<String>

    init(app: AppInfo, embedded: Set<String> = [], groups: Set<String> = [], team: String? = nil, others: Set<String> = []) {
        let main = app.bundleID?.lowercased()
        let others = Set(others.map { $0.lowercased() }).subtracting([main].compactMap { $0 })
        // Frameworks such as Sparkle bring helpers that many apps contain, so a helper must come from the developer of the app.
        let family = main.map { app.vendor == nil ? $0 + "." : $0.split(separator: ".").prefix(2).joined(separator: ".") + "." }
        let helpers = embedded.map { $0.lowercased() }.filter { id in !others.contains(id) && family.map { id.hasPrefix($0) } ?? false }
        identifiers = Set([main].compactMap { $0 } + helpers).filter { $0.contains(".") }
        self.others = others
        self.groups = Set(groups.map { $0.lowercased() })
        self.team = team?.lowercased()
        vendor = app.vendor
        names = app.isWebApp ? [] : Set(app.aliases.map(Self.normalize)).filter { $0.count >= 2 && !Self.isReserved($0) }
    }

    // MARK: Identifiers

    func matchesIdentifier(_ fileName: String) -> Bool {
        let name = Self.stem(fileName)
        return isOwn(name) || Self.withoutGroupPrefix(name, team: team).map(isOwn) == true
    }

    func matchesGroup(_ fileName: String) -> Bool { groups.contains(fileName.lowercased()) }

    private func isOwn(_ name: String) -> Bool {
        if identifiers.contains(name) { return true }
        // com.acme.app.helper belongs to com.acme.app, unless another installed app has a better claim.
        // An identifier with two parts, such as com.acme, is too short to stand for everything below it.
        guard let own = identifiers.filter({ $0.split(separator: ".").count >= 3 && name.hasPrefix($0 + ".") }).max(by: { $0.count < $1.count }) else { return false }
        return !others.contains { $0.count > own.count && (name == $0 || name.hasPrefix($0 + ".")) }
    }

    /// The file name without the endings macOS adds to an identifier.
    static func stem(_ fileName: String) -> String {
        var name = fileName.lowercased()
        for ending in [".lockfile", ".plist", ".savedstate", ".binarycookies", ".binarycookies_tmp_file"] where name.hasSuffix(ending) {
            name.removeLast(ending.count)
        }
        // ByHost preferences end in the identifier of the Mac.
        if let dot = name.lastIndex(of: "."), UUID(uuidString: String(name[name.index(after: dot)...])) != nil { name = String(name[..<dot]) }
        return name
    }

    /// com.acme.app in group.com.acme.app or TEAMID1234.com.acme.app; `nil` without such a prefix.
    private static func withoutGroupPrefix(_ name: String, team: String?) -> String? {
        var rest = name[...]
        if let team, rest.hasPrefix(team + ".") { rest = rest.dropFirst(team.count + 1) }
        for word in ["group.", "groups."] where rest.hasPrefix(word) { rest = rest.dropFirst(word.count) }
        return rest.count == name.count ? nil : String(rest)
    }

    // MARK: Names

    func matchesName(_ fileName: String) -> Bool { names.contains(Self.normalize(fileName)) }

    /// Whether a folder may be that of the developer, like "Google" or "BraveSoftware". It is only looked into.
    func isVendorFolder(_ fileName: String) -> Bool {
        guard let vendor else { return false }
        let name = Self.normalize(fileName)
        return name == vendor || (vendor.count >= 4 && name.hasPrefix(vendor))
    }

    /// Whether it is named exactly like the developer, and so may hold files of several apps.
    func isNamedLikeVendor(_ fileName: String) -> Bool { Self.normalize(fileName) == vendor }

    /// In the folder of the developer, "Chrome" is enough for Google Chrome.
    func matchesNameInVendorFolder(_ fileName: String) -> Bool {
        if matchesName(fileName) { return true }
        guard let vendor else { return false }
        let name = Self.normalize(fileName)
        return name.count >= 3 && names.contains(vendor + name)
    }

    static func normalize(_ name: String) -> String {
        name.lowercased().filter { !" -_".contains($0) }
    }

    /// Folders of macOS, of developers with many products and of common tools. Never matched by name.
    static func isReserved(_ name: String) -> Bool { reserved.contains(normalize(name)) }

    private static let reserved = Set([
        "adobe", "amazon", "apple", "google", "jetbrains", "microsoft", "mozilla", "oracle", "tencent",
        "app", "apps", "application", "applications", "app store", "launcher", "helper", "agent", "updater", "update", "electron", "java", "python", "node",
        "cache", "caches", "cookies", "containers", "group containers", "data", "database", "default", "documents", "common", "shared", "support",
        "library", "logs", "log", "preferences", "scripts", "settings", "system", "temp", "tmp", "user", "users", "webkit", "homebrew",
        "addressbook", "animoji", "automator", "byhost", "callhistorydb", "callhistorytransactions", "clouddocs", "crashreporter", "diagnosticreports",
        "dock", "facetime", "finder", "icloud", "knowledge", "mobilesync", "networkserviceproxy", "syncservices", "tcc", "geoservices", "familycircle",
        "applemediaservices", "passkit", "gamekit", "coresimulator", "identityservicesd",
    ].map(normalize))
}
