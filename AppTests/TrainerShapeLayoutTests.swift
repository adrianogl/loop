import CoreGraphics
import Testing
@testable import loop

@Suite struct TrainerShapeLayoutTests {
    private static func bars(_ count: Int, meters: Double = 400, turns: Bool = false) -> [TrainerShapeBar] {
        var bars = [TrainerShapeBar(id: 0, kind: .warmup, meters: 3_000)]
        for index in 0..<count {
            bars.append(TrainerShapeBar(id: index * 2 + 1, kind: .work, meters: meters, turnsAfter: turns && index == count / 2))
            bars.append(TrainerShapeBar(id: index * 2 + 2, kind: .recovery, meters: 0, isRest: true))
        }
        return bars
    }

    @Test(arguments: [0, 1, 5, 12, 25, 60], [120.0, 280, 398, 760, 1_160]) func neverPassesTheAvailableWidth(count: Int, width: Double) {
        for turns in [false, true] {
            let bars = Self.bars(count, turns: turns)
            let layout = TrainerShapeLayout(bars: bars, width: width)
            let marks = CGFloat(bars.filter(\.turnsAfter).count)
            let total = layout.widths.reduce(0, +) + layout.spacing * (CGFloat(bars.count - 1) + marks) + marks * TrainerConstants.turnMarkWidth
            #expect(total <= width + 0.01)
            #expect(layout.widths.allSatisfy { $0 >= 0 })
        }
    }

    @Test func fillsTheWidthAndKeepsTheProportion() {
        let bars = Self.bars(5, meters: 1_000)
        let layout = TrainerShapeLayout(bars: bars, width: 760)
        #expect(abs(layout.widths.reduce(0, +) + layout.spacing * CGFloat(bars.count - 1) - 760) < 0.01)
        #expect(abs(layout.widths[0] - layout.widths[1] * 3) < 0.01)
    }

    @Test func emptyWidthDoesNotBreak() {
        #expect(TrainerShapeLayout(bars: Self.bars(3), width: 0).widths.allSatisfy { $0 == 0 })
        #expect(TrainerShapeLayout(bars: [], width: 300).widths.isEmpty)
    }
}
