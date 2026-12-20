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

    private static var series: VolumeSeries {
        let kilometers: [Double] = [48, 61, 58, 50, 63, 57, 47, 54]
        let points = kilometers.enumerated().map { index, km in
            VolumePoint(start: monday.adding(days: (index - 7) * 7), kilometers: km, plannedKm: 60, isCurrent: index == kilometers.count - 1)
        }
        return VolumeSeries(points: points, average4Weeks: 55, adherence: 0.86, projectedKm: nil)
    }

    private static func model() async throws -> TodayModel {
        let directory = FileManager.default.temporaryDirectory.appending(path: "today-cards-\(UUID().uuidString)", directoryHint: .isDirectory)
        let store = ScreenSnapshotStore(directory: directory)
        let load = TodayLoad(
            summary: .empty, readinessDay: ReadinessDay(sleepSeconds: nil, stress: nil), lastRun: nil, raceName: nil, weekRuns: [:],
            recoveryRun: nil, reportRuns: [], currentRuns: [], signals: [], goals: []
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
        let card = TodayWeekCard(report: Self.report, isClosed: true, series: Self.series, warnings: ["VO2 no dia seguinte à força de pernas de quarta."])
        try Self.write(card, name: "today-week-card")
    }

    @Test func compactChallenge() throws {
        try Self.write(ChallengeCard(challenge: Self.challenge), name: "today-challenge-card")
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
