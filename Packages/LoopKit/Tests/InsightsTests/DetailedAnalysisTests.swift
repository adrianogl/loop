import FITReader
import Foundation
import Storage
import Testing
@testable import Insights

@Suite struct DetailedAnalysisTests {
    @Test func splitsAndFadeForLongRunThatStopsShort() throws {
        let analysis = try #require(detailedScenario().analysis())

        #expect(analysis.kind == .long)
        #expect(analysis.splits.count == 12)
        #expect(analysis.splits.first?.paceSeconds == 271)
        #expect(analysis.splits.first?.heartRate == 159)
        #expect(analysis.splits.last?.heartRate == 170)
        #expect(analysis.fadeKm == 10)
        #expect(analysis.pauseKilometers.isEmpty)
    }

    @Test func similarRunsCarryPaceHeartRateAndDistance() throws {
        let analysis = try #require(detailedScenario().analysis())

        #expect(analysis.similar.map(\.activityId) == [1, 2, 3, 4, 5, 6, 7, 8])
        #expect(analysis.similar.allSatisfy { !$0.isOutlier })
        #expect(analysis.similar[0].pace == 300)
        #expect(analysis.similar[0].heartRate == 161)
        #expect(analysis.similar[1].kilometers == 15)
        #expect(analysis.kpis.driftPercent == 7.5)
    }

    @Test func findingsFollowTheOrderOfTheScreen() throws {
        let analysis = try #require(detailedScenario().analysis())

        #expect(analysis.findings.map(\.kind) == [.completion, .fadeKm, .hrDrift, .readiness, .weekLoad, .startPace])
        let start = try #require(analysis.finding(.startPace))
        #expect(start.tone == .info)
        #expect(start.title == "O começo rápido não pesou antes do km 10")
        #expect(start.value("fastFaded") == 3)
        #expect(start.value("fastTotal") == 5)
        #expect(start.value("slowFaded") == 0)
        #expect(start.value("slowTotal") == 3)
        #expect(start.text == "Você fez os 5 primeiros km a 4:31/km. Dos 5 longões que começaram mais rápido que 4:35/km, 3 perderam ritmo antes do km 10. Dos 3 que começaram mais devagar, nenhum perdeu ritmo.")
        #expect(start.bars.isEmpty)
    }

    @Test func fadeFindingComparesBeforeAndAfter() throws {
        let fade = try #require(detailedScenario().analysis()?.finding(.fadeKm))

        #expect(fade.title == "O pace caiu a partir do km 10")
        #expect(fade.bars.map(\.label) == ["km 1–9", "km 10–12"])
        #expect(fade.bars.map(\.value) == ["4:31", "4:51"])
        #expect(fade.bars.map(\.isCurrent) == [false, true])
        #expect(fade.text == "12 s/km mais lento que antes. Nos parecidos, a queda costuma vir no km 9.")
    }

    @Test func steadyRunSaysItHeldUntilTheEnd() throws {
        let analysis = try #require(detailedScenario(todayFade: false, todayReadiness: 80).analysis())
        let rhythm = try #require(analysis.finding(.fadeKm))

        #expect(rhythm.tone == .good)
        #expect(rhythm.title == "Não perdeu ritmo no fim")
        #expect(rhythm.bars.map(\.label) == ["km 1–4", "km 5–9"])
        #expect(rhythm.text.contains("Nos outros longões, 4 de 8 perderam ritmo antes do fim."))
    }

    @Test func weekTitleFollowsTheDifference() throws {
        let heavy = try #require(detailedScenario(todayReadiness: nil).analysis()?.finding(.weekLoad))

        #expect(heavy.title == "Semana pesada antes deste treino")
        #expect(heavy.text == "62% acima da média, com tiros nesses dias.")
        #expect(heavy.bars.map(\.value) == ["34,0 km", "21,0 km"])
        #expect(heavy.bars.map(\.share) == [1, 21.0 / 34])
    }

    @Test func readinessFindingSeparatesLowFromHighDays() throws {
        let analysis = try #require(detailedScenario().analysis())
        let readiness = try #require(analysis.finding(.readiness))

        #expect(readiness.tone == .fix)
        #expect(readiness.value("lowCount") == 2)
        #expect(readiness.value("lowMean") == 72.5)
        #expect(readiness.value("highCount") == 6)
        #expect(readiness.value("highMean") == 100)
        #expect(readiness.value("readiness") == 58)
        #expect(readiness.title == "Prontidão baixa encurta o treino")
        #expect(readiness.bars.map(\.label) == ["abaixo de 60", "60 ou mais"])
        #expect(readiness.bars.map(\.isCurrent) == [true, false])
        #expect(readiness.text == "Sua prontidão era 58. Só 2 treinos abaixo de 60.")
    }

