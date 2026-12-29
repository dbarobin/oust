import Foundation
import Security

/// Finds what an app has left in the Library folders. It lists folders and compares names, and never
/// builds a path from what an app says about itself.
struct ResidualScanner: Sendable {
    var roots = Roots.system

    /// - Parameters:
    ///   - installed: all apps on this Mac, to leave alone what belongs to them.
    ///   - removing: the apps that go at the same time; they do not count as users of shared files.
    func scan(_ app: AppInfo, installed: [AppInfo], removing: [AppInfo] = []) -> Target {
        let leaving = Set((removing + [app]).map(\.url))
        let others = installed.filter { !leaving.contains($0.url) }
        let signature = CodeSignature(of: app.url)
        let matcher = NameMatcher(app: app, embedded: Self.embeddedIdentifiers(in: app.url), groups: signature.groups, team: signature.team,
                                  others: Set(others.compactMap(\.bundleID)))
        // Another copy of the same app, perhaps an older version, still needs all of this.
        let twin = others.first { $0.bundleID != nil && $0.bundleID?.lowercased() == app.bundleID?.lowercased() }
        let siblings = others.filter { app.vendor != nil && $0.vendor == app.vendor }
        var siblingGroups: [(name: String, groups: Set<String>)]?

        var files = [FoundFile(url: app.url, location: .application, reason: .application, size: nil, isSuggested: true)]
        func add(_ url: URL, _ location: Location, _ reason: FoundFile.Reason, sharedWith other: String? = nil) {
            let owner = other ?? twin?.name
            // Very short names are shown but left for the user to tick.
            let isSure = reason != .name || NameMatcher.normalize(url.lastPathComponent).count >= 4
            files.append(FoundFile(url: url, location: location, reason: owner.map { .shared(with: $0) } ?? reason, size: nil,
                                   isSuggested: owner == nil && isSure))
        }

        for location in Location.allCases {
            guard let root = roots.url(location) else { continue }
            for entry in Self.contents(of: root) {
                let name = entry.lastPathComponent
                if !app.isApple, name.lowercased().contains("com.apple.") { continue }
                if matcher.matchesIdentifier(name) {
                    add(entry, location, .identifier)
                } else if [.groupContainers, .applicationScripts].contains(location), matcher.matchesGroup(name) {
                    if siblingGroups == nil { siblingGroups = siblings.map { ($0.name, CodeSignature(of: $0.url).lowercasedGroups) } }
                    add(entry, location, .identifier, sharedWith: siblingGroups?.first { $0.groups.contains(name.lowercased()) }?.name)
                } else if location == .launchAgents, Self.launchAgent(entry, starts: app.url) {
                    add(entry, location, .launchAgent)
                } else if location.allowsNames {
                    if matcher.matchesName(name) {
                        add(entry, location, .name, sharedWith: Self.owner(of: name, isVendorFolder: matcher.isNamedLikeVendor(name), others: others, siblings: siblings))
                    } else if matcher.isVendorFolder(name), Self.isFolder(entry) {
                        for child in Self.contents(of: entry) {
                            let childName = child.lastPathComponent
                            if matcher.matchesIdentifier(childName) {
                                add(child, location, .identifier)
                            } else if matcher.matchesNameInVendorFolder(childName) {
                                add(child, location, .name, sharedWith: Self.owner(of: childName, isVendorFolder: false, others: others, siblings: []))
                            }
                        }
                    }
                }
            }
        }
        let safety = SafetyGuard(roots: roots)
        return Target(app: app, files: files.filter { safety.allows($0, of: app) })
    }

    /// The other installed app that goes by this name, or that comes from the developer whose folder this is.
    private static func owner(of name: String, isVendorFolder: Bool, others: [AppInfo], siblings: [AppInfo]) -> String? {
        let name = NameMatcher.normalize(name)
        if let other = others.first(where: { !$0.isWebApp && $0.aliases.contains { NameMatcher.normalize($0) == name } }) { return other.name }
        return isVendorFolder ? siblings.first?.name : nil
    }

    private static func contents(of folder: URL) -> [URL] {
        // Keeps the folder's own path, where contentsOfDirectory(at:) may resolve /var and the like.
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { $0 != ".DS_Store" }.sorted().map { folder.appending(path: $0) }
    }

    /// A link to a folder is not a folder here.
    private static func isFolder(_ url: URL) -> Bool {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        return values?.isDirectory == true && values?.isSymbolicLink != true
    }

    /// Whether a launch agent starts something inside the app.
    private static func launchAgent(_ url: URL, starts app: URL) -> Bool {
        guard url.pathExtension == "plist", let job = LaunchJob(contentsOf: url) else { return false }
        return job.programs.contains { $0.hasPrefix(app.path + "/") }
    }

    /// Identifiers of login items, extensions and helpers in the bundle.
    static func embeddedIdentifiers(in app: URL) -> Set<String> {
        let contents = app.appending(path: "Contents")
        let folders = ["Library/LoginItems", "PlugIns", "Extensions", "XPCServices", "Library/SystemExtensions", "Helpers", "Frameworks", "MacOS"]
        var result = Set<String>()
        for folder in folders {
            for entry in Self.contents(of: contents.appending(path: folder)) where ["app", "appex", "xpc", "systemextension"].contains(entry.pathExtension) {
                guard let data = try? Data(contentsOf: entry.appending(path: "Contents/Info.plist")),
                      let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                      let id = info["CFBundleIdentifier"] as? String else { continue }
                result.insert(id)
            }
        }
        return result
    }
}

/// What launchd is told in a property list.
struct LaunchJob: Sendable {
    let label: String?
    let programs: [String]

    init?(contentsOf url: URL) {
        guard let data = try? Data(contentsOf: url),
              let job = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else { return nil }
        label = job["Label"] as? String
        programs = [job["Program"] as? String].compactMap { $0 } + (job["ProgramArguments"] as? [String] ?? [])
    }
}

/// The developer team and app groups an app is signed with. The signature is read, not verified.
struct CodeSignature: Sendable {
    let team: String?
    let groups: Set<String>
    var lowercasedGroups: Set<String> { Set(groups.map { $0.lowercased() }) }

    init(of url: URL) {
        var code: SecStaticCode?, info: CFDictionary?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let info = info as? [String: Any] else { team = nil; groups = []; return }
        team = info[kSecCodeInfoTeamIdentifier as String] as? String
        let entitlements = info[kSecCodeInfoEntitlementsDict as String] as? [String: Any]
        groups = Set(entitlements?["com.apple.security.application-groups"] as? [String] ?? [])
    }
}
