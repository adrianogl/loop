import SwiftUI

struct DSStatGrid: View {
    let items: [DSStatItem]
    var columns = DSStatConstants.gridColumns

    var body: some View {
        Grid(alignment: .topLeading, horizontalSpacing: DSStatConstants.gridSpacing, verticalSpacing: DSStatConstants.gridSpacing) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                GridRow {
                    ForEach(row) { item in
                        DSStat(value: item.value, label: item.caption, size: .large)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(0..<max(columns - row.count, 0), id: \.self) { _ in
                        Color.clear.frame(height: 1)
                    }
                }
            }
        }
    }

    private var rows: [[DSStatItem]] {
        stride(from: 0, to: items.count, by: columns).map { Array(items[$0..<min($0 + columns, items.count)]) }
    }
}
