import Foundation

struct FileSystemHelper {
    static var libraryRoot: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return documents.appendingPathComponent("Library", isDirectory: true)
    }

    static func ensureLibraryRoot() throws {
        let fm = FileManager.default
        if !fm.fileExists(atPath: libraryRoot.path) {
            try fm.createDirectory(at: libraryRoot, withIntermediateDirectories: true)
        }
    }

    static func directory(for channelId: String) -> URL {
        libraryRoot.appendingPathComponent(channelId, isDirectory: true)
    }

    static func directory(for channelId: String, videoId: String) -> URL {
        directory(for: channelId).appendingPathComponent(videoId, isDirectory: true)
    }

    static func videoFile(channelId: String, videoId: String) -> URL {
        directory(for: channelId, videoId: videoId).appendingPathComponent("\(videoId).mp4")
    }

    static func thumbnailFile(channelId: String, videoId: String) -> URL {
        directory(for: channelId, videoId: videoId).appendingPathComponent("\(videoId).jpg")
    }

    static func subtitleFile(channelId: String, videoId: String) -> URL {
        directory(for: channelId, videoId: videoId).appendingPathComponent("\(videoId).en.vtt")
    }

    static func creatorMetaFile(channelId: String) -> URL {
        directory(for: channelId).appendingPathComponent("creator_meta.json")
    }

    static func creatorAvatarFile(channelId: String) -> URL {
        directory(for: channelId).appendingPathComponent("avatar.jpg")
    }

    static func ensureDirectory(for channelId: String) throws {
        let dir = directory(for: channelId)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    static func ensureDirectory(for channelId: String, videoId: String) throws {
        let dir = directory(for: channelId, videoId: videoId)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    static func totalSize(for channelId: String) -> Int64 {
        directorySize(at: directory(for: channelId))
    }

    static func totalLibrarySize() -> Int64 {
        directorySize(at: libraryRoot)
    }

    static func deleteVideoFiles(channelId: String, videoId: String) throws {
        let dir = directory(for: channelId, videoId: videoId)
        if FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.removeItem(at: dir)
        }
    }

    static func deleteCreatorFiles(channelId: String) throws {
        let dir = directory(for: channelId)
        if FileManager.default.fileExists(atPath: dir.path) {
            try FileManager.default.removeItem(at: dir)
        }
    }

    static func deleteAllLibraryFiles() throws {
        if FileManager.default.fileExists(atPath: libraryRoot.path) {
            try FileManager.default.removeItem(at: libraryRoot)
        }
        try ensureLibraryRoot()
    }

    static func availableDiskSpace() -> Int64 {
        let fileURL = URL(fileURLWithPath: NSHomeDirectory())
        do {
            let values = try fileURL.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            return values.volumeAvailableCapacityForImportantUsage ?? 0
        } catch {
            return 0
        }
    }

    // MARK: - Private

    private static func directorySize(at url: URL) -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey], options: [.skipsHiddenFiles]) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let resourceValues = try? fileURL.resourceValues(forKeys: [.fileSizeKey]),
                  let fileSize = resourceValues.fileSize else { continue }
            total += Int64(fileSize)
        }
        return total
    }

    static func findVideoFile(in directory: URL) -> URL? {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return nil
        }
        let videoExtensions = ["mp4", "mkv", "webm", "m4v"]
        return contents.first { url in
            videoExtensions.contains(url.pathExtension.lowercased())
        }
    }

    static func findSubtitleFile(in directory: URL) -> URL? {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return nil
        }
        return contents.first { $0.pathExtension.lowercased() == "vtt" }
    }

    static func findThumbnailFile(in directory: URL) -> URL? {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return nil
        }
        let imageExtensions = ["jpg", "jpeg", "png", "webp"]
        return contents.first { url in
            imageExtensions.contains(url.pathExtension.lowercased())
        }
    }
}
