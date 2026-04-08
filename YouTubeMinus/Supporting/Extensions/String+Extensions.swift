import Foundation

extension String {
    var isValidYouTubeURL: Bool {
        URL.isYouTubeURL(self)
    }

    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func stripHTMLTags() -> String {
        replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression, range: nil)
    }

    var youtubeVideoId: String? {
        guard let url = URL(string: self.trimmed) else { return nil }
        let host = url.host ?? ""

        if host.contains("youtu.be") {
            let id = url.pathComponents.dropFirst().first
            return id
        }

        if host.contains("youtube.com") {
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            return components?.queryItems?.first(where: { $0.name == "v" })?.value
        }

        return nil
    }

    func truncated(to maxLength: Int, trailing: String = "...") -> String {
        if count <= maxLength {
            return self
        }
        return String(prefix(maxLength)) + trailing
    }
}
