import Foundation
import Factory

extension Container {
    var databaseManager: Factory<DatabaseManager> {
        self { try! DatabaseManager() }
            .singleton
    }

    var ytdlpManager: Factory<YTDLPManager> {
        self { YTDLPManager() }
            .singleton
    }

    var downloadQueue: Factory<DownloadQueue> {
        self {
            DownloadQueue(db: self.databaseManager())
        }
        .singleton
    }

    var libraryManager: Factory<LibraryManager> {
        self { LibraryManager(db: self.databaseManager()) }
            .singleton
    }

    var creatorService: Factory<CreatorService> {
        self { CreatorService(db: self.databaseManager()) }
            .singleton
    }

    var playlistService: Factory<PlaylistService> {
        self { PlaylistService(db: self.databaseManager()) }
            .singleton
    }

    var subtitleManager: Factory<SubtitleManager> {
        self { SubtitleManager(db: self.databaseManager()) }
            .singleton
    }
}
