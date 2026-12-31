import Foundation
import Testing

/// A home folder and a disk in a temporary place.
struct Sandbox {
    let base: URL
    let roots: Roots
    private let files = FileManager.default

    init() throws {
        base = files.temporaryDirectory.resolvingSymlinksInPath().appending(path: "OustTests-\(UUID().uuidString)")
        roots = Roots(home: base.appending(path: "home"), disk: base.appending(path: "disk"))
        for folder in roots.applicationFolders { try files.createDirectory(at: folder, withIntermediateDirectories: true) }
    }

    func remove() { try? files.removeItem(at: base) }

    @discardableResult
    func app(_ name: String, id: String, bundleName: String? = nil, embedded: [String] = []) throws -> AppInfo {
        let url = roots.applicationFolders[0].appending(path: "\(name).app")
        try plist(["CFBundleIdentifier": id, "CFBundleName": bundleName ?? name, "CFBundleShortVersionString": "1.0"], url.appending(path: "Contents/Info.plist"))
        for helper in embedded {
            try plist(["CFBundleIdentifier": helper], url.appending(path: "Contents/PlugIns/\(helper).appex/Contents/Info.plist"))
        }
        return try #require(AppInfo(bundleAt: url))
    }

    func plist(_ content: [String: Any], _ url: URL) throws {
        try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: content, format: .xml, options: 0).write(to: url)
    }

    @discardableResult
    func file(_ location: Location, _ name: String) throws -> URL {
        let url = try #require(roots.url(location)).appending(path: name)
        try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 1, count: 5000).write(to: url)
        return url
    }

    func scan(_ app: AppInfo) -> [String: FoundFile] {
        let found = ResidualScanner(roots: roots).scan(app, installed: AppDiscoveryService(roots: roots).installedApps())
        return Dictionary(uniqueKeysWithValues: found.files.map { file in
            (file.location == .application ? "app" : "\(file.location.rawValue)/\(file.url.path.dropFirst(roots.url(file.location)!.path.count + 1))", file)
        })
    }
}

@Suite struct ScannerTests {
    @Test func findsFilesInEveryFolder() throws {
        let box = try Sandbox(); defer { box.remove() }
        let app = try box.app("Acme Writer", id: "com.acme.writer", embedded: ["com.acme.writer-share"])
        let expected: [(Location, String)] = [
            (.applicationSupport, "Acme Writer"), (.sharedApplicationSupport, "com.acme.writer"), (.preferences, "com.acme.writer.plist"),
            (.preferencesByHost, "com.acme.writer.6BA7B810-9DAD-11D1-80B4-00C04FD430C8.plist"), (.caches, "com.acme.writer"),
            (.caches, "com.acme.writer.ShipIt"), (.httpStorages, "com.acme.writer.binarycookies"), (.containers, "com.acme.writer-share"),
            (.groupContainers, "group.com.acme.writer"), (.savedState, "com.acme.writer.savedState"), (.logs, "Acme Writer"),
            (.webKit, "com.acme.writer"), (.cookies, "com.acme.writer.binarycookies"), (.applicationScripts, "com.acme.writer"),
            (.launchAgents, "com.acme.writer.agent.plist"),
        ]
        for (location, name) in expected { try box.file(location, name) }
        let found = box.scan(app)
        #expect(Set(found.keys) == Set(["app"] + expected.map { "\($0.0.rawValue)/\($0.1)" }))
        #expect(found.values.allSatisfy { $0.isSuggested })
    }

    @Test func neverMatchesPartsOfNames() throws {
        let box = try Sandbox(); defer { box.remove() }
        let app = try box.app("Go", id: "org.acme.go")
        for name in ["Google", "Go Tools", "GoLand", "org.acme.golang", "org.acme", "com.apple.go", "ago"] {
            try box.file(.applicationSupport, name)
            try box.file(.caches, name)
        }
        #expect(Set(box.scan(app).keys) == ["app"])
    }

    @Test func leavesShortNamesUnticked() throws {
        let box = try Sandbox(); defer { box.remove() }
        let app = try box.app("Bob", id: "com.acme.bob")
        try box.file(.applicationSupport, "Bob")
        #expect(box.scan(app)["applicationSupport/Bob"]?.isSuggested == false)
    }

