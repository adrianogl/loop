import Insights
import SwiftUI
import TrainingCore

struct TrainerReorderReviewView: View {
    @Environment(AppModel.self) private var app
    let draft: TrainerReorderDraft
    let initial: TrainerReorderDraft
    let onApplied: () -> Void
    @State private var applying = false

    private typealias T = TrainerReorderText
    private typealias C = TrainerReorderConstants
    private var model: TrainerModel { app.trainer }

    var body: some View {
        let rows = model.reorderRows(draft)
        let strength = model.reorderStrengthRows(draft, initial: initial)
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(T.reviewTitle).font(.title.bold()).foregroundStyle(BrandColors.text)
                    Text(T.changedDays(rows.count) + " " + T.nextWeekNote).font(.subheadline).foregroundStyle(BrandColors.dim)
                }
                if !rows.isEmpty {
                    VStack(spacing: 0) {
                        line(label: "", before: T.before, after: T.after, header: true)
                        ForEach(rows) { row in
                            Divider().overlay(BrandColors.line)
                            line(label: T.shortDay(row.day), before: row.before.title, after: row.after.title, header: false)
                        }
                    }
                    .brandCard()
                }
                if !strength.isEmpty {
                    DSCardLabel(T.strength)
                    VStack(spacing: 0) {
                        ForEach(Array(strength.enumerated()), id: \.element.id) { index, row in
                            if index > 0 { Divider().overlay(BrandColors.line) }
                            line(
                                label: row.before.map(T.shortDay) ?? "", before: row.name, after: T.strengthPlace(row.after),
                                header: false, afterColor: BrandColors.strength
                            )
                        }
                    }
                    .brandCard()
                }
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    note(C.watchSymbol, T.watchNote)
                    if strength.contains(where: { $0.after == nil }) { note(C.infoSymbol, T.strengthOutsideNote) }
                }
                .padding(BrandConstants.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .brandCard()
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.vertical, DSSpacing.s2)
        }
        .background(BrandBackground())
        .safeAreaInset(edge: .bottom) {
            Button(applying ? T.applying : T.apply) {
                applying = true
                Task {
                    await model.saveReorder(draft)
                    onApplied()
                }
            }
            .buttonStyle(.ds(.primary))
            .disabled(applying)
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.vertical, DSSpacing.s2)
            .background(BrandBackground())
        }
    }

    private func line(label: String, before: String, after: String, header: Bool, afterColor: Color = BrandColors.text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            Text(label).font(.subheadline.bold()).foregroundStyle(BrandColors.text)
                .frame(width: C.dayColumnWidth, alignment: .leading)
            Text(before).font(header ? .footnote.weight(.semibold) : .subheadline)
                .foregroundStyle(BrandColors.dim)
                .strikethrough(!header)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(header ? "" : C.arrow).foregroundStyle(BrandColors.dim)
            Text(after).font(header ? .footnote.weight(.semibold) : .subheadline.weight(.semibold))
                .foregroundStyle(header ? BrandColors.dim : afterColor)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, DSSpacing.s3)
    }

    private func note(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).foregroundStyle(BrandColors.dim)
        }
        .font(.subheadline)
        .foregroundStyle(BrandColors.neutralText)
    }
}
