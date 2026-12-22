import FITReader
import Testing
import WorkoutAnalysis
@testable import loop

@Suite struct SessionEffortTextTests {
    private static func review(_ blocks: [(meters: Double, pace: Double, heartRate: Double?)], target: Bool = true) -> SessionEffortReview? {
        var steps: [PrescribedStep] = []
        var segments: [SyntheticRun.Segment] = []
        for (index, block) in blocks.enumerated() {
            steps.append(SyntheticRun.step(index * 2, .active, meters: block.meters, target: SyntheticRun.pace(250, 256)))
            steps.append(SyntheticRun.rest(index * 2 + 1, seconds: 60))
            let heartRate = block.heartRate ?? 0
            segments.append(.init(step: index * 2, intensity: .active, meters: block.meters, seconds: block.pace * block.meters / 1_000, heartRateFrom: heartRate, heartRateTo: heartRate))
            segments.append(.init(step: index * 2 + 1, intensity: .rest, meters: 5, seconds: 60, heartRateFrom: heartRate, heartRateTo: heartRate))
        }
        let run = SyntheticRun(steps: steps, segments: segments)
        var structure = run.structure
        if blocks.allSatisfy({ $0.heartRate == nil }) {
            structure.laps = structure.laps.map { lap in
                var lap = lap
                lap.avgHeartRate = nil
                lap.maxHeartRate = nil
                return lap
            }
        }
        return reviewSessionEffort(blocks: buildBlocks(structure, zones: SyntheticRun.zones), samples: run.samples, zones: SyntheticRun.zones) { _ in 4 }
    }

    private static func halves(_ first: (pace: Double, heartRate: Double), _ last: (pace: Double, heartRate: Double)) -> String? {
        let run = SyntheticRun(steps: [SyntheticRun.step(0, .active, meters: 8_000, target: SyntheticRun.pace(290, 304))], segments: [
            .init(step: 0, intensity: .active, meters: 4_000, seconds: first.pace * 4, heartRateFrom: first.heartRate, heartRateTo: first.heartRate),
            .init(step: 0, intensity: .active, meters: 4_000, seconds: last.pace * 4, heartRateFrom: last.heartRate, heartRateTo: last.heartRate),
        ])
        return run.review.flatMap(SessionEffortText.headline)
    }

    @Test func continuousHeadlinesCoverEveryDirection() {
        #expect(Self.halves((291, 144), (296, 151)) == "No fim, mais esforço para um ritmo um pouco mais lento.")
        #expect(Self.halves((291, 144), (299, 151)) == "No fim, mais esforço para um ritmo mais lento.")
        #expect(Self.halves((291, 144), (292, 151)) == "No fim, mais esforço para um ritmo parecido.")
        #expect(Self.halves((296, 144), (291, 151)) == "Ritmo um pouco mais rápido no fim, com a FC 7 bpm mais alta.")
        #expect(Self.halves((291, 144), (299, 145)) == "Ritmo mais lento no fim, com a FC estável.")
        #expect(Self.halves((291, 151), (299, 144)) == "Ritmo mais lento no fim, com a FC 7 bpm mais baixa.")
        #expect(Self.halves((291, 144), (292, 146)) == "Ritmo e FC estáveis do começo ao fim.")
        #expect(Self.halves((291, 151), (291, 144)) == "Ritmo parecido no fim, com a FC 7 bpm mais baixa.")
        #expect(Self.halves((299, 144), (291, 144)) == "Ritmo mais rápido no fim, com a FC estável.")
        #expect(Self.halves((299, 151), (291, 144)) == "Ritmo mais rápido no fim, com a FC 7 bpm mais baixa.")
    }

    @Test func blockHeadlinesCoverEveryDirection() {
        let text = { (paces: [(Double, Double?)]) in Self.review(paces.map { (1_000, $0.0, $0.1) }).flatMap(SessionEffortText.headline) }

        #expect(text([(253, 161), (252, 163), (253, 165)]) == "Ritmo igual do primeiro ao último, com a FC 4 bpm mais alta.")
        #expect(text([(253, 161), (254, 165)]) == "Ritmo parecido do primeiro ao último, com a FC 4 bpm mais alta.")
        #expect(text([(253, 161), (270, 163), (253, 165)]) == "Ritmo parecido no primeiro e no último bloco, com a FC 4 bpm mais alta.")
        #expect(text([(253, 161), (253, 162)]) == "Ritmo e FC estáveis do primeiro ao último bloco.")
        #expect(text([(253, 161), (270, 163), (253, 162)]) == "Ritmo e FC parecidos no primeiro e no último bloco.")
        #expect(text([(253, 161), (257, 165)]) == "No último bloco, mais esforço para um ritmo um pouco mais lento.")
        #expect(text([(253, 161), (245, 165)]) == "Ritmo mais rápido no último bloco, com a FC 4 bpm mais alta.")
        #expect(text([(253, 165), (262, 161)]) == "Ritmo mais lento no último bloco, com a FC 4 bpm mais baixa.")
        #expect(text([(253, nil), (253, nil)]) == "Ritmo estável do primeiro ao último bloco.")
        #expect(text([(253, nil), (262, nil)]) == "Ritmo mais lento no último bloco.")
    }

