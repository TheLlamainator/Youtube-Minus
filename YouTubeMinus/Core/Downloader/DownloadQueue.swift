import Foundation
import Combine
import UIKit

class DownloadQueue: ObservableObject {
    @Published var activeItems: [DownloadRecord] = []
    @Published var queuedItems: [DownloadRecord] = []
    @Published var completedItems: [DownloadRecord] = []
    @Published var failedItems: [DownloadRecord] = []

    private let db: DatabaseManager
    private let ytdlpService = YTDLPService()
    private let nativeDownloader = NativeVideoDownloader()
    private var activeTasks: [String: Task<Void, Never>] = [:]

    private var maxConcurrent: Int {
        let stored = UserDefaults.standard.integer(forKey: "maxConcurrentDownloads")
        let value = stored == 0 ? 2 : stored
        return Swift.max(1, Swift.min(value, 5))
    }

    init(db: DatabaseManager) {
        self.db = db
        refreshState()
    }

    // MARK: - Public Interface

    /// Enqueue a single video URL
    func enqueueVideo(url: String, quality: VideoQuality, metadata: YTDLPVideoMetadata? = nil) throws {
        let download = DownloadRecord(
            url: url,
            urlType: "video",
            quality: quality.rawValue,
            videoTitle: metadata?.title,
            videoId: metadata?.id,
            channelId: metadata?.channelId
        )

        try db.saveDownload(download)
        refreshStateAndProcess()
    }

    /// Enqueue multiple videos from a playlist
    func enqueuePlaylist(
        metadataList: [YTDLPVideoMetadata],
        quality: VideoQuality,
        playlistId: String?
    ) throws {
        // Save the PlaylistRecord if we have playlist info
        if let playlist = MetadataExtractor.extractPlaylist(from: metadataList) {
            try db.savePlaylist(playlist)
        }

        for (index, meta) in metadataList.enumerated() {
            let videoURL = "https://www.youtube.com/watch?v=\(meta.id)"
            let download = DownloadRecord(
                url: videoURL,
                urlType: "video",
                quality: quality.rawValue,
                videoTitle: meta.title,
                videoId: meta.id,
                channelId: meta.channelId,
                playlistId: meta.playlistId ?? playlistId,
                playlistIndex: meta.playlistIndex ?? (index + 1)
            )
            try db.saveDownload(download)
        }

        refreshStateAndProcess()
    }

    /// Process next items in queue up to max concurrent limit
    func processNext() {
        let activeCount = activeTasks.count
        guard activeCount < maxConcurrent else { return }

        let slotsAvailable = maxConcurrent - activeCount
        let pending = queuedItems.prefix(slotsAvailable)

        for item in pending {
            startDownload(item)
        }
    }

    /// Cancel a specific download
    func cancel(downloadId: String) {
        activeTasks[downloadId]?.cancel()
        activeTasks.removeValue(forKey: downloadId)

        do {
            try db.updateDownloadStatus(id: downloadId, status: "cancelled")
        } catch {
            print("Failed to update download status: \(error)")
        }

        refreshState()
        processNext()
    }

    /// Cancel all active downloads
    func cancelAll() {
        for (id, task) in activeTasks {
            task.cancel()
            try? db.updateDownloadStatus(id: id, status: "cancelled")
        }
        activeTasks.removeAll()
        refreshState()
    }

    /// Pause all (used for backgrounding)
    func pauseAll() {
        for (id, task) in activeTasks {
            task.cancel()
            try? db.updateDownloadStatus(id: id, status: "pending")
            try? db.updateDownloadProgress(id: id, progress: 0)
        }
        activeTasks.removeAll()
        refreshState()
    }

    /// Resume interrupted downloads on app relaunch
    func resumeInterrupted() throws {
        let interrupted = try db.fetchDownloads(status: "downloading")
        for var download in interrupted {
            download.status = "pending"
            download.progress = 0
            try db.saveDownload(download)
        }
        refreshStateAndProcess()
    }

    /// Delete a download record
    func deleteDownload(id: String) {
        cancel(downloadId: id)
        try? db.deleteDownload(id: id)
        refreshState()
    }

    /// Clear completed downloads
    func clearCompleted() {
        try? db.deleteAllCompletedDownloads()
        refreshState()
    }

    // MARK: - Private

