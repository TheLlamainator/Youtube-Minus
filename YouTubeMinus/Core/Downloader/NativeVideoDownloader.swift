import Foundation
import AVFoundation
import UIKit

/// Downloads video and audio streams from URLs obtained by NativeYTExtractor,
/// then muxes them into a single .mp4 file using AVAssetExportSession.
class NativeVideoDownloader {

    struct DownloadProgress {
        let bytesWritten: Int64
        let totalBytes: Int64
        var fraction: Double {
            totalBytes > 0 ? Double(bytesWritten) / Double(totalBytes) : 0
        }
    }

    enum DownloadError: LocalizedError {
        case downloadFailed(String)
        case muxingFailed(String)
        case cancelled

        var errorDescription: String? {
            switch self {
            case .downloadFailed(let msg): return "Download failed: \(msg)"
            case .muxingFailed(let msg): return "Muxing failed: \(msg)"
            case .cancelled: return "Download was cancelled"
            }
        }
    }

    /// Download video (and optionally audio) streams, mux if needed, and return a DownloadedVideoResult.
    func download(
        videoInfo: NativeYTExtractor.VideoInfo,
        quality: VideoQuality,
        outputDirectory: URL,
        downloadSubtitles: Bool = true,
        progressHandler: @escaping @Sendable (Double) -> Void
    ) async throws -> DownloadedVideoResult {
        let fm = FileManager.default
        if !fm.fileExists(atPath: outputDirectory.path) {
            try fm.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        }

        let videoId = videoInfo.id
        let finalPath = outputDirectory.appendingPathComponent("\(videoId).mp4")

        if videoInfo.audioURL == nil {
            // Combined stream — single download
            try await downloadFile(
                from: videoInfo.streamingURL,
                to: finalPath,
                progressHandler: progressHandler
            )
        } else {
            // Separate video + audio — download both then mux
            let tempVideoPath = outputDirectory.appendingPathComponent("\(videoId)_video.mp4")
            let tempAudioPath = outputDirectory.appendingPathComponent("\(videoId)_audio.m4a")

            // Download video (70% of progress) and audio (30% of progress)
            try await downloadFile(
                from: videoInfo.streamingURL,
                to: tempVideoPath,
                progressHandler: { p in progressHandler(p * 0.45) }
            )

            if let audioURL = videoInfo.audioURL {
                try await downloadFile(
                    from: audioURL,
                    to: tempAudioPath,
                    progressHandler: { p in progressHandler(0.45 + p * 0.25) }
                )

                // Mux video + audio
                progressHandler(0.70)
                try await muxVideoAndAudio(
                    videoPath: tempVideoPath,
                    audioPath: tempAudioPath,
                    outputPath: finalPath
                )
                progressHandler(0.90)

                // Clean up temp files
                try? fm.removeItem(at: tempVideoPath)
                try? fm.removeItem(at: tempAudioPath)
            } else {
                // No audio after all, just rename video
                try fm.moveItem(at: tempVideoPath, to: finalPath)
            }
        }

        // Download thumbnail
        var thumbnailPath: URL? = nil
        if let thumbUrlStr = videoInfo.thumbnailUrl, let thumbUrl = URL(string: thumbUrlStr) {
            let thumbDest = outputDirectory.appendingPathComponent("\(videoId).jpg")
            if let (data, _) = try? await URLSession.shared.data(from: thumbUrl),
               UIImage(data: data) != nil {
                try? data.write(to: thumbDest)
                thumbnailPath = thumbDest
            }
        }

        // Download subtitles — prefer yt-dlp's extracted URL, fall back to scraping
        var subtitlePath: URL? = nil
        if downloadSubtitles {
            if let urlStr = videoInfo.subtitleUrl, let subtitleURL = URL(string: urlStr) {
                let destPath = outputDirectory.appendingPathComponent("\(videoId).en.vtt")
                subtitlePath = try? await downloadSubtitleFile(from: subtitleURL, to: destPath)
            }
            if subtitlePath == nil {
                subtitlePath = try? await fetchSubtitles(videoId: videoId, outputDirectory: outputDirectory)
            }
        }

        progressHandler(1.0)

        let fileSize = (try? fm.attributesOfItem(atPath: finalPath.path)[.size] as? Int64) ?? videoInfo.filesize

        return DownloadedVideoResult(
            videoId: videoId,
            channelId: videoInfo.channelId,
            videoFilePath: finalPath,
            thumbnailPath: thumbnailPath,
            subtitlePath: subtitlePath,
            resolution: videoInfo.resolution,
            fileSizeBytes: fileSize
        )
    }

