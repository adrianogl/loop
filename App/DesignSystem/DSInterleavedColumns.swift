import SwiftUI

struct DSInterleavedColumns: Layout {
    private typealias C = DSTwoColumnsConstants

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? C.minimumWidth
        let frames = frames(width: width, subviews: subviews)
        return CGSize(width: width, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(width: bounds.width, subviews: subviews)) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(width: frame.width, height: frame.height))
        }
    }

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        let isWide = width >= C.minimumWidth
        let column = isWide ? (width - C.columnSpacing) / 2 : width
        var bottoms: [CGFloat] = [0, 0]
        return subviews.indices.map { index in
            let side = isWide && index == C.trailingIndex ? 1 : 0
            let height = subviews[index].sizeThatFits(ProposedViewSize(width: column, height: nil)).height
            let top = bottoms[side] == 0 || height == 0 ? bottoms[side] : bottoms[side] + C.sectionSpacing
            bottoms[side] = top + height
            return CGRect(x: side == 1 ? column + C.columnSpacing : 0, y: top, width: column, height: height)
        }
    }
}
