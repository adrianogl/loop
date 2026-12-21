import Foundation
import Insights
import LoopCore
import SwiftUI
import Testing
@testable import loop

@Suite struct GelPlanTextTests {
    static let pauses = GelPlan(
        gels: [
            Gel(number: 1, km: 7, minutes: 36, inPause: true, movedByFade: false),
            Gel(number: 2, km: 14, minutes: 70, inPause: true, movedByFade: false),
        ],
        totalMeters: 20_000,
        blocks: [
            GelRouteBlock(startMeters: 2_000, endMeters: 7_000),
            GelRouteBlock(startMeters: 9_000, endMeters: 14_000),
            GelRouteBlock(startMeters: 16_000, endMeters: 20_000),
        ],
        fade: nil
    )

    static let faded = GelPlan(
        gels: [
            Gel(number: 1, km: 7, minutes: 36, inPause: false, movedByFade: false),
            Gel(number: 2, km: 12, minutes: 60, inPause: false, movedByFade: true),
        ],
        totalMeters: 20_000,
        blocks: [],
        fade: GelFade(day: Day(year: 2026, month: 12, day: 13), km: 14)
    )

    @Test func todayLineListsTheKilometers() {
        #expect(GelPlanText.todayTitle(Self.pauses) == "Leve 2 géis")
        #expect(GelPlanText.kilometers(Self.pauses) == "km 7 · km 14")
        #expect(GelPlanText.todayNote(Self.pauses) == "Nas pausas paradas, com água.")
        #expect(GelPlanText.todayNote(Self.faded) == "Com água.")
        let single = GelPlan(gels: [Self.faded.gels[0]], totalMeters: 12_000, blocks: [], fade: nil)
        #expect(GelPlanText.todayTitle(single) == "Leve 1 gel")
    }

    @Test func sectionNamesPausesAndKilometers() {
        #expect(GelPlanText.sectionTitle(Self.pauses) == "Gel · 2 no total")
        #expect(GelPlanText.laneTitle(Self.pauses.gels[0]) == "Pausa do km 7")
        #expect(GelPlanText.laneTitle(Self.faded.gels[1]) == "Km 12")
        #expect(GelPlanText.minutes(Self.pauses.gels[1]) == "~70 min")
        #expect(GelPlanText.rule(Self.pauses) == "Um gel a cada 40 min, puxado para a pausa anterior. Sem gel nos últimos 15 min.")
        #expect(GelPlanText.rule(Self.faded) == "Um gel a cada 40 min. Sem gel nos últimos 15 min.")
        #expect(GelPlanText.fadeNote(Self.pauses) == nil)
    }

    @Test func fadeNoteNamesTheMovedGel() {
        #expect(GelPlanText.fadeNote(Self.faded) == "! No longão de 13/12 o pace caiu a partir do km 14. O segundo gel vem 2 km antes.")
    }

    @Test func halfKilometerKeepsTheDecimal() {
        #expect(GelPlanText.kilometer(7.5) == "7,5")
        #expect(GelPlanText.kilometer(7) == "7")
    }
}

@MainActor
@Suite struct GelSnapshotTests {
    private static let output = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"].map { URL(filePath: $0, directoryHint: .isDirectory) }

    private static func render(_ view: some View, name: String) throws {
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

    @Test func todayCardLine() throws {
        let card = VStack(alignment: .leading, spacing: 12) {
            DSSectionTitle(String(format: TodayConstants.workoutTitleFormat, TodayConstants.planTitle, TodayConstants.workoutSourceTrainer))
            Text("Longão · 20 km").font(.title3.weight(.bold)).foregroundStyle(BrandColors.text)
            GelTodayLine(plan: GelPlanTextTests.pauses)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
        try Self.render(card, name: "gel-today-line")
    }

    @Test func daySection() throws {
        try Self.render(GelSection(plan: GelPlanTextTests.pauses).brandCard(), name: "gel-day-section")
        try Self.render(GelSection(plan: GelPlanTextTests.faded).brandCard(), name: "gel-day-section-fade")
    }
}
