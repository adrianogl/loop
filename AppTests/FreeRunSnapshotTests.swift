import Foundation
import SwiftUI
import Testing
import LoopCore
import WorkoutAnalysis
@testable import loop

@MainActor
@Suite struct FreeRunSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private static func render(_ name: String, _ view: some View) throws -> CGSize {
        let content = view
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.vertical, 16)
            .frame(width: 390)
            .background(BrandColors.background)
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 3
        let image = try #require(renderer.uiImage)
        if let output, FileManager.default.fileExists(atPath: output.path()), let data = image.pngData() {
            try data.write(to: output.appending(path: "\(name).png"))
        }
        return image.size
    }

    private static func row(_ id: Int64, title: String, day: String, distance: String, pace: String, duration: String, score: Int?, free: Bool = false) -> WorkoutRowData {
        var row = WorkoutRowData(
            activityId: id, title: title, names: [title], dayIso: day, dateText: "", distanceText: distance, durationText: duration,
            paceText: pace, hasPrescription: !free, score: score, kilometers: nil, zoneShares: [], weekStart: Day(iso: "2026-12-14")!
        )
        row.isFreeRun = free
        return row
    }

    private static let efficiency = FreeRunEfficiency(
        comparisons: 4, ratio: -0.05, trend: .lessEfficient, shortestMeters: 7_100, longestMeters: 8_900, heartRate: 154, expectedHeartRate: 148
    )

    @Test func listShowsTheFreeChip() throws {
        let list = VStack(spacing: 0) {
            WorkoutLane(row: Self.row(1, title: "Rodagem 12 km", day: "2026-12-16", distance: "12,0 km", pace: "4:54 /km", duration: "58:50", score: 90))
            WorkoutLane(row: Self.row(2, title: "Corrida", day: "2026-12-13", distance: "8,0 km", pace: "5:31 /km", duration: "44:10", score: nil, free: true))
            WorkoutLane(row: Self.row(3, title: "Longão 18 km", day: "2026-12-12", distance: "18,0 km", pace: "5:02 /km", duration: "1:30:36", score: 74))
        }
        #expect(try Self.render("livre-lista", list).width == 390)
    }

    @Test func detailShowsDistancePaceAndEfficiency() throws {
        let summary = WorkoutSummary(
            title: "Corrida", dateText: "domingo, 13 de dezembro", distanceText: "8,0", durationText: "44:10",
            paceText: "5:31 /km", averageHeartRateText: "154", elevationText: "+42 m", loadText: "96", hasPrescription: false
        )
        let detail = VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 14) {
            SummaryHeadline(title: summary.title, freeRunHeadline: FreeRunText.headline(meters: 8_000, seconds: 2_650, heartRate: 154, efficiency: Self.efficiency))
            SummaryHeader(summary: summary, isFreeRun: true)
        }
            FreeRunEfficiencyCard(lanes: FreeRunText.lanes(Self.efficiency))
        }
        let alone = VStack(alignment: .leading, spacing: 14) {
            SummaryHeadline(title: summary.title, freeRunHeadline: FreeRunText.headline(meters: 8_000, seconds: 2_650, heartRate: 154, efficiency: nil))
            SummaryHeader(summary: summary, isFreeRun: true)
        }
        #expect(try Self.render("livre-detalhe", detail).width == 390)
        #expect(try Self.render("livre-detalhe-sem-comparacao", alone).width == 390)
    }

    @Test func todayLastRunShowsTheFreeChip() throws {
        var run = LastRunSummary(
            activityId: 2, title: "Corrida", dateText: "dom., 13/12", kilometers: 8, paceSeconds: 331, averageHeartRate: 154,
            evolution: nil, evolutionOnDevice: false, notice: nil, score: nil, kind: .easy, fadeKm: nil
        )
        run.isFreeRun = true
        #expect(try Self.render("livre-hoje", LastRunCompactCard(lastRun: run, today: Day(iso: "2026-12-14")!)).width == 390)
    }
}
