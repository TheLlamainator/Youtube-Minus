import Foundation

struct MetadataExtractor {

    /// Convert yt-dlp metadata to a CreatorRecord
    static func extractCreator(from metadata: YTDLPVideoMetadata) -> CreatorRecord? {
        guard let channelId = metadata.channelId,
              let channelName = metadata.channel else {
            return nil
        }

        return CreatorRecord(
            id: channelId,
            name: channelName,
            avatarUrl: nil,
            bannerUrl: nil,
            subscriberCount: metadata.channelFollowerCount.flatMap { Int($0) },
            addedAt: Date().timeIntervalSince1970
        )
    }

    /// Convert yt-dlp metadata to a VideoRecord (pre-download, no local paths)
    static func extractVideoRecord(from metadata: YTDLPVideoMetadata) -> VideoRecord {
        VideoRecord(
            id: metadata.id,
            title: metadata.title,
            description: metadata.description,
            durationSeconds: metadata.duration,
            creatorId: metadata.channelId,
            uploadDate: metadata.uploadDate,
            viewCount: metadata.viewCount,
            likeCount: metadata.likeCount,
            commentCount: metadata.commentCount,
            categories: metadata.categories?.joined(separator: ", "),
            tags: metadata.tags?.prefix(20).joined(separator: ", "),
            language: metadata.language,
            webpageUrl: metadata.webpageUrl,
            addedAt: Date().timeIntervalSince1970
        )
    }

    /// Convert yt-dlp metadata to a PlaylistRecord
    static func extractPlaylist(from metadataList: [YTDLPVideoMetadata]) -> PlaylistRecord? {
        guard let first = metadataList.first,
              let playlistId = first.playlistId,
              let playlistTitle = first.playlistTitle else {
            return nil
        }

        return PlaylistRecord(
            id: playlistId,
            title: playlistTitle,
            creatorId: first.channelId,
            videoCount: metadataList.count,
            addedAt: Date().timeIntervalSince1970
        )
    }

    /// Update a VideoRecord with download result paths
    static func updateVideoWithDownload(
        video: VideoRecord,
        result: DownloadedVideoResult,
        channelId: String?
    ) -> VideoRecord {
        var updated = video
        updated.localFilePath = result.videoFilePath.path
        updated.thumbnailLocalPath = result.thumbnailPath?.path
        updated.subtitlePath = result.subtitlePath?.path
        updated.fileSizeBytes = result.fileSizeBytes
        updated.resolution = result.resolution
        updated.creatorId = channelId ?? result.channelId ?? video.creatorId
        updated.downloadCompletedAt = Date().timeIntervalSince1970
        return updated
    }

    /// Estimate total download size for a list of videos
    static func estimatedSize(metadataList: [YTDLPVideoMetadata]) -> Int64 {
        metadataList.reduce(0) { total, meta in
            total + (meta.filesizeApprox ?? meta.filesize ?? 200_000_000) // default 200MB estimate
        }
    }
}
