import SwiftUI

struct TrainerStrengthWeekCard: View {
    let rows: [TrainerStrengthWeekRow]

    private typealias T = TrainerStrengthPageText

    var body: some View {
        DSLaneGroup(title: T.weekTitle(rows), first: true) {
            if rows.isEmpty {
                DSLane(title: TrainerStrengthText.weekEmpty, dimmed: true)
            }
            ForEach(rows) { row in
                if let route = row.route {
                    NavigationLink(value: route) { line(row, linked: true) }
                        .buttonStyle(.cardLink)
                } else {
                    line(row, linked: false)
                }
            }
        }
    }

    private func line(_ row: TrainerStrengthWeekRow, linked: Bool) -> some View {
        HStack(spacing: DSSpacing.s2) {
            Text(row.weekday)
                .font(.subheadline.weight(row.isToday ? .semibold : .regular))
                .foregroundStyle(row.isToday ? BrandColors.accent : BrandColors.dim)
                .frame(width: TrainerConstants.dayDateWidth, alignment: .leading)
            Text(row.title).font(.subheadline).foregroundStyle(BrandColors.text).lineLimit(1)
            DSChip(text: row.origin)
            Spacer(minLength: DSSpacing.s2)
            if let status = T.status(row) {
                Text(status)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(row.isToday && !row.isDone ? BrandColors.accent : BrandColors.text)
            }
            if linked { CardLinkChevron() }
        }
        .padding(.horizontal, DSLaneConstants.horizontalPadding)
        .frame(minHeight: TrainerStrengthConstants.weekRowHeight)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct TrainerStrengthPendingCard<Icon: View>: View {
    let title: String
    var summary: String?
    var detail: String?
    let primary: String
    let onPrimary: () -> Void
    var secondary: String?
    var onSecondary: (() -> Void)?
    @ViewBuilder var icon: Icon

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Label {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
            } icon: {
                icon
            }
            if let summary {
                Text(summary).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
            if let detail {
                Text(detail).font(.caption).foregroundStyle(BrandColors.dim)
            }
            Button(primary, action: onPrimary)
                .buttonStyle(.ds(.primary))
                .padding(.top, DSSpacing.s1)
            if let secondary, let onSecondary {
                Button(secondary, action: onSecondary)
                    .buttonStyle(.ds(.text))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}

struct TrainerStrengthSourcesCard: View {
    let rows: [TrainerStrengthSourceRow]
    var onPlan: (() -> Void)?

    var body: some View {
        DSLaneGroup(title: TrainerStrengthPageText.sourcesTitle) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index == 0, let onPlan {
                    Button(action: onPlan) { line(row, linked: true) }
                        .buttonStyle(.cardLink)
                } else {
                    line(row, linked: false)
                }
            }
        }
    }

    private func line(_ row: TrainerStrengthSourceRow, linked: Bool) -> some View {
        DSLane(title: row.title, detail: row.detail, value: row.value, color: BrandColors.dim, style: .text, showsChevron: linked)
    }
}