    @Test func weekLoadComparesSevenDaysWithTheFourWeeksBefore() throws {
        let analysis = try #require(detailedScenario(todayReadiness: nil).analysis())
        let week = try #require(analysis.finding(.weekLoad))

        #expect(week.value("weekKm") == 34)
        #expect(week.value("weekAverageKm") == 21)
        let percent = try #require(week.value("percent"))
        #expect(abs(percent - (34.0 / 21 - 1) * 100) < 0.001)
        #expect(week.value("hadIntervals") == 1)
        #expect(week.tone == .fix)
        #expect(week.bars.map(\.label) == ["7 dias antes", "média de 4 semanas"])
        let load = try #require(analysis.weekLoad)
        #expect(load.lastKilometers == 34)
        #expect(load.averageKilometers == 21)
        #expect(!load.activityIds.isEmpty)
        #expect(!load.activityIds.contains(analysis.current.activityId))
    }

    @Test func completionFindingNeedsAPlan() throws {
        let plannedAnalysis = try #require(detailedScenario().analysis())
        let planned = try #require(plannedAnalysis.finding(.completion))
        let free = try #require(detailedScenario(plan: nil).analysis())

        #expect(planned.tone == .fix)
        #expect(planned.value("plannedKm") == 20)
        #expect(planned.title == "Fez 63% da distância planejada")
        #expect(planned.bars.map(\.value) == ["12,7 km", "20,0 km"])
        #expect(free.finding(.completion) == nil)
        #expect(try #require(detailedScenario(plan: 12).analysis()).finding(.completion) == nil)
    }

    @Test func planDistanceReplacesTheOneRecordedByTheWatch() throws {
        let record = detailedScenario().record
        let analysis = try #require(detailedAnalysis(record: record, history: [], daily: [], plannedMeters: 13_000))

        #expect(analysis.plannedMeters == 13_000)
        #expect(analysis.comparison?.metrics.first { $0.kind == .distance }?.planned == 13)
        #expect(analysis.finding(.completion) == nil)
    }

    @Test func recommendationsFollowTheSiteRules() throws {
        let analysis = try #require(detailedScenario().analysis())

        #expect(analysis.recommendations.map(\.kind) == [.fuel, .swapDay, .easeWeek])
        #expect(analysis.recommendations[0].title == "Gel no km 9")
        #expect(analysis.recommendations[0].number == 9)
        #expect(analysis.recommendations[0].reason == "O pace caiu a partir do km 10. Nos treinos parecidos, a queda costuma vir no km 9.")
        #expect(analysis.recommendations[1].title == "Treino forte em dia de prontidão 60 ou mais")
        #expect(analysis.recommendations[1].number == 72.5)
        #expect(analysis.recommendations[2].title == "Aliviar a semana antes do treino")
        #expect(abs(analysis.recommendations[2].number - (34.0 / 21 - 1) * 100) < 0.001)
    }

    @Test func fastStartWithEarlyFadeSuggestsTheMedianStartOfTheSteadyRuns() throws {
        let paces: [Double] = [271, 271, 271, 271, 271, 271, 271, 283, 291, 299, 299, 299]
        let analysis = try #require(detailedScenario(todayReadiness: 80, paces: paces).analysis())

        #expect(analysis.fadeKm == 8)
        #expect(analysis.recommendations.map(\.kind) == [.startPace, .fuel, .easeWeek])
        #expect(analysis.recommendations[0].title == "Primeiros 5 km a 4:40/km")
        #expect(analysis.recommendations[0].number == 280)
        #expect(analysis.recommendations[1].title == "Gel no km 7")
    }

    @Test func slowStartWithEarlyFadeGetsNoStartPaceAdvice() throws {
        let paces: [Double] = [285, 285, 285, 285, 285, 285, 285, 297, 305, 313, 313, 313]
        let analysis = try #require(detailedScenario(todayReadiness: 80, paces: paces).analysis())

        #expect(analysis.fadeKm == 8)
        #expect(!analysis.recommendations.contains { $0.kind == .startPace })
    }

