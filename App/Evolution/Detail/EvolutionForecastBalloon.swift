import SwiftUI

struct EvolutionForecastBalloon: View {
    let selection: ForecastSelection

    private typealias C = EvolutionForecastConstants

    var body: some View {
        HStack(spacing: DSSpacing.s4) {
            ForEach(EvolutionForecastText.balloon(selection)) { column in
                VStack(alignment: .leading, spacing: 0) {
                    Text(column.title).font(.caption).foregroundStyle(BrandColors.dim)
                    Text(column.value)
                        .font(BrandFonts.number(column.isMain ? C.balloonValueSize : C.balloonComparisonSize))
                        .foregroundStyle(BrandColors.text)
                }
            }
        }
        .monospacedDigit()
        .padding(.horizontal, DSSpacing.s3)
        .frame(height: C.balloonHeight)
        .background(BrandColors.card, in: RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous).strokeBorder(BrandColors.line))
        .fixedSize()
    }
}
