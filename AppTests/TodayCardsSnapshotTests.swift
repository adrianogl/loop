import Foundation
import GarminAPI
import Insights
import Storage
import SwiftUI
import Testing
import LoopCore
@testable import loop

@MainActor
@Suite struct TodayCardsSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let today = Day(iso: "2026-12-20")!
    private static let monday = Day(iso: "2026-12-14")!

    private static let tomorrow = PlannedWorkout(id: 2, day: "2026-12-21", title: "Rodagem 11 km", estimatedSeconds: nil, estimatedMeters: 11_000, steps: [
        PlannedStep(kind: .active, meters: 10_400, target: .pace(fastest: 290, slowest: 304)),
        PlannedStep(kind: .other, repeats: 6, children: [
            PlannedStep(kind: .active, meters: 100, target: .pace(fastest: 220, slowest: 226)),
            PlannedStep(kind: .recovery, meters: 100),
        ]),
    ])

    private static var challenge: PhaseChallenge {
        PhaseChallenge(
            key: "k", kind: .easyHeartRate, phase: .build, heartRateCeiling: 152, evidence: PhaseChallengeEvidence(flagged: 5, total: 9),
            weekStart: monday, ticks: [
                PhaseChallengeTick(day: monday, state: .done, heartRate: 148, activityId: 1),
                PhaseChallengeTick(day: monday.adding(days: 2), state: .done, heartRate: 151, activityId: 2),
                PhaseChallengeTick(day: monday.adding(days: 4), state: .done, heartRate: 144, activityId: 3),
            ],
            daysLeft: 1
        )
    }

    private static var report: WeeklyReport {
        let done: [Double?] = [11, 9, 12, 10, 12, nil, nil]
        let planned: [Double?] = [11, 9, 12, 10, 12, 13, nil]
        let days = (0..<7).map { index in
            WeeklyDay(
                day: monday.adding(days: index), weekday: WeeklyReportConstants.weekdays[(index + 1) % 7], plannedKm: planned[index], doneKm: done[index],
                kind: planned[index] == nil ? nil : .easy, label: nil, state: done[index] != nil ? .done : planned[index] == nil ? .off : .missed
            )
        }
        return WeeklyReport(
            start: monday, isCurrentWeek: true, doneKm: 54, runs: 5, plannedKm: 73.3, adherence: 0.74, percent: 74, missingKm: 19.3, isComplete: false,
            days: days, runCount: nil, quality: nil, long: nil, best: nil, bestCard: nil, race: nil, note: "", headline: "", text: "", notification: ""
        )
    }

    private static var plannedReport: WeeklyReport {
        let planned: [Double?] = [11, 11, 14, 6, 12, 18, nil]
        let sessions = planned.enumerated().compactMap { index, km in
            km.map { PlannedSession(day: monday.adding(days: index), title: "Rodagem", kilometers: $0, kind: .easy) }
        }
        return WeeklyReportBuilder.report(start: monday, isCurrent: true, runs: [], plannedKm: 72, race: nil, sessions: sessions, today: monday)
    }

    private static var strength: [Day: DSWeekStrength] {
        [
            monday: DSWeekStrength(title: "Superiores", minutes: 32, isDone: true),
            monday.adding(days: 2): DSWeekStrength(title: "Pernas", minutes: 105, isDone: true),
            monday.adding(days: 4): DSWeekStrength(title: "Corpo inteiro", minutes: nil, isDone: true),
            monday.adding(days: 6): DSWeekStrength(title: "Core", minutes: 48, isDone: false),
        ]
    }

    private static func model() async throws -> TodayModel {
        let directory = FileManager.default.temporaryDirectory.appending(path: "today-cards-\(UUID().uuidString)", directoryHint: .isDirectory)
        let store = ScreenSnapshotStore(directory: directory)
        let load = TodayLoad(
            summary: .empty, readinessDay: ReadinessDay(sleepSeconds: nil, stress: nil), lastRun: nil, raceName: nil, weekRuns: [:],
            recoveryRun: nil, reportRuns: [], currentRuns: [], signals: [], raceGoals: RaceGoals(race: nil, others: [])
        )
        store.save(TodaySnapshot(today: today, load: load), for: .today)
        return try #require(await TodayModel.restored(container: try TrainingSchema.container(inMemory: true), snapshots: store))
    }

    private static func write(_ view: some View, name: String) throws {
        for (scheme, suffix) in [(ColorScheme.dark, ""), (.light, "-light")] {
            let content = view
                .padding(16)
                .frame(width: 390)
                .background(BrandColors.background)
                .environment(\.colorScheme, scheme)
                .environment(\.horizontalSizeClass, .compact)
            let renderer = ImageRenderer(content: content)
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            #expect(image.size.width == 390)
            if let output, FileManager.default.fileExists(atPath: output.path()), let data = image.pngData() {
                try data.write(to: output.appending(path: "\(name)\(suffix).png"))
            }
        }
    }

    @Test func weekCardWithoutChartOrInnerCard() throws {
        let card = TodayWeekCard(report: Self.report, today: Self.today, strength: Self.strength)
        try Self.write(card, name: "today-week-card")
        try Self.write(card.environment(\.dynamicTypeSize, .accessibility3), name: "today-week-card-large-type")
        let planned = TodayWeekCard(report: Self.plannedReport, today: Self.monday, challenge: Self.challenge, strength: Self.strength.mapValues { DSWeekStrength(title: $0.title, minutes: $0.minutes, isDone: false) })
        try Self.write(planned, name: "today-week-card-planned")
        try Self.write(TodayWeekCard(report: Self.report, today: Self.today), name: "today-week-card-no-strength")
        let summary = SidebarWeekSummary(
            doneMeters: 54_000, plannedMeters: 73_300, doneWorkouts: 5, plannedWorkouts: 6,
            bars: TodayWeekBars.make(Self.report.days, strength: Self.strength, today: Self.today), next: nil
        )
        try Self.write(SidebarWeekCard(summary: summary).frame(width: 272), name: "sidebar-week-card")
    }

    @Test func restDayShowsTomorrow() async throws {
        let today = Self.today
        let app = try AppModel(
            container: TrainingSchema.container(inMemory: true), keyStore: MemoryKeyStore(), transport: FakeSyncServer(),
            remoteKeyStore: MemoryKeyStore(nil), watchTokenStore: MemoryKeyStore(nil),
            remoteDefaults: UserDefaults(suiteName: "TodayCardsSnapshotTests.\(UUID().uuidString)")!,
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false, today: { today }
        )
        let model = try await Self.model()
        let card = TodayWorkoutCard(model: model, trainer: app.trainer, pick: TodayWorkoutPick(today: nil, tomorrow: .garmin(Self.tomorrow)))
        try Self.write(card.environment(app), name: "today-rest-card")
    }
}
