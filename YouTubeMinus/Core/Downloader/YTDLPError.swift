import Foundation

enum YTDLPError: LocalizedError {
    case binaryNotFound
    case networkUnavailable
    case invalidURL(String)
    case downloadFailed(String)
    case metadataParsingFailed
    case diskSpaceLow(available: Int64)
    case processTerminated(code: Int32, stderr: String)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .binaryNotFound:
            return "yt-dlp binary not found in app bundle. Please follow the setup instructions."
        case .networkUnavailable:
            return "No internet connection"
        case .invalidURL(let url):
            return "Could not recognize YouTube URL: \(url)"
        case .downloadFailed(let msg):
            return msg
        case .metadataParsingFailed:
            return "Could not read video information"
        case .diskSpaceLow(let bytes):
            return "Only \(bytes / 1_000_000)MB free. Please delete some videos."
        case .processTerminated(let code, let stderr):
            return "yt-dlp exited with code \(code): \(stderr.prefix(200))"
        case .cancelled:
            return "Download was cancelled"
        }
    }
}

enum VideoQuality: String, CaseIterable, Identifiable {
    case p1080 = "1080p"
    case p720 = "720p"
    case p480 = "480p"
    case audioOnly = "Audio Only"

    var id: String { rawValue }

    var ytdlpFormat: String {
        switch self {
        case .p1080:
            return "bestvideo[height<=1080][vcodec~='^(avc|h264)'][ext=mp4]+bestaudio[ext=m4a]/bestvideo[height<=1080][vcodec~='^(avc|h264)']+bestaudio/best[ext=mp4]/best"
        case .p720:
            return "bestvideo[height<=720][vcodec~='^(avc|h264)'][ext=mp4]+bestaudio[ext=m4a]/bestvideo[height<=720][vcodec~='^(avc|h264)']+bestaudio/best[ext=mp4]/best"
        case .p480:
            return "bestvideo[height<=480][vcodec~='^(avc|h264)'][ext=mp4]+bestaudio[ext=m4a]/bestvideo[height<=480][vcodec~='^(avc|h264)']+bestaudio/best[ext=mp4]/best"
        case .audioOnly:
            return "bestaudio[ext=m4a]/bestaudio"
        }
    }

    var outputExtension: String {
        switch self {
        case .audioOnly: return "m4a"
        default: return "mp4"
        }
    }
}