    @Test func highReadinessSwapsTheDayAdviceOut() throws {
        let analysis = try #require(detailedScenario(todayReadiness: 80).analysis())

        #expect(analysis.finding(.readiness)?.tone == .info)
        #expect(analysis.recommendations.map(\.kind) == [.fuel, .easeWeek])
    }

    @Test func noGelAdviceUnderSeventyFiveMinutes() throws {
        let analysis = try #require(detailedScenario(plan: 15).analysis())

        #expect(analysis.fadeKm == 10)
        #expect(!analysis.recommendations.contains { $0.kind == .fuel })
    }

    @Test func noGelAdviceWhenThePaceFellInTheFirstHalfHour() throws {
        let paces: [Double] = [271, 271, 271, 271, 283, 291, 299, 299, 299, 299, 299, 299]
        let analysis = try #require(detailedScenario(paces: paces).analysis())

        #expect(analysis.fadeKm == 5)
        #expect(!analysis.recommendations.contains { $0.kind == .fuel })
    }

    @Test func noGelAdviceWhenTheRunHeldUntilTheEnd() throws {
        let analysis = try #require(detailedScenario(todayFade: false, todayReadiness: 80).analysis())

        #expect(analysis.fadeKm == nil)
        #expect(analysis.recommendations.map(\.kind) == [.easeWeek])
        #expect(analysis.finding(.fadeKm)?.tone == .good)
    }

    @Test func easyRunsGetHeartRateAtPaceAndDrift() throws {
        let analysis = try #require(detailedScenario(name: "Rodagem", plan: nil).analysis())

        #expect(analysis.kind == .easy)
        #expect(analysis.findings.map(\.kind) == [.fadeKm, .hrDrift, .readiness, .weekLoad, .hrAtPace])
        let pace = try #require(analysis.finding(.hrAtPace))
        #expect(pace.tone == .good)
        let delta = try #require(pace.value("deltaBpm"))
        let first = try #require(pace.value("firstBpm"))
        let last = try #require(pace.value("lastBpm"))
        #expect(delta < -2)
        #expect(first > last)
        #expect(analysis.finding(.startPace) == nil)
        #expect(!analysis.recommendations.contains { $0.kind == .fuel })
    }

    @Test func runsWithoutSamplesProduceNoAnalysis() {
        let record = makeRun(id: 1, offset: 0, name: "Longão", kilometers: 10, plan: 20)

        #expect(detailedAnalysis(record: record, history: [], daily: []) == nil)
    }

    @Test func similarRunsOutsideTheWindowOrOtherKindsAreLeftOut() throws {
        var scenario = detailedScenario()
        scenario.history.append(makeRun(id: 301, offset: 120, name: "Longão", kilometers: 20, paces: Array(repeating: 270, count: 20), plan: 20))
        scenario.history.append(makeRun(id: 302, offset: 5, name: "Tiros 5x1000", kilometers: 10, paces: Array(repeating: 250, count: 10)))
        let analysis = try #require(scenario.analysis())

        #expect(analysis.similar.count == 8)
        #expect(!analysis.similar.map(\.activityId).contains(301))
        #expect(!analysis.similar.map(\.activityId).contains(302))
    }

    @Test func similarRunsAreLimitedToTheEightMostRecent() throws {
        var scenario = detailedScenario()
        scenario.history.append(makeRun(id: 303, offset: 88, name: "Longão", kilometers: 20, paces: Array(repeating: 270, count: 20), plan: 20))
        let analysis = try #require(scenario.analysis())

        #expect(analysis.similar.count == 8)
        #expect(!analysis.similar.map(\.activityId).contains(303))
        #expect(analysis.readinessDays == 9)
    }

    @Test func goalNoteBecomesAFinding() throws {
        let goal = DetailedGoalNote(title: "Longo contínuo 16 km", status: "Quase", isMet: false, lines: ["Maior trecho: 12,7 km."])
        var scenario = detailedScenario()
        scenario.daily = []
        scenario.history = []
        let analysis = try #require(scenario.analysis(goals: [goal]))

        let finding = try #require(analysis.finding(.goal))
        #expect(finding.title == "Meta: Longo contínuo 16 km")
        #expect(finding.text == "Quase. Maior trecho: 12,7 km.")
        #expect(finding.tone == .info)
    }

