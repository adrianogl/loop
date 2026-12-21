import SwiftUI

struct DSStepBar: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: DSStepBarConstants.gap) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(color(index))
                    .frame(height: DSStepBarConstants.height)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(format: DSStepBarConstants.spokenFormat, current + 1, count))
    }

    private func color(_ index: Int) -> Color {
        if index == current { return BrandColors.accentFill }
        return index < current ? BrandColors.text : BrandColors.track
    }
}
