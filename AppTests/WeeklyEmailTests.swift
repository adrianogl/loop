import Foundation
import GarminAPI
import Insights
import Testing
import LoopCore
@testable import loop

@Suite struct WeeklyEmailTests {
    private let closed = Day(iso: "2026-11-23")!
    private let next = Day(iso: "2026-11-30")!
    private var saturday: Day { closed.adding(days: 5) }

    private func report() -> WeeklyReport {
        let runs = [
            ReportRun(title: "Rodagem", kilometers: 12.3, score: 95, day: closed.iso, kind: .easy),
            ReportRun(title: "Limiar", kilometers: 9, score: 88, day: closed.adding(days: 1).iso, kind: .threshold),
            ReportRun(title: "Rodagem", kilometers: 6, score: 70, day: closed.adding(days: 2).iso, kind: .easy),
            ReportRun(title: "Livre", kilometers: 5, score: nil, day: closed.adding(days: 3).iso, kind: .easy),
            ReportRun(title: "Longão", kilometers: 15.8, score: 81, day: closed.adding(days: 5).iso, kind: .long),
        ]
        let sessions = [
            PlannedSession(day: closed, title: "Rodagem", kilometers: 12, kind: .easy),
            PlannedSession(day: closed.adding(days: 1), title: "Limiar", kilometers: 9, kind: .threshold),
            PlannedSession(day: closed.adding(days: 2), title: "Rodagem", kilometers: 10, kind: .easy),
            PlannedSession(day: closed.adding(days: 4), title: "VO2", kilometers: 9, kind: .intervals),
            PlannedSession(day: closed.adding(days: 5), title: "Longão", kilometers: 20, kind: .long),
            PlannedSession(day: closed.adding(days: 6), title: "Rodagem", kilometers: 6, kind: .easy),
        ]
        return WeeklyReportBuilder.report(start: closed, isCurrent: true, runs: runs, plannedKm: 66, race: nil, sessions: sessions, today: closed.adding(days: 6))
    }

    private func closedWorkouts() -> [TrainerWorkout] {
        [
            TrainerWorkout(day: closed, kind: .easy, title: "Rodagem 12 km", totalMeters: 12_000, steps: [], paceLow: 290, paceHigh: 304, rationale: ""),
            TrainerWorkout(
                day: closed.adding(days: 1), kind: .threshold, title: "Limiar 9 km", totalMeters: 9_000,
                steps: [
                    TrainerStep(kind: .warmup, meters: 3_000, paceLow: 290, paceHigh: 304),
                    TrainerStep(kind: .work, repeats: 5, meters: 1_000, paceLow: 256, paceHigh: 262),
                    TrainerStep(kind: .recovery, repeats: 4, meters: 0, restSeconds: 60),
                ],
                rationale: ""
            ),
            TrainerWorkout(day: closed.adding(days: 6), kind: .easy, title: "Rodagem 6 km", totalMeters: 6_000, steps: [], paceLow: 290, paceHigh: 304, rationale: ""),
        ]
    }

    private func closedRuns() -> [WeeklyClosedRun] {
        [
            WeeklyClosedRun(day: closed, kilometers: 12.3, paceSeconds: 308, heartRate: 155, score: 95),
            WeeklyClosedRun(day: closed.adding(days: 1), kilometers: 9, paceSeconds: 273, heartRate: 158, score: 88),
            WeeklyClosedRun(day: closed.adding(days: 2), kilometers: 6, paceSeconds: 302, heartRate: nil, score: 70),
            WeeklyClosedRun(day: closed.adding(days: 3), kilometers: 5, paceSeconds: 320, heartRate: 140, score: nil),
            WeeklyClosedRun(day: closed.adding(days: 5), kilometers: 15.8, paceSeconds: 301, heartRate: 160, score: 81),
        ]
    }

