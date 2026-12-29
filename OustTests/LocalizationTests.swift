import Foundation
import Testing

@Suite struct LocalizationTests {
    private static let source = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Oust")

    private func table(_ language: String) throws -> [String: String] {
        let url = Self.source.appending(path: "Localization/\(language).lproj/Localizable.strings")
        return try #require(try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: String])
    }

    private func placeholders(_ text: String) -> [String] { text.matches(of: /%(\d+\$)?(@|lld|d)/).map { String($0.output.0) }.sorted() }

    @Test func bothLanguagesHaveTheSameKeys() throws {
        let english = try table("en"), chinese = try table("zh-Hans")
        #expect(Set(english.keys).symmetricDifference(chinese.keys).isEmpty)
        for (key, text) in english { #expect(placeholders(text) == placeholders(chinese[key] ?? ""), "\(key)") }
    }

    /// Every `tr("…")` in the source has a text.
    @Test func everyUsedKeyExists() throws {
        let english = try table("en")
        let files = try #require(FileManager.default.enumerator(at: Self.source, includingPropertiesForKeys: nil))
        var used = 0
        while let file = files.nextObject() as? URL {
            guard file.pathExtension == "swift" else { continue }
            for match in try String(contentsOf: file, encoding: .utf8).matches(of: /\btr\("([^"\\]+)"/) {
                used += 1
                #expect(english[String(match.output.1)] != nil, "\(match.output.1) in \(file.lastPathComponent)")
            }
        }
        #expect(used > 50)
        for location in Location.allCases { #expect(english["location.\(location.rawValue)"] != nil) }
        for category in FileCategory.allCases { #expect(english["category.\(category.rawValue)"] != nil) }
    }
}
