import Foundation
import Insights
import LoopCore
import Observation
import UIKit

@MainActor @Observable final class PageTextModel {
    @ObservationIgnored var isActive: () -> Bool = { UIApplication.shared.applicationState != .background }
    @ObservationIgnored var pull: () async -> Void = {}
    @ObservationIgnored var push: () -> Void = {}

    private(set) var writing: Set<String> = []
    private var tried: Set<String> = []
    private var revision = 0
    @ObservationIgnored private(set) var isClosed = false
    @ObservationIgnored private var runs: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var waits: [String: Date] = [:]
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let gemini: GeminiModel
    @ObservationIgnored private let apple: AppleTextModel
    @ObservationIgnored private let store: PageTextStore

    init(defaults: UserDefaults, gemini: GeminiModel, apple: AppleTextModel, now: @escaping () -> Date = { .now }) {
        self.gemini = gemini
        self.now = now
        self.apple = apple
        self.store = PageTextStore(defaults: defaults)
    }

    func written(_ source: PageSource) -> WrittenPage {
        _ = revision
        return WrittenPage.resolve(gemini: store.text(source), apple: apple.texts(source.id), source: source)
    }

    func saved(_ kind: PageKind, key: String) -> PageText? {
        _ = revision
        return store.text(kind, key: key)
    }

    func isExpecting(_ source: PageSource) -> Bool {
        _ = revision
        return writing.contains(source.id) || canWrite(source)
    }

    func previousEvolution(before week: Day, period: MetricPeriod) -> PreviousEvolution? {
        _ = revision
        return (1...EvolutionPageConstants.previousWeeks).lazy.map { week.adding(days: -$0 * EvolutionPageConstants.daysPerWeek) }.compactMap { [store] start in
            store.text(PageSource(kind: .evolution, key: start.iso, version: period.rawValue))?.topics.map { PreviousEvolution(week: start, topics: $0.map { WrittenTopic(topic: $0, source: .gemini) }) }
        }.first
    }

    func evolution(_ source: PageSource, input: EvolutionPageInput) -> EvolutionWhyText {
        guard input.isOpening else { return .app(source) }
        if isExpecting(source), let previous = previousEvolution(before: input.week, period: input.period) { return EvolutionWhyText(week: previous.week, topics: previous.topics) }
        let topics = written(source).topics
        return EvolutionWhyText(week: topics.contains { $0.source == .gemini } ? input.week : nil, topics: topics)
    }

    func openEvolution(_ source: PageSource, input: EvolutionPageInput) async {
        guard input.isOpening else { return }
        await open(source)
    }

    func isTried(_ kind: PageKind, key: String) -> Bool {
        let id = PageSource(kind: kind, key: key).id
        return writing.contains(id) || tried.contains { $0.hasPrefix(id + ".") }
    }

    func refresh() {
        revision += 1
    }

    func open(_ source: PageSource) async {
        guard !isClosed, writing.insert(source.id).inserted else { return }
        let run = Task { await self.fill(source) }
        runs[source.id] = run
        await run.value
        runs[source.id] = nil
    }

    func request(_ source: PageSource, within limit: TimeInterval) async -> PageText? {
        if let text = store.text(source) { return text }
        guard !isClosed, limit > 0, let run = runs[source.id] ?? start(source) else { return nil }
        let (stream, continuation) = AsyncStream.makeStream(of: Void.self)
        let finished = Task {
            await run.value
            continuation.finish()
        }
        let timer = Task {
            try? await Task.sleep(for: .seconds(limit))
            continuation.finish()
        }
        for await _ in stream {}
        finished.cancel()
        timer.cancel()
        return isClosed ? nil : store.text(source)
    }

    func canRetry(_ source: PageSource) -> Bool {
        runs[source.id] != nil || source.canSend && !source.facts.isEmpty && !tried.contains(source.attempt)
            && gemini.block(source.kind.use, text: source.id, isBackfill: source.isBackfill) == nil
    }

    private func start(_ source: PageSource) -> Task<Void, Never>? {
        guard canWrite(source, inBackground: true), writing.insert(source.id).inserted else { return nil }
        let run = Task {
            await self.write(source, inBackground: true)
            self.writing.remove(source.id)
            self.runs[source.id] = nil
            self.revision += 1
        }
        runs[source.id] = run
        return run
    }

    func stop() async {
        let running = Array(runs.values)
        running.forEach { $0.cancel() }
        for run in running { await run.value }
    }

    func close() {
        isClosed = true
    }

    private func fill(_ source: PageSource) async {
        if canWrite(source) { await write(source) }
        writing.remove(source.id)
        let page = written(source)
        let parts = source.parts.filter { page.parts[$0.key]?.source != .gemini }.map(\.draft)
        guard isActive(), !isStopped else { return }
        await apple.write(parts, for: source.id)
        revision += 1
    }

    private var isStopped: Bool { isClosed || Task.isCancelled }

    private func canWrite(_ source: PageSource, inBackground: Bool = false) -> Bool {
        source.canSend && !source.facts.isEmpty && (inBackground || isActive()) && !tried.contains(source.attempt) && (waits[source.id].map { $0 <= now() } ?? true) && store.text(source) == nil
            && gemini.block(source.kind.use, text: source.id, isBackfill: source.isBackfill) == nil
    }

    private func write(_ source: PageSource, inBackground: Bool = false) async {
        await pull()
        guard !isStopped, canWrite(source, inBackground: inBackground) else { return }
        switch await gemini.write(PageTextPrompt.make(source), use: source.kind.use, text: source.id, isBackfill: source.isBackfill) {
        case .text(let text):
            tried.insert(source.attempt)
            guard let reply = try? JSONDecoder().decode(PageReply.self, from: Data(text.utf8)) else { return }
            let page = PageText.accepted(reply, source: source)
            guard !page.isEmpty else { return }
            await pull()
            guard !isStopped, store.text(source) == nil else { return }
            store.save(page, source.kind, key: source.key)
            push()
        case .failed, .lost: tried.insert(source.attempt)
        case .blocked(.alreadyWritten): await pull()
        case .blocked, .offline: waits[source.id] = now().addingTimeInterval(PageTextConstants.retrySeconds)
        }
    }
}
