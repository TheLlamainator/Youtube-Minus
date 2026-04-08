import Foundation
import Combine
import UIKit

struct YTDLPVideoMetadata: Codable {
    let id: String
    let title: String
    let description: String?
    let duration: Int?
    let channelId: String?
    let channel: String?
    let channelUrl: String?
    let thumbnail: String?
    let uploadDate: String?
    let playlistId: String?
    let playlistTitle: String?
    let playlistIndex: Int?
    let resolution: String?
    let filesize: Int64?
    let filesizeApprox: Int64?
    // Extended metadata
    let viewCount: Int64?
    let likeCount: Int64?
    let commentCount: Int64?
    let ageLimit: Int?
    let categories: [String]?
    let tags: [String]?
    let liveStatus: String?
    let language: String?
    let channelFollowerCount: Int64?
    let uploaderUrl: String?
    let webpageUrl: String?

    enum CodingKeys: String, CodingKey {
        case id, title, description, duration, thumbnail, resolution, filesize
        case categories, tags, language
        case channelId = "channel_id"
        case channel
        case channelUrl = "channel_url"
        case uploadDate = "upload_date"
        case playlistId = "playlist_id"
        case playlistTitle = "playlist_title"
        case playlistIndex = "playlist_index"
        case filesizeApprox = "filesize_approx"
        case viewCount = "view_count"
        case likeCount = "like_count"
        case commentCount = "comment_count"
        case ageLimit = "age_limit"
        case liveStatus = "live_status"
        case channelFollowerCount = "channel_follower_count"
        case uploaderUrl = "uploader_url"
        case webpageUrl = "webpage_url"
    }
}

struct DownloadedVideoResult {
    let videoId: String
    let channelId: String?
    let videoFilePath: URL
    let thumbnailPath: URL?
    let subtitlePath: URL?
    let resolution: String?
    let fileSizeBytes: Int64?
}

class YTDLPManager: ObservableObject {
    @Published var isBinaryReady: Bool = false

