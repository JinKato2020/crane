import Foundation

struct Announcement: Decodable, Identifiable {
    let id: String
    let title: String
    let body: String
    let publishedAt: Date
    let destination: String?
}

struct AnnouncementCatalog: Decodable {
    static let resource = "announcements"
    static let key = "content/announcements.json"

    let schema: Int
    let announcements: [Announcement]

    static func decode(_ data: Data) -> Self? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard data.count <= 256_000,
              let catalog = try? decoder.decode(Self.self, from: data),
              catalog.schema == 1, catalog.announcements.count <= 50,
              Set(catalog.announcements.map(\.id)).count == catalog.announcements.count,
              catalog.announcements.allSatisfy({ item in
                  item.id.range(of: "^[a-z0-9_-]{1,80}$", options: .regularExpression) != nil
                      && !item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                      && !item.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              }) else { return nil }
        return catalog
    }
}
