import Foundation
import Insights
import SwiftUI
import Testing
import LoopCore
@testable import loop

@MainActor
@Suite struct TrainerDifficultySnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let start = Day(iso: "2026-12-14")!
    private static let long = TrainerWorkout(
        day: start.adding(days: 5), kind: .long, title: "Longão 20 km", totalMeters: 20_000,
        steps: [TrainerStep(kind: .steady, meters: 20_000, paceLow: 286, paceHigh: 305)],
        rationale: ""
    )

    private static var planned: TrainerWorkoutDifficulty {
        let load = TrainerDifficulty.plannedLoad(long, fallback: nil)!
        var difficulty = TrainerWorkoutDifficulty(planned: load, plannedScore: TrainerDifficulty.workoutScore(load.value), longestOfWeek: true)
        difficulty.lighter = TrainerDifficultyComparison(workout: TrainerWorkout(day: start, kind: .easy, title: "", totalMeters: 10_000, steps: [], rationale: ""), score: 3)
        difficulty.heavier = TrainerDifficultyComparison(workout: TrainerWorkout(day: start, kind: .threshold, title: "", totalMeters: 11_000, steps: [], rationale: ""), score: 7)
        return difficulty
    }

    private static var done: TrainerWorkoutDifficulty {
        var difficulty = planned
        difficulty.ran = true
        difficulty.done = TrainerLoad(zoneMinutes: [0, 66, 34, 0, 0])
        difficulty.doneScore = 7
        difficulty.reason = TrainerDifficultyReason(zone: 3, doneMinutes: 34, plannedMinutes: 0)
        return difficulty
    }

    private static var withoutHeartRate: TrainerWorkoutDifficulty {
        var difficulty = planned
        difficulty.ran = true
        return difficulty
    }

    private static var week: TrainerWeekDifficulty {
        let entries: [(TrainerWeekDayState, TrainerDayKind?, Int?, TrainerIntensity?)] = [
            (.done, .easy, 3, .light), (.done, .threshold, 5, .hard), (.done, .easy, 3, .light), (.done, .vo2max, 5, .hard),
            (.done, .easy, 3, .light), (.upcoming, .long, 6, .light), (.rest, nil, nil, nil),
        ]
        let days = entries.enumerated().map { offset, entry in
            TrainerWeekDifficultyDay(day: start.adding(days: offset), state: entry.0, kind: entry.1, score: entry.2, intensity: entry.3, isToday: offset == 5)
        }
        return TrainerWeekDifficulty(score: 6, plannedScore: 6, average: 6, days: days)
    }

    @Test func rendersTheThreePlaces() throws {
        for scheme in [ColorScheme.dark, .light] {
            let suffix = scheme == .dark ? "escuro" : "claro"
            try Self.render("dificuldade-planejado-\(suffix)", TrainerPlannedLoad(difficulty: Self.planned), scheme: scheme)
            try Self.render("dificuldade-feito-\(suffix)", TrainerDoneLoad(difficulty: Self.done), scheme: scheme)
            try Self.render("dificuldade-feito-largura-minima-\(suffix)", TrainerDoneLoad(difficulty: Self.done).frame(width: SummaryHeaderConstants.narrowestLoad), scheme: scheme)
            try Self.render("dificuldade-feito-texto-grande-\(suffix)", TrainerDoneLoad(difficulty: Self.done).dynamicTypeSize(.accessibility3), scheme: scheme)
            try Self.render("dificuldade-feito-sem-fc-\(suffix)", TrainerDoneLoad(difficulty: Self.withoutHeartRate), scheme: scheme)
            try Self.render("dificuldade-semana-\(suffix)", VStack(alignment: .leading, spacing: DSSpacing.s2) {
                HStack(spacing: DSSpacing.s2) {
                    ForEach(Self.week.days, id: \.day) { DSIntensityTick(intensity: $0.intensity) }
                }
                TrainerWeekLoadBlock(data: TrainerWeekLoadText.block(difficulty: Self.week, doneKilometers: 11.3, plannedKilometers: 72.6, showsAverage: true))
            }, scheme: scheme)
        }
    }

    private static func render(_ name: String, _ view: some View, scheme: ColorScheme) throws {
        let content = view
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.vertical, 16)
            .frame(width: 390)
            .background(BrandColors.background)
            .environment(\.colorScheme, scheme)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        let image = try #require(renderer.uiImage)
        if let output, FileManager.default.fileExists(atPath: output.path()), let data = image.pngData() {
            try data.write(to: output.appending(path: "\(name).png"))
        }
    }
}