    private var binaryURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("yt-dlp")
    }

    func setupBinary() throws {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!

        if !fm.fileExists(atPath: appSupport.path) {
            try fm.createDirectory(at: appSupport, withIntermediateDirectories: true)
        }

        let dest = binaryURL
        NSLog("[YTDLPManager] Binary destination: %@", dest.path)

        if fm.fileExists(atPath: dest.path) {
            NSLog("[YTDLPManager] Binary already exists, ready")
            isBinaryReady = true
            return
        }

        guard let bundled = Bundle.main.url(forResource: "yt-dlp", withExtension: nil) else {
            NSLog("[YTDLPManager] ERROR: yt-dlp not found in bundle")
            throw YTDLPError.binaryNotFound
        }

        NSLog("[YTDLPManager] Copying binary from bundle: %@", bundled.path)
        try fm.copyItem(at: bundled, to: dest)
        try fm.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: dest.path
        )
        NSLog("[YTDLPManager] Binary setup complete")
        isBinaryReady = true
    }

    var binaryVersion: String {
        get async {
            guard isBinaryReady else { return "Not installed" }
            do {
                let output = try await runProcess(
                    arguments: ["--version"],
                    lineHandler: { _ in }
                )
                let version = output.trimmingCharacters(in: .whitespacesAndNewlines)
                return version.isEmpty ? "Unknown (empty output)" : version
            } catch {
                print("yt-dlp version check failed: \(error)")
                return "Error: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Metadata Fetch

    func fetchMetadata(for url: String) async throws -> [YTDLPVideoMetadata] {
        guard isBinaryReady else { throw YTDLPError.binaryNotFound }

        let arguments = [
            "--dump-json",
            "--flat-playlist",
            "--no-warnings",
            url
        ]

        let output = try await runProcess(
            arguments: arguments,
            lineHandler: { _ in }
        )

        let decoder = JSONDecoder()
        var metadataList: [YTDLPVideoMetadata] = []
        let lines = output.components(separatedBy: "\n")
        for line in lines where !line.isEmpty {
            guard let data = line.data(using: .utf8) else { continue }
            if let metadata = try? decoder.decode(YTDLPVideoMetadata.self, from: data) {
                metadataList.append(metadata)
            }
        }

        if metadataList.isEmpty {
            throw YTDLPError.metadataParsingFailed
        }

        return metadataList
    }

    func fetchSingleMetadata(for url: String) async throws -> YTDLPVideoMetadata {
        guard isBinaryReady else { throw YTDLPError.binaryNotFound }

        let arguments = [
            "--dump-json",
            "--no-playlist",
            "--no-warnings",
            url
        ]

        let output = try await runProcess(
            arguments: arguments,
            lineHandler: { _ in }
        )

        guard let data = output.data(using: .utf8) else {
            throw YTDLPError.metadataParsingFailed
        }

        let decoder = JSONDecoder()
        do {
            return try decoder.decode(YTDLPVideoMetadata.self, from: data)
        } catch {
            throw YTDLPError.metadataParsingFailed
        }
    }

    // MARK: - Download Video

    func downloadVideo(
        videoId: String,
        url: String,
        quality: VideoQuality,
        outputDirectory: URL,
        downloadSubtitles: Bool = true,
        progressHandler: @escaping @Sendable (Double) -> Void
    ) async throws -> DownloadedVideoResult {
        guard isBinaryReady else { throw YTDLPError.binaryNotFound }

        // Check disk space
        let available = FileSystemHelper.availableDiskSpace()
        if available < 100_000_000 { // 100 MB minimum
            throw YTDLPError.diskSpaceLow(available: available)
        }

        let fm = FileManager.default
        if !fm.fileExists(atPath: outputDirectory.path) {
            try fm.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        }

        let outputTemplate = outputDirectory.appendingPathComponent("%(id)s.%(ext)s").path
        var arguments = [
            "-f", quality.ytdlpFormat,
            "--merge-output-format", quality.outputExtension,
            "--write-thumbnail",
            "--convert-thumbnails", "jpg",
            "--output", outputTemplate,
            "--progress",
            "--newline",
            "--no-playlist",
            "--continue",
            "--no-warnings",
        ]

        if downloadSubtitles {
            arguments.append(contentsOf: [
                "--write-auto-subs",
                "--sub-langs", "en.*",
                "--convert-subs", "vtt",
            ])
        }

        arguments.append(url)

        _ = try await runProcess(
            arguments: arguments,
            lineHandler: { line in
                if let progress = Self.parseProgress(from: line) {
                    progressHandler(progress)
                }
            }
        )

        // Find the output files
        let videoFile = FileSystemHelper.findVideoFile(in: outputDirectory)
        let thumbnailFile = FileSystemHelper.findThumbnailFile(in: outputDirectory)
        let subtitleFile = FileSystemHelper.findSubtitleFile(in: outputDirectory)

        guard let videoFilePath = videoFile else {
            throw YTDLPError.downloadFailed("Video file not found after download")
        }

        let fileSize = try? fm.attributesOfItem(atPath: videoFilePath.path)[.size] as? Int64

        return DownloadedVideoResult(
            videoId: videoId,
            channelId: nil,
            videoFilePath: videoFilePath,
            thumbnailPath: thumbnailFile,
            subtitlePath: subtitleFile,
            resolution: nil,
            fileSizeBytes: fileSize
        )
    }

    // MARK: - Progress Parsing

    static func parseProgress(from line: String) -> Double? {
        // yt-dlp outputs lines like:
        // [download]  45.3% of   234.56MiB at   3.21MiB/s ETA 00:45
        // [download] 100% of   234.56MiB in 00:05:23
        guard line.contains("[download]") && line.contains("%") else { return nil }

        let pattern = #"(\d+\.?\d*)%"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
              let range = Range(match.range(at: 1), in: line) else {
            return nil
        }

        guard let percent = Double(line[range]) else { return nil }
        return Swift.min(percent / 100.0, 1.0)
    }

    // MARK: - Subprocess Execution via posix_spawn

    private func runProcess(
        arguments: [String],
        lineHandler: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        let binaryPath: String = self.binaryURL.path

        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                // Build the full argv: [binary, arg1, arg2, ...]
                var allArgs = [binaryPath] + arguments

                // Create pipes for stdout and stderr
                var stdoutPipe: [Int32] = [0, 0]
                var stderrPipe: [Int32] = [0, 0]
                pipe(&stdoutPipe)
                pipe(&stderrPipe)

                // Set up file actions
                var fileActions: posix_spawn_file_actions_t?
                posix_spawn_file_actions_init(&fileActions)
                posix_spawn_file_actions_addclose(&fileActions, stdoutPipe[0])
                posix_spawn_file_actions_addclose(&fileActions, stderrPipe[0])
                posix_spawn_file_actions_adddup2(&fileActions, stdoutPipe[1], STDOUT_FILENO)
                posix_spawn_file_actions_adddup2(&fileActions, stderrPipe[1], STDERR_FILENO)
                posix_spawn_file_actions_addclose(&fileActions, stdoutPipe[1])
                posix_spawn_file_actions_addclose(&fileActions, stderrPipe[1])

                // Set up environment — PyInstaller-built yt-dlp needs TMPDIR and HOME
                let home = NSHomeDirectory()
                let tmpDir = NSTemporaryDirectory()
                let envVars = [
                    "HOME=\(home)",
                    "TMPDIR=\(tmpDir)",
                    "PATH=/usr/bin:/usr/local/bin:/opt/homebrew/bin",
                    "LANG=en_US.UTF-8",
                    "PYTHONDONTWRITEBYTECODE=1",
                ]

                // Convert args and env to C strings
                let cArgs = allArgs.map { strdup($0) }
                let cEnv = envVars.map { strdup($0) }

                // Null-terminate the arrays
                var cArgsWithNull = cArgs + [nil]
                var cEnvWithNull = cEnv + [nil]

                var pid: pid_t = 0
                NSLog("[YTDLPManager] posix_spawn: %@ args: %@", binaryPath, arguments.joined(separator: " "))
                let spawnResult = posix_spawn(
                    &pid,
                    binaryPath,
                    &fileActions,
                    nil,
                    &cArgsWithNull,
                    &cEnvWithNull
                )
                NSLog("[YTDLPManager] posix_spawn result: %d, pid: %d", spawnResult, pid)

                // Clean up C strings
                cArgs.forEach { free($0) }
                cEnv.forEach { free($0) }
                posix_spawn_file_actions_destroy(&fileActions)

                // Close write ends of pipes in parent
                close(stdoutPipe[1])
                close(stderrPipe[1])

                guard spawnResult == 0 else {
                    close(stdoutPipe[0])
                    close(stderrPipe[0])
                    continuation.resume(throwing: YTDLPError.downloadFailed(
                        "Failed to spawn yt-dlp process: \(spawnResult)"
                    ))
                    return
                }

                // Read stdout in a background thread
                var fullOutput = ""
                var errorOutput = ""

                let stdoutHandle = FileHandle(fileDescriptor: stdoutPipe[0], closeOnDealloc: false)
                let stderrHandle = FileHandle(fileDescriptor: stderrPipe[0], closeOnDealloc: false)

                let readGroup = DispatchGroup()

                readGroup.enter()
                DispatchQueue.global().async {
                    var buffer = ""
                    while true {
                        let data = stdoutHandle.availableData
                        if data.isEmpty { break }
                        guard let str = String(data: data, encoding: .utf8) else { continue }
                        fullOutput += str
                        buffer += str
                        // Process complete lines
                        while let newlineRange = buffer.range(of: "\n") {
                            let line = String(buffer[buffer.startIndex..<newlineRange.lowerBound])
                                .trimmingCharacters(in: .whitespacesAndNewlines)
                            if !line.isEmpty {
                                lineHandler(line)
                            }
                            buffer = String(buffer[newlineRange.upperBound...])
                        }
                    }
                    // Process remaining buffer
                    let remaining = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !remaining.isEmpty {
                        lineHandler(remaining)
                    }
                    readGroup.leave()
                }

                readGroup.enter()
                DispatchQueue.global().async {
                    while true {
                        let data = stderrHandle.availableData
                        if data.isEmpty { break }
                        if let str = String(data: data, encoding: .utf8) {
                            errorOutput += str
                        }
                    }
                    readGroup.leave()
                }

                // Wait for reads to complete
                readGroup.wait()

                close(stdoutPipe[0])
                close(stderrPipe[0])

                // Wait for process to finish
                var status: Int32 = 0
                waitpid(pid, &status, 0)

                // WIFEXITED/WEXITSTATUS are C macros, replicate in Swift
                let exited = (status & 0x7f) == 0
                let exitCode: Int32 = exited ? ((status >> 8) & 0xff) : -1

                if exitCode != 0 {
                    continuation.resume(throwing: YTDLPError.processTerminated(
                        code: exitCode,
                        stderr: errorOutput
                    ))
                } else {
                    continuation.resume(returning: fullOutput)
                }
            }
        }
    }
}
