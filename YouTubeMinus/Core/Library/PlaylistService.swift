import Foundation

class PlaylistService {
    private let db: DatabaseManager

    init(db: DatabaseManager) {
        self.db = db
    }

    func getOrCreatePlaylist(from metadataList: [YTDLPVideoMetadata]) throws -> PlaylistRecord? {
        guard let playlist = MetadataExtractor.extractPlaylist(from: metadataList) else {
            return nil
        }

        if let existing = try db.read({ db in
            try PlaylistRecord.fetchOne(db, key: playlist.id)
        }) {
            // Update video count
            var updated = existing
            updated.videoCount = metadataList.count
            try db.savePlaylist(updated)
            return updated
        }

        try db.savePlaylist(playlist)
        return playlist
    }

    func allPlaylists() throws -> [PlaylistRecord] {
        try db.fetchAllPlaylists()
    }

    func playlists(for creatorId: String) throws -> [PlaylistRecord] {
        try db.fetchPlaylists(creatorId: creatorId)
    }

    func videos(for playlistId: String) throws -> [VideoRecord] {
        try db.fetchVideos(playlistId: playlistId)
    }

    func deletePlaylist(id: String) throws {
        let videos = try db.fetchVideos(playlistId: id)
        for video in videos {
            if let creatorId = video.creatorId {
                try? FileSystemHelper.deleteVideoFiles(channelId: creatorId, videoId: video.id)
            }
            try db.deleteVideo(id: video.id)
        }
        try db.write { db in
            try db.execute(sql: "DELETE FROM playlists WHERE id = ?", arguments: [id])
        }
    }

    struct PlaylistWithStats: Identifiable {
        let playlist: PlaylistRecord
        let videos: [VideoRecord]

        var id: String { playlist.id }

        var totalDuration: String {
            let total = videos.compactMap(\.durationSeconds).reduce(0, +)
            return DurationFormatter.formatLong(seconds: total)
        }

        var totalSize: String {
            let total = videos.compactMap(\.fileSizeBytes).reduce(0, +)
            return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
        }

        var watchProgress: Double {
            guard !videos.isEmpty else { return 0 }
            let watched = videos.filter(\.isWatched).count
            return Double(watched) / Double(videos.count)
        }
    }

    func playlistsWithStats() throws -> [PlaylistWithStats] {
        let playlists = try db.fetchAllPlaylists()
        return playlists.map { playlist in
            let videos = (try? db.fetchVideos(playlistId: playlist.id)) ?? []
            return PlaylistWithStats(playlist: playlist, videos: videos)
        }
    }
}
