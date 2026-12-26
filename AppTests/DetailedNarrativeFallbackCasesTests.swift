import FITReader
import Foundation
import LoopCore
import Testing
import WorkoutAnalysis
@testable import Insights
@testable import loop

@MainActor
@Suite struct DetailedNarrativeFallbackCasesTests {
    private typealias F = DetailedNarrativeFixtures
    private typealias S = SyntheticRun

    private func repeats(_ paces: [Double], heartRates: [Double], lastMeters: Double, id: Int64) throws -> DetailedNarrativeSource {
        let run = SyntheticRun(
            steps: [S.step(0, .active, meters: 1_000, target: S.pace(236, 244)), S.rest(1, seconds: 120), S.repeats(2, from: 0, count: paces.count)],
            segments: paces.enumerated().flatMap { index, pace in
                let meters = index == paces.count - 1 ? lastMeters : 1_000
                return [
                    S.Segment(step: 0, intensity: .active, meters: meters, seconds: pace * meters / 1_000, heartRateFrom: heartRates[index], heartRateTo: heartRates[index]),
                    S.Segment(step: 1, intensity: .rest, meters: 10, seconds: 120, heartRateFrom: 150, heartRateTo: 120),
                ]
            }
        )
        return try #require(try F.source([F.record(run, name: "Tiros 6x1km", id: F.garminId + id)]))
    }

    @Test func abandonedLastRepeatIsNotReadAsAStrongFinish() throws {
        let source = try repeats([234, 240, 243, 241, 237, 236], heartRates: [163, 162, 160, 158, 157, 155], lastMeters: 500, id: 800)
        let text = DetailedNarrativeFallback.text(source.blocks[0])
        let summary = DetailedNarrativeFallback.summary(source.analysis, blocks: source.blocks)

        #expect(text == "Você abriu a 3:54/km, um pouco acima do alvo. O ritmo caiu até o 3º, a 4:03/km, e depois voltou: o último completo saiu a 3:57/km. Dos 6 tiros, 4 ficaram dentro do alvo, 1 saiu um pouco acima e 1 saiu sem completar a distância. Segurar o 1º dentro do alvo deve deixar a série mais regular na próxima vez que você fizer um treino assim.")
        #expect(summary.hasPrefix("Você não completou o último tiro de 1 km."))
        #expect(!(text + summary).contains("Sobrou ritmo") && !summary.contains("mais forte"))
    }

    @Test func completeSeriesKeepsTheStrongFinish() throws {
        let source = try repeats([234, 240, 243, 241, 237, 236], heartRates: [163, 162, 160, 158, 157, 155], lastMeters: 1_000, id: 801)

        #expect(DetailedNarrativeFallback.text(source.blocks[0]).contains("Sobrou ritmo no fim."))
        #expect(DetailedNarrativeFallback.summary(source.analysis, blocks: source.blocks).hasPrefix("Você terminou mais forte"))
    }

    @Test func threeCompleteRepeatsAreNotEnoughForAdvice() throws {
        let source = try repeats([240, 245, 250, 236], heartRates: [150, 150, 150, 150], lastMeters: 500, id: 802)

        #expect(!DetailedNarrativeFallback.text(source.blocks[0]).contains("próxima vez"))
    }

    private func running(_ paces: [Double], climbs: [Double] = [], kind: RunKind = .long) -> String {
        let splits = paces.enumerated().map { index, pace in
            DetailedSplit(km: index + 1, paceSeconds: pace, heartRate: 140, climb: climbs.isEmpty ? 0 : climbs[index])
        }
        let current = DetailedRunPoint(activityId: 1, day: Day(iso: "2026-12-15")!, pace: paces.reduce(0, +) / Double(paces.count), heartRate: 140, kilometers: Double(paces.count))
        return DetailedNarrativeFallback.summary(
            DetailedAnalysis(
                kind: kind, kpis: DetailedKPIs(), splits: splits, fadeKm: nil, pauseKilometers: [], current: current, similar: [], comparison: nil,
                plannedMeters: nil, windowDays: 90, readinessDays: 0, findings: [], recommendations: []
            ), blocks: []
        )
    }

    @Test func climbOnlyExplainsTheFallWhenItIsMostOfIt() throws {
        let flat = Array(repeating: 300.0, count: 4)
        let small = running(flat + Array(repeating: 304, count: 4), climbs: Array(repeating: 0, count: 7) + [6])
        let large = running(flat + Array(repeating: 310, count: 4), climbs: Array(repeating: 0, count: 4) + Array(repeating: 12, count: 4))

        #expect(small == "O ritmo caiu na segunda metade: de 5:00/km para 5:04/km. Foram 8,0 km a 5:02/km.")
        #expect(large.hasPrefix("A segunda metade saiu a 5:10/km, contra 5:00/km na primeira, e a subida explica a maior parte da diferença."))
        #expect(!large.contains("próxima vez"))
    }