    @Test func leavesOtherAppsAlone() throws {
        let box = try Sandbox(); defer { box.remove() }
        let chrome = try box.app("Google Chrome", id: "com.google.Chrome")
        try box.app("Google Chrome Canary", id: "com.google.Chrome.canary")
        try box.file(.applicationSupport, "Google/Chrome/Default")
        try box.file(.applicationSupport, "Google/Chrome Canary/Default")
        try box.file(.preferences, "com.google.Chrome.plist")
        try box.file(.preferences, "com.google.Chrome.canary.plist")
        try box.file(.caches, "com.google.Chrome.helper")
        #expect(Set(box.scan(chrome).keys) == ["app", "applicationSupport/Google/Chrome", "preferences/com.google.Chrome.plist", "caches/com.google.Chrome.helper"])
    }

    @Test func findsFoldersOfDevelopersWithOtherSpelling() throws {
        let box = try Sandbox(); defer { box.remove() }
        let brave = try box.app("Brave Browser", id: "com.brave.Browser")
        try box.file(.applicationSupport, "BraveSoftware/Brave-Browser/Local State")
        #expect(box.scan(brave)["applicationSupport/BraveSoftware/Brave-Browser"] != nil)
        #expect(box.scan(brave)["applicationSupport/BraveSoftware"] == nil)
    }

    @Test func sharedFoldersAreNotTicked() throws {
        let box = try Sandbox(); defer { box.remove() }
        let app = try box.app("Omni", id: "com.omni.main")
        try box.app("Omni Focus", id: "com.omni.focus")
        try box.file(.applicationSupport, "Omni/data")
        let file = try #require(box.scan(app)["applicationSupport/Omni"])
        #expect(file.reason == .shared(with: "Omni Focus"))
        #expect(!file.isSuggested)
    }

    @Test func secondCopyKeepsItsFiles() throws {
        let box = try Sandbox(); defer { box.remove() }
        let app = try box.app("Editor", id: "com.acme.editor")
        try box.app("Editor old", id: "com.acme.editor")
        try box.file(.preferences, "com.acme.editor.plist")
        #expect(box.scan(app)["preferences/com.acme.editor.plist"]?.isSuggested == false)
        #expect(box.scan(app)["app"]?.isSuggested == true)
    }

    @Test func findsLaunchAgentsByProgram() throws {
        let box = try Sandbox(); defer { box.remove() }
        let app = try box.app("Editor", id: "com.acme.editor")
        let agents = try #require(box.roots.url(.launchAgents))
        try box.plist(["Label": "Editor", "ProgramArguments": [app.url.path + "/Contents/MacOS/Editor"]], agents.appending(path: "Editor.plist"))
        try box.plist(["Label": "Other", "ProgramArguments": [app.url.path + "2/Contents/MacOS/Editor"]], agents.appending(path: "Other.plist"))
        #expect(Set(box.scan(app).keys) == ["app", "launchAgents/Editor.plist"])
    }

    @Test func ignoresHelpersOfOtherDevelopers() throws {
        let matcher = NameMatcher(app: AppInfo(url: URL(filePath: "/Applications/A.app"), bundleID: "com.acme.a", name: "Acme A"),
                                  embedded: ["org.sparkle-project.Sparkle.Updater", "com.acme.b"], others: ["com.acme.b"])
        #expect(matcher.identifiers == ["com.acme.a"])
    }

    @Test func twoPartIdentifiersMatchOnlyThemselves() {
        let matcher = NameMatcher(app: AppInfo(url: URL(filePath: "/Applications/A.app"), bundleID: "com.acme", name: "Acme A"))
        #expect(matcher.matchesIdentifier("com.acme.plist"))
        #expect(!matcher.matchesIdentifier("com.acme.other.plist"))
    }

    @Test func reservedNamesAreNeverMatched() {
        for name in ["Google", "Microsoft", "Caches", "System", "Application Support", "Mobile Sync"] {
            let matcher = NameMatcher(app: AppInfo(url: URL(filePath: "/Applications/\(name).app"), bundleID: "com.acme.x", name: name))
            #expect(name == "Application Support" || !matcher.matchesName(name))
        }
    }
}

