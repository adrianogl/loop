import Insights
import SwiftUI
import LoopCore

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
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    HStack(alignment: .lastTextBaseline) {
                        Text("\(rows.count)").font(BrandFonts.number(C.countSize)).foregroundStyle(BrandColors.text)
                        Spacer(minLength: DSSpacing.s2)
                        VStack(alignment: .trailing, spacing: DSSpacing.s1) {
                            Text(T.changedCaption(rows.count))
                            if let index = model.plan?.weeks.first(where: { $0.start == draft.week })?.number {
                                Text(T.weekLabel(index))
                            }
                        }
                        .font(.footnote)
                        .foregroundStyle(BrandColors.dim)
                    }
                    .accessibilityElement(children: .combine)
                    DSAnswerHeadline(primary: T.reviewHeadline(rows), secondary: T.nextWeekNote)
                }
                if !rows.isEmpty || !strength.isEmpty {
                    DSLaneGroup {
                        ForEach(rows) { row in
                            line(label: T.weekdayLabel(row.day), before: row.before.title, after: row.after.title)
                        }
                        ForEach(strength) { row in
                            line(label: row.before.map(T.weekdayLabel) ?? "", before: T.strengthPrefix + row.name, after: T.strengthPlace(row.after))
                        }
                    }
                }
                if strength.contains(where: { $0.after == nil }) {
                    Text(T.strengthOutsideNote).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.vertical, DSSpacing.s2)
        }
        .background(BrandBackground())
        .navigationTitle(T.reviewTitle)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: DSSpacing.s1) {
                Button(applying ? T.applying : T.apply) {
                    applying = true
                    Task {
                        await model.saveReorder(draft)
                        onApplied()
                    }
                }
                .buttonStyle(.ds(.primary))
                .disabled(applying)
                Text(T.watchNote).font(.caption).foregroundStyle(BrandColors.dim)
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.vertical, DSSpacing.s2)
            .background(BrandBackground())
        }
    }

    private func line(label: String, before: String, after: String) -> some View {
        let unchanged = before == after
        return HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            Text(label).font(.subheadline).foregroundStyle(BrandColors.dim)
                .frame(width: C.dayColumnWidth, alignment: .leading)
            (Text(before).foregroundStyle(unchanged ? BrandColors.text : BrandColors.dim)
                + Text(unchanged ? T.stays : " " + C.arrow + " ").foregroundStyle(BrandColors.dim)
                + Text(unchanged ? "" : after).fontWeight(.semibold).foregroundStyle(BrandColors.text))
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
    }
}
