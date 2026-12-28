import Foundation
import LoopCore
import Observation

@MainActor @Observable final class WeekClosingModel {
    private(set) var weeks: [String: WeekClosing]
    private(set) var drafts: [String: WeekClosing] = [:]
    @ObservationIgnored var onSave: (() -> Void)?
    @ObservationIgnored private let store: WeekClosingStore
    @ObservationIgnored private var finished: [Day: WeekClosingKey] = [:]
    @ObservationIgnored private var running: [Day: WeekClosingRun] = [:]

    init(store: WeekClosingStore) {
        self.store = store
        weeks = Self.byStart(store.document())
    }

    func week(_ start: Day) -> WeekClosing? {
        weeks[start.iso] ?? drafts[start.iso]
    }

    func saved(_ start: Day) -> WeekClosing? {
        weeks[start.iso]
    }

    func reload() {
        weeks.merge(Self.byStart(store.document())) { _, stored in stored }
    }

    func refresh(_ key: WeekClosingKey, persists: Bool, make: @escaping @MainActor () async -> WeekClosing?) async {
        guard finished[key.start] != key else { return }
        if let run = running[key.start], run.key == key { return await run.task.value }
        let task = Task {
            let made = await make()
            guard running[key.start]?.key == key else { return }
            running[key.start] = nil
            guard let made else { return }
            finished[key.start] = key
            keep(made, persists: persists)
        }
        running[key.start] = WeekClosingRun(key: key, task: task)
        await task.value
    }

    func keep(_ closing: WeekClosing, persists: Bool) {
        guard persists else {
            drafts[closing.start] = closing
            return
        }
        drafts[closing.start] = nil
        let copy = weeks[closing.start]
        let kept = closing.keepingDevice(of: copy)
        if let copy, copy.hasSameContent(as: kept), WeekClosingRule.isSettled(copy) || !WeekClosingRule.isSettled(kept) { return }
        weeks[closing.start] = kept
        store.save(kept)
        onSave?()
    }

    private static func byStart(_ document: WeekClosingDocument) -> [String: WeekClosing] {
        Dictionary(document.weeks.map { ($0.start, $0) }, uniquingKeysWith: { first, _ in first })
    }
}