    private func nextWorkouts() -> [TrainerWorkout] {
        [
            TrainerWorkout(
                day: next, kind: .easy, title: "Rodagem 9 km", totalMeters: 9_000,
                steps: [TrainerStep(kind: .steady, meters: 9_000, paceLow: 290, paceHigh: 304)], paceLow: 290, paceHigh: 304, rationale: ""
            ),
            TrainerWorkout(
                day: next.adding(days: 1), kind: .threshold, title: "Limiar 11 km", totalMeters: 11_000,
                steps: [
                    TrainerStep(kind: .warmup, meters: 3_000, paceLow: 290, paceHigh: 304),
                    TrainerStep(kind: .work, repeats: 8, meters: 1_000, paceLow: 240, paceHigh: 246),
                    TrainerStep(kind: .recovery, repeats: 7, meters: 0, restSeconds: 60),
                ],
                rationale: ""
            ),
            TrainerWorkout(
                day: next.adding(days: 5), kind: .long, title: "Longão 20 km", totalMeters: 20_000,
                steps: [
                    TrainerStep(kind: .steady, repeats: 5, meters: 4_000, restSeconds: 60, paceLow: 283, paceHigh: 297),
                ],
                rationale: ""
            ),
            TrainerWorkout(day: next.adding(days: 6), kind: .off, title: "Folga", totalMeters: 0, steps: [], rationale: ""),
        ]
    }

    private func nextSessions() -> [WeeklyNextSession] {
        let block = StrengthBlock(
            exercises: [
                StrengthExercise(name: "Supino reto", detail: nil, category: nil, exerciseKey: nil, reps: 10, seconds: nil),
                StrengthExercise(name: "Prancha", detail: nil, category: nil, exerciseKey: nil, reps: nil, seconds: 40),
                StrengthExercise(name: "Alongamento", detail: nil, category: nil, exerciseKey: nil, reps: nil, seconds: nil),
            ],
            sets: 4, restSeconds: 60
        )
        let generated = [
            GeneratedExercise(exerciseId: "a", name: "Ponte de glúteo", category: "HIP", exerciseName: nil, sets: 3, reps: 12, seconds: nil, restSeconds: 45, weight: nil, perSide: false),
            GeneratedExercise(exerciseId: "b", name: "Prancha lateral", category: "PLANK", exerciseName: nil, sets: 2, reps: nil, seconds: 30, restSeconds: 30, weight: nil, perSide: true),
        ]
        return [
            WeeklyNextSession(day: next.adding(days: 1), source: .trainer, title: "Mobilidade", minutes: 20, exercises: WeeklyEmailNextBuilder.trainerExercises(generated)),
            WeeklyNextSession(day: next, source: .mfit, title: "Superiores", minutes: nil, exercises: WeeklyEmailNextBuilder.mfitExercises([block])),
        ]
    }

    private func plannedStrength() -> [WeeklyStrengthPlanned] {
        [
            WeeklyStrengthPlanned(day: closed, source: .mfit, title: "Superiores"),
            WeeklyStrengthPlanned(day: closed, source: .trainer, title: "Core 15 min"),
            WeeklyStrengthPlanned(day: closed.adding(days: 1), source: .trainer, title: "Mobilidade 20 min"),
            WeeklyStrengthPlanned(day: closed.adding(days: 2), source: .mfit, title: "MMII"),
            WeeklyStrengthPlanned(day: closed.adding(days: 6), source: .mfit, title: "Full Body"),
        ]
    }

    private func strengthActivities() -> [WeeklyStrengthActivity] {
        [
            WeeklyStrengthActivity(day: closed, seconds: 2_940, heartRate: 95),
            WeeklyStrengthActivity(day: closed.adding(days: 3), seconds: 2_400, heartRate: 98),
        ]
    }

