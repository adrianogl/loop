import Insights
import LoopCore
import SwiftUI

struct TrainerDoneSwapCard: View {
    let swap: TrainerDoneSwap
    let initial: TrainerReorderDraft
    let today: Day
    let onOpen: () -> Void
    let onOther: () -> Void
    let onKeep: () -> Void

    private typealias T = TrainerDoneSwapText

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                if let title = T.title(swap) {
                    Text(title).font(BrandFonts.display(TrainerMissedConstants.titleSize)).foregroundStyle(BrandColors.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                Text(T.body(swap, today: today)).font(.subheadline).foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 0) {
                ForEach(T.rows(swap, initial: initial)) { TrainerSuggestionLine(row: $0) }
            }
            VStack(spacing: DSSpacing.s1) {
                Button(T.see, action: onOpen).buttonStyle(.ds(.primary))
                Button(T.other, action: onOther).buttonStyle(.ds(.text)).frame(maxWidth: .infinity)
                Button(T.keep, action: onKeep).buttonStyle(.ds(.text)).frame(maxWidth: .infinity)
            }
        }
        .brandCard()
    }
}
