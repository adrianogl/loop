import Foundation
import Insights
import LoopCore
import SwiftUI
import Testing
@testable import loop

@MainActor @Suite struct ProfileYearSnapshotTests {
    private static let totals = YearTotals(
        runKm: 2_840, runs: 236, runSeconds: 831_600,
        strengthDays: Dictionary(uniqueKeysWithValues: (1...118).map { (Int64($0), Day(iso: "2026-12-22")!) }),
        strengthSeconds: 302_400
    )

    @Test(arguments: [("claro", ColorScheme.light), ("escuro", ColorScheme.dark)])
    func yearRowsShowTheKindMark(name: String, scheme: ColorScheme) throws {
        let content = ProfileYearSection(year: 2026, totals: Self.totals, sets: .total(1_930))
            .padding(BrandConstants.screenPadding)
            .frame(width: 390)
            .background(BrandColors.background)
            .environment(\.colorScheme, scheme)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        let image = try #require(renderer.uiImage)
        #expect(image.size.width == 390)
        if let folder = ProcessInfo.processInfo.environment["SNAPSHOT_DIR"], let data = image.pngData() {
            try data.write(to: URL(filePath: folder).appending(path: "perfil-ano-\(name).png"))
        }
    }
}
