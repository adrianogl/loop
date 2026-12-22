import Insights
import SwiftUI

struct TrainerStageList: View {
    let rows: [TrainerStageRow]

    private typealias C = TrainerStageConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(rows) { row in
                if row.isTurn {
                    turn(row)
                } else {
                    stage(row)
                }
            }
        }
    }

    private func turn(_ row: TrainerStageRow) -> some View {
        HStack(spacing: DSSpacing.s2) {
            Image(systemName: "arrow.uturn.backward").font(.caption.weight(.bold))
            Text(row.title).font(.footnote.weight(.semibold))
            Spacer(minLength: DSSpacing.s2)
            if let value = row.value { Text(value).font(.footnote.weight(.semibold)).monospacedDigit() }
        }
        .foregroundStyle(BrandColors.accent)
        .padding(.horizontal, TrainerConstants.turnRowPadding)
        .padding(.vertical, DSSpacing.s2)
        .background(BrandColors.accentGlow, in: RoundedRectangle(cornerRadius: TrainerConstants.turnRowRadius, style: .continuous))
        .padding(.vertical, DSSpacing.s1)
        .accessibilityElement(children: .combine)
    }

    private func stage(_ row: TrainerStageRow) -> some View {
        HStack(alignment: .center, spacing: DSSpacing.s3) {
            if !row.isHeader { bar(row) }
            VStack(alignment: .leading, spacing: 1) {
                Text(row.title).font(.subheadline.weight(row.isHeader ? .semibold : .bold)).foregroundStyle(BrandColors.text)
                if let detail = row.detail { Text(detail).font(.footnote).foregroundStyle(BrandColors.dim) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: DSSpacing.s2)
            VStack(alignment: .trailing, spacing: 1) {
                if let value = row.value { Text(value).font(BrandFonts.number(C.valueSize)).foregroundStyle(BrandColors.text) }
                if let detail = row.valueDetail { Text(detail).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit() }
            }
            .fixedSize()
        }
        .padding(.leading, row.isNested ? TrainerConstants.nestedStepInset : 0)
        .padding(.vertical, C.rowPadding)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func bar(_ row: TrainerStageRow) -> some View {
        let shape = RoundedRectangle(cornerRadius: C.barRadius, style: .continuous)
        let color = row.course.map(CourseConstants.color) ?? row.zone.map { BrandColors.zone($0) } ?? TrainerConstants.color(for: row.kind)
        Group {
            if row.course == nil, BrandColors.zoneStriped(row.zone) {
                shape.dsStriped(color, stripe: BrandColors.zoneStripe)
            } else {
                shape.fill(color)
            }
        }
        .frame(width: C.barWidth, height: row.kind == .recovery ? C.restBarHeight : C.barHeight)
        .frame(width: C.barWidth)
        .accessibilityHidden(true)
    }
}