@Suite struct SafetyTests {
    let app = AppInfo(url: URL(filePath: "/Applications/A.app"), bundleID: "com.acme.a", name: "A")
    let safety = SafetyGuard(roots: Roots(home: URL(filePath: "/Users/someone"), disk: URL(filePath: "/")))
    func allows(_ path: String, _ location: Location, _ app: AppInfo? = nil) -> Bool {
        safety.allows(FoundFile(url: URL(filePath: path), location: location, reason: .identifier, size: nil, isSuggested: true), of: app ?? self.app)
    }

    @Test func allowsOnlyWhatIsInsideTheFolders() {
        #expect(allows("/Applications/A.app", .application))
        #expect(allows("/Users/someone/Library/Caches/com.acme.a", .caches))
        #expect(allows("/Users/someone/Library/Application Support/Acme/A", .applicationSupport))
        #expect(!allows("/Applications/B.app", .application))
        #expect(!allows("/Applications", .application))
        #expect(!allows("/Users/someone/Library/Caches", .caches))
        #expect(!allows("/Users/someone/Library", .caches))
        #expect(!allows("/Users/someone/Library/Preferences/a/b", .preferences))
        #expect(!allows("/Users/someone/Library/Caches/../Mail", .caches))
        #expect(!allows("/Users/someone/Library/Caches/com.apple.Safari", .caches))
        #expect(!allows("/Users/someone/Library/Application Support/Google", .applicationSupport))
        #expect(!allows("/Users/someone/Documents/com.acme.a", .caches))
    }

    @Test func systemAppsCannotBeRemoved() {
        let mail = AppInfo(url: URL(filePath: "/System/Applications/Mail.app"), bundleID: "com.apple.mail", name: "Mail")
        #expect(mail.isApple)
        #expect(safety.isPartOfSystem(mail.url))
        #expect(!allows(mail.url.path, .application, mail))
    }

    @Test func appsOnTheDataVolumeAreNotPartOfTheSystem() {
        for path in ["/System/Volumes/Data/Applications/A.app", "/System/Volumes/Data/Users/someone/Applications/A.app", "/System/Volumes/Data/A.app"] {
            #expect(!safety.isPartOfSystem(URL(filePath: path)), "\(path)")
        }
        for path in ["/System/Volumes/Data/System/Library/A.app", "/System/Volumes/Data/private/var/db/A.app", "/System/Volumes/Preboot/A.app", "/System/Volumes/Database/A.app"] {
            #expect(safety.isPartOfSystem(URL(filePath: path)), "\(path)")
        }
    }

    /// Finds, removes and restores an app that was given by its path on the data volume.
    @Test func appsOnTheDataVolumeAreFoundUnderTheirUsualPath() throws {
        let box = try Sandbox(); defer { box.remove() }
        let app = try box.app("OustTest Volume", id: "com.acme.volume")
        try box.file(.caches, "com.acme.volume")
        // /var is a link that only the system volume has.
        let path = app.url.path
        let long = URL(filePath: "/System/Volumes/Data" + (path.hasPrefix("/var/") ? "/private" : "") + path)
        try #require(FileManager.default.fileExists(atPath: long.path))
        let given = try #require(AppInfo(bundleAt: long))
        #expect(given.url.path == app.url.path)
        #expect(Set(box.scan(given).keys) == ["app", "caches/com.acme.volume"])
        let service = TrashService(safety: SafetyGuard(roots: box.roots))
        let outcome = service.trash([ResidualScanner(roots: box.roots).scan(given, installed: [app])])
        #expect(outcome.failures.isEmpty && outcome.moved.count == 2)
        #expect(service.restore(outcome.moved).isEmpty)
        #expect(FileManager.default.fileExists(atPath: app.url.path))
    }

    @Test func foldersBehindLinksAreRefused() throws {
        let box = try Sandbox(); defer { box.remove() }
        let app = try box.app("Editor", id: "com.acme.editor")
        try box.file(.logs, "elsewhere/Editor")
        let support = try #require(box.roots.url(.applicationSupport))
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: support.appending(path: "Acme"), withDestinationURL: box.roots.url(.logs)!.appending(path: "elsewhere"))
        #expect(Set(box.scan(app).keys) == ["app"])
    }
}

