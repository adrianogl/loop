import SwiftUI

struct TrainerWeekVolumeBars: View {
    let values: [Double]
    let light: Set<Int>
    let leading: String
    let trailing: String
    let label: String

    private typealias C = TrainerCyclePlanConstants

    var body: some View {
        let top = max(values.max() ?? 0, 1)
        VStack(spacing: DSSpacing.s1) {
            HStack(alignment: .bottom, spacing: C.barSpacing) {
                ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                    RoundedRectangle(cornerRadius: C.barRadius, style: .continuous)
                        .fill(BrandColors.text.opacity(light.contains(index) ? C.lightOpacity : 1))
                        .frame(maxWidth: .infinity)
                        .frame(height: C.barsHeight * value / top)
                }
            }
            .frame(height: C.barsHeight, alignment: .bottom)
            HStack {
                Text(leading)
                Spacer(minLength: DSSpacing.s2)
                Text(trailing)
            }
            .font(.caption)
            .foregroundStyle(BrandColors.dim)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}
