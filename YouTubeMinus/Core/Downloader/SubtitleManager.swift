import Foundation

struct SubtitleCue: Identifiable {
    let id = UUID()
    let startSeconds: Double
    let endSeconds: Double
    let text: String
}

class SubtitleManager {
    private let db: DatabaseManager

    init(db: DatabaseManager) {
        self.db = db
    }

    /// Find the .vtt subtitle file for a video in its directory
    func findSubtitleFile(in directory: URL, videoId: String) -> URL? {
        FileSystemHelper.findSubtitleFile(in: directory)
    }

    /// Parse a VTT file into subtitle cues
    func parseVTT(at url: URL) throws -> [SubtitleCue] {
        let content = try String(contentsOf: url, encoding: .utf8)
        return Self.parseVTTContent(content)
    }

    /// Register the subtitle path in the database
    func registerSubtitle(videoId: String, path: URL) throws {
        try db.write { db in
            try db.execute(
                sql: "UPDATE videos SET subtitlePath = ? WHERE id = ?",
                arguments: [path.path, videoId]
            )
        }
    }

    // MARK: - Static VTT Parser

    static func parseVTTContent(_ content: String) -> [SubtitleCue] {
        var cues: [SubtitleCue] = []
        let lines = content.components(separatedBy: "\n")
        var i = 0

        while i < lines.count {
            let line = lines[i].trimmingCharacters(in: .whitespacesAndNewlines)

            // Look for timestamp lines: "00:00:01.000 --> 00:00:04.000"
            if line.contains("-->") {
                let parts = line.components(separatedBy: "-->")
                guard parts.count == 2 else {
                    i += 1
                    continue
                }

                let startTime = parseTimestamp(parts[0].trimmingCharacters(in: .whitespaces))
                let endTimeStr = parts[1].trimmingCharacters(in: .whitespaces)
                // End time might have position info after it
                let endTimePart = endTimeStr.components(separatedBy: " ").first ?? endTimeStr
                let endTime = parseTimestamp(endTimePart)

                // Collect text lines until empty line
                i += 1
                var textLines: [String] = []
                while i < lines.count {
                    let textLine = lines[i].trimmingCharacters(in: .whitespacesAndNewlines)
                    if textLine.isEmpty {
                        break
                    }
                    textLines.append(textLine)
                    i += 1
                }

                let text = textLines
                    .joined(separator: " ")
                    .stripHTMLTags()
                    .trimmingCharacters(in: .whitespacesAndNewlines)

                if !text.isEmpty, let start = startTime, let end = endTime {
                    cues.append(SubtitleCue(
                        startSeconds: start,
                        endSeconds: end,
                        text: text
                    ))
                }
            }

            i += 1
        }

        // Remove duplicate cues (common in auto-generated subs)
        return deduplicateCues(cues)
    }

    private static func parseTimestamp(_ str: String) -> Double? {
        // Format: HH:MM:SS.mmm or MM:SS.mmm
        let components = str.components(separatedBy: ":")
        guard components.count >= 2 else { return nil }

        if components.count == 3 {
            guard let hours = Double(components[0]),
                  let minutes = Double(components[1]),
                  let seconds = Double(components[2]) else { return nil }
            return hours * 3600 + minutes * 60 + seconds
        } else if components.count == 2 {
            guard let minutes = Double(components[0]),
                  let seconds = Double(components[1]) else { return nil }
            return minutes * 60 + seconds
        }
        return nil
    }

    private static func deduplicateCues(_ cues: [SubtitleCue]) -> [SubtitleCue] {
        var result: [SubtitleCue] = []
        var lastText = ""

        for cue in cues {
            if cue.text != lastText {
                result.append(cue)
                lastText = cue.text
            }
        }

        return result
    }
}