    @Test func shortRepeatHeadlinesLookOnlyAtThePace() {
        let text = { (paces: [Double]) in Self.review(paces.map { (400, $0, 165) }).flatMap(SessionEffortText.headline) }

        #expect(text([226, 227, 225]) == "Ritmo firme até o último tiro.")
        #expect(text([226, 240, 225]) == "Primeiro e último tiro no mesmo ritmo.")
        #expect(text([226, 236]) == "Último tiro mais lento que o primeiro.")
        #expect(text([226, 222]) == "Último tiro um pouco mais rápido que o primeiro.")
    }

    @Test func differentBlocksCountTheOnesOnTarget() {
        let text = { (blocks: [(Double, Double)]) in Self.review(blocks.map { ($0.0, $0.1, 160) }).flatMap(SessionEffortText.headline) }

        #expect(text([(3_000, 253), (2_000, 252)]) == "Os dois trechos saíram no alvo.")
        #expect(text([(3_000, 253), (2_000, 262), (1_000, 263)]) == "1 de 3 trechos saiu no alvo.")
        #expect(text([(3_000, 253), (2_000, 252), (1_000, 263)]) == "2 de 3 trechos saíram no alvo.")
        #expect(text([(3_000, 263), (2_000, 262)]) == "Nenhum dos dois trechos saiu no alvo.")
    }

    @Test func tablesShowTheDifferenceInWords() throws {
        let equal = try #require(SyntheticRun.equalBlocks.review.flatMap(SessionEffortText.table))
        let short = try #require(SyntheticRun.shortRepeats.review.flatMap(SessionEffortText.table))

        #expect(equal.first == "1º bloco" && equal.last == "4º bloco")
        #expect(equal.rows[0] == EffortCompareRow(title: "Ritmo", first: "4:13", last: "4:13", difference: "igual"))
        #expect(equal.rows[1].difference == "4 bpm a mais")
        #expect(short.first == "1º tiro" && short.last == "12º tiro")
        #expect(short.rows == [
            EffortCompareRow(title: "Ritmo", first: "3:46", last: "3:45", difference: "1 s mais rápido"),
            EffortCompareRow(title: "FC máx", first: "164", last: "175", difference: "11 bpm a mais"),
        ])
    }

    @Test func groupRowsNameEasyAndHardParts() throws {
        let review = try #require(SyntheticRun.strongFinish.review)
        let rows = SessionEffortText.groups(review)

        #expect(rows.map(\.title) == ["14 km leves", "6 km fortes"])
        #expect(rows.map(\.target) == ["alvo 4:50–5:04", "alvo 4:33–4:39"])
        #expect(rows.map(\.status) == ["no alvo", "no alvo"])
        #expect(SessionEffortText.headline(review) == "Os dois trechos saíram no alvo.")
    }

    @Test func groupWithMixedResultsSaysHowManyWereOnTarget() throws {
        let review = try #require(Self.review([(2_000, 253, 160), (2_000, 262, 160), (1_000, 253, 160)]))

        #expect(SessionEffortText.groups(review).map(\.title) == ["2 × 2 km", "1 km"])
        #expect(SessionEffortText.groups(review).map(\.status) == ["1 de 2 no alvo", "no alvo"])
    }

    @Test func captionsNameTheTarget() throws {
        let easy = try #require(SyntheticRun.easyWithStrides.review)
        let short = try #require(SyntheticRun.shortRepeats.review)
        let equal = try #require(SyntheticRun.equalBlocks.review)

        #expect(SessionEffortText.caption(easy, metric: .pace) == EffortChartCaption(start: "início", target: "faixa: alvo 4:50–5:04", end: "10,4 km", showsBand: true))
        #expect(SessionEffortText.caption(easy, metric: .heartRate).target == "faixa: alvo Z2")
        #expect(SessionEffortText.caption(equal, metric: .heartRate).target == "faixa: alvo de cada bloco")
        #expect(SessionEffortText.caption(short, metric: .pace) == EffortChartCaption(start: "1º tiro", target: "faixa: alvo 3:42–3:50", end: "12º tiro", showsBand: true))
        #expect(SessionEffortText.caption(short, metric: .heartRate).target == "sem alvo de FC")
    }

    @Test func paceAxisPutsFasterOnTop() throws {
        let chart = try #require(SyntheticRun.easyWithStrides.review).chart
        let domain = SessionEffortScale.domain(chart, metric: .pace)

        #expect(SessionEffortScale.position(280, metric: .pace, in: domain) > SessionEffortScale.position(300, metric: .pace, in: domain))
    }

    @Test func touchedStretchShowsPaceAndHeartRate() {
        func mark(_ kind: SessionEffortMarkKind, meters: Double, heartRate: Int? = 151) -> SessionEffortMark {
            SessionEffortMark(kind: kind, ordinal: 3, meters: meters, from: 0, to: 10, paceSeconds: 296, heartRate: heartRate)
        }

        #expect(SessionEffortText.mark(mark(.kilometer, meters: 1_000), short: false) == "Km 3 · 4:56 · 151 bpm")
        #expect(SessionEffortText.mark(mark(.lastPart, meters: 402), short: false) == "Últimos 400 m · 4:56 · 151 bpm")
        #expect(SessionEffortText.mark(mark(.block, meters: 2_000), short: false) == "3º bloco · 4:56 · 151 bpm")
        #expect(SessionEffortText.mark(mark(.block, meters: 400, heartRate: nil), short: true) == "3º tiro · 4:56")
    }
}
