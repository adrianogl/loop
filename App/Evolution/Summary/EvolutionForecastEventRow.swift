import Metrics
import SwiftUI

struct EvolutionForecastEventRow: View {
    let event: PredictionEvent

    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = EvolutionForecastConstants
    private typealias T = EvolutionForecastText

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s1)) : AnyLayout(HStackLayout(spacing: DSSpacing.s3))
        layout {
            Circle().fill(BrandColors.fitness).frame(width: C.infoDot, height: C.infoDot)
            column(T.name(event), T.day(event.day), alignment: .leading)
            if !stacked { Spacer(minLength: 0) }
            column(WorkoutListModel.clockText(event.seconds), T.change(event.change), alignment: stacked ? .leading : .trailing)
        }
        .padding(.vertical, DSSpacing.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityHidden(true)
    }

    private func column(_ title: String, _ detail: String, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
            Text(detail).font(.caption).foregroundStyle(BrandColors.dim)
        }
        .monospacedDigit()
    }
}
