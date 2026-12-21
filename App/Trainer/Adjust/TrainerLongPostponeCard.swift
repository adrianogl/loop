import Insights
import LoopCore
import SwiftUI

struct TrainerLongPostponeCard: View {
    let postpone: TrainerLongPostpone
    let longDay: Int
    let today: Day
    let onPostpone: () -> Void

    private typealias T = TrainerAdjustText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(T.postponeQuestion(postpone, today: today)).font(.subheadline).foregroundStyle(BrandColors.text)
            Text(T.postponeOnlyThisWeek(longDay: longDay)).font(.footnote).foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
            Button(T.postponeButton(postpone), action: onPostpone)
                .buttonStyle(.ds(.text))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, DSSpacing.s2)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
    }
}
