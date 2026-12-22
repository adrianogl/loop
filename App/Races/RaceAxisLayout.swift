import SwiftUI

struct RaceAxisLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        return CGSize(width: proposal.width ?? sizes.reduce(0) { $0 + $1.width }, height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = subviews.map { $0.sizeThatFits(.unspecified).width }
        let offsets = Self.offsets(widths: widths, positions: subviews.map { $0[RaceAxisPosition.self] }, total: bounds.width)
        for (subview, offset) in zip(subviews, offsets) {
            subview.place(at: CGPoint(x: bounds.minX + offset, y: bounds.minY), proposal: .unspecified)
        }
    }

    static func offsets(widths: [CGFloat], positions: [Double], total: CGFloat) -> [CGFloat] {
        var offsets: [CGFloat] = []
        for (width, position) in zip(widths, positions) {
            let centered = total * position - width / 2
            let floor = offsets.last.map { $0 + widths[offsets.count - 1] + RaceAxisConstants.gap } ?? 0
            offsets.append(max(centered, floor))
        }
        var limit = total
        for index in offsets.indices.reversed() {
            offsets[index] = max(min(offsets[index], limit - widths[index]), 0)
            limit = offsets[index] - RaceAxisConstants.gap
        }
        return offsets
    }
}
