import Insights
import SwiftUI

struct TrainerLongPostponeCard: View {
    let postpone: TrainerLongPostpone
    let longDay: Int
    let onPostpone: () -> Void

    private typealias T = TrainerAdjustText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(T.postponeQuestion(postpone)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
            Button(T.postponeButton(postpone), action: onPostpone)
                .buttonStyle(.ds(.secondary))
            Text(T.postponeOnlyThisWeek(longDay: longDay)).font(.footnote).foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}
