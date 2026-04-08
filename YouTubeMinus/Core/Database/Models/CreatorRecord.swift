import Foundation
import GRDB

struct CreatorRecord: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var avatarUrl: String?
    var bannerUrl: String?
    var avatarLocalPath: String?
    var subscriberCount: Int?
    var addedAt: Double

    init(
        id: String,
        name: String,
        avatarUrl: String? = nil,
        bannerUrl: String? = nil,
        avatarLocalPath: String? = nil,
        subscriberCount: Int? = nil,
        addedAt: Double = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.name = name
        self.avatarUrl = avatarUrl
        self.bannerUrl = bannerUrl
        self.avatarLocalPath = avatarLocalPath
        self.subscriberCount = subscriberCount
        self.addedAt = addedAt
    }

    var initials: String {
        let words = name.split(separator: " ")
        if words.count >= 2 {
            return String(words[0].prefix(1) + words[1].prefix(1)).uppercased()
        }
        return String(name.prefix(2)).uppercased()
    }

    var avatarLocalURL: URL? {
        guard let path = avatarLocalPath else { return nil }
        let url = URL(fileURLWithPath: path)
        if FileManager.default.fileExists(atPath: path) {
            return url
        }
        // Rebase absolute path from old container onto current Documents
        if let range = path.range(of: "Documents/Library/") {
            let relativePart = String(path[range.upperBound...])
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let rebased = documents.appendingPathComponent("Library").appendingPathComponent(relativePart)
            if FileManager.default.fileExists(atPath: rebased.path) {
                return rebased
            }
        }
        return url
    }

    static var preview: CreatorRecord {
        CreatorRecord(
            id: "UCuAXFkgsw1L7xaCfnd5JJOw",
            name: "Rick Astley",
            subscriberCount: 7_500_000
        )
    }

    static var previewList: [CreatorRecord] {
        [
            preview,
            CreatorRecord(id: "UCrDkAvwZum", name: "PSY", subscriberCount: 19_000_000),
            CreatorRecord(id: "UCLp8RBhQHu", name: "Luis Fonsi", subscriberCount: 32_000_000),
        ]
    }
}

extension CreatorRecord: FetchableRecord, MutablePersistableRecord {
    static let databaseTableName = "creators"
}
