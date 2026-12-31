import Foundation

/// macOS never asks for this permission by itself, and has no call that tells whether it was given.
enum FullDiskAccess {
    /// Tries to open a file that only apps with the permission may read. Nothing is read from it.
    static var isGranted: Bool {
        let file = open("/Library/Application Support/com.apple.TCC/TCC.db", O_RDONLY | O_CLOEXEC)
        guard file < 0 else { close(file); return true }
        return errno != EPERM && errno != EACCES
    }

}

/// A list in Privacy & Security. macOS ties a permission to the signature of one build, so after an update
/// the switch can be on and mean nothing, and only adding Oust again helps.
enum PrivacyList: String {
    case fullDiskAccess = "SystemPolicyAllFiles", appManagement = "SystemPolicyAppBundles"

    /// Takes Oust off the list, so that it can be added again.
    func forgetOust() {
        guard let id = Bundle.main.bundleIdentifier else { return }
        _ = TrashService.run("/usr/bin/tccutil", ["reset", rawValue, id])
    }
}

/// Moves files to the Trash, and back. Nothing in Oust deletes a file for good.
struct TrashService: Sendable {
    struct Moved: Hashable, Sendable {
        let file: FoundFile
        let trashed: URL
    }

    struct Failure: Hashable, Identifiable, Sendable {
        /// `administrator`: the file belongs to somebody else, and no permission for Oust changes that.
        enum Reason: Hashable, Sendable { case permission, fullDiskAccess, administrator, refused, other(String) }
        let file: FoundFile
        let app: AppInfo
        let reason: Reason
        var id: URL { file.url }
        /// Finder has permissions of its own, and can ask for a password.
        var canUseFinder: Bool { [.permission, .fullDiskAccess, .administrator].contains(reason) }
    }

    struct Outcome: Sendable {
        var moved: [Moved] = []
        var failures: [Failure] = []
        /// Moved by Finder, which does not say where to.
        var movedByFinder: [FoundFile] = []

        var files: [FoundFile] { moved.map(\.file) + movedByFinder }
        var size: Int64 { files.reduce(0) { $0 + ($1.size ?? 0) } }
    }

    var safety = SafetyGuard()
    var hasFullDiskAccess: @Sendable () -> Bool = { FullDiskAccess.isGranted }

    func trash(_ targets: [Target]) -> Outcome {
        var outcome = Outcome()
        for target in targets {
            for file in target.files {
                guard safety.allows(file, of: target.app) else {
                    outcome.failures.append(Failure(file: file, app: target.app, reason: .refused))
                    continue
                }
                // Read now: the property list is gone once it is in the Trash.
                let job = file.location == .launchAgents ? LaunchJob(contentsOf: file.url) : nil
                do {
                    var result: NSURL?
                    try FileManager.default.trashItem(at: file.url, resultingItemURL: &result)
                    if let trashed = result as URL? { outcome.moved.append(Moved(file: file, trashed: trashed)) }
                    if let label = job?.label { Self.stopLaunchAgent(label) }
                } catch {
                    // It went away by itself, for example when the app quit.
                    if (try? FileManager.default.attributesOfItem(atPath: file.url.path)) == nil, Self.isMissing(error) { continue }
                    outcome.failures.append(Failure(file: file, app: target.app, reason: reason(error, for: file)))
                }
            }
        }
        return outcome
    }

    /// Puts everything back where it was. Returns what could not be moved.
    func restore(_ moved: [Moved]) -> [Moved] {
        moved.filter { item in
            do {
                let folder = item.file.url.deletingLastPathComponent()
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                // Fails if something new is there by now, and so overwrites nothing.
                try FileManager.default.moveItem(at: item.trashed, to: item.file.url)
                return false
            } catch {
                return true
            }
        }
    }

    /// Finder can ask for an administrator's password, which App Store apps need. It uses the same Trash.
    func trashWithFinder(_ failures: [Failure]) -> [FoundFile] {
        let allowed = failures.filter { $0.canUseFinder && safety.allows($0.file, of: $0.app) }
        guard !allowed.isEmpty else { return [] }
        // The paths are arguments, so nothing in them is run as a script.
        let script = """
        on run argv
          set theFiles to {}
          repeat with p in argv
            set end of theFiles to (POSIX file p) as alias
          end repeat
          with timeout of 600 seconds
            tell application "Finder" to delete theFiles
          end timeout
        end run
        """
        _ = Self.run("/usr/bin/osascript", ["-e", script] + allowed.map(\.file.url.path))
        return allowed.map(\.file).filter { !FileManager.default.fileExists(atPath: $0.url.path) }
    }

    // MARK: Helpers

    private static func stopLaunchAgent(_ label: String) {
        _ = run("/bin/launchctl", ["bootout", "gui/\(getuid())/\(label)"])
    }

    fileprivate static func run(_ tool: String, _ arguments: [String]) -> Int32 {
        let process = Process()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return -1 }
        process.waitUntilExit()
        return process.terminationStatus
    }

    private static func chain(_ error: Error) -> [NSError] {
        var errors: [NSError] = [], next: NSError? = error as NSError
        while let error = next, errors.count < 5 { errors.append(error); next = error.userInfo[NSUnderlyingErrorKey] as? NSError }
        return errors
    }

    private static func isMissing(_ error: Error) -> Bool {
        chain(error).contains { ($0.domain == NSCocoaErrorDomain && [NSFileNoSuchFileError, NSFileReadNoSuchFileError].contains($0.code))
            || ($0.domain == NSPOSIXErrorDomain && $0.code == Int(ENOENT)) || ($0.domain == NSOSStatusErrorDomain && $0.code == -43) }
    }

    private func reason(_ error: Error, for file: FoundFile) -> Failure.Reason {
        let isPermission = Self.chain(error).contains {
            ($0.domain == NSCocoaErrorDomain && [NSFileWriteNoPermissionError, NSFileReadNoPermissionError].contains($0.code))
                || ($0.domain == NSPOSIXErrorDomain && [Int(EPERM), Int(EACCES)].contains($0.code))
                || ($0.domain == NSOSStatusErrorDomain && [-54, -61, -5000, -8072].contains($0.code))
        }
        guard isPermission else { return .other(error.localizedDescription) }
        if file.location.needsFullDiskAccess, !hasFullDiskAccess() { return .fullDiskAccess }
        // Moving a folder takes write access to the folder itself as well as to the one it is in.
        return Self.isLocked(file.url) || Self.isLocked(file.url.deletingLastPathComponent()) ? .administrator : .permission
    }

    /// Whether the owner and mode of a file keep Oust out. Privacy settings answer EPERM instead.
    private static func isLocked(_ url: URL) -> Bool { access(url.path, W_OK) != 0 && errno == EACCES }
}