    private func input() -> WeeklyPublishInput {
        let report = report()
        let runs = closedRuns()
        let strengthDays = WeeklyEmailClosedBuilder.strengthDays(planned: plannedStrength(), done: strengthActivities(), publishedOn: saturday)
        let nextRuns = WeeklyEmailNextBuilder.runs(nextWorkouts(), from: next, thresholdHeartRate: 172, maxHeartRate: 190)
        let strength = WeeklyEmailNextBuilder.sessions(nextSessions())
        let review = WeeklyReviewInput(
            doneKm: report.doneKm, plannedKm: report.plannedKm, runs: report.runs, plannedRuns: report.runCount?.planned,
            days: WeeklyEmailClosedBuilder.reviewDays(report, runs: runs, publishedOn: saturday), strength: WeeklyEmailClosedBuilder.strengthCount(strengthDays),
            recovery: WeeklyReviewRecovery(
                readiness: [70, 74, 72], hrv: [60, 64], hrvRange: 55...70, sleepSeconds: [24_600], load: 530, previousLoad: 500, acuteChronic: 1.1
            ),
            next: WeeklyReviewNext(index: 3, total: 14, reason: "O longão repete a etapa 1.", plannedKm: 70, longBefore: "Longão 20 km", longAfter: "Longão 20 km")
        )
        var parts = DateComponents(year: 2026, month: 11, day: 28, hour: 18, minute: 42)
        parts.timeZone = TimeZone(identifier: "America/Sao_Paulo")
        return WeeklyPublishInput(
            closedStart: closed, nextStart: next, trigger: .long, publishedAt: Calendar(identifier: .gregorian).date(from: parts)!,
            report: report, closedIndex: 2, planWeeks: 14,
            closedDays: WeeklyEmailClosedBuilder.days(report, workouts: closedWorkouts(), runs: runs, publishedOn: saturday),
            strengthDays: strengthDays, analysis: WeeklyReview.sections(review),
            nextWeek: TrainerWeekInfo(index: 3, totalKm: 70.04, phase: "base"), reason: "O longão repete a etapa 1.",
            runs: nextRuns, restDays: WeeklyEmailNextBuilder.restDays(from: next, runs: nextRuns, strength: strength), strength: strength,
            watch: WeeklyPublishWatch(count: 5, runs: 3, strength: 2, from: next, to: next.adding(days: 5))
        )
    }

    @Test func statusFollowsTheWeekCard() {
        func day(_ state: WeeklyDayState, planned: Double?) -> WeeklyDay {
            WeeklyDay(day: closed, weekday: "seg", plannedKm: planned, doneKm: nil, kind: nil, label: nil, state: state)
        }
        let later = closed.adding(days: 1)
        #expect(WeeklyEmailClosedBuilder.status(day(.done, planned: 10), publishedOn: later) == .done)
        #expect(WeeklyEmailClosedBuilder.status(day(.done, planned: nil), publishedOn: later) == .extra)
        #expect(WeeklyEmailClosedBuilder.status(day(.partial, planned: 10), publishedOn: later) == .partial)
        #expect(WeeklyEmailClosedBuilder.status(day(.missed, planned: 10), publishedOn: later) == .missed)
        #expect(WeeklyEmailClosedBuilder.status(day(.pending, planned: 10), publishedOn: later) == .missed)
        #expect(WeeklyEmailClosedBuilder.status(day(.off, planned: nil), publishedOn: later) == .off)
        #expect(WeeklyEmailClosedBuilder.status(day(.pending, planned: 10), publishedOn: closed) == .upcoming)
        #expect(WeeklyEmailClosedBuilder.status(day(.missed, planned: 10), publishedOn: closed) == .upcoming)
        #expect(WeeklyEmailClosedBuilder.status(day(.off, planned: nil), publishedOn: closed) == .off)
    }

