import SwiftUI

struct EvolutionBlock: View {
    let block: EvolutionBlockData

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title) private var numberScale = 1.0

    private typealias C = EvolutionBlockConstants

    private var stacked: Bool { typeSize.isAccessibilitySize }

    var body: some View {
        NavigationLink(value: block.route) {
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                heading
                figures
                if let change = block.change { DSDelta(text: change.text, trend: change.trend) }
                ForEach(block.notes) { note in
                    Text(note.text)
                        .font(.caption.weight(note.isRecord ? .semibold : .regular))
                        .foregroundStyle(note.isRecord ? BrandColors.record : BrandColors.dim)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: DSSpacing.s1)
                EvolutionSparkline(data: block.sparkline)
            }
            .padding(.vertical, DSSpacing.s4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cardLink)
        .accessibilityLabel(EvolutionBlocks.spoken(block))
    }

    private var heading: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: DSSpacing.s2))
            layout {
                HStack(spacing: DSSpacing.s1) {
                    if block.isRace { Image(systemName: EvolutionSummaryConstants.raceSymbol).font(.caption2) }
                    Text(block.label)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.text)
                if !stacked { Spacer(minLength: 0) }
                if let caption = block.caption {
                    Text(caption).font(.caption).foregroundStyle(BrandColors.dim).multilineTextAlignment(.leading)
                }
            }
            if stacked { Spacer(minLength: 0) }
            CardLinkChevron()
        }
    }

    private var figures: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(alignment: .lastTextBaseline, spacing: DSSpacing.s2))
        return layout {
            Text(block.value)
                .font(BrandFonts.number((block.isRace ? C.raceValueSize : C.valueSize) * numberScale))
                .foregroundStyle(BrandColors.text)
                .lineLimit(1)
                .minimumScaleFactor(C.minimumScale)
            if let target = block.target {
                if !stacked { Spacer(minLength: 0) }
                VStack(alignment: stacked ? .leading : .trailing, spacing: 0) {
                    Text(String(format: EvolutionSummaryConstants.targetFormat, target.time))
                        .font(BrandFonts.number(C.targetSize * numberScale))
                        .foregroundStyle(BrandColors.text)
                    Text(target.remaining).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
        }
    }
}