    @Test func goalStatusStartsWithACapitalLetterOrStaysOut() throws {
        func text(_ status: String?) throws -> String? {
            let note = DetailedGoalNote(title: "10 km em 40:00", status: status, isMet: false, lines: ["Blocos fortes a 3:50/km."])
            var scenario = detailedScenario()
            scenario.daily = []
            scenario.history = []
            return try #require(scenario.analysis(goals: [note])).finding(.goal)?.text
        }

        #expect(try text("ainda não") == "Ainda não. Blocos fortes a 3:50/km.")
        #expect(try text(nil) == "Blocos fortes a 3:50/km.")
    }

    @Test func pausesFindingReportsTheLongestStretch() throws {
        var rows = [FITSample(t: 0, distance: 0)]
        var time = 0.0
        var distance = 0.0
        for km in 0..<8 {
            for _ in 0..<10 {
                time += 27
                distance += 100
                rows.append(FITSample(t: time, heartRate: 150, distance: distance))
            }
            if km == 3 {
                time += 60
                rows.append(FITSample(t: time, heartRate: 140, distance: distance))
            }
        }
        let record = makeRun(id: 100, offset: 0, name: "Longão", kilometers: 8, paces: nil)
        record.samplesData = try JSONEncoder().encode(rows)
        let analysis = try #require(detailedAnalysis(record: record, history: [], daily: []))

        let finding = try #require(analysis.finding(.pauses))
        #expect(finding.tone == .fix)
        #expect(finding.value("pauses") == 1)
        #expect(finding.text.hasPrefix("Foi 1 pausa, no km 4,0."))
        #expect(analysis.pauseKilometers == [4])
    }
}

@Suite struct DetailedAnalysisMathTests {
    @Test func fadeNeedsTheNextKilometerStillSlowerOrTheLastOne() {
        let spike = [270.0, 270, 270, 270, 285, 270, 270, 270]
        let fade = [270.0, 270, 270, 270, 285, 286, 270, 270]
        let partialRecovery = [270.0, 270, 270, 270, 280, 275, 270]

        #expect(fadeKilometer(spike) == nil)
        #expect(fadeKilometer(fade) == 5)
        #expect(fadeKilometer(partialRecovery) == 5)
        #expect(fadeKilometer([270, 270, 270, 270, 270, 290]) == 6)
    }

    @Test func fadeIgnoresTheFirstTwoKilometers() {
        #expect(fadeKilometer([300, 270, 270, 270, 270]) == nil)
        #expect(fadeKilometer([270, 285, 285, 285, 285]) == nil)
        #expect(fadeKilometer([270, 270, 285, 285]) == 3)
    }

    @Test func fadeNeedsEightSecondsOverTheMedian() {
        #expect(fadeKilometer([270, 270, 270, 277, 277, 277]) == nil)
        #expect(fadeKilometer([270, 270, 270, 278, 278, 270]) == 4)
    }

    @Test func decouplingComparesSpeedPerBeatBetweenHalves() throws {
        let splits = [DetailedSplit(km: 1, paceSeconds: 330, heartRate: 130)] + (2...5).map { DetailedSplit(km: $0, paceSeconds: $0 <= 3 ? 300 : 315, heartRate: $0 <= 3 ? 150 : 160) }
        let first = (1000.0 / 300) / 150
        let second = (1000.0 / 315) / 160

        let drift = try #require(decoupling(splits))
        #expect(abs(drift - (first - second) / first * 100) < 0.0001)
        #expect(decoupling(Array(splits.prefix(4))) == nil)
    }

    @Test func splitsIgnoreStoppedTimeAndTheLastPartialKilometer() {
        var rows = [FITSample(t: 0, distance: 0)]
        rows.append(FITSample(t: 300, distance: 1_000))
        rows.append(FITSample(t: 400, distance: 1_000))
        rows.append(FITSample(t: 700, distance: 2_000))
        rows.append(FITSample(t: 800, distance: 2_300))

        let splits = detailedSplits(rows)
        #expect(splits.map(\.paceSeconds) == [300, 300])
    }

    @Test func splitsIgnoreStandingTimeRecordedEverySecond() {
        let splits = detailedSplits(steadyRun(kilometers: 3, pace: 285, standing: [(meters: 1_500, seconds: 60)]))
        #expect(splits.map(\.paceSeconds) == [285, 285, 285])
    }

    @Test func plannedRestInsideAKilometerIsNotAFade() {
        let rests = [3_000.0, 6_000, 9_000, 12_000].map { (meters: $0 + 10, seconds: 60.0) }
        let splits = detailedSplits(steadyRun(kilometers: 15, pace: 285, standing: rests))
        #expect(splits.allSatisfy { abs($0.paceSeconds - 285) <= 1 })
        #expect(fadeKilometer(splits.map(\.levelPace)) == nil)
    }