@Suite struct TrashTests {
    /// Uses the real Trash, and takes everything out of it again.
    @Test func movesToTheTrashAndBack() throws {
        let box = try Sandbox(); defer { box.remove() }
        let app = try box.app("OustTest Editor", id: "com.acme.editor")
        let caches = try box.file(.caches, "com.acme.editor"), kept = try box.file(.caches, "com.acme.other")
        let target = ResidualScanner(roots: box.roots).scan(app, installed: [app])
        let service = TrashService(safety: SafetyGuard(roots: box.roots))
        let outcome = service.trash([target])
        #expect(outcome.failures.isEmpty)
        #expect(outcome.moved.count == 2)
        #expect(!FileManager.default.fileExists(atPath: app.url.path))
        #expect(!FileManager.default.fileExists(atPath: caches.path))
        #expect(FileManager.default.fileExists(atPath: kept.path))
        #expect(outcome.moved.allSatisfy { FileManager.default.fileExists(atPath: $0.trashed.path) })
        #expect(service.restore(outcome.moved).isEmpty)
        #expect(FileManager.default.fileExists(atPath: app.url.path))
        #expect(FileManager.default.fileExists(atPath: caches.path))
    }

    /// Permission to manage apps does not cover containers, so the reason has to name the right one.
    @Test(arguments: [(Location.containers, false, TrashService.Failure.Reason.fullDiskAccess), (.groupContainers, false, .fullDiskAccess),
                      (.containers, true, .administrator), (.caches, false, .administrator)])
    func namesTheMissingPermission(location: Location, hasAccess: Bool, expected: TrashService.Failure.Reason) throws {
        let box = try Sandbox(); defer { box.remove() }
        let app = try box.app("Editor", id: "com.acme.editor")
        let url = try box.file(location, "com.acme.editor"), folder = url.deletingLastPathComponent().path
        // Nothing can be moved out of a folder that is read-only.
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        let service = TrashService(safety: SafetyGuard(roots: box.roots), hasFullDiskAccess: { hasAccess })
        let outcome = service.trash([Target(app: app, files: [FoundFile(url: url, location: location, reason: .identifier, size: 1, isSuggested: true)])])
        #expect(outcome.failures.map(\.reason) == [expected])
        #expect(FileManager.default.fileExists(atPath: url.path))
    }

    /// Like an app that an installer put in Applications: the folder around it is open, the app is not.
    @Test func namesTheAdministratorForLockedApps() throws {
        let box = try Sandbox(); defer { box.remove() }
        let app = try box.app("Editor", id: "com.acme.editor"), path = app.url.path
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path) }
        let outcome = TrashService(safety: SafetyGuard(roots: box.roots)).trash([Target(app: app, files: [FoundFile(url: app.url, location: .application, reason: .application, size: 1, isSuggested: true)])])
        #expect(outcome.failures.map(\.reason) == [.administrator])
        #expect(outcome.failures.first?.canUseFinder == true)
        #expect(FileManager.default.fileExists(atPath: path))
    }

    @Test func refusesWhatTheGuardRefuses() throws {
        let box = try Sandbox(); defer { box.remove() }
        let app = try box.app("Editor", id: "com.acme.editor")
        let precious = try box.file(.logs, "precious")
        let forged = FoundFile(url: precious, location: .preferences, reason: .identifier, size: 1, isSuggested: true)
        let outcome = TrashService(safety: SafetyGuard(roots: box.roots)).trash([Target(app: app, files: [forged])])
        #expect(outcome.failures.map(\.reason) == [.refused])
        #expect(FileManager.default.fileExists(atPath: precious.path))
    }

    @Test func measuresFolders() throws {
        let box = try Sandbox(); defer { box.remove() }
        try box.file(.caches, "a/one"); try box.file(.caches, "a/two")
        let size = try #require(FileSizer.size(of: box.roots.url(.caches)!.appending(path: "a")))
        #expect(size >= 10_000)
        #expect(FileSizer.size(of: box.base.appending(path: "missing")) == nil)
    }
}

@Suite struct VersionTests {
    @Test func compares() throws {
        func isOlder(_ a: String, _ b: String) throws -> Bool { try #require(Version(a)) < #require(Version(b)) }
        let ordered = ["0.9.9", "v0.10.0", "1.0.0-beta.2", "1.0.0-beta.10", "1.0.0", "1.0.1", "v2"]
        for (a, b) in zip(ordered, ordered.dropFirst()) {
            let forward = try isOlder(a, b), backward = try isOlder(b, a)
            #expect(forward && !backward, "\(a) < \(b)")
        }
        #expect(Version("1.0") == Version("1.0.0"))
        #expect(Version("latest") == nil)
    }
}
