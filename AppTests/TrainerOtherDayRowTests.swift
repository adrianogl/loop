import Foundation
import Insights
import SwiftUI
import Testing
import TrainingCore
import WorkoutAnalysis
@testable import loop

@MainActor
@Suite struct TrainerOtherDayRowTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let monday = Day(year: 2026, month: 11, day: 30)
    private static let nextMonday = monday.adding(days: 7)
    private static var wednesday: Day { monday.adding(days: 2) }
    private static var thursday: Day { monday.adding(days: 3) }
    private static var saturday: Day { monday.adding(days: 5) }
    private static var sunday: Day { monday.adding(days: 6) }

    private static func workout(_ offset: Int, _ kind: TrainerDayKind, km: Double = 8) -> TrainerWorkout {
        TrainerWorkout(
            day: monday.adding(days: offset), kind: kind, title: "Treino", totalMeters: kind == .off ? 0 : km * 1_000, steps: [],
            paceLow: 310, paceHigh: 330, rationale: ""
        )
    }

    private static func plan(_ kinds: [TrainerDayKind]) -> TrainerPlan {
        let sizes: [TrainerDayKind: Double] = [.threshold: 11, .long: 18]
        return TrainerPlan(
            target: TrainerTarget(kind: .race, name: "Meia", date: monday.adding(days: 60), distanceMeters: 21_097, goalSeconds: 5_700),
            structure: [:],
            paces: TrainerPaces(easy: 320, long: 315, threshold: 260, vo2max: 240, thresholdSource: .work, vo2Source: .prediction),
            weeks: [TrainerWeek(index: 4, start: monday, phase: .build, isRecovery: false, plannedMeters: 50_000, longMeters: 18_000, thresholdFocus: "", vo2Focus: "")],
            workouts: kinds.enumerated().map { workout($0.offset, $0.element, km: sizes[$0.element] ?? 7) },
            versions: [],
            strength: []
        )
    }

    private static let weekPlan = plan([.off, .easy, .easy, .threshold, .easy, .long, .off])

    private static func run(_ id: Int64, _ day: Day, km: Double, kind: RunKind, onTarget: Int? = nil, total: Int? = nil) -> TrainerRun {
        TrainerRun(activityId: id, day: day, meters: km * 1_000, seconds: km * 300, kind: kind, activeOnTarget: onTarget, activeTotal: total)
    }

    private static let movedHistory = TrainerHistory(runs: [
        run(1, monday.adding(days: 1), km: 7, kind: .easy),
        run(2, wednesday, km: 11.2, kind: .tempo, onTarget: 3, total: 3),
        run(3, monday.adding(days: 4), km: 7, kind: .easy),
        run(4, sunday, km: 18.3, kind: .long),
    ])

    private static func row(_ day: Day, plan: TrainerPlan = weekPlan, history: TrainerHistory = movedHistory, postponed: TrainerLongPostponeRole? = nil) throws -> TrainerDayRow {
        let workout = try #require(plan.workouts.first { $0.day == day })
        let outcome = TrainerModel.dayOutcome(workout, plan: plan, history: history, today: nextMonday)
        return TrainerDayRow(workout: workout, status: outcome.status, run: outcome.run, isChanged: false, postponed: postponed, hosted: outcome.hosted)
    }

    private static func line(_ row: TrainerDayRow) -> TrainerDayLine {
        TrainerText.dayLine(row.workout, postponed: row.postponed, run: row.run, hosted: row.hosted)
    }

    @Test func longDoneOnSundayShowsOnSaturdayWithTheDay() throws {
        let saturday = try Self.row(Self.saturday)
        #expect(TrainerText.status(for: saturday) == TrainerStatusLabel(text: "feito dom ✓", tone: .good))
        #expect(Self.line(saturday).detail == "Feito no domingo · 18,3 km")

        let sunday = try Self.row(Self.sunday)
        #expect(TrainerText.status(for: sunday) == nil)
        #expect(Self.line(sunday).detail == "O longão de sábado foi feito aqui")
    }

    @Test func thresholdDoneOnWednesdayLeavesWednesdaySwapped() throws {
        let thursday = try Self.row(Self.thursday)
        #expect(TrainerText.status(for: thursday) == TrainerStatusLabel(text: "no alvo qua", tone: .good))
        #expect(Self.line(thursday).detail == "Feito na quarta · 11,2 km · blocos no alvo")

        let wednesday = try Self.row(Self.wednesday)
        #expect(wednesday.run == nil)
        #expect(TrainerText.status(for: wednesday) == TrainerStatusLabel(text: "trocado", tone: .dim))
        #expect(Self.line(wednesday).detail == "O limiar de quinta foi feito aqui")
    }

    @Test func otherDayStatusKeepsTheSameLabels() {
        #expect(TrainerText.otherDayStatus("fora do alvo", day: Self.wednesday) == "fora do alvo qua")
        #expect(TrainerText.otherDayStatus("9 km", day: Self.sunday) == "9 km dom")
        #expect(TrainerText.otherDayStatus("feito ✓", day: Self.sunday) == "feito dom ✓")
    }

    @Test func postponedLongStaysAsBefore() throws {
        let postponedPlan = Self.plan([.off, .easy, .easy, .threshold, .easy, .off, .long])
        let postpone = TrainerLongPostpone(from: Self.saturday, to: Self.sunday)
        let history = TrainerHistory(runs: [Self.run(4, Self.sunday, km: 18.3, kind: .long)])

        let sunday = try Self.row(Self.sunday, plan: postponedPlan, history: history, postponed: .moved(postpone))
        #expect(sunday.hosted == nil)
        #expect(TrainerText.status(for: sunday)?.text == "feito ✓")
        #expect(Self.line(sunday).tags.contains { $0.text == TrainerText.postponedTag })
        #expect(!Self.line(sunday).detail.hasPrefix("Feito"))

        let saturday = try Self.row(Self.saturday, plan: postponedPlan, history: history, postponed: .freed(postpone))
        #expect(saturday.hosted == nil)
        #expect(Self.line(saturday).detail == "Longão adiado para domingo")
    }

    @Test func withoutAMatchingRunTheWorkoutIsStillMissed() throws {
        let history = TrainerHistory(runs: [Self.run(2, Self.wednesday, km: 7, kind: .easy)])
        let thursday = try Self.row(Self.thursday, history: history)
        #expect(TrainerText.status(for: thursday) == TrainerStatusLabel(text: "não feito", tone: .bad))
        #expect(!Self.line(thursday).detail.hasPrefix("Feito"))

        let wednesday = try Self.row(Self.wednesday, history: history)
        #expect(wednesday.hosted == nil)
        #expect(TrainerText.status(for: wednesday)?.text == "feito ✓")
    }

    private static func done(_ run: TrainerRun) -> WorkoutRowData {
        WorkoutRowData(
            activityId: run.activityId, title: "Corrida", names: ["Corrida"], dayIso: run.day.iso, dateText: "",
            distanceText: TrainerText.distance(run.meters), durationText: nil, paceText: nil, hasPrescription: true, score: nil,
            kilometers: run.meters / 1_000, zoneShares: [], weekStart: monday
        )
    }

    private static func weekItems() throws -> [TrainerWeekItem] {
        let rows = try (0..<7).map { try row(monday.adding(days: $0)) }
        return TrainerWeekItems.items(rows: rows, done: movedHistory.runs.map(done))
    }

    @Test func weekItemsKeepTheHostLineNextToItsRun() throws {
        let items = try Self.weekItems()
        #expect(items.map(\.id) == [
            "plano-2026-11-30", "plano-feito-2026-12-01", "plano-feito-2026-12-02", "plano-2026-12-03",
            "plano-feito-2026-12-04", "plano-2026-12-05", "plano-feito-2026-12-06",
        ])
        guard case .plannedDone(let wednesday, let wednesdayRuns) = items[2], case .plannedDone(let sunday, let sundayRuns) = items[6],
              case .planned(let saturday) = items[5] else {
            Issue.record("quarta e domingo deveriam juntar o planejado e a corrida, e sábado ficar planejado")
            return
        }
        #expect(TrainerText.status(for: wednesday)?.text == "trocado")
        #expect(Self.line(wednesday).detail == "O limiar de quinta foi feito aqui")
        #expect(wednesdayRuns.map(\.activityId) == [2])
        #expect(Self.line(sunday).detail == "O longão de sábado foi feito aqui")
        #expect(sundayRuns.map(\.activityId) == [4])
        #expect(TrainerText.status(for: saturday)?.text == "feito dom ✓")
        #expect(TrainerUpNextText.doneSummary(items) == "Seg a dom feitos · 43,5 km")
    }

    @Test func rendersTheWeekThroughTheWeekItems() throws {
        let items = try Self.weekItems()
        for scheme in [ColorScheme.light, .dark] {
            let content = VStack(spacing: 10) {
                ForEach(items) { item in
                    switch item {
                    case .planned(let row): TrainerDayRowView(row: row, isToday: false).fixedSize(horizontal: false, vertical: true)
                    case .plannedDone(let row, let done): TrainerPlannedDoneCard(row: row, done: done, newIds: [])
                    case .done(let row): WorkoutRow(row: row, isFromPlan: true, isNew: false)
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.vertical, 16)
            .frame(width: 390)
            .background(BrandColors.background)
            .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: content)
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            #expect(image.size.height > 0)
            if let output = Self.output, FileManager.default.fileExists(atPath: output.path()), let data = image.pngData() {
                try data.write(to: output.appending(path: "semana-outro-dia-\(scheme == .dark ? "escuro" : "claro").png"))
            }
        }
    }

    @Test func prescriptionOfTheHostRunShowsThePlannedWorkout() throws {
        let wednesday = try Self.row(Self.wednesday)
        let planned = WorkoutPrescriptionBuilder.plannedRow(wednesday) { iso in
            Day(iso: iso).flatMap { try? Self.row($0) }
        }
        #expect(planned?.workout.day == Self.thursday)
        let prescription = try #require(WorkoutPrescriptionBuilder.prescription(row: planned, activityId: 2, isRun: true, doneMeters: 11_200))
        #expect(prescription.iso == Self.thursday.iso)
        #expect(prescription.workout.kind == .threshold)
        #expect(WorkoutPrescriptionBuilder.prescription(row: wednesday, activityId: 2, isRun: true, doneMeters: 11_200) == nil)

        let tuesday = try Self.row(Self.monday.adding(days: 1))
        #expect(WorkoutPrescriptionBuilder.plannedRow(tuesday) { _ in nil } == tuesday)
    }

    @Test func withoutThePlanTheRowKeepsTheRunOfItsOwnDay() throws {
        let wednesday = try #require(Self.weekPlan.workouts.first { $0.day == Self.wednesday })
        let outcome = TrainerModel.dayOutcome(wednesday, plan: nil, history: Self.movedHistory, today: Self.nextMonday)
        #expect(outcome.status == .done)
        #expect(outcome.run?.activityId == 2)
        #expect(outcome.hosted == nil)
    }
}