    @Test func equalHalvesWithVariedKilometersAreNotSteady() {
        let text = running([300, 300, 330, 330, 330, 330, 300, 300])

        #expect(text == "As duas metades saíram quase iguais, a 5:15/km e 5:15/km, mas o ritmo variou entre os km, de 5:00 a 5:30/km. Foram 8,0 km a 5:15/km. O km 3 foi o mais lento, a 5:30/km.")
    }

    @Test(arguments: [(314.0, true), (315.0, false)])
    func steadyPaceHasALimit(slowest: Double, isSteady: Bool) {
        let text = running([300, 300, slowest, 300, 300, slowest, 300, 300])

        #expect(text.contains("Você manteve o ritmo") == isSteady)
        #expect(text.contains("Vale repetir") == isSteady)
    }

    @Test func intervalsWithoutBlocksDoNotCompareHalves() {
        #expect(running([300, 240, 240, 240, 300, 300], kind: .intervals) == "Foram 6,0 km a 4:30/km. Os km ficaram entre 4:00 e 5:00/km.")
    }

    private func continuous(_ laps: [(pace: Double, meters: Double, climb: Double)], target: StepTarget = SyntheticRun.pace(236, 250)) throws -> (text: String, summary: String) {
        let meters = laps.reduce(0) { $0 + $1.meters }
        let seconds = laps.reduce(0) { $0 + $1.pace * $1.meters / 1_000 }
        let done = laps.map {
            LapSummary(startOffset: 0, timerSeconds: $0.pace * $0.meters / 1_000, distance: $0.meters, avgSpeed: 1_000 / $0.pace, avgHeartRate: 160, climb: $0.climb)
        }
        let average = seconds * 1_000 / meters
        let block = WorkoutBlock(
            kind: .active, ordinal: 1, label: "Bloco", prescribed: S.step(0, .active, meters: meters, target: target), laps: done, seconds: seconds, distance: meters,
            avgSpeed: meters / seconds, avgHeartRate: 160, maxHeartRate: 170, dominantZone: nil, status: average > 250 ? .slower : .inTarget
        )
        let blocks = DetailedBlockBuilder.blocks([block])
        let current = DetailedRunPoint(activityId: 1, day: Day(iso: "2026-12-15")!, pace: average, heartRate: 160, kilometers: meters / 1_000)
        let analysis = DetailedAnalysis(
            kind: .tempo, kpis: DetailedKPIs(), splits: [], fadeKm: nil, pauseKilometers: [], current: current, similar: [], comparison: nil,
            plannedMeters: nil, windowDays: 90, readinessDays: 0, findings: [], recommendations: []
        )
        return (DetailedNarrativeFallback.text(try #require(blocks.first)), DetailedNarrativeFallback.summary(analysis, blocks: blocks))
    }

    @Test func lapsInsideTheTargetAreNotALoss() throws {
        let result = try continuous([(240, 1_000, 0), (248, 1_000, 0)])

        #expect(result.text == "Você fez 2 km a 4:04/km, dentro do alvo, com FC média de 160 bpm. As voltas foram de 4:00 a 4:08/km, todas dentro do alvo.")
        #expect(!result.summary.contains("caiu"))
    }

    @Test func adviceNeedsFourFullLapsOutOfTheTarget() throws {
        let three = try continuous([(245, 1_000, 0), (252, 1_000, 0), (258, 1_000, 0)])
        let four = try continuous([(245, 1_000, 0), (252, 1_000, 0), (258, 1_000, 0), (262, 1_000, 0)])

        #expect(three.text.hasSuffix("Você abriu a 4:05/km e perdeu ritmo: a última volta saiu a 4:18/km."))
        #expect(four.text.hasSuffix("a última volta saiu a 4:22/km. Na próxima vez que fizer um treino assim, começar um pouco mais contido deve ajudar a segurar o ritmo até o fim."))
        #expect(four.summary.hasPrefix("O ritmo caiu ao longo do"))
    }

    @Test func climbInTheLossGivesNoAdvice() throws {
        let result = try continuous([(245, 1_000, 0), (250, 1_000, 0), (256, 1_000, 10), (262, 1_000, 20)])

        #expect(result.text.hasSuffix("Você abriu a 4:05/km, e a última volta saiu a 4:22/km. A subida pesou nessa diferença."))
        #expect(!result.summary.contains("caiu"))
    }

    @Test func discardedPartialLapIsTold() throws {
        let result = try continuous([(245, 1_000, 0), (252, 1_000, 0), (258, 1_000, 0), (262, 1_000, 0), (230, 300, 0)])

        #expect(result.text.contains("a última volta cheia saiu a 4:22/km"))
    }

    @Test func longTargetListsAreSplit() throws {
        let source = try #require(try F.source([F.record(F.repeats(Array(repeating: 233, count: 60)), name: "VO2", id: F.garminId + 810)]))
        let facts = try #require(DetailedNarrativeFacts.request(source).blocks.first { $0.title == "60 × 400 m" }).facts
        let inside = facts.filter { $0.hasPrefix("Dentro do alvo: ") }

        #expect(inside.count == 2)
        #expect(inside.joined().matches(of: /\d+º/).count == 60)
        #expect(facts.allSatisfy { $0.count <= 240 } && facts.count <= 20)
    }
}
