import SwiftUI

struct TrainerSuggestionLine: View {
    let row: TrainerMissedRow

    private typealias C = TrainerMissedConstants

    var body: some View {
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
            if let tag = row.tag {
                Text(tag).font(.footnote.weight(.semibold)).foregroundStyle(BrandColors.accent)
            }
        }
        .font(.subheadline)
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}
