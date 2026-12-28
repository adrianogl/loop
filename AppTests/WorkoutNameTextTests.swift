import Foundation
import Insights
import LoopCore
import Storage
import Testing
@testable import loop

@Suite struct WorkoutNameTextTests {
    private typealias F = PlannedRunFixtures

    private static let thursday = Day(year: 2027, month: 1, day: 7)

    private static func workout(_ kind: TrainerDayKind, method: TrainerMethod? = nil, variant: TrainerVariant? = nil, title: String = "", day: Day = thursday) -> TrainerWorkout {
        TrainerWorkout(day: day, kind: kind, title: title, totalMeters: 6_000, steps: [], rationale: "", method: method, variant: variant)
    }

    private static let hills = workout(.vo2max, method: .intervals, variant: .hills, title: "Subidas 6 km")
    private static let shortReps = workout(.vo2max, method: .repetition, variant: .shortReps, title: "Tiros curtos 8 × 200 m")
    private static let goalPace = workout(.vo2max, method: .goalPace, title: "Pace-alvo 2 × 3 km")
    private static let intervals = workout(.vo2max, method: .intervals, title: "VO2 5 × 1 km")
    private static let tempo = workout(.threshold, method: .tempo, variant: .continuousTempo, title: "Tempo 6 km")

    private static func lastRun(_ title: String, kind: SessionKind) -> LastRunSummary {
        LastRunSummary(
            activityId: 1, title: title, dateText: "", kilometers: 6, paceSeconds: nil, averageHeartRate: nil, evolution: nil, evolutionOnDevice: false,
            notice: nil, score: nil, kind: kind
        )
    }

    @Test func dayNameFollowsMethodAndVariant() {
        let names: [(TrainerWorkout, String)] = [
            (Self.hills, "Subidas"), (Self.shortReps, "Tiros curtos"), (Self.goalPace, "Pace-alvo"), (Self.intervals, "VO2 máx"), (Self.tempo, "Tempo"),
            (Self.workout(.threshold, variant: .progressiveThreshold), "Limiar progressivo"),
            (Self.workout(.threshold, method: .racePace, variant: .referencePace), "Ritmo específico"),
            (Self.workout(.threshold, method: .racePace), "Ritmo de prova"), (Self.workout(.threshold, method: .cruiseIntervals), "Limiar"),
            (Self.workout(.easy, variant: .mediumLong), "Média-longa"), (Self.workout(.easy, variant: .hillSprints), "Rodagem com subidas"),
            (Self.workout(.optionalEasy, variant: .fartlek), "Fartlek"), (Self.workout(.optionalEasy), "Rodagem"), (Self.workout(.easy), "Rodagem"),
            (Self.workout(.long), "Longão"),
        ]
        for (workout, name) in names { #expect(TrainerText.dayName(workout) == name) }
    }

    @Test func editCaptionAndSwapChipNameTheWorkout() {
        #expect(TrainerText.editCaption(Self.hills, warmup: nil) == "Subidas · qui 7")
        #expect(TrainerText.editCaption(Self.shortReps, warmup: nil) == "Tiros curtos · qui 7")
        #expect(TrainerText.swapChip(Self.thursday, workout: Self.hills) == "qui 7 · subidas")
        #expect(TrainerText.swapChip(Self.thursday, workout: Self.intervals) == "qui 7 · VO2")
        #expect(TrainerText.swapChip(Self.thursday, workout: Self.goalPace) == "qui 7 · pace-alvo")
    }

    @Test func workoutDoneOnAnotherDayAgreesWithTheName() {
        let host = Self.workout(.easy, day: Self.thursday.adding(days: -1))
        #expect(TrainerText.otherDayNote(host, run: nil, hosted: Self.hills) == "As subidas de quinta foram feitas aqui")
        #expect(TrainerText.otherDayNote(host, run: nil, hosted: Self.shortReps) == "Os tiros curtos de quinta foram feitos aqui")
        #expect(TrainerText.otherDayNote(host, run: nil, hosted: Self.intervals) == "O VO2 de quinta foi feito aqui")
        #expect(TrainerText.otherDayNote(host, run: nil, hosted: Self.workout(.easy)) == "A rodagem de quinta foi feita aqui")
        #expect(TrainerText.otherDayNote(host, run: nil, hosted: Self.tempo) == "O treino de tempo de quinta foi feito aqui")
    }

    @Test func missedTitleAgreesWithTheName() {
        #expect(TrainerMissedText.title([Self.hills]) == "As subidas de quinta não foram feitas.")
        #expect(TrainerMissedText.title([Self.shortReps]) == "Os tiros curtos de quinta não foram feitos.")
        #expect(TrainerMissedText.title([Self.intervals]) == "O VO2 de quinta não foi feito.")
        #expect(TrainerMissedText.label(Self.hills) == "Subidas")
        #expect(TrainerMissedText.of(Self.hills) == "das subidas")
    }

    @Test func movedCaptionNamesTheWorkout() {
        let move = TrainerWorkoutMove(from: Self.thursday, to: Self.thursday.adding(days: 1), kind: .vo2max)
        #expect(TrainerWeekBoardText.moved(move, workout: Self.hills) == "Subidas de qui foram para sex")
        #expect(TrainerWeekBoardText.moved(move, workout: Self.goalPace) == "Pace-alvo de qui foi para sex")
        #expect(TrainerWeekBoardText.moved(move, workout: Self.intervals) == "VO2 máx de qui foi para sex")
    }

    @Test func adjustSummariesAgreeWithThePluralNames() {
        let friday = Self.thursday.adding(days: 1)
        #expect(TrainerAdjustText.moveSummary(Self.hills, to: friday, freesDay: true, keepsStrength: false) == "Subidas de quinta passam para sexta.")
        #expect(TrainerAdjustText.moveSummary(Self.tempo, to: friday, freesDay: true, keepsStrength: false) == "Tempo de quinta passa para sexta.")
        let missed = Self.workout(.threshold, day: Self.thursday.adding(days: -2))
        #expect(TrainerAdjustText.placeMissedSummary(missed, to: Self.thursday, replacing: Self.shortReps)
            == "Limiar de terça passa para quinta. Tiros curtos de quinta saem da semana e ficam em Reorganizar, se quiser voltar.")
    }

