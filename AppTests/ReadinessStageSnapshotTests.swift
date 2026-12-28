import Foundation
import Insights
import Metrics
import Storage
import SwiftUI
import Testing
import LoopCore
@testable import loop

@MainActor
@Suite struct ReadinessStageSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let today = Day(iso: "2026-12-20")!

    private static func factors(hrv: Double?, sleep: Double?) -> [ReadinessFactor] {
        [
            ReadinessFactor(component: .hrv, todayScore: hrv, normalScore: 70, points: hrv.map { ($0 - 70) * 0.35 }, weight: hrv == nil ? 0 : 0.35),
            ReadinessFactor(component: .sleep, todayScore: sleep, normalScore: 75, points: sleep.map { ($0 - 75) * 0.25 }, weight: sleep == nil ? 0 : 0.25),
            ReadinessFactor(component: .bodyBattery, todayScore: 90, normalScore: 80, points: 2, weight: 0.2),
            ReadinessFactor(component: .load, todayScore: 80, normalScore: 78, points: 0.4, weight: 0.2),
        ]
    }

    private static func summary(stage: ReadinessStage, score: Int?, factors: [ReadinessFactor], pending: [ReadinessComponent]) -> TodaySummary {
        var summary = TodaySummary.empty
        summary.readiness = score.map { ReadinessBreakdown(score: $0, normal: 70, factors: factors) }
        summary.verdict = score.map { readinessVerdict(score: $0) }
        summary.readinessStage = stage
        summary.readinessPending = pending
        summary.readinessFromYesterday = stage == .waiting || stage == .missingNight
        summary.readinessMissingNight = stage == .missingNight
        summary.supporting = ReadinessSupport(hrvVsBaseline: nil, sleepScore: nil, acuteChronic: 1.04, stress: nil, bodyBattery: 88)
        return summary
    }

    private static func model(_ summary: TodaySummary) async throws -> TodayModel {
        let directory = FileManager.default.temporaryDirectory.appending(path: "readiness-stage-\(UUID().uuidString)", directoryHint: .isDirectory)
        let store = ScreenSnapshotStore(directory: directory)
        let load = TodayLoad(
            summary: summary, readinessDay: ReadinessDay(sleepSeconds: 26_000, stress: nil), lastRun: nil, raceName: nil, weekRuns: [:],
            recoveryRun: nil, reportRuns: [], currentRuns: [], signals: [], raceGoals: RaceGoals(race: nil, others: [])
        )
        store.save(TodaySnapshot(today: today, load: load), for: .today)
        return try #require(await TodayModel.restored(container: try TrainingSchema.container(inMemory: true), snapshots: store))
    }

    @Test func cardPerStage() async throws {
        let friday = Date(timeIntervalSince1970: 1_797_606_000)
        let recovery = RecoveryEstimate(
            title: "Rodagem", kind: .easy, kilometers: 12, averageHeartRate: 144, end: friday, now: friday.addingTimeInterval(2 * 86_400), hours: 24,
            readyAt: friday.addingTimeInterval(86_400), progress: 1, remainingHours: 0, upcoming: [], axisEnd: friday.addingTimeInterval(86_400), advice: nil
        )
        let cases: [(String, TodaySummary, RecoveryEstimate?)] = [
            ("readiness-waiting", Self.summary(stage: .waiting, score: 72, factors: Self.factors(hrv: 75, sleep: 80), pending: [.hrv, .sleep]), nil),
            ("readiness-preview", Self.summary(stage: .preview, score: 86, factors: Self.factors(hrv: nil, sleep: 92), pending: [.hrv]), nil),
            ("readiness-final", Self.summary(stage: .final, score: 66, factors: Self.factors(hrv: 55, sleep: 92), pending: []), nil),
            ("readiness-final-recovery", Self.summary(stage: .final, score: 68, factors: Self.factors(hrv: 92, sleep: 46), pending: []), recovery),
            ("readiness-missing-night", Self.summary(stage: .missingNight, score: 72, factors: Self.factors(hrv: 75, sleep: 80), pending: []), nil),
        ]
        let today = Self.today
        let app = try AppModel(
            container: TrainingSchema.container(inMemory: true), keyStore: MemoryKeyStore(), transport: FakeSyncServer(),
            remoteKeyStore: MemoryKeyStore(nil), watchTokenStore: MemoryKeyStore(nil),
            remoteDefaults: UserDefaults(suiteName: "ReadinessStageSnapshotTests.\(UUID().uuidString)")!,
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false, today: { today }
        )
        for (name, summary, recovery) in cases {
            let model = try await Self.model(summary)
            #expect(model.readinessStage == summary.readinessStage)
            for (scheme, suffix) in [(ColorScheme.dark, ""), (.light, "-light")] {
                let content = ReadinessHeroCard(model: model, recovery: recovery)
                    .environment(app)
                    .padding(16)
                    .frame(width: 390)
                    .background(BrandColors.background)
                    .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: content)
                renderer.scale = 2
                let image = try #require(renderer.uiImage)
                if let output = Self.output, FileManager.default.fileExists(atPath: output.path()), let data = image.pngData() {
                    try data.write(to: output.appending(path: "\(name)\(suffix).png"))
                }
            }
        }
    }
}
