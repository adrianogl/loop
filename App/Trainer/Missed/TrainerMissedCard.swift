import Insights
import LoopCore
import SwiftUI

struct TrainerMissedSection: View {
    @Environment(AppModel.self) private var app
    let onOpen: (TrainerMissedFit) -> Void

    var body: some View {
        if !app.isRefreshing, let suggestion = app.trainer.missedSuggestion {
            TrainerMissedCard(suggestion: suggestion) {
                if let fit = suggestion.fit { onOpen(fit) }
            } onKeep: {
                app.trainer.keepMissed(suggestion)
            }
        }
    }
}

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
                    ForEach(T.rows(fit)) { row in line(row) }
                }
            }
            VStack(spacing: DSSpacing.s1) {
                if suggestion.fit != nil { Button(T.see, action: onOpen).buttonStyle(.ds(.primary)) }
                Button(suggestion.fit == nil ? T.understood : T.keep, action: onKeep).buttonStyle(.ds(.text)).frame(maxWidth: .infinity)
            }
        }
        .brandCard()
    }

    private func line(_ row: TrainerMissedRow) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            Text(TrainerReorderText.shortDay(row.day)).foregroundStyle(BrandColors.dim)
                .frame(width: C.dayColumnWidth, alignment: .leading)
            if row.changed {
                (Text(row.before).strikethrough().foregroundStyle(BrandColors.dim) + Text(C.arrow).foregroundStyle(BrandColors.dim)
                    + Text(row.after).fontWeight(.semibold).foregroundStyle(BrandColors.text))
            } else {
                Text(row.after).foregroundStyle(BrandColors.text)
            }
            Spacer(minLength: 0)
        }
        .font(.subheadline)
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}
