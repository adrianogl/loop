import Foundation
import Insights
import Storage
import SwiftUI
import Testing
import LoopCore
@testable import loop

@MainActor
@Suite struct TrainerPlanCardsSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }
    private static let today = Day(iso: "2026-12-20")!
    private static let phases: [TrainerPhase] = Array(repeating: .base, count: 4) + Array(repeating: .build, count: 6)
        + Array(repeating: .specific, count: 6) + Array(repeating: .taper, count: 2)

    private static var cells: [TrainerWeekCell] {
        phases.enumerated().map { index, phase in
            TrainerWeekCell(
                id: index + 1, title: "S\(index + 1)", kilometers: "70 km", detail: "longão 19", phase: phase,
                isCurrent: index == 4, isPast: index < 4, isRace: false
            )
        }
    }

    private static var upNext: TrainerUpNext {
        let workout = TrainerWorkout(
            day: today.adding(days: 1), kind: .easy, title: "Rodagem 11 km", totalMeters: 11_000,
            steps: [
                TrainerStep(kind: .steady, meters: 10_400, paceLow: 290, paceHigh: 304),
                TrainerStep(kind: .work, repeats: 6, meters: 100, paceLow: 220, paceHigh: 226, method: .strides),
            ],
            rationale: ""
        )
        let following = TrainerWorkout(day: today.adding(days: 2), kind: .threshold, title: "Limiar", totalMeters: 13_000, steps: [], rationale: "")
        return TrainerUpNext(
            next: TrainerDayRow(workout: workout, status: .planned, run: nil, isChanged: false, estimate: RunTimeRange(fastest: 3_420, slowest: 3_600)),
            following: TrainerDayRow(workout: following, status: .planned, run: nil, isChanged: false)
        )
    }

    @Test func upNextAndGoalCards() async throws {
        let today = Self.today
        let app = try AppModel(
            container: TrainingSchema.container(inMemory: true), keyStore: MemoryKeyStore(), transport: FakeSyncServer(),
            remoteKeyStore: MemoryKeyStore(nil), watchTokenStore: MemoryKeyStore(nil),
            remoteDefaults: UserDefaults(suiteName: "TrainerPlanCardsSnapshotTests.\(UUID().uuidString)")!,
            remoteBaseURL: URL(string: "https://sync.example.test")!, autoSyncEnabled: false, today: { today }
        )
        try Self.write(TrainerUpNextCard(upNext: Self.upNext, today: today).environment(app), name: "treinos-proximo")
        var plan = TrainerStoreTests.plan()
        plan.target = TrainerTarget(kind: .paceDistance, name: "", distanceMeters: 21_000, goalPace: 240)
        plan.paces.threshold = 250
        let header = TrainerPlanHeaderCard(plan: plan, cells: Self.cells, weeksToTarget: 13, weekProgress: "semana 5 de 18")
        try Self.write(header, name: "treinos-objetivo")
    }

    @Test func phaseProgressFillsReachedWeeks() {
        let phases = TrainerText.phaseProgress(Self.cells)
        #expect(phases.map(\.name) == ["base", "construção", "específico", "polimento"])
        #expect(phases.map(\.share) == [1, 1.0 / 6, 0, 0])
        #expect(phases.map(\.isCurrent) == [false, true, false, false])
        #expect(TrainerText.weekProgress("semana 5 de 18", cells: Self.cells) == "semana 5 de 18 · construção")
    }

    private static func write(_ view: some View, name: String) throws {
        for (scheme, suffix) in [(ColorScheme.dark, ""), (.light, "-light")] {
            let content = view
                .padding(16)
                .frame(width: 390)
                .background(BrandColors.background)
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: content)
            renderer.scale = 2
            let image = try #require(renderer.uiImage)
            #expect(image.size.width == 390)
            if let output, FileManager.default.fileExists(atPath: output.path()), let data = image.pngData() {
                try data.write(to: output.appending(path: "\(name)\(suffix).png"))
            }
        }
    }
}
