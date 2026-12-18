import Foundation

struct CraneAtlasPart: Decodable, Identifiable {
    let id: String
    let title: String
    let x: Double
    let y: Double
    let description: String
    let reference: TextRef
}

struct CraneAtlasEntry: Decodable, Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let asset: String
    let parts: [CraneAtlasPart]
}

struct CraneAtlasCatalog: Decodable {
    static let resource = "crane_atlas"
    static let key = "content/crane_atlas.json"
    let schema: Int
    let entries: [CraneAtlasEntry]

    static func decode(_ data: Data) -> Self? {
        guard data.count <= 256_000, let catalog = try? JSONDecoder().decode(Self.self, from: data),
              catalog.schema == 1, (1...50).contains(catalog.entries.count),
              Set(catalog.entries.map(\.id)).count == catalog.entries.count else { return nil }

        func identifier(_ value: String) -> Bool {
            value.range(of: "^[A-Za-z0-9_-]{1,100}$", options: .regularExpression) != nil
        }

        guard catalog.entries.allSatisfy({ entry in
            identifier(entry.id) && identifier(entry.asset)
                && !entry.title.isEmpty && !entry.subtitle.isEmpty
                && (1...12).contains(entry.parts.count)
                && Set(entry.parts.map(\.id)).count == entry.parts.count
                && entry.parts.allSatisfy { part in
                    identifier(part.id) && !part.title.isEmpty && !part.description.isEmpty
                        && (0.08...0.92).contains(part.x) && (0.08...0.92).contains(part.y)
                        && identifier(part.reference.section)
                        && part.reference.blockID.map(identifier) == true
                }
        }) else { return nil }
        return catalog
    }

    static func load(textbook: Textbook?) -> Self? {
        func contentsAreAvailable(_ catalog: Self) -> Bool {
            let allSections = textbook?.chapters.flatMap(\.sections) ?? []
            let sections = Dictionary(allSections.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            return catalog.entries.allSatisfy { entry in
                ContentOTA.imagePath(name: entry.asset) != nil && entry.parts.allSatisfy { part in
                    guard let section = sections[part.reference.section] else { return false }
                    return TextbookReferenceResolver.index(in: section, for: part.reference) != nil
                }
            }
        }

        if let data = ContentOTA.contentData(key: key, bundledResource: resource),
           let updated = decode(data), contentsAreAvailable(updated) {
            return updated
        }
        guard let path = Bundle.main.url(forResource: resource, withExtension: "json"),
              let data = try? Data(contentsOf: path) else { return nil }
        return decode(data)
    }
}
