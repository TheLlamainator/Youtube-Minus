import Foundation
import UIKit

/// Native YouTube video info and URL extractor using YouTube's InnerTube API.
/// Works on real iOS devices without needing yt-dlp binary execution.
class NativeYTExtractor {

    struct VideoInfo {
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
        let streamingURL: URL
        let audioURL: URL?
        let subtitleUrl: String?
        let resolution: String?
        let filesize: Int64?
    }

    enum ExtractionError: LocalizedError {
        case invalidURL
        case networkError(Error)
        case parsingFailed(String)
        case noStreamsAvailable
        case videoUnavailable(String)
        case allClientsFailed([String])

        var errorDescription: String? {
            switch self {
            case .invalidURL: return "Invalid YouTube URL"
            case .networkError(let e): return "Network error: \(e.localizedDescription)"
            case .parsingFailed(let msg): return "Failed to parse video info: \(msg)"
            case .noStreamsAvailable: return "No downloadable streams found"
            case .videoUnavailable(let reason): return "Video unavailable: \(reason)"
            case .allClientsFailed(let errors): return "All extraction methods failed: \(errors.joined(separator: "; "))"
            }
        }
    }

    // MARK: - Public API

    /// Extract video info and streaming URLs for a given YouTube video ID
    func extractVideoInfo(videoId: String, preferredQuality: VideoQuality = .p1080) async throws -> VideoInfo {
        var errors: [String] = []

        // 1. Try TV embedded client first — most reliable, no PoToken needed
        do {
            let info = try await fetchWithClient(videoId: videoId, client: .tvEmbedded, preferredQuality: preferredQuality)
            NSLog("[NativeYTExtractor] Success with TV embedded client for %@", videoId)
            return info
        } catch {
            errors.append("TV embedded: \(error.localizedDescription)")
            NSLog("[NativeYTExtractor] TV embedded failed: %@", error.localizedDescription)
        }

        // 2. Try iOS client
        do {
            let info = try await fetchWithClient(videoId: videoId, client: .ios, preferredQuality: preferredQuality)
            NSLog("[NativeYTExtractor] Success with iOS client for %@", videoId)
            return info
        } catch {
            errors.append("iOS: \(error.localizedDescription)")
            NSLog("[NativeYTExtractor] iOS client failed: %@", error.localizedDescription)
        }

        // 3. Try Android client
        do {
            let info = try await fetchWithClient(videoId: videoId, client: .android, preferredQuality: preferredQuality)
            NSLog("[NativeYTExtractor] Success with Android client for %@", videoId)
            return info
        } catch {
            errors.append("Android: \(error.localizedDescription)")
            NSLog("[NativeYTExtractor] Android client failed: %@", error.localizedDescription)
        }

        // 4. Try embedded page scraping
        do {
            let info = try await fetchFromEmbedPage(videoId: videoId, preferredQuality: preferredQuality)
            NSLog("[NativeYTExtractor] Success with embed page for %@", videoId)
            return info
        } catch {
            errors.append("Embed page: \(error.localizedDescription)")
            NSLog("[NativeYTExtractor] Embed page failed: %@", error.localizedDescription)
        }

        // 5. Try regular watch page scraping
        do {
            let info = try await fetchFromWebPage(videoId: videoId, preferredQuality: preferredQuality)
            NSLog("[NativeYTExtractor] Success with web page for %@", videoId)
            return info
        } catch {
            errors.append("Web page: \(error.localizedDescription)")
            NSLog("[NativeYTExtractor] Web page failed: %@", error.localizedDescription)
        }

        throw ExtractionError.allClientsFailed(errors)
    }

