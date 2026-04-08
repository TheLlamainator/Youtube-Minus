import Foundation

enum URLType: Equatable {
    case video
    case playlist(id: String)
    case channel
    case ambiguous

    var displayName: String {
        switch self {
        case .video: return "Video"
        case .playlist: return "Playlist"
        case .channel: return "Channel"
        case .ambiguous: return "Video + Playlist"
        }
    }

    var rawValue: String {
        switch self {
        case .video: return "video"
        case .playlist: return "playlist"
        case .channel: return "channel"
        case .ambiguous: return "ambiguous"
        }
    }
}

extension URL {
    var youtubeURLType: URLType? {
        let host = self.host ?? ""
        guard host.contains("youtube.com") || host.contains("youtu.be") else { return nil }

        let components = URLComponents(url: self, resolvingAgainstBaseURL: false)
        let queryItems = components?.queryItems ?? []

        if let listParam = queryItems.first(where: { $0.name == "list" })?.value, !listParam.isEmpty {
            if queryItems.first(where: { $0.name == "v" })?.value != nil {
                return .ambiguous
            }
            return .playlist(id: listParam)
        }

        if host.contains("youtu.be") || queryItems.first(where: { $0.name == "v" })?.value != nil {
            return .video
        }

        let path = self.path
        if path.hasPrefix("/channel/") || path.hasPrefix("/@") || path.hasPrefix("/c/") || path.hasPrefix("/user/") {
            return .channel
        }

        return .video
    }

    static func detectURLType(_ urlString: String) -> URLType? {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed) else { return nil }
        return url.youtubeURLType
    }

    static func isYouTubeURL(_ urlString: String) -> Bool {
        guard let url = URL(string: urlString.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return false
        }
        let host = url.host ?? ""
        return host.contains("youtube.com") || host.contains("youtu.be")
    }
}
