import SwiftUI

struct EvolutionBlockGrid: View {
    let blocks: [EvolutionBlockData]

    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = EvolutionBlockConstants

    var body: some View {
        VStack(spacing: 0) {
            ForEach(EvolutionBlocks.rows(blocks, columns: typeSize.isAccessibilitySize ? 1 : C.columns), id: \.first?.id) { row in
                HStack(spacing: 0) {
                    ForEach(row) { block in
                        let isLeading = block.id == row.first?.id
                        EvolutionBlock(block: block)
                            .padding(.leading, isLeading ? 0 : DSSpacing.s5)
                            .padding(.trailing, isLeading && row.count > 1 ? DSSpacing.s5 : 0)
                            .overlay(alignment: .leading) {
                                if !isLeading { Rectangle().fill(BrandColors.line).frame(width: C.lineWidth) }
                            }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: C.lineWidth) }
            }
        }
        .overlay(alignment: .bottom) { Rectangle().fill(BrandColors.line).frame(height: C.lineWidth) }
    }
}
