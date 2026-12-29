import Foundation
import Observation

/// Asks GitHub for the latest release: once a day if the setting is on, and when told to.
@MainActor @Observable
final class UpdateChecker {
    struct Release: Equatable {
        let version: String
        let notes: String
        let page: URL
    }
    enum State: Equatable { case idle, checking, upToDate, available(Release), failed }
    private(set) var state = State.idle

    static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    static let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"

    private struct Answer: Decodable { let tag_name: String, html_url: URL, body: String? }

    func check() async -> Release? {
        guard state != .checking else { return nil }
        state = .checking
        do {
            var request = URLRequest(url: Links.latestRelease, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode
            // No release has been published yet.
            if status == 404 { state = .upToDate; return nil }
            guard status == 200 else { state = .failed; return nil }
            let answer = try JSONDecoder().decode(Answer.self, from: data)
            guard let latest = Version(answer.tag_name), let current = Version(Self.version),
                  answer.html_url.scheme == "https", answer.html_url.host() == "github.com" else { state = .failed; return nil }
            guard latest > current else { state = .upToDate; return nil }
            let release = Release(version: String(answer.tag_name.drop { $0 == "v" }), notes: Self.plain(answer.body ?? ""), page: answer.html_url)
            state = .available(release)
            return release
        } catch {
            state = .failed
            return nil
        }
    }

    /// The first lines of the release notes, without Markdown.
    private static func plain(_ markdown: String) -> String {
        markdown.split(whereSeparator: \.isNewline)
            .filter { !$0.contains("Full Changelog") }
            .map { line in
                var text = line.drop { "# ".contains($0) }.description
                if text.hasPrefix("* ") || text.hasPrefix("- ") { text = "• " + text.dropFirst(2) }
                return text.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
            }
            .prefix(8).joined(separator: "\n")
    }
}
