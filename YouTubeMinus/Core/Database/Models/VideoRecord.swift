import Foundation
import GRDB

struct VideoRecord: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var description: String?
    var durationSeconds: Int?
    var creatorId: String?
    var playlistId: String?
    var playlistIndex: Int?
    var localFilePath: String?
    var thumbnailLocalPath: String?
    var subtitlePath: String?
    var fileSizeBytes: Int64?
    var resolution: String?
    var uploadDate: String?
    var viewCount: Int64?
    var likeCount: Int64?
    var commentCount: Int64?
    var categories: String?
    var tags: String?
    var language: String?
    var webpageUrl: String?
    var watchProgressSeconds: Double
    var isWatched: Bool
    var downloadCompletedAt: Double?
    var addedAt: Double

    init(
        id: String,
        title: String,
        description: String? = nil,
        durationSeconds: Int? = nil,
        creatorId: String? = nil,
        playlistId: String? = nil,
        playlistIndex: Int? = nil,
        localFilePath: String? = nil,
        thumbnailLocalPath: String? = nil,
        subtitlePath: String? = nil,
        fileSizeBytes: Int64? = nil,
        resolution: String? = nil,
        uploadDate: String? = nil,
        viewCount: Int64? = nil,
        likeCount: Int64? = nil,
        commentCount: Int64? = nil,
        categories: String? = nil,
        tags: String? = nil,
        language: String? = nil,
        webpageUrl: String? = nil,
        watchProgressSeconds: Double = 0,
        isWatched: Bool = false,
        downloadCompletedAt: Double? = nil,
        addedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.durationSeconds = durationSeconds
        self.creatorId = creatorId
        self.playlistId = playlistId
        self.playlistIndex = playlistIndex
        self.localFilePath = localFilePath
        self.thumbnailLocalPath = thumbnailLocalPath
        self.subtitlePath = subtitlePath
        self.fileSizeBytes = fileSizeBytes
        self.resolution = resolution
        self.uploadDate = uploadDate
        self.viewCount = viewCount
        self.likeCount = likeCount
        self.commentCount = commentCount
        self.categories = categories
        self.tags = tags
        self.language = language
        self.webpageUrl = webpageUrl
        self.watchProgressSeconds = watchProgressSeconds
        self.isWatched = isWatched
        self.downloadCompletedAt = downloadCompletedAt
        self.addedAt = addedAt
    }

    var formattedDuration: String {
        guard let seconds = durationSeconds else { return "--:--" }
        return DurationFormatter.format(seconds: seconds)
    }

    var formattedFileSize: String {
        guard let bytes = fileSizeBytes else { return "" }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    var watchProgress: Double {
        guard let duration = durationSeconds, duration > 0 else { return 0 }
        return watchProgressSeconds / Double(duration)
    }

    var localFileURL: URL? {
        guard let path = localFilePath else { return nil }
        return Self.resolveURL(from: path)
    }

    var thumbnailURL: URL? {
        guard let path = thumbnailLocalPath else { return nil }
        return Self.resolveURL(from: path)
    }

    var subtitleURL: URL? {
        guard let path = subtitlePath else { return nil }
        return Self.resolveURL(from: path)
    }

    /// Resolves a stored path to a URL. Handles both absolute paths (legacy)
    /// and relative paths (from Documents root). If an absolute path doesn't
    /// exist but contains a known relative portion (Documents/Library/...),
    /// it rebases it onto the current container's Documents directory.
    private static func resolveURL(from path: String) -> URL? {
        let url = URL(fileURLWithPath: path)
        if FileManager.default.fileExists(atPath: path) {
            return url
        }
        // Try to extract relative path after "Documents/" and rebase
        if let range = path.range(of: "Documents/Library/") {
            let relativePart = String(path[range.upperBound...])
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let rebased = documents.appendingPathComponent("Library").appendingPathComponent(relativePart)
            if FileManager.default.fileExists(atPath: rebased.path) {
                return rebased
            }
        }
        return url
    }

    static var preview: VideoRecord {
        VideoRecord(
            id: "dQw4w9WgXcQ",
            title: "Never Gonna Give You Up",
            description: "The official video for Rick Astley's classic hit.",
            durationSeconds: 213,
            creatorId: "UCuAXFkgsw1L7xaCfnd5JJOw",
            watchProgressSeconds: 45,
            isWatched: false
        )
    }

    static var previewList: [VideoRecord] {
        [
            preview,
            VideoRecord(id: "9bZkp7q19f0", title: "PSY - GANGNAM STYLE", durationSeconds: 252, creatorId: "UCrDkAvwZum-UTjHmzDI2iIw"),
            VideoRecord(id: "kJQP7kiw5Fk", title: "Luis Fonsi - Despacito ft. Daddy Yankee", durationSeconds: 282, creatorId: "UCLp8RBhQHu9wSsq62j_Md6A"),
        ]
    }
}

extension VideoRecord: FetchableRecord, MutablePersistableRecord {
    static let databaseTableName = "videos"
}