    // MARK: - File Download (Range-based chunked)

    /// Download a file using HTTP Range requests in chunks.
    /// YouTube throttles single-request downloads and drops connections,
    /// so we download in ~10MB chunks with automatic retry on failure.
    private func downloadFile(
        from url: URL,
        to destination: URL,
        progressHandler: @escaping (Double) -> Void
    ) async throws {
        let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"

        // First, get the total content length with a HEAD request
        var headRequest = URLRequest(url: url)
        headRequest.httpMethod = "HEAD"
        headRequest.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        headRequest.timeoutInterval = 30

        let (_, headResponse) = try await URLSession.shared.data(for: headRequest)
        guard let httpHead = headResponse as? HTTPURLResponse,
              (200...299).contains(httpHead.statusCode) else {
            let code = (headResponse as? HTTPURLResponse)?.statusCode ?? 0
            throw DownloadError.downloadFailed("HTTP \(code) on HEAD request")
        }

        let totalBytes = httpHead.expectedContentLength
        guard totalBytes > 0 else {
            // Fallback: single request if server doesn't report content length
            try await downloadFileSingleRequest(from: url, to: destination, progressHandler: progressHandler)
            return
        }

        NSLog("[NativeDownloader] Starting chunked download: %lld bytes from %@", totalBytes, url.host ?? "unknown")

        // Create or truncate the destination file
        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let fileHandle = try FileHandle(forWritingTo: destination)
        defer { try? fileHandle.close() }

        let chunkSize: Int64 = 10_485_760 // 10MB chunks
        var offset: Int64 = 0
        let maxRetries = 3

        while offset < totalBytes {
            try Task.checkCancellation()

            let end = min(offset + chunkSize - 1, totalBytes - 1)
            var success = false

            for attempt in 1...maxRetries {
                do {
                    var request = URLRequest(url: url)
                    request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
                    request.setValue("bytes=\(offset)-\(end)", forHTTPHeaderField: "Range")
                    request.timeoutInterval = 60

                    let (data, response) = try await URLSession.shared.data(for: request)

                    guard let httpResponse = response as? HTTPURLResponse,
                          (200...299).contains(httpResponse.statusCode) || httpResponse.statusCode == 206 else {
                        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                        throw DownloadError.downloadFailed("HTTP \(code)")
                    }

                    try fileHandle.seek(toOffset: UInt64(offset))
                    fileHandle.write(data)

                    offset += Int64(data.count)
                    let progress = Double(offset) / Double(totalBytes)
                    progressHandler(min(progress, 1.0))
                    success = true
                    break
                } catch is CancellationError {
                    throw DownloadError.cancelled
                } catch {
                    if attempt == maxRetries {
                        throw error
                    }
                    NSLog("[NativeDownloader] Chunk retry %d/%d at offset %lld: %@", attempt, maxRetries, offset, error.localizedDescription)
                    try await Task.sleep(nanoseconds: UInt64(attempt) * 1_000_000_000) // backoff
                }
            }

            if !success {
                throw DownloadError.downloadFailed("Failed after \(maxRetries) retries at offset \(offset)")
            }
        }

        NSLog("[NativeDownloader] Download complete: %lld bytes", offset)
        progressHandler(1.0)
    }

    /// Fallback single-request download for when content length is unknown
    private func downloadFileSingleRequest(
        from url: URL,
        to destination: URL,
        progressHandler: @escaping (Double) -> Void
    ) async throws {
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_5_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 300

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw DownloadError.downloadFailed("HTTP \(code)")
        }

