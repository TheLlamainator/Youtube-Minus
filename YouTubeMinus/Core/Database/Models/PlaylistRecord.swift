import Foundation
import GRDB

struct PlaylistRecord: Codable, Identifiable, Equatable {
    var id: String
    var title: String
    var description: String?
    var creatorId: String?
    var thumbnailLocalPath: String?
    var videoCount: Int
    var addedAt: Double

    init(
        id: String,
        title: String,
        description: String? = nil,
        creatorId: String? = nil,
        thumbnailLocalPath: String? = nil,
        videoCount: Int = 0,
        addedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.creatorId = creatorId
        self.thumbnailLocalPath = thumbnailLocalPath
        self.videoCount = videoCount
        self.addedAt = addedAt
    }

    var thumbnailURL: URL? {
        guard let path = thumbnailLocalPath else { return nil }
        return URL(fileURLWithPath: path)
    }

    static var preview: PlaylistRecord {
        PlaylistRecord(
            id: "PLrAXtmErZgOeiKm4sgNOknGvNjby9efdf",
            title: "Rick Astley - Greatest Hits",
            creatorId: "UCuAXFkgsw1L7xaCfnd5JJOw",
            videoCount: 12
        )
    }

    static var previewList: [PlaylistRecord] {
        [
            preview,
            PlaylistRecord(id: "PL2", title: "Music Videos 2024", videoCount: 47),
            PlaylistRecord(id: "PL3", title: "Tech Tutorials", videoCount: 23),
        ]
    }
}

extension PlaylistRecord: FetchableRecord, MutablePersistableRecord {
    static let databaseTableName = "playlists"
}
