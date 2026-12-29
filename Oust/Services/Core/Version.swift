import Foundation

/// A version such as 1.2.3 or v1.2.3-beta.1.
struct Version: Comparable, Sendable {
    private let numbers: [Int]
    private let prerelease: String?

    init?(_ text: String) {
        let parts = text.drop { $0 == "v" || $0 == "V" }.split(separator: "-", maxSplits: 1)
        guard let first = parts.first else { return nil }
        let fields = first.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard !fields.isEmpty, !fields.contains(nil) else { return nil }
        numbers = (fields.compactMap { $0 } + [0, 0, 0]).prefix(max(3, fields.count)).map { $0 }
        prerelease = parts.count > 1 ? String(parts[1]) : nil
    }

    static func < (a: Version, b: Version) -> Bool {
        for index in 0..<max(a.numbers.count, b.numbers.count) {
            let x = index < a.numbers.count ? a.numbers[index] : 0, y = index < b.numbers.count ? b.numbers[index] : 0
            if x != y { return x < y }
        }
        switch (a.prerelease, b.prerelease) {
        case (nil, _): return false
        case (_, nil): return true
        case let (x?, y?): return x.compare(y, options: .numeric) == .orderedAscending
        }
    }

    static func == (a: Version, b: Version) -> Bool { !(a < b) && !(b < a) }
}
