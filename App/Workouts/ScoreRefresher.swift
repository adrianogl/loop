import Foundation
import Observation

@MainActor @Observable final class ScoreRefresher {
    @ObservationIgnored private let work: @Sendable () async -> Bool
    @ObservationIgnored private var current: Task<Void, Never>?
    @ObservationIgnored private var waiting: Task<Void, Never>?
    @ObservationIgnored private var waitingGeneration = 0
    private(set) var revision = 0

    init(work: @escaping @Sendable () async -> Bool) {
        self.work = work
    }

    @discardableResult
    func refresh() -> Task<Void, Never> {
        if let waiting { return waiting }
        let previous = current
        let work = work
        waitingGeneration += 1
        let generation = waitingGeneration
        let task = Task {
            await previous?.value
            if waitingGeneration == generation { waiting = nil }
            if await work() { revision += 1 }
        }
        current = task
        waiting = previous == nil ? nil : task
        return task
    }

    func finish() async {
        await current?.value
    }
}
