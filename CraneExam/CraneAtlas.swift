import Foundation

struct CraneAtlasFigure: Decodable, Identifiable {
    let id: String
    let title: String
    let asset: String
    let caption: String

    var descriptionText: String { caption.components(separatedBy: "\n\n写真「").first ?? caption }
    var credit: String? {
        guard let start = caption.range(of: "\n\n写真「") else { return nil }
        return "写真「" + String(caption[start.upperBound...].prefix { !$0.isNewline })
    }
    var creditLinks: [URL] {
        caption.split(whereSeparator: \.isNewline).compactMap { line in
            guard line.hasPrefix("https://"), let url = URL(string: String(line)), url.host != nil else { return nil }
            return url
        }
    }
}

struct CraneAtlasFieldCase: Decodable {
    let location: String
    let story: String
    let sourceURL: URL

    var isValid: Bool {
        !location.isEmpty && !story.isEmpty
            && sourceURL.scheme == "https" && sourceURL.host?.isEmpty == false
    }
}

struct CraneAtlasTrivia: Decodable, Identifiable {
    let title: String
    let story: String
    let sourceName: String
    let sourceURL: URL

    var id: String { title }

    var isValid: Bool {
        !title.isEmpty && !story.isEmpty && !sourceName.isEmpty
            && sourceURL.scheme == "https" && sourceURL.host?.isEmpty == false
    }
}

struct CraneAtlasSpecifications: Decodable {
    struct Source: Decodable, Identifiable {
        let title: String
        let url: URL
        var id: URL { url }
    }
    struct Item: Decodable, Identifiable {
        let label: String
        let value: String

        var id: String { label }
        var isValid: Bool { !label.isEmpty && !value.isEmpty }
    }

    let type: String
    let scope: String
    let items: [Item]
    let note: String?
    let sourceName: String
    let sourceURL: URL
    let additionalSources: [Source]?

    var isValid: Bool {
        !type.isEmpty && !scope.isEmpty && !sourceName.isEmpty
            && sourceURL.scheme == "https" && sourceURL.host?.isEmpty == false
            && (1...10).contains(items.count)
            && Set(items.map(\.id)).count == items.count
            && items.allSatisfy(\.isValid)
            && (additionalSources ?? []).allSatisfy {
                !$0.title.isEmpty && $0.url.scheme == "https" && $0.url.host?.isEmpty == false
            }
    }
}

struct CraneAtlasEntry: Decodable, Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let exterior: CraneAtlasFigure
    let details: [CraneAtlasFigure]
    let fieldCase: CraneAtlasFieldCase?
    let trivia: [CraneAtlasTrivia]?
    let specifications: CraneAtlasSpecifications?

    var figures: [CraneAtlasFigure] { [exterior] + details }
}

struct CraneAtlasCatalog: Decodable {
    static let resource = "crane_gallery"
    static let key = "content/crane_gallery.json"
    let schema: Int
    let entries: [CraneAtlasEntry]
    let referenceEntries: [CraneAtlasEntry]?
    var allEntries: [CraneAtlasEntry] { entries + (referenceEntries ?? []) }

    static func decode(_ data: Data) -> Self? {
        guard data.count <= 256_000,
              let catalog = try? JSONDecoder().decode(Self.self, from: data),
              catalog.schema == 2,
              !catalog.entries.isEmpty, catalog.allEntries.count <= 50,
              Set(catalog.allEntries.map(\.id)).count == catalog.allEntries.count else { return nil }

        func isIdentifier(_ value: String) -> Bool {
            value.range(of: "^[A-Za-z0-9_-]{1,100}$", options: .regularExpression) != nil
        }

        guard catalog.allEntries.allSatisfy({ entry in
            let trivia = entry.trivia ?? []
            return isIdentifier(entry.id) && !entry.title.isEmpty && !entry.subtitle.isEmpty
                && (entry.fieldCase?.isValid ?? true)
                && (entry.specifications?.isValid ?? true)
                && trivia.count <= 8 && Set(trivia.map(\.id)).count == trivia.count
                && trivia.allSatisfy(\.isValid)
                && (1...8).contains(entry.details.count)
                && Set(entry.figures.map(\.id)).count == entry.figures.count
                && entry.figures.allSatisfy { figure in
                    isIdentifier(figure.id) && isIdentifier(figure.asset)
                        && !figure.title.isEmpty && !figure.caption.isEmpty
                }
        }) else { return nil }
        return catalog
    }

    static func load() -> Self? {
        func availableCatalog(from data: Data?) -> Self? {
            guard let data, let catalog = decode(data),
                  catalog.allEntries.allSatisfy({ entry in
                      entry.figures.allSatisfy { ContentOTA.imagePath(name: $0.asset) != nil }
                  }) else { return nil }
            return catalog
        }

        if let updated = availableCatalog(from: ContentOTA.contentData(key: key, bundledResource: resource)) {
            return updated
        }
        guard let url = Bundle.main.url(forResource: resource, withExtension: "json") else { return nil }
        return availableCatalog(from: try? Data(contentsOf: url))
    }
}
