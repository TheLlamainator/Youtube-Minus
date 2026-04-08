import Foundation

class CreatorService {
    private let db: DatabaseManager

    init(db: DatabaseManager) {
        self.db = db
    }

    func getOrCreateCreator(from metadata: YTDLPVideoMetadata) throws -> CreatorRecord? {
        guard let channelId = metadata.channelId else { return nil }

        if let existing = try db.fetchCreator(id: channelId) {
            return existing
        }

        guard let creator = MetadataExtractor.extractCreator(from: metadata) else {
            return nil
        }

        try db.saveCreator(creator)
        return creator
    }

    func allCreators() throws -> [CreatorRecord] {
        try db.fetchAllCreators()
    }

    func creator(id: String) throws -> CreatorRecord? {
        try db.fetchCreator(id: id)
    }

    func videoCount(for creatorId: String) throws -> Int {
        try db.videoCount(creatorId: creatorId)
    }

    func storageSize(for creatorId: String) -> Int64 {
        FileSystemHelper.totalSize(for: creatorId)
    }

    func deleteCreatorAndVideos(creatorId: String) throws {
        let videos = try db.fetchVideos(creatorId: creatorId)
        for video in videos {
            try db.deleteVideo(id: video.id)
        }
        try FileSystemHelper.deleteCreatorFiles(channelId: creatorId)
        try db.write { db in
            try db.execute(sql: "DELETE FROM creators WHERE id = ?", arguments: [creatorId])
        }
    }

    struct CreatorWithStats: Identifiable {
        let creator: CreatorRecord
        let videoCount: Int
        let storageBytes: Int64

        var id: String { creator.id }

        var formattedStorage: String {
            ByteCountFormatter.string(fromByteCount: storageBytes, countStyle: .file)
        }
    }

    func creatorsWithStats() throws -> [CreatorWithStats] {
        let creators = try db.fetchAllCreators()
        return creators.map { creator in
            let count = (try? db.videoCount(creatorId: creator.id)) ?? 0
            let storage = FileSystemHelper.totalSize(for: creator.id)
            return CreatorWithStats(creator: creator, videoCount: count, storageBytes: storage)
        }
    }
}
