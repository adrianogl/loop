import Insights
import SwiftUI

struct EvolutionPeriodMenu: View {
    let model: EvolutionModel

    private typealias C = EvolutionConstants

    var body: some View {
        Menu {
            Picker(C.periodLabel, selection: Binding(
                get: { model.period },
                set: { period in Task { await model.select(period: period) } }
            )) {
                ForEach(MetricPeriodOption.options(planStart: model.planStart), id: \.period) { option in
                    VStack {
                        Text(option.title)
                        if let subtitle = option.subtitle { Text(subtitle) }
                    }
                    .tag(option.period)
                }
            }
        } label: {
            HStack(spacing: C.periodMenuSpacing) {
                Text(C.periodTitles[model.period] ?? "")
                Image(systemName: C.periodMenuIcon).font(.caption.weight(.semibold))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(BrandColors.text)
            .padding(.horizontal, C.periodMenuPadding)
            .frame(minHeight: C.periodMenuHeight)
            .background(BrandColors.card, in: Capsule())
            .overlay(Capsule().strokeBorder(BrandColors.cardBorder))
            .frame(minHeight: DSButtonConstants.textHeight)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(C.periodLabel)
        .accessibilityValue(C.periodTitles[model.period] ?? "")
    }
}
