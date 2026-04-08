import Foundation

/// Service that uses embedded yt-dlp (via Python) to extract video info and streaming URLs.
/// Replaces NativeYTExtractor with a reliable, battle-tested extraction pipeline.
class YTDLPService {
    private let bridge = PythonBridge.shared

    struct ExtractedVideo {
        let id: String
        let title: String
        let description: String?
        let duration: Int?
        let channelId: String?
        let channelName: String?
        let channelUrl: String?
        let thumbnailUrl: String?
        let viewCount: Int64?
        let uploadDate: String?
        let videoStreamURL: URL?
        let audioStreamURL: URL?
        let combinedStreamURL: URL?
        let resolution: Int?
        let filesize: Int64?
        let hasSubtitles: Bool
        let subtitleUrl: String?
    }

    struct PlaylistInfo {
        let id: String
        let title: String
        let channelName: String?
        let channelId: String?
        let videos: [PlaylistEntry]
    }

    struct PlaylistEntry {
        let id: String
        let title: String
        let duration: Int?
        let channelId: String?
        let channelName: String?
        let thumbnailUrl: String?
    }

    // MARK: - Video Extraction

    /// Extract video info and streaming URLs for a single video
    func extractVideo(url: String, quality: VideoQuality = .p1080) async throws -> ExtractedVideo {
        NSLog("[YTDLPService] Extracting video info for: %@", url)

        let jsonString = try await bridge.extractVideoInfo(url: url, quality: quality.maxHeight)

        guard let data = jsonString.data(using: .utf8),
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw YTDLPServiceError.parsingFailed("Invalid JSON from yt-dlp")
        }

        let formats = json["formats"] as? [[String: Any]] ?? []
        NSLog("[YTDLPService] Got %d format(s) from yt-dlp", formats.count)

        var videoURL: URL?
        var audioURL: URL?
        var combinedURL: URL?
        var resolution: Int?
        var filesize: Int64?

        for format in formats {
            guard let urlString = format["url"] as? String,
                  let url = URL(string: urlString) else { continue }

            let vcodec = format["vcodec"] as? String ?? "none"
            let acodec = format["acodec"] as? String ?? "none"
            let hasVideo = vcodec != "none"
            let hasAudio = acodec != "none"

            if hasVideo && hasAudio {
                // Combined stream
                combinedURL = url
                resolution = format["height"] as? Int
                filesize = format["filesize"] as? Int64
            } else if hasVideo {
                videoURL = url
                resolution = format["height"] as? Int
                filesize = format["filesize"] as? Int64
            } else if hasAudio {
                audioURL = url
            }
        }

        NSLog("[YTDLPService] Streams - combined: %@, video: %@, audio: %@",
              combinedURL != nil ? "yes" : "no",
              videoURL != nil ? "yes" : "no",
              audioURL != nil ? "yes" : "no")

        return ExtractedVideo(
            id: json["id"] as? String ?? "",
            title: json["title"] as? String ?? "Unknown",
            description: json["description"] as? String,
            duration: json["duration"] as? Int,
            channelId: json["channel_id"] as? String,
            channelName: json["channel"] as? String,
            channelUrl: json["channel_url"] as? String,
            thumbnailUrl: json["thumbnail"] as? String,
            viewCount: json["view_count"] as? Int64,
            uploadDate: json["upload_date"] as? String,
            videoStreamURL: videoURL,
            audioStreamURL: audioURL,
            combinedStreamURL: combinedURL,
            resolution: resolution,
            filesize: filesize,
            hasSubtitles: json["has_subtitles"] as? Bool ?? false,
            subtitleUrl: json["subtitle_url"] as? String
        )
    }

    /// Extract metadata for a video (used for creating database records)
    func extractMetadata(url: String) async throws -> YTDLPVideoMetadata {
        let video = try await extractVideo(url: url)

        return YTDLPVideoMetadata(
            id: video.id,
            title: video.title,
            description: video.description,
            duration: video.duration,
            channelId: video.channelId,
            channel: video.channelName,
            channelUrl: video.channelUrl,
            thumbnail: video.thumbnailUrl,
            uploadDate: video.uploadDate,
            playlistId: nil,
            playlistTitle: nil,
            playlistIndex: nil,
            resolution: video.resolution.map { "\($0)p" },
            filesize: video.filesize,
            filesizeApprox: nil,
            viewCount: video.viewCount,
            likeCount: nil,
            commentCount: nil,
            ageLimit: nil,
            categories: nil,
            tags: nil,
            liveStatus: nil,
            language: nil,
            channelFollowerCount: nil,
            uploaderUrl: video.channelUrl,
            webpageUrl: "https://www.youtube.com/watch?v=\(video.id)"
        )
    }

    // MARK: - Playlist Extraction

    /// Extract playlist info (flat listing of videos)
    func extractPlaylist(url: String) async throws -> PlaylistInfo {
        NSLog("[YTDLPService] Extracting playlist info for: %@", url)

        let jsonString = try await bridge.extractPlaylistInfo(url: url)

        guard let data = jsonString.data(using: .utf8),
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw YTDLPServiceError.parsingFailed("Invalid JSON from yt-dlp")
        }

        let entries = (json["entries"] as? [[String: Any]] ?? []).map { entry in
            PlaylistEntry(
                id: entry["id"] as? String ?? "",
                title: entry["title"] as? String ?? "Unknown",
                duration: entry["duration"] as? Int,
                channelId: entry["channel_id"] as? String,
                channelName: entry["channel"] as? String,
                thumbnailUrl: entry["thumbnail"] as? String
            )
        }

        NSLog("[YTDLPService] Found %d videos in playlist", entries.count)

        return PlaylistInfo(
            id: json["id"] as? String ?? "",
            title: json["title"] as? String ?? "Unknown Playlist",
            channelName: json["channel"] as? String,
            channelId: json["channel_id"] as? String,
            videos: entries
        )
    }
}

// MARK: - Errors

enum YTDLPServiceError: LocalizedError {
    case parsingFailed(String)
    case noStreamsFound

    var errorDescription: String? {
        switch self {
        case .parsingFailed(let msg): return "Failed to parse yt-dlp output: \(msg)"
        case .noStreamsFound: return "No downloadable streams found"
        }
    }
}
