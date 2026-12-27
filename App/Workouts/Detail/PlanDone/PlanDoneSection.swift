import SwiftUI

struct PlanDoneSection: View {
    let table: PlanDoneTable
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = PlanDoneConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            DSExplainedTitle(C.title, items: PlanDoneText.explanation(table), trailing: table.effectLabel)
            if typeSize >= C.stackedTypeSize { stacked } else { grid }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var grid: some View {
        Grid(alignment: .topTrailing, horizontalSpacing: DSSpacing.s4, verticalSpacing: 0) {
            GridRow {
                Color.clear.frame(height: 1)
                caption(C.planned)
                caption(C.done)
            }
            .padding(.bottom, DSSpacing.s2)
            .accessibilityHidden(true)
            ForEach(table.rows) { row in
                rule
                GridRow(alignment: .firstTextBaseline) {
                    Text(row.title)
                        .foregroundStyle(BrandColors.text)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel(PlanDoneText.spoken(row))
                    Text(row.planned ?? C.missing).foregroundStyle(BrandColors.dim).monospacedDigit().fixedSize().accessibilityHidden(true)
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(row.done).fontWeight(.bold).foregroundStyle(BrandColors.text).monospacedDigit()
                        if let word = row.word { caption(word) }
                    }
                    .fixedSize()
                    .accessibilityHidden(true)
                }
                .font(.callout)
                .padding(.vertical, C.rowPadding)
            }
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(table.rows) { row in
                rule
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(row.title).font(.callout.weight(.semibold)).foregroundStyle(BrandColors.text)
                    stackedValue(C.planned, row.planned ?? C.missing, weight: .regular)
                    stackedValue(C.done, row.done, weight: .bold)
                    if let word = row.word { caption(word) }
                }
                .padding(.vertical, C.rowPadding)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(PlanDoneText.spoken(row))
            }
        }
    }

    private var rule: some View { Rectangle().fill(BrandColors.line).frame(height: 1) }

    private func stackedValue(_ title: String, _ value: String, weight: Font.Weight) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) { stackedParts(title, value, weight: weight) }
            VStack(alignment: .leading, spacing: 0) { stackedParts(title, value, weight: weight) }
        }
    }

    @ViewBuilder
    private func stackedParts(_ title: String, _ value: String, weight: Font.Weight) -> some View {
        caption(title)
        Text(value).font(.callout.weight(weight)).foregroundStyle(BrandColors.text).monospacedDigit()
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(BrandColors.dim)
    }
}