    @Test func difficultyAndStrengthNameTheWorkout() {
        #expect(TrainerDifficultyText.workoutName(Self.hills) == "umas subidas de 6 km")
        #expect(TrainerDifficultyText.workoutName(Self.shortReps) == "uns tiros curtos de 6 km")
        #expect(TrainerDifficultyText.workoutName(Self.intervals) == "um VO2 de 6 km")
        #expect(StrengthText.runLabel(Self.hills) == "Subidas")
        #expect(StrengthText.runLabel(Self.shortReps) == "Tiros curtos")
        #expect(StrengthText.runLabel(Self.intervals) == "VO2")
        #expect(StrengthText.runLabel(Self.workout(.easy)) == "6 km")
    }

    @Test func nextWorkoutTipNamesTheWorkout() {
        #expect(WorkoutFeedbackNext.instruction(Self.hills) == nil)
        #expect(WorkoutFeedbackNext.instruction(Self.intervals) == "Nos 6 km de VO2, comece o primeiro tiro no meio do alvo.")
        #expect(WorkoutFeedbackNext.instruction(Self.tempo) == "Nos 6 km de treino de tempo, comece o primeiro bloco no meio do alvo.")
        #expect(WorkoutFeedbackNext.instruction(Self.workout(.threshold)) == "Nos 6 km de limiar, comece o primeiro bloco no meio do alvo.")
    }

    @Test func plannedPageUsesTheNameOfTheLoopWorkout() {
        let plan = F.series("Tiros curtos 6 km", count: 8, meters: 200, target: .pace(fastest: 215, slowest: 225), rest: 90, easy: nil)
        let reason = TrainerReason(purpose: "a", format: "b", pace: "c")
        let trainer = PlannedTrainerDay(
            reason: reason, method: .repetition, difficulty: nil, name: TrainerText.dayName(Self.shortReps), workName: TrainerText.mainWorkName(Self.shortReps),
            caption: TrainerText.mainCaption(Self.shortReps)
        )
        let named = F.page(plan, trainer: trainer)
        let unnamed = F.page(plan)

        #expect(unnamed.title.hasPrefix("VO2 máx 5,6 km"))
        #expect(named.title.hasPrefix("Tiros curtos 5,6 km"))
        #expect(named.summary == "8 × 200 m em tiros curtos.")
        #expect(!named.stages.contains { $0.title.contains("VO2") })
        #expect(TrainerText.mainWorkName(Self.hills) == "Subida")
        #expect(TrainerText.mainCaption(Self.hills) == "em subida")
        #expect(TrainerText.mainWorkName(Self.goalPace) == "Pace-alvo")
        #expect(TrainerText.mainWorkName(Self.workout(.easy)) == nil)
    }

