import Insights
import LoopCore
import SwiftUI

struct TrainerMissedCard: View {
    let suggestion: TrainerMissedSuggestion
    let onOpen: () -> Void
    let onKeep: () -> Void

    private typealias T = TrainerMissedText
    private typealias C = TrainerMissedConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                (Text(C.mark).foregroundStyle(BrandColors.attentionText) + Text(T.title(suggestion.missed)).foregroundStyle(BrandColors.text))
                    .font(BrandFonts.display(C.titleSize))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(T.body(suggestion)).font(.subheadline).foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let fit = suggestion.fit {
                VStack(spacing: 0) {
                    ForEach(T.rows(fit)) { TrainerSuggestionLine(row: $0) }
                }
            }
            VStack(spacing: DSSpacing.s1) {
                if suggestion.fit != nil { Button(T.see, action: onOpen).buttonStyle(.ds(.primary)) }
                Button(suggestion.fit == nil ? T.understood : T.keep, action: onKeep).buttonStyle(.ds(.text)).frame(maxWidth: .infinity)
            }
        }
        .brandCard()
    }
}