    private func startDownload(_ download: DownloadRecord) {
        let task = Task { [weak self] in
            guard let self = self else { return }

            var record = download
            record.status = "downloading"
            record.startedAt = Date().timeIntervalSince1970
            try? self.db.saveDownload(record)
            self.refreshState()

            // Begin background task + silent audio to keep app alive while screen is locked.
            // The `audio` UIBackgroundModes entry in Info.plist allows indefinite background
            // execution as long as audio is actively playing.
            BackgroundAudio.shared.acquire()
            var backgroundTaskId: UIBackgroundTaskIdentifier = .invalid
            backgroundTaskId = UIApplication.shared.beginBackgroundTask {
                UIApplication.shared.endBackgroundTask(backgroundTaskId)
            }

            do {
                let quality = VideoQuality(rawValue: download.quality) ?? .p1080
                let downloadSubs = UserDefaults.standard.object(forKey: "downloadSubtitles_preference") as? Bool ?? true
                let downloadId = download.id

                let progressHandler: @Sendable (Double) -> Void = { [weak self] progress in
                    Task { @MainActor [weak self] in
                        try? self?.db.updateDownloadProgress(id: downloadId, progress: progress)
                        if let idx = self?.activeItems.firstIndex(where: { $0.id == downloadId }) {
                            self?.activeItems[idx].progress = progress
                        }
                    }
                }

                try await self.performDownload(
                    download: download,
                    quality: quality,
                    downloadSubtitles: downloadSubs,
                    progressHandler: progressHandler
                )

                // Mark download as completed
                record.status = "completed"
                record.progress = 1.0
                record.completedAt = Date().timeIntervalSince1970
                try self.db.saveDownload(record)

            } catch is CancellationError {
                record.status = "cancelled"
                try? self.db.saveDownload(record)
            } catch {
                record.status = "failed"
                record.errorMessage = error.localizedDescription
                try? self.db.saveDownload(record)
            }

            self.activeTasks.removeValue(forKey: download.id)
            self.refreshState()
            self.processNext()

            BackgroundAudio.shared.release()
            UIApplication.shared.endBackgroundTask(backgroundTaskId)
        }

        activeTasks[download.id] = task
    }

    private func performDownload(
        download: DownloadRecord,
        quality: VideoQuality,
        downloadSubtitles: Bool,
        progressHandler: @escaping @Sendable (Double) -> Void
    ) async throws {
        let url = download.url

        // Extract video info via yt-dlp (embedded Python)
        NSLog("[DownloadQueue] Extracting video info via yt-dlp for: %@", url)
        let extracted = try await ytdlpService.extractVideo(url: url, quality: quality)

        // Determine streaming URLs
        guard let streamingURL = extracted.videoStreamURL ?? extracted.combinedStreamURL else {
            throw NSError(domain: "DownloadQueue", code: 1,
                         userInfo: [NSLocalizedDescriptionKey: "No streaming URL found by yt-dlp"])
        }

        // Build VideoInfo for the native downloader
        let videoInfo = NativeYTExtractor.VideoInfo(
            id: extracted.id,
            title: extracted.title,
            description: extracted.description,
            duration: extracted.duration,
            channelId: extracted.channelId,
            channelName: extracted.channelName,
            channelUrl: extracted.channelUrl,
            thumbnailUrl: extracted.thumbnailUrl,
            viewCount: extracted.viewCount,
            uploadDate: extracted.uploadDate,
            streamingURL: streamingURL,
            audioURL: extracted.audioStreamURL,
            subtitleUrl: extracted.subtitleUrl,
            resolution: extracted.resolution.map { "\($0)p" },
            filesize: extracted.filesize
        )

        // Build metadata for creator/video record
        let metadata = YTDLPVideoMetadata(
            id: extracted.id,
            title: extracted.title,
            description: extracted.description,
            duration: extracted.duration,
            channelId: extracted.channelId,
            channel: extracted.channelName,
            channelUrl: extracted.channelUrl,
            thumbnail: extracted.thumbnailUrl,
            uploadDate: extracted.uploadDate,
            playlistId: download.playlistId,
            playlistTitle: nil,
            playlistIndex: download.playlistIndex,
            resolution: extracted.resolution.map { "\($0)p" },
            filesize: extracted.filesize,
            filesizeApprox: nil,
            viewCount: extracted.viewCount,
            likeCount: nil,
            commentCount: nil,
            ageLimit: nil,
            categories: nil,
            tags: nil,
            liveStatus: nil,
            language: nil,
            channelFollowerCount: nil,
            uploaderUrl: extracted.channelUrl,
            webpageUrl: url
        )

        // Handle creator
        try await handleCreator(from: metadata, channelUrl: extracted.channelUrl)

        let channelId = extracted.channelId ?? "unknown"
        try FileSystemHelper.ensureDirectory(for: channelId, videoId: extracted.id)
        let outputDir = FileSystemHelper.directory(for: channelId, videoId: extracted.id)

        // Download using native downloader (URLSession + AVAssetExportSession muxing)
        let result = try await nativeDownloader.download(
            videoInfo: videoInfo,
            quality: quality,
            outputDirectory: outputDir,
            downloadSubtitles: downloadSubtitles,
            progressHandler: progressHandler
        )

        // Create video record
        var videoRecord = MetadataExtractor.extractVideoRecord(from: metadata)
        videoRecord = MetadataExtractor.updateVideoWithDownload(
            video: videoRecord,
            result: result,
            channelId: channelId
        )
        videoRecord.playlistId = download.playlistId
        videoRecord.playlistIndex = download.playlistIndex

        try db.saveVideo(videoRecord)
    }

