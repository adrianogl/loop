import Foundation
import Insights
import SwiftUI
import Testing
import LoopCore
@testable import loop

@MainActor
@Suite struct TrainerDifficultySnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let start = Day(iso: "2026-11-16")!
    private static let long = TrainerWorkout(
        day: start.adding(days: 5), kind: .long, title: "Longão 18 km", totalMeters: 18_000,
        steps: [
            TrainerStep(kind: .steady, meters: 12_000, paceLow: 289, paceHigh: 303),
            TrainerStep(kind: .work, meters: 6_000, paceLow: 266, paceHigh: 272, method: .racePace),
        ],
        rationale: ""
    )

    private static var planned: TrainerWorkoutDifficulty {
        var difficulty = TrainerWorkoutDifficulty(planned: TrainerDifficulty.plannedLoad(long, fallback: nil)!, plannedScore: 6)
        difficulty.lighter = TrainerDifficultyComparison(workout: TrainerWorkout(day: start, kind: .long, title: "", totalMeters: 14_000, steps: [], rationale: ""), score: 4)
        difficulty.heavier = TrainerDifficultyComparison(workout: TrainerWorkout(day: start, kind: .threshold, title: "", totalMeters: 9_000, steps: [], rationale: ""), score: 7)
        return difficulty
    }

    private static var done: TrainerWorkoutDifficulty {
        var difficulty = planned
        difficulty.ran = true
        difficulty.done = TrainerLoad(zoneMinutes: [0, 45, 41, 0, 0])
        difficulty.doneScore = 8
        difficulty.reason = TrainerDifficultyReason(zone: 3, doneMinutes: 41, plannedMinutes: 27)
        return difficulty
    }

    private static var week: TrainerWeekDifficulty {
        let entries: [(TrainerWeekDayState, TrainerDayKind?, Int?, Int?)] = [
            (.done, .easy, 3, 3), (.done, .threshold, 7, 7), (.done, .easy, 3, 3), (.done, .vo2max, 7, 7),
            (.rest, nil, nil, nil), (.done, .long, 8, 6), (.upcoming, .easy, 2, 2),
        ]
        let days = entries.enumerated().map { offset, entry in
            TrainerWeekDifficultyDay(day: start.adding(days: offset), state: entry.0, kind: entry.1, score: entry.2, plannedScore: entry.3, isToday: offset == 5)
        }
        return TrainerWeekDifficulty(score: 7, plannedScore: 6, average: 5, days: days)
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
                        Text(TrainerText.weekTitle(index: 6, start: Self.start)).font(.caption.weight(.medium)).tracking(1).textCase(.uppercase).foregroundStyle(BrandColors.dim)
                        Text("58 de 62 km").font(.caption).foregroundStyle(BrandColors.dim)
                    }
                    Spacer(minLength: DSSpacing.s2)
                    TrainerWeekDifficultyScore(week: Self.week)
                    CardDisclosure(expanded: true)
                }
                TrainerWeekDifficultyChart(week: Self.week).brandCard()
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