    @Test func closedDaysPairPlannedAndDone() {
        let days = WeeklyEmailClosedBuilder.days(report(), workouts: closedWorkouts(), runs: closedRuns(), publishedOn: saturday)
        #expect(days.count == 7)
        #expect(days[0] == WeeklyEmailClosedDay(
            day: "2026-11-23", weekday: "Seg 23", planned: WeeklyEmailEntry(title: "Rodagem 12 km", detail: "4:50–5:04/km"),
            done: WeeklyEmailEntry(title: "12,3 km · 5:08", detail: "FC 155"), score: 95, status: .done
        ))
        #expect(days[1].planned == WeeklyEmailEntry(title: "Limiar 9 km", detail: "5 × 1 km · 4:16–4:22/km"))
        #expect(days[2].status == .partial)
        #expect(days[2].done == WeeklyEmailEntry(title: "6 km · 5:02", detail: nil))
        #expect(days[3].status == .extra)
        #expect(days[3].planned == nil)
        #expect(days[4].status == .missed)
        #expect(days[4].planned == WeeklyEmailEntry(title: "VO2 9 km", detail: nil))
        #expect(days[4].done == nil)
        #expect(days[6].status == .upcoming)
        #expect(days[6].planned == WeeklyEmailEntry(title: "Rodagem 6 km", detail: "4:50–5:04/km"))
        #expect(days[6].done == nil)
    }

    @Test func closedStrengthShowsSourceAndDone() {
        let days = input().strengthDays
        #expect(days.map(\.source) == ["MFIT", "Treinador", "Treinador", "MFIT", "MFIT"])
        #expect(days[0].done == "49 min · FC 95")
        #expect(days[1].done == nil)
        #expect(days[2].done == nil)
        #expect(days[3].done == "qui · 40 min · FC 98")
        #expect(days[4].done == nil)
        #expect(days.map(\.upcoming) == [false, false, false, false, true])
        let payload = WeeklyEmailBuilder.payload(input())
        #expect(payload.closed.strength == 2)
        #expect(payload.closed.strengthSummary == "2 de 4 sessões de força.")
        #expect(WeeklyEmailClosedBuilder.strengthCount(days) == WeeklyReviewCount(done: 2, planned: 4))
        let analysis = payload.analysis.first { $0.title == "O que não fechou" }?.text ?? ""
        #expect(analysis.contains("Na força, 2 das 4 sessões ficaram de fora."))
        #expect(!analysis.contains("domingo"))
        #expect(WeeklyEmailText.strengthDone(seconds: nil, heartRate: nil) == "feito")
        #expect(WeeklyEmailText.strengthSummary(done: 0, planned: 1) == "0 de 1 sessão de força.")
    }

    @Test func oneActivityMarksOnlyOneSession() {
        let planned = [
            WeeklyStrengthPlanned(day: closed, source: .mfit, title: "Superiores"),
            WeeklyStrengthPlanned(day: closed, source: .trainer, title: "Core 15 min"),
        ]
        let days = WeeklyEmailClosedBuilder.strengthDays(planned: planned, done: [WeeklyStrengthActivity(day: closed, seconds: 600, heartRate: nil)], publishedOn: saturday)
        #expect(days.map { $0.done != nil } == [true, false])
        #expect(days[0].done == "10 min")
    }

    @Test func activityOnAnotherDayTakesTheNearestPendingSession() {
        let planned = [
            WeeklyStrengthPlanned(day: closed, source: .mfit, title: "A"),
            WeeklyStrengthPlanned(day: closed.adding(days: 2), source: .mfit, title: "B"),
            WeeklyStrengthPlanned(day: closed.adding(days: 4), source: .mfit, title: "C"),
        ]
        let done = [
            WeeklyStrengthActivity(day: closed, seconds: 600, heartRate: nil),
            WeeklyStrengthActivity(day: closed.adding(days: 1), seconds: 1_200, heartRate: 100),
            WeeklyStrengthActivity(day: closed.adding(days: 1), seconds: 1_800, heartRate: 110),
        ]
        let days = WeeklyEmailClosedBuilder.strengthDays(planned: planned, done: done, publishedOn: saturday)
        #expect(days.map(\.done) == ["10 min", "ter · 20 min · FC 100", "ter · 30 min · FC 110"])
        #expect(WeeklyEmailClosedBuilder.strengthCount(days) == WeeklyReviewCount(done: 3, planned: 3))
    }

    @Test func stepsAboveTheLimitEndWithEllipsis() {
        let steps = (1...20).map { WeeklyEmailStep(text: "Passo \($0)", zone: nil) }
        let limited = WeeklyEmailNextBuilder.limited(steps)
        #expect(limited.count == 16)
        #expect(limited[14].text == "Passo 15")
        #expect(limited[15] == WeeklyEmailStep(text: "…", zone: nil))
        #expect(WeeklyEmailNextBuilder.limited(Array(steps.prefix(16))).count == 16)
        #expect(WeeklyEmailNextBuilder.limited(Array(steps.prefix(16))).last?.text == "Passo 16")
    }

    @Test func labelsShowThePlanLength() {
        let label = WeeklyPublishText.weekLabel(index: 12, total: 14, first: next, last: next.adding(days: 6))
        #expect(label == "Semana 12 de 14 · 30/11 a 06/12")
        #expect(label.count <= 60)
        #expect(WeeklyPublishText.weekLabel(index: nil, total: 14, first: closed, last: closed.adding(days: 6)) == "Semana 23 a 29/11")
    }

    @Test func runStepsFollowWhatGoesToTheWatch() {
        let runs = WeeklyEmailNextBuilder.runs(nextWorkouts(), from: next, thresholdHeartRate: 172, maxHeartRate: 190)
        #expect(runs.map(\.weekday) == ["Seg 30", "Ter 1", "Sáb 5"])
        #expect(runs[0].steps.map(\.text) == ["9 km contínuo · 4:50–5:04/km · 43–46 min"])
        #expect(runs[1].steps.map(\.text) == [
            "Aquecimento 3 km · 4:50–5:04/km · 14–16 min", "8 × 1 km · 4:00–4:06/km · 4:00–4:06 cada", "entre os tiros: 1:00 de pausa",
        ])
        #expect(runs[1].steps[0].zone?.hasPrefix("Z") == true)
        #expect(runs[1].steps[1].zone?.hasPrefix("Z") == true)
        #expect(runs[1].steps[2].zone == nil)
        #expect(runs[2].steps.map(\.text) == ["5 × 4 km · 4:43–4:57/km · 18–20 min cada", "entre os blocos: 1:00 de pausa"])
    }

    @Test func zoneLabelMatchesTheBand() throws {
        let bands = TrainerZones.bands(thresholdHeartRate: 172, paces: nil, maxHeartRate: 190)
        let band = try #require(bands.first { $0.zone == 2 })
        let low = try #require(band.heartRateLow)
        let high = try #require(band.heartRateHigh)
        #expect(WeeklyEmailNextBuilder.zone(low...high, bands: bands) == "Z2 · \(low)–\(high)")
        #expect(WeeklyEmailNextBuilder.zone(1...2, bands: bands) == "FC 1–2")
    }

    @Test func otherStepsKeepDistanceAndRest() {
        let steps: [PlannedRunStep] = [
            .recovery(meters: 400), .rest(seconds: 90), .cooldown(meters: 1_000),
            .repeated(times: 6, steps: [.interval(meters: 400, fastest: 230, slowest: 236), .recovery(meters: 200)]),
        ]
        #expect(WeeklyEmailNextBuilder.lines(steps, long: false, bands: []).map(\.text) == [
            "Trote 400 m", "1:30 de pausa", "Desaquecimento 1 km · livre", "6 × 400 m · 3:50–3:56/km · 1:32–1:34 cada", "entre os tiros: 200 m de trote",
        ])
    }

    @Test func exercisesShowSetsAndRepsOrTime() {
        let sessions = WeeklyEmailNextBuilder.sessions(nextSessions())
        #expect(sessions.map(\.weekday) == ["Seg 30", "Ter 1"])
        #expect(sessions[0].exercises == ["Supino reto 4 × 10", "Prancha 4 × 40 s", "Alongamento · 4 séries"])
        #expect(sessions[0].minutes == nil)
        #expect(sessions[1].source == "Treinador")
        #expect(sessions[1].exercises == ["Ponte de glúteo 3 × 12", "Prancha lateral 2 × 30 s cada"])
    }

    @Test func restDaysListDaysWithoutTraining() {
        let runs = WeeklyEmailNextBuilder.runs(nextWorkouts(), from: next, thresholdHeartRate: nil, maxHeartRate: nil)
        let strength = WeeklyEmailNextBuilder.sessions(nextSessions())
        #expect(WeeklyEmailNextBuilder.restDays(from: next, runs: runs, strength: strength) == "Quarta 2, quinta 3, sexta 4 e domingo 6: folga.")
        #expect(WeeklyEmailText.restDays([]) == nil)
    }

    @Test func longSectionEndsAtASentence() {
        let long = Array(repeating: "Foram 62,0 km na semana.", count: 80).joined(separator: " ")
        let clipped = WeeklyEmailBuilder.clipSentences(long, 1_200)
        #expect(clipped.unicodeScalars.count <= 1_200 && clipped.hasSuffix("na semana."))
        #expect(WeeklyEmailBuilder.clipSentences("Curto. Sem corte", 40) == "Curto. Sem corte")
        #expect(WeeklyEmailBuilder.clipSentences(String(repeating: "palavra ", count: 20), 40).hasSuffix("…"))
        #expect(WeeklyEmailBuilder.clipSentences("Uma frase.\nOutra frase que passa do limite", 15) == "Uma frase.")
    }

    @Test func limitsTruncateWithoutBreakingTheLine() {
        let long = String(repeating: "Supino inclinado com halteres ", count: 10)
        let clipped = WeeklyEmailBuilder.clip(long, 80)
        #expect(clipped.unicodeScalars.count <= 80)
        #expect(clipped.hasSuffix("…"))
        #expect(WeeklyEmailBuilder.clip("Linha\nquebrada", 40) == "Linha quebrada")
        #expect(WeeklyEmailBuilder.clip("curto", 40) == "curto")
        let many = WeeklyNextSession(
            day: next, source: .mfit, title: long, minutes: 900, exercises: (1...20).map { "Exercício \($0) " + long }
        )
        let session = WeeklyEmailNextBuilder.sessions(Array(repeating: many, count: 20))
        #expect(session.count == 14)
        #expect(session[0].exercises.count == 15)
        #expect(session[0].exercises.allSatisfy { $0.unicodeScalars.count <= 80 })
        #expect(session[0].title.unicodeScalars.count <= 60)
        #expect(session[0].minutes == 600)
        let sections = WeeklyEmailBuilder.analysis((1...6).map { _ in WeeklyReviewSection(title: long, text: String(repeating: long, count: 10)) })
        #expect(sections.count == 4)
        #expect(sections.allSatisfy { $0.title.unicodeScalars.count <= 40 && $0.text.unicodeScalars.count <= 1_200 })
    }

    @Test func payloadFollowsTheV2Contract() throws {
        let payload = WeeklyEmailBuilder.payload(input(), timeZone: TimeZone(identifier: "America/Sao_Paulo")!)
        #expect(payload.version == 2)
        #expect(payload.weekStart == "2026-11-23")
        #expect(payload.publishedAt == "2026-11-28T18:42:00-03:00")
        #expect(payload.closed.label == "Semana 2 de 14 · 23 a 29/11")
        #expect(payload.closed.strength == 2)
        #expect(payload.closed.days.count == 7)
        #expect(payload.analysis.map(\.title) == ["O que foi bem", "O que não fechou", "Carga e recuperação", "O que muda na semana 3 de 14"])
        #expect(payload.next.label == "Semana 3 de 14 · 30/11 a 05/12")
        #expect(payload.next.totalKm == 70)
        #expect(payload.next.runs.count == 3)
        #expect(payload.next.restDays == "Quarta 2, quinta 3, sexta 4 e domingo 6: folga.")
        #expect(payload.watch == WeeklyEmailWatch(count: 5, runs: 3, strength: 2, from: "2026-11-30", to: "2026-12-05"))
        let data = try #require(WeeklyEmailBuilder.encode(payload))
        #expect(data.count < 48 * 1_024)
        let json = try #require(String(data: data, encoding: .utf8))
        #expect(json.contains(#""version":2"#))
        #expect(json.contains(#""status":"extra""#))
        #expect(json.contains(#""status":"upcoming""#))
        #expect(json.contains(#""upcoming":true"#))
        #expect(json.contains(#""zone":null"#))
        #expect(json.contains(#""minutes":null"#))
        #expect(!json.contains("appUrl"))
        if let path = ProcessInfo.processInfo.environment["WEEKLY_EMAIL_JSON"] {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(payload).write(to: URL(fileURLWithPath: path))
        }
    }

    @Test func payloadWithoutWatchSendsNull() throws {
        let base = input()
        let payload = WeeklyEmailBuilder.payload(WeeklyPublishInput(
            closedStart: base.closedStart, nextStart: base.nextStart, trigger: .time, publishedAt: base.publishedAt, report: base.report,
            closedIndex: nil, planWeeks: nil, closedDays: base.closedDays, strengthDays: [], analysis: base.analysis, nextWeek: nil,
            reason: nil, runs: [], restDays: nil, strength: [], watch: nil
        ))
        let json = try #require(WeeklyEmailBuilder.encode(payload).flatMap { String(data: $0, encoding: .utf8) })
        #expect(json.contains(#""watch":null"#))
        #expect(json.contains(#""strengthSummary":null"#))
        #expect(json.contains(#""restDays":null"#))
    }
}
