import SwiftUI

struct WeightedRow {
    struct Item: Equatable {
        let weight: Double
        var fixed: CGFloat = 0
    }

    let items: [Item]
    let spacing: CGFloat
    var minimum: CGFloat = 0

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