    // MARK: - Shared Helpers

    private func handleCreator(from metadata: YTDLPVideoMetadata, channelUrl: String?) async throws {
        guard let creator = MetadataExtractor.extractCreator(from: metadata) else { return }
        let channelId = creator.id
        try FileSystemHelper.ensureDirectory(for: channelId)

        let existing = try? db.fetchCreator(id: channelId)
        if existing == nil {
            var creatorToSave = creator
            if let channelUrl = channelUrl {
                if let avatarPath = await downloadChannelAvatar(channelUrl: channelUrl, channelId: channelId) {
                    creatorToSave.avatarLocalPath = avatarPath
                }
            }
            try db.saveCreator(creatorToSave)
        } else if existing?.avatarLocalPath == nil, let channelUrl = channelUrl {
            if let avatarPath = await downloadChannelAvatar(channelUrl: channelUrl, channelId: channelId) {
                var updated = existing!
                updated.avatarLocalPath = avatarPath
                try db.saveCreator(updated)
            }
        }
    }

    private static func extractVideoId(from url: String) -> String? {
        // Handle various YouTube URL formats
        if let urlObj = URLComponents(string: url) {
            // ?v=VIDEO_ID
            if let v = urlObj.queryItems?.first(where: { $0.name == "v" })?.value {
                return v
            }
            // youtu.be/VIDEO_ID
            if urlObj.host == "youtu.be" {
                return String(urlObj.path.dropFirst())
            }
        }
        return nil
    }

    /// Download a channel's avatar image from YouTube
    private func downloadChannelAvatar(channelUrl: String, channelId: String) async -> String? {
        do {
            // Fetch the channel page HTML
            guard let url = URL(string: channelUrl) else { return nil }
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let html = String(data: data, encoding: .utf8) else { return nil }

            // Extract og:image URL from HTML meta tags
            let pattern = #"<meta\s+property=["\']og:image["\']\s+content=["\']([^"\']+)["\']"#
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                  let range = Range(match.range(at: 1), in: html) else { return nil }

            let avatarURLString = String(html[range])
            guard let avatarURL = URL(string: avatarURLString) else { return nil }

            // Download the avatar image
            let (imageData, _) = try await URLSession.shared.data(from: avatarURL)
            guard UIImage(data: imageData) != nil else { return nil }

            // Save to local storage
            let destPath = FileSystemHelper.creatorAvatarFile(channelId: channelId)
            try imageData.write(to: destPath)
            NSLog("[DownloadQueue] Downloaded avatar for channel %@", channelId)
            return destPath.path
        } catch {
            NSLog("[DownloadQueue] Failed to download avatar: %@", error.localizedDescription)
            return nil
        }
    }

    func refreshState() {
        let update = {
            do {
                self.activeItems = try self.db.fetchDownloads(status: "downloading")
                self.queuedItems = try self.db.fetchDownloads(status: "pending")
                self.completedItems = try self.db.fetchDownloads(status: "completed")
                self.failedItems = try self.db.fetchDownloads(status: "failed")
            } catch {
                print("Failed to refresh download state: \(error)")
            }
        }
        if Thread.isMainThread {
            update()
        } else {
            DispatchQueue.main.async { update() }
        }
    }

    /// Refresh state then process queue — ensures queuedItems is populated before processNext runs
    private func refreshStateAndProcess() {
        let doWork = {
            do {
                self.activeItems = try self.db.fetchDownloads(status: "downloading")
                self.queuedItems = try self.db.fetchDownloads(status: "pending")
                self.completedItems = try self.db.fetchDownloads(status: "completed")
                self.failedItems = try self.db.fetchDownloads(status: "failed")
            } catch {
                print("Failed to refresh download state: \(error)")
            }
            self.processNext()
        }
        if Thread.isMainThread {
            doWork()
        } else {
            DispatchQueue.main.async { doWork() }
        }
    }
}
