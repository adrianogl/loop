import Foundation

struct CourseLibraryStore: Sendable {
    let url: URL
    let stamps: SyncDocumentStamp?

    private static let lock = NSLock()

    init(url: URL = AccountScope.current.courseLibraryURL, stamps: SyncDocumentStamp? = SyncDocumentStamp(
        defaults: AccountScope.current.defaults, syncedKey: CourseLibraryConstants.syncedStampKey, documentKey: CourseLibraryConstants.documentStampKey
    )) {
        self.url = url
        self.stamps = stamps
    }

    func library() -> CourseLibrary {
        document().library
    }

    func document() -> CourseLibraryDocument {
        Self.lock.withLock { load() }
    }

    func save(_ library: CourseLibrary, at now: Date = .now) throws {
        let updated = try Self.lock.withLock { () -> Date? in
            var doc = load()
            guard doc.library != library else { return nil }
            doc.library = library
            doc.updatedAt = max(now, doc.updatedAt.addingTimeInterval(0.001))
            try write(doc)
            return doc.updatedAt
        }
        if let updated { stamps?.bumpForLocalChange(newestEntry: updated) }
    }

    func merge(remote: CourseLibraryDocument) -> Bool {
        let applied = try? Self.lock.withLock { () -> Bool in
            let local = load()
            guard remote.updatedAt > local.updatedAt, remote != local else { return false }
            try write(remote)
            return true
        }
        return applied ?? false
    }

    private func load() -> CourseLibraryDocument {
        guard let data = try? Data(contentsOf: url) else { return .empty }
        return (try? JSONDecoder().decode(CourseLibraryDocument.self, from: data)) ?? .empty
    }

    private func write(_ doc: CourseLibraryDocument) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(doc)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
