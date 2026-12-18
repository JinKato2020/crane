#if TESTFLIGHT_OTA
import Foundation
import CryptoKit

/// Only compiled into the internal TestFlight build. Production never reads these caches.
enum TestFlightOTA {
    enum Channel: String {
        case preview = "crane-testflight"
        case live = "crane"

        var title: String { self == .preview ? "開発中の教材" : "本番教材" }
        var baseURL: URL { URL(string: "https://content.safa-lang.com/\(rawValue)/")! }
        func path(_ key: String, _ entry: ContentOTA.Entry) -> String {
            self == .preview ? "objects/" + filename(key, entry) : key
        }
        func filename(_ key: String, _ entry: ContentOTA.Entry) -> String {
            entry.sha256 + "." + (key as NSString).pathExtension
        }
    }

    private static let preference = "cr_internal_ota_source_v1"
    private static let fm = FileManager.default
    private static let root = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("CraneInternalOTA", isDirectory: true)
    private static let baseline = ContentOTA.bundledManifest()?.files ?? [:]
    private static let tag = ContentOTA.bundleTag()
    private static let lock = NSLock()

    struct Snapshot {
        let channel: Channel
        let release: String?
        let files: [String: URL]
    }

    private static var active: Snapshot = {
        let channel = UserDefaults.standard.string(forKey: preference).flatMap(Channel.init(rawValue:)) ?? .preview
        if let blob = try? Data(contentsOf: pointer(channel)),
           let manifest = decode(blob, channel), let files = paths(manifest, channel),
           files.values.allSatisfy({ fm.fileExists(atPath: $0.path) }) {
            return Snapshot(channel: channel, release: manifest.generatedAt, files: files)
        }
        // A different bundle or missing snapshot always starts with the bundled test book.
        return Snapshot(channel: .preview, release: nil, files: [:])
    }()

    static var current: Snapshot {
        lock.lock()
        defer { lock.unlock() }
        return active
    }

    private static func select(_ snapshot: Snapshot) {
        lock.lock()
        active = snapshot
        lock.unlock()
        UserDefaults.standard.set(snapshot.channel.rawValue, forKey: preference)
    }

    private static func folder(_ channel: Channel) -> URL {
        root.appendingPathComponent(channel.rawValue, isDirectory: true)
    }

    private static func pointer(_ channel: Channel) -> URL {
        folder(channel).appendingPathComponent("manifest-\(tag).json")
    }

    static func decode(_ blob: Data, _ channel: Channel) -> ContentOTA.Manifest? {
        guard let m = try? JSONDecoder().decode(ContentOTA.Manifest.self, from: blob),
              m.appId == channel.rawValue, m.schema == 1, m.generatedAt != nil,
              ContentOTA.targets.allSatisfy({ m.files[$0.key] != nil }),
              m.files.allSatisfy({ key, entry in
                  key.range(of: "^content/(images/[a-zA-Z0-9_-][a-zA-Z0-9_.-]*[.](jpg|png|svg)|[a-zA-Z0-9_-]+[.]json)$",
                            options: .regularExpression) != nil &&
                  entry.sha256.range(of: "^[a-f0-9]{64}$", options: .regularExpression) != nil &&
                  (entry.size ?? 0) > 0
              }) else { return nil }
        return m
    }

    private static func paths(_ m: ContentOTA.Manifest, _ channel: Channel) -> [String: URL]? {
        guard !baseline.isEmpty else { return nil }
        var files = [String: URL]()
        for (key, entry) in m.files where baseline[key]?.sha256 != entry.sha256 {
            files[key] = folder(channel).appendingPathComponent(channel.filename(key, entry))
        }
        return files
    }

    private static func valid(_ data: Data, for key: String, entry: ContentOTA.Entry) -> Bool {
        guard data.count == entry.size,
              SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == entry.sha256 else { return false }
        if let n = ChapterPracticeBank.chapter(forKey: key) {
            return ChapterPracticeBank.decode(data, chapter: n) != nil
        }
        switch key {
        case "content/textbook.json":
            guard let book = try? JSONDecoder().decode(Textbook.self, from: data) else { return false }
            return book.chapters.map(\.id) == [1,2,3,4] && book.chapters.allSatisfy { !$0.sections.isEmpty }
        case "content/exams.json":
            guard let exams = try? JSONDecoder().decode([Exam].self, from: data) else { return false }
            return Set(exams.map(\.round)).isSuperset(of: 1...CraneExamFormat.mockRoundCount)
        case "content/home_heroes.json": return HomeHeroCatalog.decode(data) != nil
        case AnnouncementCatalog.key: return AnnouncementCatalog.decode(data) != nil
        case CraneAtlasCatalog.key: return CraneAtlasCatalog.decode(data) != nil
        default: return true
        }
    }

    private static func fetch(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 45)
        request.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    /// Immutable files first. The active snapshot only changes after the entire release validates.
    static func sync(_ channel: Channel, onProgress: @MainActor (Int, Int) -> Void) async -> ContentOTA.SyncResult {
        do {
            var directory = folder(channel)
            try fm.createDirectory(at: directory, withIntermediateDirectories: true)
            var flags = URLResourceValues()
            flags.isExcludedFromBackup = true
            try directory.setResourceValues(flags)
            let manifestURL = channel.baseURL.appendingPathComponent("_manifest.json")
                .appending(queryItems: [URLQueryItem(name: "t", value: UUID().uuidString)])
            let blob = try await fetch(manifestURL)
            guard let manifest = decode(blob, channel), let files = paths(manifest, channel) else {
                throw URLError(.cannotDecodeContentData)
            }
            let previous = current
            var changed = 0
            await onProgress(0, files.count)
            for (i, key) in files.keys.sorted().enumerated() {
                try Task.checkCancellation()
                guard let entry = manifest.files[key], let file = files[key] else { throw URLError(.badURL) }
                if let data = try? Data(contentsOf: file), valid(data, for: key, entry: entry) {
                    // This content hash was already downloaded during an earlier attempt.
                } else {
                    let url = channel.baseURL.appendingPathComponent(channel.path(key, entry))
                        .appending(queryItems: [URLQueryItem(name: "v", value: entry.sha256)])
                    let data = try await fetch(url)
                    guard valid(data, for: key, entry: entry) else { throw URLError(.cannotDecodeContentData) }
                    try data.write(to: file, options: .atomic)
                    changed += 1
                }
                await onProgress(i + 1, files.count)
            }
            let pointerURL = pointer(channel)
            try blob.write(to: pointerURL, options: .atomic)
            select(Snapshot(channel: channel, release: manifest.generatedAt, files: files))
            let retained = Set(files.values.map(\.lastPathComponent) + [pointerURL.lastPathComponent])
            for old in (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
                where !retained.contains(old.lastPathComponent) {
                try? fm.removeItem(at: old)
            }
            let switched = previous.channel != channel || previous.files != files || previous.release == nil
            return .init(updated: max(changed, switched ? 1 : 0), failed: 0, message: nil)
        } catch {
            return .init(updated: 0, failed: 1, message: "\(channel.title)を取得できませんでした。表示中の教材を維持しています。")
        }
    }
}
#endif