    @Test func doneRunUsesThePrescribedName() {
        let hills = Self.lastRun("Subidas 6 km", kind: .intervals)
        #expect(LastRunBuilder.kindTitle(hills) == "Subidas")
        #expect(LastRunBuilder.compactTitle(hills) == "Subidas 6,0 km")
        #expect(LastRunBuilder.recentTitle(hills) == "Treinos parecidos")
        #expect(LastRunBuilder.noSimilar(hills) == "Sem outros treinos parecidos nos últimos 60 dias.")
        #expect(LastRunBuilder.kindTitle(Self.lastRun("Tiros curtos 8 × 200 m", kind: .intervals)) == "Tiros curtos")
        #expect(LastRunBuilder.kindTitle(Self.lastRun("Pace-alvo 2 × 3 km", kind: .intervals)) == "Pace-alvo")
        #expect(LastRunBuilder.kindTitle(Self.lastRun("Opcional 5 km", kind: .easy)) == "Rodagem")

        let free = Self.lastRun("São Paulo Corrida", kind: .intervals)
        #expect(LastRunBuilder.kindTitle(free) == "VO2 máx")
        #expect(LastRunBuilder.recentTitle(free) == "VO2 máx recentes")
        #expect(LastRunBuilder.noSimilar(free) == "Sem outros treinos de VO2 máx nos últimos 60 dias.")
        #expect(LastRunBuilder.recentTitle(Self.lastRun("VO2 5 × 1 km", kind: .intervals)) == "VO2 máx recentes")
    }

    @Test func readingNamesTheReferenceRunByItsPrescription() {
        let reference = LastRunReference(dateText: "31/12", paceSeconds: 250, averageHeartRate: nil)
        let named = LastRunBuilder.reading(
            kind: .intervals, paceSeconds: 240, averageHeartRate: nil, fadeKm: nil, readiness: nil, reference: reference,
            referenceName: TrainerWorkoutName(title: "Pace-alvo 2 × 3 km")
        )
        #expect(named == "Pace 10 s/km mais rápido que o pace-alvo de 31/12.")
        let hills = LastRunBuilder.reading(
            kind: .intervals, paceSeconds: 240, averageHeartRate: nil, fadeKm: nil, readiness: nil, reference: reference,
            referenceName: TrainerWorkoutName(title: "Subidas 6,2 km")
        )
        #expect(hills == nil)
        let same = LastRunBuilder.reading(
            kind: .intervals, paceSeconds: 250, averageHeartRate: nil, fadeKm: nil, readiness: nil, reference: reference,
            referenceName: TrainerWorkoutName(title: "Tiros curtos 8 × 200 m")
        )
        #expect(same == "Mesmo pace dos tiros curtos de 31/12.")
        let unnamed = LastRunBuilder.reading(kind: .intervals, paceSeconds: 240, averageHeartRate: nil, fadeKm: nil, readiness: nil, reference: reference)
        #expect(unnamed == "Pace 10 s/km mais rápido que o VO2 máx de 31/12.")
    }

    @Test func recoveryNamesTheRunByItsPrescription() {
        let end = Date(timeIntervalSince1970: 1_800_000_000)
        func estimate(_ title: String) -> RecoveryEstimate {
            RecoveryEstimate(
                title: title, kind: .intervals, kilometers: 6, averageHeartRate: nil, end: end, now: end, hours: 24, readyAt: end, progress: 1,
                remainingHours: 0, upcoming: [], axisEnd: end, advice: nil
            )
        }
        #expect(RecoveryText.heroLine(estimate("Subidas 6 km")) == "Recuperado das subidas de hoje")
        #expect(RecoveryText.heroLine(estimate("Tiros curtos 8 × 200 m")) == "Recuperado dos tiros curtos de hoje")
        #expect(RecoveryText.heroLine(estimate("São Paulo Corrida")) == "Recuperado do VO2 de hoje")

        let run = RecoveryRun(title: "Longão 20 km", end: end, aerobicEffect: 3.0, anaerobicEffect: 0, typicalHour: 17, kind: .long)
        let day = Day.today(now: end).adding(days: 1)
        let sessions = [PlannedSession(day: day, title: "Subidas", kilometers: 6, kind: .intervals)]
        let advice = RecoveryEstimator.estimate(run: run, readiness: nil, sessions: sessions, now: end).advice
        #expect(advice?.hasPrefix("As subidas caem ") != false)
    }

    @Test func weeklyReportNamesTheMissedWorkout() {
        let start = Day(iso: "2026-11-09")!
        let sessions = [
            PlannedSession(day: start.adding(days: 1), title: "Limiar", kilometers: 10, kind: .threshold),
            PlannedSession(day: start.adding(days: 3), title: "Subidas", kilometers: 6, kind: .intervals),
            PlannedSession(day: start.adding(days: 4), title: "Tiros curtos", kilometers: 6, kind: .intervals),
        ]
        let runs = [ReportRun(title: "Limiar 3 × 2 km", kilometers: 10, score: 80, day: start.adding(days: 1).iso, kind: .threshold)]
        let report = WeeklyReportBuilder.report(start: start, isCurrent: false, runs: runs, plannedKm: 22, race: nil, sessions: sessions)

        #expect(report.days[3].label == "subidas")
        #expect(report.days[1].label == "limiar")
        #expect(report.days[4].label == "tiros")
        #expect(report.note.contains("Faltaram as subidas de quinta e os tiros curtos de sexta"))
    }