    @Test func stridesAtTheEndOfAnEasyRunAreNotAFade() throws {
        var rows = steadyRun(kilometers: 10, pace: 290, standing: [])
        var time = rows.last?.t ?? 0
        var distance = rows.last?.distance ?? 0
        for _ in 0..<40 { time += 2.9; distance += 10; rows.append(FITSample(t: time, speed: 10 / 2.9, distance: distance)) }
        let stridesStart = time
        for _ in 0..<6 {
            for _ in 0..<10 { time += 2.2; distance += 10; rows.append(FITSample(t: time, speed: 10 / 2.2, distance: distance)) }
            for _ in 0..<60 { time += 1; distance += 1.2; rows.append(FITSample(t: time, speed: 1.2, distance: distance)) }
        }
        let prescription = WorkoutPrescription(name: "Rodagem 11 km", steps: [
            PrescribedStep(index: 0, intensity: .active, duration: .distance(meters: 10_400), target: .open),
            PrescribedStep(index: 1, intensity: .active, duration: .distance(meters: 100), target: .open),
            PrescribedStep(index: 2, intensity: .rest, duration: .time(seconds: 60), target: .open),
            PrescribedStep(index: 3, intensity: .active, duration: .repeatSteps(fromIndex: 1, count: 6), target: .open),
        ])
        var laps = [LapSummary(stepIndex: 0, intensity: .active, startOffset: 0, timerSeconds: stridesStart, distance: 10_400)]
        for rep in 0..<6 {
            let start = stridesStart + Double(rep) * 82
            laps.append(LapSummary(stepIndex: 1, intensity: .active, startOffset: start, timerSeconds: 22, distance: 100))
            laps.append(LapSummary(stepIndex: 2, intensity: .rest, startOffset: start + 22, timerSeconds: 60, distance: 72))
        }
        let record = ActivityRecord(
            activityId: 300, typeKey: "running", name: "Rodagem 11 km", start: noon(fixtureToday), distance: distance, duration: time,
            samplesData: try JSONEncoder().encode(rows), localDay: fixtureToday.iso, workoutName: "Rodagem 11 km",
            structureData: try JSONEncoder().encode(WorkoutStructure(prescription: prescription, laps: laps))
        )

        let run = PreparedRun(record)
        #expect(run.splits.count == 10)
        #expect(run.fadeKm == nil)
        #expect(fadeKilometer(detailedSplits(rows).map(\.levelPace)) == 11)
    }

    @Test func realFadeWithoutStopsIsStillFound() {
        var rows = steadyRun(kilometers: 11, pace: 285, standing: [])
        var time = rows.last?.t ?? 0
        var distance = rows.last?.distance ?? 0
        for _ in 0..<(4 * 100) {
            time += 3.05
            distance += 10
            rows.append(FITSample(t: time, speed: 10 / 3.05, distance: distance))
        }
        #expect(fadeKilometer(detailedSplits(rows).map(\.levelPace)) == 12)
    }

    @Test func linearFitReturnsSlopeAndIntercept() throws {
        let fit = try #require(linearFit([(x: 0, y: 160), (x: 10, y: 158), (x: 20, y: 156)]))

        #expect(abs(fit.slope + 0.2) < 0.0001)
        #expect(abs(fit.intercept - 160) < 0.0001)
        #expect(linearFit([(x: 1, y: 1), (x: 1, y: 2)]) == nil)
    }
}

private func steadyRun(kilometers: Int, pace: Double, standing: [(meters: Double, seconds: Double)]) -> [FITSample] {
    let step = 10.0
    let stepSeconds = pace * step / 1_000
    var rows = [FITSample(t: 0, speed: step / stepSeconds, distance: 0)]
    var time = 0.0
    var distance = 0.0
    var pending = standing.sorted { $0.meters < $1.meters }
    while distance < Double(kilometers) * 1_000 {
        time += stepSeconds
        distance += step
        rows.append(FITSample(t: time, speed: step / stepSeconds, distance: distance))
        if let stop = pending.first, distance >= stop.meters {
            pending.removeFirst()
            for _ in 0..<Int(stop.seconds) {
                time += 1
                rows.append(FITSample(t: time, speed: 0, distance: distance))
            }
        }
    }
    return rows
}
