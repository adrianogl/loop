import Foundation
import Observation

@MainActor @Observable final class AppleTextModel {
    private(set) var writing: Set<String> = []
    private var revision = 0
    @ObservationIgnored private var isClosed = false
    @ObservationIgnored private var tried: Set<String> = []
    @ObservationIgnored private let store: AppleTextStore
    @ObservationIgnored private let writer: AppleTextWriter
    @ObservationIgnored private let now: () -> Date

    init(defaults: UserDefaults, writer: AppleTextWriter = .live, now: @escaping () -> Date = { .now }) {
        self.store = AppleTextStore(defaults: defaults)
        self.writer = writer
        self.now = now
    }

    var isAvailable: Bool { writer.isAvailable() }

    func texts(_ id: String) -> [String: String] {
        _ = revision
        return store.texts(id)
    }

    func close() {
        isClosed = true
    }

    func write(_ drafts: [String], for id: String) async {
        let known = store.texts(id)
        let drafts = Set(drafts.filter { !$0.isEmpty })
        let missing = drafts.filter { known[$0] == nil && !tried.contains($0) }.sorted()
        guard !isClosed, !missing.isEmpty, !writing.contains(id), writer.isAvailable() else { return }
        writing.insert(id)
        defer { writing.remove(id) }
        var texts = known.filter { drafts.contains($0.key) }
        for draft in missing {
            guard !isClosed, !Task.isCancelled else { break }
            if let text = await writer.rewrite(draft) { texts[draft] = text } else if !Task.isCancelled { tried.insert(draft) }
        }
        guard !isClosed, texts != known else { return }
        store.save(texts, for: id, now: now())
        revision += 1
    }
}
