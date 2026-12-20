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
            try Self.render("dificuldade-planejado-\(suffix)", VStack(alignment: .leading, spacing: 4) {
                Text(Self.long.title).font(.title3.weight(.bold)).foregroundStyle(BrandColors.text)
                TrainerDifficultyBlock(difficulty: Self.planned).padding(.top, DSSpacing.s2)
            }.brandCard(), scheme: scheme)
            try Self.render("dificuldade-feito-\(suffix)", VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSSectionTitle(TrainerDifficultyConstants.sectionTitle)
                TrainerDifficultyDoneBlock(difficulty: Self.done, weather: RunWeather(temperature: 29, dewPoint: 21)).brandCard()
            }, scheme: scheme)
            try Self.render("dificuldade-semana-\(suffix)", VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 6) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(TrainerText.weekTitle(index: 5, start: Self.start)).font(.caption.weight(.medium)).tracking(1).textCase(.uppercase).foregroundStyle(BrandColors.dim)
                        Text("54,0 de 73,3 km · 5 corridas").font(.caption).foregroundStyle(BrandColors.dim)
                    }
                    Spacer(minLength: DSSpacing.s2)
                    CardDisclosure(expanded: true)
                }
                VStack(alignment: .leading, spacing: DSSpacing.s3) {
                    TrainerWeekLoadLine(week: Self.week)
                    TrainerWeekDifficultyChart(week: Self.week)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .brandCard()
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