    @Test func namedWorkoutsCompareOnlyWithTheSameName() {
        let now = Date(timeIntervalSince1970: 1_793_000_000)
        func run(_ id: Int64, daysAgo: Double, name: String) -> ActivityRecord {
            ActivityRecord(
                activityId: id, typeKey: "running", name: name, start: now.addingTimeInterval(-daysAgo * 86_400),
                distance: 6_000, duration: 1_800, averageHR: 160, workoutName: name
            )
        }
        let hills = run(1, daysAgo: 0, name: "Subidas 6,2 km")
        let flat = run(2, daysAgo: 7, name: "VO2 5 × 1 km")
        let olderHills = run(3, daysAgo: 14, name: "Subidas 6 km")
        let short = run(4, daysAgo: 21, name: "Tiros curtos 5,6 km")
        let history = [hills, flat, olderHills, short]

        #expect(LastRunBuilder.kind(of: hills) == LastRunBuilder.kind(of: flat))
        #expect(LastRunBuilder.similar(to: hills, among: history).map(\.activityId) == [3])
        #expect(LastRunBuilder.similar(to: run(5, daysAgo: 0, name: "VO2 6 × 800 m"), among: history).map(\.activityId) == [2])
        #expect(LastRunBuilder.similar(to: run(6, daysAgo: 0, name: "Tempo 6 km"), among: history).isEmpty)
    }

    @Test func hillsNeverTakeThePaceHighlight() {
        var input = StravaSummaryInput(
            kind: .intervals, steps: [StravaBlockStep(set: 0, size: "300 m")], workPace: 228, kilometers: 6, paceSeconds: 300, score: 88,
            similar: [StravaSimilar(dateText: "15/10", workPace: 240, kilometers: 6, paceSeconds: 305, heartRate: 160)]
        )
        input.name = TrainerWorkoutName(title: "Tiros curtos 5,6 km")
        #expect(StravaSummaryBuilder.text(input)?.contains("Melhor treino de tiros curtos das últimas 6 semanas") == true)
        input.name = TrainerWorkoutName(title: "Subidas 6,2 km")
        #expect(StravaSummaryBuilder.text(input)?.contains("Melhor") == false)
    }

    @Test func weeklyLabelKeepsTheWordThatNamesTheWorkout() {
        let start = Day(iso: "2026-11-09")!
        let titles = ["Tempo", "Ritmo específico", "Ritmo de prova", "Limiar progressivo", "Pace-alvo", "VO2"]
        let sessions = titles.enumerated().map { PlannedSession(day: start.adding(days: $0.offset), title: $0.element, kilometers: 6, kind: $0.offset < 4 ? .threshold : .intervals) }
        let report = WeeklyReportBuilder.report(start: start, isCurrent: false, runs: [], plannedKm: 36, race: nil, sessions: sessions)
        #expect(report.days.prefix(6).map(\.label) == ["tempo", "ritmo", "ritmo", "limiar", "pace-alvo", "VO2"])
    }

    @Test func weeklyReviewNamesPluralWorkoutsInTheSingular() {
        let start = Day(iso: "2026-11-09")!
        let sessions = ["Limiar", "Subidas", "Tiros curtos", "Tempo"].enumerated().map {
            PlannedSession(day: start.adding(days: $0.offset), title: $0.element, kilometers: 6, kind: $0.offset == 0 || $0.offset == 3 ? .threshold : .intervals)
        }
        let report = WeeklyReportBuilder.report(start: start, isCurrent: false, runs: [], plannedKm: 24, race: nil, sessions: sessions)
        let days = WeeklyEmailClosedBuilder.reviewDays(report, runs: [], publishedOn: start.adding(days: 6))

        #expect(days.prefix(4).map(\.noun) == ["o limiar", "o treino de subidas", "o treino de tiros curtos", "o treino de tempo"])
    }

    @Test func stravaTitleUsesThePrescribedName() {
        var input = StravaSummaryInput(kind: .intervals, kilometers: 6)
        #expect(StravaSummaryBuilder.title(input) == "VO2 máx")
        input.name = TrainerWorkoutName(title: "Subidas 6 km")
        #expect(StravaSummaryBuilder.title(input) == "Subidas")
        input.name = TrainerWorkoutName(title: "Tiros curtos 8 × 200 m")
        #expect(StravaSummaryBuilder.title(input) == "Tiros curtos")
    }
}