        try data.write(to: destination)
        progressHandler(1.0)
    }

    // MARK: - Muxing

    private func muxVideoAndAudio(videoPath: URL, audioPath: URL, outputPath: URL) async throws {
        let videoAsset = AVURLAsset(url: videoPath)
        let audioAsset = AVURLAsset(url: audioPath)

        let composition = AVMutableComposition()

        // Add video track
        guard let videoTrack = try await videoAsset.loadTracks(withMediaType: .video).first,
              let compositionVideoTrack = composition.addMutableTrack(
                  withMediaType: .video,
                  preferredTrackID: kCMPersistentTrackID_Invalid
              ) else {
            throw DownloadError.muxingFailed("Could not create video track")
        }

        let videoDuration = try await videoAsset.load(.duration)
        try compositionVideoTrack.insertTimeRange(
            CMTimeRange(start: .zero, duration: videoDuration),
            of: videoTrack,
            at: .zero
        )

        // Add audio track
        if let audioTrack = try await audioAsset.loadTracks(withMediaType: .audio).first,
           let compositionAudioTrack = composition.addMutableTrack(
               withMediaType: .audio,
               preferredTrackID: kCMPersistentTrackID_Invalid
           ) {
            let audioDuration = try await audioAsset.load(.duration)
            let insertDuration = CMTimeMinimum(videoDuration, audioDuration)
            try compositionAudioTrack.insertTimeRange(
                CMTimeRange(start: .zero, duration: insertDuration),
                of: audioTrack,
                at: .zero
            )
        }

        // AVAssetExportSession cannot overwrite an existing file
        try? FileManager.default.removeItem(at: outputPath)

        guard let exportSession = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough) else {
            throw DownloadError.muxingFailed("Could not create export session")
        }

        exportSession.outputURL = outputPath
        exportSession.outputFileType = .mp4

        await exportSession.export()

        switch exportSession.status {
        case .completed:
            return
        case .failed:
            throw DownloadError.muxingFailed(exportSession.error?.localizedDescription ?? "Unknown error")
        case .cancelled:
            throw DownloadError.cancelled
        default:
            throw DownloadError.muxingFailed("Export ended with status: \(exportSession.status.rawValue)")
        }
    }

    // MARK: - Subtitles

    /// Download a subtitle file directly from a known URL (e.g. from yt-dlp extraction).
    private func downloadSubtitleFile(from url: URL, to destination: URL) async throws -> URL? {
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_5_1 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 30

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200, data.count > 20 else {
            return nil
        }
        try data.write(to: destination)
        NSLog("[NativeDownloader] Downloaded subtitle (%d bytes) to %@", data.count, destination.lastPathComponent)
        return destination
    }

    private func fetchSubtitles(videoId: String, outputDirectory: URL) async throws -> URL? {
        // Try fetching auto-generated English subtitles from YouTube's timedtext API
        let subtitleURL = "https://www.youtube.com/api/timedtext?v=\(videoId)&lang=en&fmt=vtt"
        guard let url = URL(string: subtitleURL) else { return nil }

        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200,
              data.count > 50 else {
            // Try auto-generated captions
            return try await downloadAutoSubtitles(videoId: videoId, outputDirectory: outputDirectory)
        }

        let destPath = outputDirectory.appendingPathComponent("\(videoId).en.vtt")
        try data.write(to: destPath)
        return destPath
    }

    private func downloadAutoSubtitles(videoId: String, outputDirectory: URL) async throws -> URL? {
        // Fetch the watch page to get subtitle track URLs
        let watchURL = URL(string: "https://www.youtube.com/watch?v=\(videoId)")!
        var request = URLRequest(url: watchURL)
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36", forHTTPHeaderField: "User-Agent")

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let html = String(data: data, encoding: .utf8) else { return nil }

        // Extract captions player response
        let pattern = #""captionTracks":\[(\{[^\]]+\})\]"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
              let range = Range(match.range(at: 1), in: html) else {
            return nil
        }

        let captionJSON = "[\(String(html[range]))]"
        guard let jsonData = captionJSON.data(using: .utf8),
              let tracks = try? JSONSerialization.jsonObject(with: jsonData) as? [[String: Any]] else {
            return nil
        }

        // Find English caption track
        let englishTrack = tracks.first { track in
            let lang = track["languageCode"] as? String ?? ""
            return lang.hasPrefix("en")
        } ?? tracks.first

        guard let track = englishTrack,
              var baseUrlStr = track["baseUrl"] as? String else { return nil }

        // Request VTT format
        if !baseUrlStr.contains("fmt=") {
            baseUrlStr += "&fmt=vtt"
        }

        guard let captionURL = URL(string: baseUrlStr) else { return nil }

        let (captionData, captionResponse) = try await URLSession.shared.data(from: captionURL)
        guard let httpResponse = captionResponse as? HTTPURLResponse,
              httpResponse.statusCode == 200,
              captionData.count > 50 else { return nil }

        let destPath = outputDirectory.appendingPathComponent("\(videoId).en.vtt")
        try captionData.write(to: destPath)
        return destPath
    }
}
