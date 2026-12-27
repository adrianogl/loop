import SwiftUI

struct EvolutionForecastBalloon: View {
    let point: ChartPoint

    private typealias C = EvolutionForecastConstants

    var body: some View {
        VStack(spacing: 0) {
            Text(EvolutionForecastText.day(point)).font(.caption).foregroundStyle(BrandColors.dim)
            Text(WorkoutListModel.clockText(point.value)).font(BrandFonts.number(C.balloonValueSize)).foregroundStyle(BrandColors.text)
        }
        .monospacedDigit()
        .padding(.horizontal, DSSpacing.s3)
        .frame(height: C.balloonHeight)
        .background(BrandColors.card, in: RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DSRadius.small, style: .continuous).strokeBorder(BrandColors.line))
        .fixedSize()
    }
}
