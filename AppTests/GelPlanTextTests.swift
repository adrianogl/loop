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
        totalSeconds: 6_000,
        gramsPerGel: 30,
        spacing: GelSpacing(minutes: 35, isSpread: false),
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
        totalSeconds: 6_000,
        gramsPerGel: 25,
        spacing: GelSpacing(minutes: 30, isSpread: false),
        blocks: [],
        fade: GelFade(day: Day(year: 2026, month: 12, day: 13), km: 14)
    )

    @Test func todayLineListsTheKilometers() {
        #expect(GelPlanText.todayTitle(Self.pauses) == "Leve 2 géis")
        #expect(GelPlanText.kilometers(Self.pauses) == "km 7 · km 14")
        #expect(GelPlanText.todayNote(Self.pauses) == "Nas pausas paradas, com água.")
        #expect(GelPlanText.todayNote(Self.faded) == "Com água.")
        let single = GelPlan(gels: [Self.faded.gels[0]], totalMeters: 12_000, totalSeconds: 4_500, gramsPerGel: 50, spacing: GelSpacing(minutes: 60, isSpread: false), blocks: [], fade: nil)
        #expect(GelPlanText.todayTitle(single) == "Leve 1 gel")
    }

    @Test func sectionNamesPausesAndKilometers() {
        #expect(GelPlanText.sectionTitle(Self.pauses) == "Gel · 2 no total")
        #expect(GelPlanText.laneTitle(Self.pauses.gels[0]) == "Pausa do km 7")
        #expect(GelPlanText.laneTitle(Self.faded.gels[1]) == "Km 12")
        #expect(GelPlanText.minutes(Self.pauses.gels[1]) == "~70 min")
        #expect(GelPlanText.rule(Self.pauses) == "Um gel a cada 35 min, com água. Com uma pausa parada pouco antes, tome nela. Sem gel nos últimos 15 min.")
        #expect(GelPlanText.rule(Self.faded) == "Um gel a cada 30 min, com água. Sem gel nos últimos 15 min.")
        #expect(GelPlanText.fadeNote(Self.pauses) == nil)
    }

    @Test func totalShowsGramsAndHourlyRate() throws {
        let plan = try #require(GelPlanner.plan(GelPlanInput(meters: 22_000, seconds: 6_600, isLong: true)))
        #expect(GelPlanText.total(plan) == "60 g, 33 g/h")
        #expect(GelPlanText.grams(plan.gramsPerGel) == "20 g")
        let small = try #require(GelPlanner.plan(GelPlanInput(meters: 22_000, seconds: 6_600, isLong: true, gramsPerGel: 18)))
        #expect(GelPlanText.total(small) == "72 g, 39 g/h")
        #expect(GelPlanText.rule(small) == "Um gel a cada 22 min, mais ou menos, com água. Sem gel nos últimos 15 min.")
    }

    @Test func gramsPreferenceIsClampedAndSynced() throws {
        let defaults = try #require(UserDefaults(suiteName: "gel-\(UUID().uuidString)"))
        #expect(GelPreference.grams(defaults) == 20)
        defaults.set(18, forKey: GelPreferenceConstants.gramsDefaultsKey)
        #expect(GelPreference.grams(defaults) == 18)
        defaults.set(90, forKey: GelPreferenceConstants.gramsDefaultsKey)
        #expect(GelPreference.grams(defaults) == 50)
        #expect(PreferenceSyncStore(defaults: defaults).pendingBlobs().map(\.id).contains(GelPreferenceConstants.gramsDefaultsKey))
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
            DSSectionTitle(TodayConstants.planTitle)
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
