import Foundation

enum FileSizer {
    private static let keys: Set<URLResourceKey> = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey]

    /// The space a file or folder takes on disk, or `nil` when macOS does not let Oust look inside.
    static func size(of url: URL) -> Int64? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path) else { return nil }
        guard attributes[.type] as? FileAttributeType == .typeDirectory else { return allocated(url) }
        guard (try? FileManager.default.contentsOfDirectory(atPath: url.path)) != nil,
              let files = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys), errorHandler: { _, _ in true }) else { return nil }
        var total: Int64 = 0
        while let file = files.nextObject() as? URL {
            if Task.isCancelled { return nil }
            autoreleasepool { total += allocated(file) ?? 0 }
        }
        return total
    }

    private static func allocated(_ url: URL) -> Int64? {
        guard let values = try? url.resourceValues(forKeys: keys) else { return nil }
        return Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
    }
}
