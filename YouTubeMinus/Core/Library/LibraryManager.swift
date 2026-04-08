import Foundation
import Combine

enum SmartCollection: String, CaseIterable, Identifiable {
    case recentlyAdded = "Recently Added"
    case unwatched = "Unwatched"
    case inProgress = "In Progress"
    case longForm = "Long Form"
    case shortForm = "Short Form"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .recentlyAdded: return "clock.fill"
        case .unwatched: return "eye.slash.fill"
        case .inProgress: return "play.circle.fill"
        case .longForm: return "film.fill"
        case .shortForm: return "bolt.fill"
        }
    }
}

enum LibraryFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case creators = "Creators"
    case playlists = "Playlists"
    case unwatched = "Unwatched"
    case recentlyAdded = "Recently Added"

    var id: String { rawValue }
}

class LibraryManager: ObservableObject {
    @Published var allVideos: [VideoRecord] = []
    @Published var creators: [CreatorRecord] = []
    @Published var playlists: [PlaylistRecord] = []
    @Published var searchResults: [VideoRecord] = []
    @Published var selectedFilter: LibraryFilter = .all

    private let db: DatabaseManager

    init(db: DatabaseManager) {
        self.db = db
        refresh()
    }

    func refresh() {
        do {
            allVideos = try db.fetchAllVideos()
            creators = try db.fetchAllCreators()
            playlists = try db.fetchAllPlaylists()
        } catch {
            print("Failed to refresh library: \(error)")
        }
    }

    func search(query: String) {
        guard !query.isEmpty else {
            searchResults = []
            return
        }
        do {
            searchResults = try db.searchVideos(query: query)
        } catch {
            print("Search failed: \(error)")
        }
    }

    func videosForCollection(_ collection: SmartCollection) -> [VideoRecord] {
        do {
            switch collection {
            case .recentlyAdded:
                return try db.fetchRecentVideos(limit: 50)
            case .unwatched:
                return try db.fetchUnwatchedVideos()
            case .inProgress:
                return try db.fetchInProgressVideos()
            case .longForm:
                return try db.fetchLongFormVideos()
            case .shortForm:
                return try db.fetchShortFormVideos()
            }
        } catch {
            print("Failed to fetch collection: \(error)")
            return []
        }
    }

    func videosForCreator(_ creatorId: String) -> [VideoRecord] {
        do {
            return try db.fetchVideos(creatorId: creatorId)
        } catch {
            print("Failed to fetch creator videos: \(error)")
            return []
        }
    }

    func videosForPlaylist(_ playlistId: String) -> [VideoRecord] {
        do {
            return try db.fetchVideos(playlistId: playlistId)
        } catch {
            print("Failed to fetch playlist videos: \(error)")
            return []
        }
    }

    func videoCount(for creatorId: String) -> Int {
        (try? db.videoCount(creatorId: creatorId)) ?? 0
    }

    func markAsWatched(videoId: String, watched: Bool = true) {
        do {
            try db.markAsWatched(videoId: videoId, watched: watched)
            refresh()
        } catch {
            print("Failed to mark as watched: \(error)")
        }
    }

    func deleteVideo(_ video: VideoRecord) {
        do {
            // Delete files
            if let creatorId = video.creatorId {
                try FileSystemHelper.deleteVideoFiles(channelId: creatorId, videoId: video.id)
            }
            // Delete from database
            try db.deleteVideo(id: video.id)
            refresh()
        } catch {
            print("Failed to delete video: \(error)")
        }
    }

    func totalDuration(videos: [VideoRecord]) -> String {
        let totalSeconds = videos.compactMap(\.durationSeconds).reduce(0, +)
        return DurationFormatter.formatLong(seconds: totalSeconds)
    }

    func totalSize(videos: [VideoRecord]) -> String {
        let totalBytes = videos.compactMap(\.fileSizeBytes).reduce(0, +)
        return ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
    }

    var filteredVideos: [VideoRecord] {
        switch selectedFilter {
        case .all, .creators, .playlists:
            return allVideos
        case .unwatched:
            return allVideos.filter { !$0.isWatched }
        case .recentlyAdded:
            return Array(allVideos.prefix(50))
        }
    }
}
