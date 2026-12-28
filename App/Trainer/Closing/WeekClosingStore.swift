import Foundation

struct WeekClosingStore: Sendable {
    let url: URL
    let stamps: SyncDocumentStamp?

    private static let lock = NSLock()
    private typealias C = WeekClosingConstants

    func document() -> WeekClosingDocument {
        Self.lock.withLock { load() }
    }

    func save(_ closing: WeekClosing) {
        let saved = Self.lock.withLock { () -> Bool in
            var weeks = load().weeks.filter { $0.start != closing.start }
            weeks.append(closing)
            return write(weeks)
        }
        if saved, closing.isShareable { stamps?.bumpForLocalChange(newestEntry: closing.updatedAt) }
    }

    func merge(_ remote: WeekClosingDocument) -> Bool {
        Self.lock.withLock {
            let local = load()
            var weeks = Dictionary(local.weeks.map { ($0.start, $0) }, uniquingKeysWith: { first, _ in first })
            for week in remote.weeks where week.updatedAt > weeks[week.start]?.updatedAt ?? .distantPast { weeks[week.start] = week }
            let merged = Self.limited(Array(weeks.values))
            return merged != local.weeks && write(merged)
        }
    }

    static func limited(_ weeks: [WeekClosing]) -> [WeekClosing] {
        var kept = Array(weeks.sorted { $0.start > $1.start }.prefix(C.maximumWeeks))
        while kept.count > 1, let data = encode(WeekClosingDocument(weeks: kept)), data.count > C.maximumBytes { kept.removeLast() }
        return kept
    }

    static func encode(_ document: WeekClosingDocument) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(document)
    }

    private func load() -> WeekClosingDocument {
        guard let data = try? Data(contentsOf: url) else { return .empty }
        return (try? JSONDecoder().decode(WeekClosingDocument.self, from: data)) ?? .empty
    }

    private func write(_ weeks: [WeekClosing]) -> Bool {
        guard let data = Self.encode(WeekClosingDocument(weeks: Self.limited(weeks))) else { return false }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        return (try? data.write(to: url, options: .atomic)) != nil
    }
}
