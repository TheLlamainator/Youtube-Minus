import Foundation
import GRDB
import Combine

final class DatabaseManager {
    private let dbQueue: DatabaseQueue

    init() throws {
        let databaseURL = try FileManager.default
            .url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("youtubeminus.sqlite")

        var config = Configuration()
        config.foreignKeysEnabled = true
        config.prepareDatabase { db in
            db.trace { print("SQL: \($0)") }
        }

        dbQueue = try DatabaseQueue(path: databaseURL.path, configuration: config)
    }

    func setup() throws {
        try migrator.migrate(dbQueue)
    }

    private var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()

        #if DEBUG
        migrator.eraseDatabaseOnSchemaChange = true
        #endif

        migrator.registerMigration("v1") { db in
            try db.create(table: "creators") { t in
                t.column("id", .text).primaryKey()
                t.column("name", .text).notNull()
                t.column("avatarUrl", .text)
                t.column("bannerUrl", .text)
                t.column("avatarLocalPath", .text)
                t.column("subscriberCount", .integer)
                t.column("addedAt", .double).notNull()
            }

            try db.create(table: "playlists") { t in
                t.column("id", .text).primaryKey()
                t.column("title", .text).notNull()
                t.column("description", .text)
                t.column("creatorId", .text).references("creators", onDelete: .setNull)
                t.column("thumbnailLocalPath", .text)
                t.column("videoCount", .integer).defaults(to: 0)
                t.column("addedAt", .double).notNull()
            }

            try db.create(table: "videos") { t in
                t.column("id", .text).primaryKey()
                t.column("title", .text).notNull()
                t.column("description", .text)
                t.column("durationSeconds", .integer)
                t.column("creatorId", .text).references("creators", onDelete: .setNull)
                t.column("playlistId", .text).references("playlists", onDelete: .setNull)
                t.column("playlistIndex", .integer)
                t.column("localFilePath", .text)
                t.column("thumbnailLocalPath", .text)
                t.column("subtitlePath", .text)
                t.column("fileSizeBytes", .integer)
                t.column("resolution", .text)
                t.column("uploadDate", .text)
                t.column("viewCount", .integer)
                t.column("likeCount", .integer)
                t.column("commentCount", .integer)
                t.column("categories", .text)
                t.column("tags", .text)
                t.column("language", .text)
                t.column("webpageUrl", .text)
                t.column("watchProgressSeconds", .double).defaults(to: 0)
                t.column("isWatched", .boolean).defaults(to: false)
                t.column("downloadCompletedAt", .double)
                t.column("addedAt", .double).notNull()
            }

            try db.create(table: "downloadQueue") { t in
                t.column("id", .text).primaryKey()
                t.column("url", .text).notNull()
                t.column("urlType", .text).notNull()
                t.column("status", .text).notNull().defaults(to: "pending")
                t.column("quality", .text).notNull().defaults(to: "1080p")
                t.column("progress", .double).defaults(to: 0)
                t.column("errorMessage", .text)
                t.column("createdAt", .double).notNull()
                t.column("startedAt", .double)
                t.column("completedAt", .double)
                t.column("videoTitle", .text)
                t.column("videoId", .text)
                t.column("channelId", .text)
                t.column("playlistId", .text)
                t.column("playlistIndex", .integer)
            }

            try db.create(index: "idx_videos_creator", on: "videos", columns: ["creatorId"])
            try db.create(index: "idx_videos_playlist", on: "videos", columns: ["playlistId"])
            try db.create(index: "idx_videos_watched", on: "videos", columns: ["isWatched"])
            try db.create(index: "idx_downloads_status", on: "downloadQueue", columns: ["status"])
        }

