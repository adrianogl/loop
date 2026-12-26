import SwiftUI

struct WeightedRow: Layout {
    struct Item: Equatable {
        let weight: Double
        var fixed: CGFloat = 0
    }

    let items: [Item]
    let spacing: CGFloat
    var minimum: CGFloat = 0

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 0
        let widths = widths(total: width)
        let height = zip(subviews, widths).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: proposal.height)).height }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths(total: bounds.width)) {
            subview.place(at: CGPoint(x: x, y: bounds.maxY), anchor: .bottomLeading, proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + spacing
        }
    }

    func widths(total: CGFloat) -> [CGFloat] {
        guard !items.isEmpty else { return [] }
        let gaps = spacing * CGFloat(items.count - 1)
        var pinned: Set<Int> = []
        while true {
            let open = items.indices.filter { !pinned.contains($0) }
            let weight = open.reduce(0) { $0 + items[$1].weight }
            let available = max(0, total - gaps - minimum * CGFloat(pinned.count) - open.reduce(0) { $0 + items[$1].fixed })
            let widths = items.indices.map { pinned.contains($0) ? minimum : items[$0].fixed + (weight > 0 ? available * items[$0].weight / weight : 0) }
            let narrow = open.filter { widths[$0] < minimum }
            if narrow.isEmpty || narrow.count == open.count { return widths }
            pinned.formUnion(narrow)
        }
    }
}
