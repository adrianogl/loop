import Insights
import SwiftUI

struct TrainerWorkoutReason: View {
    let reason: TrainerReason
    let method: TrainerMethod?

    private typealias T = TrainerDayScreenText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSSectionTitle(TrainerText.whyTitle)
            part(T.purposeTitle, reason.purpose)
            part(T.formatTitle, reason.format)
            part(T.paceTitle, reason.pace)
            if let method {
                Text(TrainerText.methodLine(method)).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func part(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.subheadline.weight(.bold))
            Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(BrandColors.text)
        .accessibilityElement(children: .combine)
    }
}
