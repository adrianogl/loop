import SwiftUI

struct TodayWorkoutLines: View {
    let lines: [TodayWorkoutLine]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(lines) { line in
                if line.id != lines.first?.id { Rectangle().fill(BrandColors.line).frame(height: 1) }
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                    Text(line.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                    Spacer(minLength: DSSpacing.s2)
                    Text(TodayWorkoutLineText.value(line))
                        .font(.subheadline)
                        .foregroundStyle(BrandColors.dim)
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                }
                .padding(.vertical, DSSpacing.s2)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
