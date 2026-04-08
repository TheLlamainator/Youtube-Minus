import Foundation

struct DurationFormatter {
    static func format(seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    static func formatLong(seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60

        if hours > 0 {
            if minutes > 0 {
                return "\(hours)h \(minutes)m"
            }
            return "\(hours)h"
        }
        return "\(minutes)m"
    }

    static func totalDuration(videos: [Int]) -> String {
        let total = videos.reduce(0, +)
        return formatLong(seconds: total)
    }

    static func formatETA(_ etaString: String) -> String {
        // Parse yt-dlp ETA strings like "00:45" or "01:23:45"
        let components = etaString.split(separator: ":")
        guard !components.isEmpty else { return etaString }

        if components.count == 2 {
            guard let min = Int(components[0]), let sec = Int(components[1]) else { return etaString }
            if min == 0 {
                return "\(sec)s"
            }
            return "\(min)m \(sec)s"
        } else if components.count == 3 {
            guard let hr = Int(components[0]), let min = Int(components[1]) else { return etaString }
            if hr == 0 {
                return "\(min)m"
            }
            return "\(hr)h \(min)m"
        }
        return etaString
    }
}