    /// Extract metadata only (for creator/video record creation)
    func extractMetadata(videoId: String) async throws -> YTDLPVideoMetadata {
        // Try TV embedded first, then iOS
        let clients: [InnerTubeClient] = [.tvEmbedded, .ios, .android]
        for client in clients {
            if let data = try? await innerTubePlayerRequest(videoId: videoId, client: client),
               let json = try? parseJSON(data),
               let videoDetails = json["videoDetails"] as? [String: Any] {
                return buildMetadata(from: videoDetails, videoId: videoId)
            }
        }

        // Fallback: scrape from web page
        let url = URL(string: "https://www.youtube.com/watch?v=\(videoId)")!
        var request = URLRequest(url: url)
        request.setValue(InnerTubeClient.web.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let html = String(data: data, encoding: .utf8),
              let json = extractPlayerResponse(from: html),
              let videoDetails = json["videoDetails"] as? [String: Any] else {
            throw ExtractionError.parsingFailed("Could not extract metadata")
        }
        return buildMetadata(from: videoDetails, videoId: videoId)
    }

    private func buildMetadata(from videoDetails: [String: Any], videoId: String) -> YTDLPVideoMetadata {
        YTDLPVideoMetadata(
            id: videoDetails["videoId"] as? String ?? videoId,
            title: videoDetails["title"] as? String ?? "Unknown",
            description: videoDetails["shortDescription"] as? String,
            duration: Int(videoDetails["lengthSeconds"] as? String ?? ""),
            channelId: videoDetails["channelId"] as? String,
            channel: videoDetails["author"] as? String,
            channelUrl: nil,
            thumbnail: extractThumbnailUrl(from: videoDetails),
            uploadDate: nil,
            playlistId: nil,
            playlistTitle: nil,
            playlistIndex: nil,
            resolution: nil,
            filesize: nil,
            filesizeApprox: nil,
            viewCount: Int64(videoDetails["viewCount"] as? String ?? ""),
            likeCount: nil,
            commentCount: nil,
            ageLimit: nil,
            categories: nil,
            tags: videoDetails["keywords"] as? [String],
            liveStatus: nil,
            language: nil,
            channelFollowerCount: nil,
            uploaderUrl: nil,
            webpageUrl: "https://www.youtube.com/watch?v=\(videoId)"
        )
    }

    // MARK: - InnerTube Clients

    private enum InnerTubeClient {
        case tvEmbedded
        case ios
        case android
        case web

        var clientName: String {
            switch self {
            case .tvEmbedded: return "TVHTML5_SIMPLY_EMBEDDED_PLAYER"
            case .ios: return "IOS"
            case .android: return "ANDROID"
            case .web: return "WEB"
            }
        }

        var clientVersion: String {
            switch self {
            case .tvEmbedded: return "2.0"
            case .ios: return "20.03.02"
            case .android: return "20.03.02"
            case .web: return "2.20250316.01.00"
            }
        }

        var apiKey: String {
            switch self {
            case .tvEmbedded: return "AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8"
            case .ios: return "AIzaSyB-63vPrdThhKuerbB2N_l7Kwwcxj6yUAc"
            case .android: return "AIzaSyA8eiZmM1FaDVjRy-df2KTyQ_vz_yYM39w"
            case .web: return "AIzaSyAO_FJ2SlqU8Q4STEHLGCilw_Y9_11qcW8"
            }
        }

        var userAgent: String {
            switch self {
            case .tvEmbedded:
                return "Mozilla/5.0 (ChromiumStylePlatform) Cobalt/Version"
            case .ios:
                return "com.google.ios.youtube/20.03.02 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)"
            case .android:
                return "com.google.android.youtube/20.03.02 (Linux; U; Android 15; en_US) gzip"
            case .web:
                return "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
            }
        }

        var contextBody: [String: Any] {
            var client: [String: Any] = [
                "clientName": clientName,
                "clientVersion": clientVersion,
                "hl": "en",
            ]

            switch self {
            case .tvEmbedded:
                client["platform"] = "TV"
            case .ios:
                client["deviceMake"] = "Apple"
                client["deviceModel"] = "iPhone16,2"
                client["osName"] = "iPhone"
                client["osVersion"] = "18.3.2.22D60"
            case .android:
                client["androidSdkVersion"] = 35
                client["osName"] = "Android"
                client["osVersion"] = "15"
                client["platform"] = "MOBILE"
            case .web:
                client["platform"] = "DESKTOP"
            }

            return ["client": client]
        }

        var extraHeaders: [(String, String)] {
            switch self {
            case .tvEmbedded:
                return [
                    ("Origin", "https://www.youtube.com"),
                    ("Referer", "https://www.youtube.com/"),
                ]
            case .ios, .android:
                return []
            case .web:
                return [
                    ("Origin", "https://www.youtube.com"),
                    ("Referer", "https://www.youtube.com/"),
                    ("X-YouTube-Client-Name", "1"),
                    ("X-YouTube-Client-Version", clientVersion),
                ]
            }
        }
    }

    // MARK: - Fetch Methods

    private func fetchWithClient(
        videoId: String,
        client: InnerTubeClient,
        preferredQuality: VideoQuality
    ) async throws -> VideoInfo {
        let data = try await innerTubePlayerRequest(videoId: videoId, client: client)
        let json = try parseJSON(data)

        // Check playability
        if let playability = json["playabilityStatus"] as? [String: Any] {
            let status = playability["status"] as? String ?? ""
            if status == "ERROR" || status == "UNPLAYABLE" || status == "LOGIN_REQUIRED" {
                let reason = playability["reason"] as? String
                    ?? (playability["messages"] as? [String])?.first
                    ?? status
                throw ExtractionError.videoUnavailable(reason)
            }
        }

        guard let videoDetails = json["videoDetails"] as? [String: Any] else {
            throw ExtractionError.parsingFailed("Missing videoDetails")
        }

        guard let streamingData = json["streamingData"] as? [String: Any] else {
            throw ExtractionError.parsingFailed("Missing streamingData")
        }

        return try buildVideoInfo(
            from: videoDetails,
            streamingData: streamingData,
            videoId: videoId,
            preferredQuality: preferredQuality
        )
    }

    private func fetchFromEmbedPage(videoId: String, preferredQuality: VideoQuality) async throws -> VideoInfo {
        let url = URL(string: "https://www.youtube.com/embed/\(videoId)?html5=1")!
        var request = URLRequest(url: url)
        request.setValue(InnerTubeClient.web.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let html = String(data: data, encoding: .utf8) else {
            throw ExtractionError.parsingFailed("Could not decode embed HTML")
        }

        guard let json = extractPlayerResponse(from: html) else {
            throw ExtractionError.parsingFailed("Could not find player response in embed page")
        }

        guard let videoDetails = json["videoDetails"] as? [String: Any],
              let streamingData = json["streamingData"] as? [String: Any] else {
            throw ExtractionError.parsingFailed("Missing data in embed page response")
        }

        return try buildVideoInfo(
            from: videoDetails,
            streamingData: streamingData,
            videoId: videoId,
            preferredQuality: preferredQuality
        )
    }

    private func fetchFromWebPage(videoId: String, preferredQuality: VideoQuality) async throws -> VideoInfo {
        let url = URL(string: "https://www.youtube.com/watch?v=\(videoId)&has_verified=1&bpctr=9999999999")!
        var request = URLRequest(url: url)
        request.setValue(InnerTubeClient.web.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        // Set consent cookie to bypass consent page
        request.setValue("CONSENT=YES+cb; SOCS=CAISNQgDEitib3FfaWRlbnRpdHlmcm9udGVuZHVpc2VydmVyXzIwMjMxMTE0LjA3X3AxGgJlbiACGgYIgJnsBhAB", forHTTPHeaderField: "Cookie")

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let html = String(data: data, encoding: .utf8) else {
            throw ExtractionError.parsingFailed("Could not decode HTML")
        }

        guard let json = extractPlayerResponse(from: html) else {
            throw ExtractionError.parsingFailed("Could not find ytInitialPlayerResponse")
        }

        guard let videoDetails = json["videoDetails"] as? [String: Any],
              let streamingData = json["streamingData"] as? [String: Any] else {
            throw ExtractionError.parsingFailed("Missing videoDetails or streamingData in web response")
        }

        return try buildVideoInfo(
            from: videoDetails,
            streamingData: streamingData,
            videoId: videoId,
            preferredQuality: preferredQuality
        )
    }

    // MARK: - Build VideoInfo

    private func buildVideoInfo(
        from videoDetails: [String: Any],
        streamingData: [String: Any],
        videoId: String,
        preferredQuality: VideoQuality
    ) throws -> VideoInfo {
        let adaptiveFormats = streamingData["adaptiveFormats"] as? [[String: Any]] ?? []
        let regularFormats = streamingData["formats"] as? [[String: Any]] ?? []

        NSLog("[NativeYTExtractor] Found %d adaptive + %d regular formats", adaptiveFormats.count, regularFormats.count)

        // Log available formats for debugging
        for format in adaptiveFormats {
            let mime = format["mimeType"] as? String ?? "?"
            let height = format["height"] as? Int ?? 0
            let hasUrl = format["url"] != nil
            let hasCipher = format["signatureCipher"] != nil || format["cipher"] != nil
            NSLog("[NativeYTExtractor] Adaptive: %@ h=%d url=%@ cipher=%@", mime, height, hasUrl ? "yes" : "no", hasCipher ? "yes" : "no")
        }

        // First try: combined format (video+audio in one stream) — simplest
        if let combined = selectBestCombinedStream(from: regularFormats, quality: preferredQuality),
           let streamURL = try? extractStreamURL(from: combined) {
            return VideoInfo(
                id: videoDetails["videoId"] as? String ?? videoId,
                title: videoDetails["title"] as? String ?? "Unknown",
                description: videoDetails["shortDescription"] as? String,
                duration: Int(videoDetails["lengthSeconds"] as? String ?? ""),
                channelId: videoDetails["channelId"] as? String,
                channelName: videoDetails["author"] as? String,
                channelUrl: (videoDetails["channelId"] as? String).map { "https://www.youtube.com/channel/\($0)" },
                thumbnailUrl: extractThumbnailUrl(from: videoDetails),
                viewCount: Int64(videoDetails["viewCount"] as? String ?? ""),
                uploadDate: nil,
                streamingURL: streamURL,
                audioURL: nil,
                subtitleUrl: nil,
                resolution: combined["qualityLabel"] as? String,
                filesize: combined["contentLength"] as? Int64 ?? Int64(combined["contentLength"] as? String ?? "")
            )
        }

        // Second try: separate video + audio adaptive streams
        guard let video = selectBestVideoStream(from: adaptiveFormats, quality: preferredQuality) else {
            throw ExtractionError.noStreamsAvailable
        }

        let videoURL = try extractStreamURL(from: video)
        let audioStream = selectBestAudioStream(from: adaptiveFormats)
        var audioURL: URL? = nil
        if let audio = audioStream {
            audioURL = try? extractStreamURL(from: audio)
        }

        return VideoInfo(
            id: videoDetails["videoId"] as? String ?? videoId,
            title: videoDetails["title"] as? String ?? "Unknown",
            description: videoDetails["shortDescription"] as? String,
            duration: Int(videoDetails["lengthSeconds"] as? String ?? ""),
            channelId: videoDetails["channelId"] as? String,
            channelName: videoDetails["author"] as? String,
            channelUrl: (videoDetails["channelId"] as? String).map { "https://www.youtube.com/channel/\($0)" },
            thumbnailUrl: extractThumbnailUrl(from: videoDetails),
            viewCount: Int64(videoDetails["viewCount"] as? String ?? ""),
            uploadDate: nil,
            streamingURL: videoURL,
            audioURL: audioURL,
            subtitleUrl: nil,
            resolution: video["qualityLabel"] as? String,
            filesize: Int64(video["contentLength"] as? String ?? "")
        )
    }

    // MARK: - Network

    private func innerTubePlayerRequest(videoId: String, client: InnerTubeClient) async throws -> Data {
        let endpoint = "https://www.youtube.com/youtubei/v1/player?key=\(client.apiKey)&prettyPrint=false"
        guard let url = URL(string: endpoint) else { throw ExtractionError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(client.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")

        for (key, value) in client.extraHeaders {
            request.setValue(value, forHTTPHeaderField: key)
        }

        var body: [String: Any] = [
            "videoId": videoId,
            "context": client.contextBody,
            "contentCheckOk": true,
            "racyCheckOk": true,
        ]

        // TV embedded needs thirdParty context
        if case .tvEmbedded = client {
            body["thirdParty"] = ["embedUrl": "https://www.youtube.com/"]
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ExtractionError.networkError(NSError(domain: "HTTP", code: 0))
        }

        if httpResponse.statusCode != 200 {
            NSLog("[NativeYTExtractor] HTTP %d from %@ client", httpResponse.statusCode, client.clientName)
            throw ExtractionError.networkError(
                NSError(domain: "HTTP", code: httpResponse.statusCode,
                       userInfo: [NSLocalizedDescriptionKey: "HTTP \(httpResponse.statusCode)"])
            )
        }

        return data
    }

    // MARK: - HTML Parsing

    private func extractPlayerResponse(from html: String) -> [String: Any]? {
        // Try multiple patterns
        let patterns = [
            #"var ytInitialPlayerResponse\s*=\s*(\{.+?\})\s*;"#,
            #"ytInitialPlayerResponse\s*=\s*(\{.+?\})\s*;"#,
            #"\"playerResponse\"\s*:\s*\"(.+?)\""#,
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .dotMatchesLineSeparators),
                  let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                  let range = Range(match.range(at: 1), in: html) else { continue }

            var jsonString = String(html[range])

            // If it was escaped (from playerResponse string), unescape it
            if jsonString.contains("\\\"") {
                jsonString = jsonString.replacingOccurrences(of: "\\\"", with: "\"")
                    .replacingOccurrences(of: "\\\\", with: "\\")
            }

            guard let jsonData = jsonString.data(using: .utf8),
                  let json = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] else {
                continue
            }

            return json
        }

        return nil
    }

    // MARK: - Stream Selection

    private func selectBestCombinedStream(from formats: [[String: Any]], quality: VideoQuality) -> [String: Any]? {
        let maxHeight = quality.maxHeight
        return formats
            .filter { format in
                guard let mimeType = format["mimeType"] as? String,
                      mimeType.contains("video/mp4") else { return false }
                // Must have a direct URL (not cipher)
                guard format["url"] != nil else { return false }
                let height = format["height"] as? Int ?? 0
                return height <= maxHeight && height > 0
            }
            .sorted { ($0["height"] as? Int ?? 0) > ($1["height"] as? Int ?? 0) }
            .first
    }

    private func selectBestVideoStream(from formats: [[String: Any]], quality: VideoQuality) -> [String: Any]? {
        let maxHeight = quality.maxHeight

        // Prefer H.264 with direct URL
        let h264WithUrl = formats
            .filter { format in
                guard let mimeType = format["mimeType"] as? String,
                      mimeType.contains("video/"),
                      mimeType.contains("avc1"),
                      format["url"] != nil else { return false }
                let height = format["height"] as? Int ?? 0
                return height <= maxHeight && height > 0
            }
            .sorted { ($0["height"] as? Int ?? 0) > ($1["height"] as? Int ?? 0) }

        if let best = h264WithUrl.first { return best }

        // Any video with direct URL
        let anyWithUrl = formats
            .filter { format in
                guard let mimeType = format["mimeType"] as? String,
                      mimeType.contains("video/"),
                      format["url"] != nil else { return false }
                let height = format["height"] as? Int ?? 0
                return height <= maxHeight && height > 0
            }
            .sorted { ($0["height"] as? Int ?? 0) > ($1["height"] as? Int ?? 0) }

        if let best = anyWithUrl.first { return best }

        // Last resort: H.264 with cipher (may not work)
        return formats
            .filter { format in
                guard let mimeType = format["mimeType"] as? String,
                      mimeType.contains("video/") else { return false }
                let height = format["height"] as? Int ?? 0
                return height <= maxHeight && height > 0
            }
            .sorted { ($0["height"] as? Int ?? 0) > ($1["height"] as? Int ?? 0) }
            .first
    }

    private func selectBestAudioStream(from formats: [[String: Any]]) -> [String: Any]? {
        // Prefer m4a with direct URL
        let m4aWithUrl = formats
            .filter { format in
                guard let mimeType = format["mimeType"] as? String,
                      mimeType.contains("audio/mp4"),
                      format["url"] != nil else { return false }
                return true
            }
            .sorted { ($0["averageBitrate"] as? Int ?? $0["bitrate"] as? Int ?? 0) >
                      ($1["averageBitrate"] as? Int ?? $1["bitrate"] as? Int ?? 0) }

        if let best = m4aWithUrl.first { return best }

        // Any audio with direct URL
        return formats
            .filter { format in
                guard let mimeType = format["mimeType"] as? String,
                      (mimeType.contains("audio/mp4") || mimeType.contains("audio/webm")),
                      format["url"] != nil else { return false }
                return true
            }
            .sorted { ($0["averageBitrate"] as? Int ?? $0["bitrate"] as? Int ?? 0) >
                      ($1["averageBitrate"] as? Int ?? $1["bitrate"] as? Int ?? 0) }
            .first
    }

    // MARK: - Helpers

    private func extractStreamURL(from format: [String: Any]) throws -> URL {
        if let urlString = format["url"] as? String, let url = URL(string: urlString) {
            return url
        }

        // Some formats use signatureCipher — these won't work without JS execution
        if let cipher = format["signatureCipher"] as? String ?? format["cipher"] as? String {
            let params = parseCipherParams(cipher)
            if let urlString = params["url"], let url = URL(string: urlString) {
                NSLog("[NativeYTExtractor] WARNING: Using cipher URL without signature — may not work")
                return url
            }
        }

        throw ExtractionError.noStreamsAvailable
    }

    private func parseCipherParams(_ cipher: String) -> [String: String] {
        var params: [String: String] = [:]
        for pair in cipher.components(separatedBy: "&") {
            let parts = pair.components(separatedBy: "=")
            if parts.count == 2 {
                params[parts[0]] = parts[1].removingPercentEncoding ?? parts[1]
            }
        }
        return params
    }

    private func extractThumbnailUrl(from videoDetails: [String: Any]) -> String? {
        guard let thumbnails = videoDetails["thumbnail"] as? [String: Any],
              let thumbList = thumbnails["thumbnails"] as? [[String: Any]] else { return nil }
        return thumbList.sorted { ($0["width"] as? Int ?? 0) > ($1["width"] as? Int ?? 0) }
            .first?["url"] as? String
    }

    private func parseJSON(_ data: Data) throws -> [String: Any] {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ExtractionError.parsingFailed("Invalid JSON")
        }
        return json
    }
}

// MARK: - VideoQuality Extension

extension VideoQuality {
    var maxHeight: Int {
        switch self {
        case .p1080: return 1080
        case .p720: return 720
        case .p480: return 480
        case .audioOnly: return 0
        }
    }
}
