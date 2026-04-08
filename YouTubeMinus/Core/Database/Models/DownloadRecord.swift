import Foundation
import GRDB

struct DownloadRecord: Codable, Identifiable, Equatable {
    var id: String
    var url: String
    var urlType: String
    var status: String
    var quality: String
    var progress: Double
    var errorMessage: String?
    var createdAt: Double
    var startedAt: Double?
    var completedAt: Double?
    var videoTitle: String?
    var videoId: String?
    var channelId: String?
    var playlistId: String?
    var playlistIndex: Int?

    init(
        id: String = UUID().uuidString,
        url: String,
        urlType: String,
        status: String = "pending",
        quality: String = "1080p",
        progress: Double = 0,
        errorMessage: String? = nil,
        createdAt: Double = Date().timeIntervalSince1970,
        startedAt: Double? = nil,
        completedAt: Double? = nil,
        videoTitle: String? = nil,
        videoId: String? = nil,
        channelId: String? = nil,
        playlistId: String? = nil,
        playlistIndex: Int? = nil
    ) {
        self.id = id
        self.url = url
        self.urlType = urlType
        self.status = status
        self.quality = quality
        self.progress = progress
        self.errorMessage = errorMessage
        self.createdAt = createdAt
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.videoTitle = videoTitle
        self.videoId = videoId
        self.channelId = channelId
        self.playlistId = playlistId
        self.playlistIndex = playlistIndex
    }

    var isActive: Bool {
        status == "downloading"
    }

    var isPending: Bool {
        status == "pending"
    }

    var isCompleted: Bool {
        status == "completed"
    }

    var isFailed: Bool {
        status == "failed"
    }

    var displayTitle: String {
        videoTitle ?? url
    }

    static var preview: DownloadRecord {
        DownloadRecord(
            url: "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
            urlType: "video",
            status: "downloading",
            progress: 0.45,
            videoTitle: "Never Gonna Give You Up"
        )
    }

    static var previewList: [DownloadRecord] {
        [
            preview,
            DownloadRecord(url: "https://www.youtube.com/watch?v=9bZkp7q19f0", urlType: "video", status: "pending", videoTitle: "GANGNAM STYLE"),
            DownloadRecord(url: "https://www.youtube.com/watch?v=kJQP7kiw5Fk", urlType: "video", status: "completed", progress: 1.0, videoTitle: "Despacito"),
        ]
    }
}

extension DownloadRecord: FetchableRecord, MutablePersistableRecord {
    static let databaseTableName = "downloadQueue"
}