        return migrator
    }

    // MARK: - Read

    func read<T>(_ block: (Database) throws -> T) throws -> T {
        try dbQueue.read(block)
    }

    // MARK: - Write

    func write<T>(_ block: (Database) throws -> T) throws -> T {
        try dbQueue.write(block)
    }

    // MARK: - Creator Operations

    func saveCreator(_ creator: CreatorRecord) throws {
        var record = creator
        try dbQueue.write { db in
            try record.save(db)
        }
    }

    func fetchAllCreators() throws -> [CreatorRecord] {
        try dbQueue.read { db in
            try CreatorRecord.fetchAll(db)
        }
    }

    func fetchCreator(id: String) throws -> CreatorRecord? {
        try dbQueue.read { db in
            try CreatorRecord.fetchOne(db, key: id)
        }
    }

    // MARK: - Playlist Operations

    func savePlaylist(_ playlist: PlaylistRecord) throws {
        var record = playlist
        try dbQueue.write { db in
            try record.save(db)
        }
    }

    func fetchAllPlaylists() throws -> [PlaylistRecord] {
        try dbQueue.read { db in
            try PlaylistRecord.fetchAll(db)
        }
    }

    func fetchPlaylists(creatorId: String) throws -> [PlaylistRecord] {
        try dbQueue.read { db in
            try PlaylistRecord.filter(Column("creatorId") == creatorId).fetchAll(db)
        }
    }

    // MARK: - Video Operations

    func saveVideo(_ video: VideoRecord) throws {
        var record = video
        try dbQueue.write { db in
            try record.save(db)
        }
    }

    func fetchAllVideos() throws -> [VideoRecord] {
        try dbQueue.read { db in
            try VideoRecord.order(Column("addedAt").desc).fetchAll(db)
        }
    }

    func fetchVideos(creatorId: String) throws -> [VideoRecord] {
        try dbQueue.read { db in
            try VideoRecord
                .filter(Column("creatorId") == creatorId)
                .order(Column("addedAt").desc)
                .fetchAll(db)
        }
    }

    func fetchVideos(playlistId: String) throws -> [VideoRecord] {
        try dbQueue.read { db in
            try VideoRecord
                .filter(Column("playlistId") == playlistId)
                .order(Column("playlistIndex").asc)
                .fetchAll(db)
        }
    }

    func fetchUnwatchedVideos() throws -> [VideoRecord] {
        try dbQueue.read { db in
            try VideoRecord
                .filter(Column("isWatched") == false)
                .order(Column("addedAt").desc)
                .fetchAll(db)
        }
    }

    func fetchRecentVideos(limit: Int = 50) throws -> [VideoRecord] {
        try dbQueue.read { db in
            try VideoRecord
                .order(Column("addedAt").desc)
                .limit(limit)
                .fetchAll(db)
        }
    }

    func fetchInProgressVideos() throws -> [VideoRecord] {
        try dbQueue.read { db in
            try VideoRecord
                .filter(Column("watchProgressSeconds") > 60 && Column("isWatched") == false)
                .order(Column("addedAt").desc)
                .fetchAll(db)
        }
    }

    func fetchLongFormVideos() throws -> [VideoRecord] {
        try dbQueue.read { db in
            try VideoRecord
                .filter(Column("durationSeconds") > 3600)
                .order(Column("durationSeconds").desc)
                .fetchAll(db)
        }
    }

    func fetchShortFormVideos() throws -> [VideoRecord] {
        try dbQueue.read { db in
            try VideoRecord
                .filter(Column("durationSeconds") < 600)
                .order(Column("addedAt").desc)
                .fetchAll(db)
        }
    }

    func updateWatchProgress(videoId: String, seconds: Double) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "UPDATE videos SET watchProgressSeconds = ? WHERE id = ?",
                arguments: [seconds, videoId]
            )
        }
    }

    func markAsWatched(videoId: String, watched: Bool = true) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "UPDATE videos SET isWatched = ? WHERE id = ?",
                arguments: [watched, videoId]
            )
        }
    }

    func deleteVideo(id: String) throws {
        try dbQueue.write { db in
            _ = try VideoRecord.deleteOne(db, key: id)
        }
    }

    func videoCount(creatorId: String) throws -> Int {
        try dbQueue.read { db in
            try VideoRecord.filter(Column("creatorId") == creatorId).fetchCount(db)
        }
    }

    // MARK: - Download Queue Operations

    func saveDownload(_ download: DownloadRecord) throws {
        var record = download
        try dbQueue.write { db in
            try record.save(db)
        }
    }

    func fetchDownloads(status: String) throws -> [DownloadRecord] {
        try dbQueue.read { db in
            try DownloadRecord
                .filter(Column("status") == status)
                .order(Column("createdAt").asc)
                .fetchAll(db)
        }
    }

    func fetchAllDownloads() throws -> [DownloadRecord] {
        try dbQueue.read { db in
            try DownloadRecord.order(Column("createdAt").desc).fetchAll(db)
        }
    }

    func updateDownloadStatus(id: String, status: String, errorMessage: String? = nil) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "UPDATE downloadQueue SET status = ?, errorMessage = ? WHERE id = ?",
                arguments: [status, errorMessage, id]
            )
        }
    }

    func updateDownloadProgress(id: String, progress: Double) throws {
        try dbQueue.write { db in
            try db.execute(
                sql: "UPDATE downloadQueue SET progress = ? WHERE id = ?",
                arguments: [progress, id]
            )
        }
    }

    func deleteDownload(id: String) throws {
        try dbQueue.write { db in
            _ = try DownloadRecord.deleteOne(db, key: id)
        }
    }

    func deleteAllCompletedDownloads() throws {
        try dbQueue.write { db in
            _ = try DownloadRecord.filter(Column("status") == "completed").deleteAll(db)
        }
    }

    // MARK: - Search

    func searchVideos(query: String) throws -> [VideoRecord] {
        try dbQueue.read { db in
            let pattern = "%\(query)%"
            return try VideoRecord
                .filter(Column("title").like(pattern))
                .order(Column("addedAt").desc)
                .fetchAll(db)
        }
    }

    func searchCreators(query: String) throws -> [CreatorRecord] {
        try dbQueue.read { db in
            let pattern = "%\(query)%"
            return try CreatorRecord
                .filter(Column("name").like(pattern))
                .fetchAll(db)
        }
    }
}
