import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct SummaryTopicBuilderTests {
    private static func list(
        _ run: SyntheticRun, name: String?, entries: [AnalysisEntry] = [], headline: String? = nil, signals: [AboveExpectedSignal] = [],
        done: Double? = nil, planned: Double? = nil, temperature: Double? = nil
    ) -> SummaryTopicList {
        SummaryTopicBuilder.list(SummaryTopicInput(
            summary: WorkoutAnalysisSummary(headline: headline, sentences: ["Detalhe da perda."], next: nil, entries: entries), sections: WorkoutSectionBuilderTests.sections(run, name: name),
            aboveExpected: signals, doneMeters: done, plannedMeters: planned, temperature: temperature, averagePace: 300, averageHeartRate: 145
        ))
    }

    private static func entry(_ id: Int, _ tag: AnalysisTag, _ kind: FindingKind?) -> AnalysisEntry {
        AnalysisEntry(id: id, tag: tag, title: "Item \(id)", evidence: "prova \(id)", why: "Motivo \(id).", kind: kind)
    }

    @Test func intervalsOnTargetAndStrongFinish() {
        let run = DetailedNarrativeFixtures.repeats([232, 235, 235, 235, 235, 231, 230, 231], short: [221, 222, 223])
        let topics = Self.list(run, name: "VO2").topics
        #expect((3 ... 5).contains(topics.count))
        #expect(topics[0].title == "8 × 400 m no alvo")
        #expect(topics.contains { $0.mark == .standout && $0.title == "Final forte" && $0.detail.contains("3:51, 3:50 e 3:51") })
        #expect(topics.contains { $0.title == "3 × 200 m no alvo" && $0.detail.contains("3:41, 3:42 e 3:43") })
        #expect(!topics.contains { $0.mark == .attention })
    }

    @Test func missedRepeatsBecomeAttentionWithTheSize() throws {
        let topic = try #require(Self.list(WorkoutPageFixtures.missed, name: "VO2").topics.first { $0.mark == .attention })
        #expect(topic.title.hasSuffix("dos 8 × 400 m no alvo"))
        #expect(topic.detail.contains("até 12 s/km"))
    }

    @Test func longRunExplainsTheStartAndTheFade() {
        let topics = Self.list(WorkoutPageFixtures.long, name: "Longão 16 km", done: 16_000, planned: 16_000, temperature: 27).topics
        #expect(topics[0] == SummaryTopic(mark: .good, title: "Distância completa", detail: "16 km, com 27 °C."))
        #expect(topics.filter { $0.mark == .attention }.map(\.title) == ["Começou rápido demais", "O ritmo caiu no fim"])
        #expect(topics.last?.detail == "Do km 14 ao 16, 5:15/km, até 22 s/km mais lento que o alvo.")
    }

    @Test func steadyRunFillsUpToThreeTopics() {
        let list = Self.list(WorkoutPageFixtures.easy, name: "Rodagem 10 km", done: 10_000, planned: 10_000)
        #expect(list.topics.count == 3)
        #expect(list.topics.map(\.title).prefix(2) == ["Distância completa", "Ritmo no alvo"])
        #expect(list.more.isEmpty)
    }

    @Test func runWithoutTargetNeverSaysOnTarget() {
        let topics = Self.list(WorkoutPageFixtures.free, name: nil, done: 6_000).topics
        #expect(topics.map(\.title) == ["Ritmo médio de 5:00/km", "FC média de 145 bpm", "Km 6 foi o mais rápido"])
        #expect(!topics.contains { ($0.title + $0.detail).contains("alvo") })
    }

    @Test func attentionComesLastAndTheRestStaysInMore() {
        let entries = [
            Self.entry(0, .fix, .cardiacDrift), Self.entry(1, .fix, .runFormFade), Self.entry(2, .fix, .hardOnLowReadiness), Self.entry(3, .fix, .highAcuteChronic),
            Self.entry(4, .good, .goodRecovery), Self.entry(5, .expected, .windAgainst),
        ]
        let list = Self.list(WorkoutPageFixtures.easy, name: "Rodagem 10 km", entries: entries, done: 10_000, planned: 10_000)
        #expect(list.topics.count == 5)
        #expect(list.topics.map(\.mark) == [.good, .good, .attention, .attention, .attention])
        #expect(list.topics.last?.title == "Prontidão baixa, prova 2")
        #expect(list.more.map(\.title) == ["Item 4", "Item 3", "Item 5"])
    }

    @Test func signalAboveExpectedStandsOut() {
        let signal = AboveExpectedSignal(kind: .heartRateAtPace, before: 155, today: 151, compared: 3)
        let topics = Self.list(WorkoutPageFixtures.easy, name: "Rodagem 10 km", signals: [signal]).topics
        #expect(topics.contains(SummaryTopic(mark: .standout, title: "FC mais baixa no mesmo ritmo", detail: "151 bpm hoje, contra 155 nos últimos 3.")))
    }
}
