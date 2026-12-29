import Foundation

/// The last check before a file goes to the Trash. It does not trust the scanner: whatever
/// was found, only an app, or something directly in one of the known Library folders, may pass.
struct SafetyGuard: Sendable {
    var roots = Roots.system

    /// Apps that are part of macOS. They cannot be removed, whatever the settings are.
    func isPartOfSystem(_ url: URL) -> Bool {
        // The data volume is mounted below /System, but what is on it belongs to the user.
        let paths = [url.standardizedFileURL.path, url.resolvingSymlinksInPath().path].map { DataVolume.shortened($0) ?? $0 }
        return paths.contains { path in ["/System/", "/usr/", "/bin/", "/sbin/", "/private/var/db/"].contains { path.hasPrefix($0) } }
    }

    func allows(_ file: FoundFile, of app: AppInfo) -> Bool {
        let url = file.url.standardizedFileURL
        guard url.isFileURL, !isPartOfSystem(url), !url.pathComponents.contains("..") else { return false }
        if file.location == .application {
            return url == app.url.standardizedFileURL && url.pathExtension.lowercased() == "app" && url.pathComponents.count >= 3
        }
        guard let root = roots.url(file.location) else { return false }
        let base = root.standardizedFileURL.pathComponents, parts = url.pathComponents
        // One level down, or two inside the folder of a developer.
        let depth = parts.count - base.count
        guard Array(parts.prefix(base.count)) == base, depth == 1 || (depth == 2 && file.location.allowsNames) else { return false }
        // A link in the middle of the path could lead anywhere.
        guard url.deletingLastPathComponent().resolvingSymlinksInPath().path == root.resolvingSymlinksInPath().path
            + (depth == 2 ? "/" + parts[parts.count - 2] : "") else { return false }
        // Files of Apple only ever go together with an app of Apple.
        let names = parts.suffix(depth).map { $0.lowercased() }
        guard app.isApple || !names.contains(where: { $0.contains("com.apple.") }) else { return false }
        return !NameMatcher.isReserved(names.last!)
    }
}
