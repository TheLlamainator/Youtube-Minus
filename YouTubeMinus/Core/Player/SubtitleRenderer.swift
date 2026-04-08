import Foundation

/// Utility for subtitle timing and lookup
struct SubtitleRenderer {
    let cues: [SubtitleCue]

    /// Find the cue that should be displayed at the given time
    func cue(at timeSeconds: Double) -> SubtitleCue? {
        cues.first { $0.startSeconds <= timeSeconds && timeSeconds <= $0.endSeconds }
    }

    /// Binary search for better performance with large subtitle files
    func cueOptimized(at timeSeconds: Double) -> SubtitleCue? {
        guard !cues.isEmpty else { return nil }

        var low = 0
        var high = cues.count - 1

        while low <= high {
            let mid = (low + high) / 2
            let cue = cues[mid]

            if cue.startSeconds <= timeSeconds && timeSeconds <= cue.endSeconds {
                return cue
            } else if cue.endSeconds < timeSeconds {
                low = mid + 1
            } else {
                high = mid - 1
            }
        }

        return nil
    }

    /// Get upcoming cues for preview
    func upcomingCues(from timeSeconds: Double, count: Int = 5) -> [SubtitleCue] {
        let upcoming = cues.filter { $0.startSeconds > timeSeconds }
        return Array(upcoming.prefix(count))
    }

    var totalCueCount: Int {
        cues.count
    }

    var isEmpty: Bool {
        cues.isEmpty
    }
}
