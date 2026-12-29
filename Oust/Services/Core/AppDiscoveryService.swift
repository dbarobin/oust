import CoreServices
import Foundation

/// Finds the installed apps in /Applications and ~/Applications.
struct AppDiscoveryService: Sendable {
    var roots = Roots.system

    func installedApps() -> [AppInfo] {
        var seen = Set<URL>()
        return roots.applicationFolders.flatMap { apps(in: $0, depth: 3) }.filter { seen.insert($0.url).inserted }
    }

    /// Goes into subfolders such as Utilities, but not into apps.
    private func apps(in folder: URL, depth: Int) -> [AppInfo] {
        guard depth > 0 else { return [] }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { !$0.hasPrefix(".") }.flatMap { name -> [AppInfo] in
            let url = folder.appending(path: name)
            if url.pathExtension.lowercased() == "app" { return AppInfo(bundleAt: url).map { [$0] } ?? [] }
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
            return values?.isDirectory == true && values?.isSymbolicLink != true ? apps(in: url, depth: depth - 1) : []
        }
    }

    /// As Spotlight remembers it.
    static func lastUsed(_ url: URL) -> Date? {
        guard let item = MDItemCreateWithURL(nil, url as CFURL) else { return nil }
        return MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date
    }
}
