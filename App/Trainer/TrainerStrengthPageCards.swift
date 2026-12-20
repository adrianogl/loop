import SwiftUI

struct TrainerStrengthWeekCard: View {
    let rows: [TrainerStrengthWeekRow]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if rows.isEmpty {
                Text(TrainerStrengthText.weekEmpty).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { Divider().overlay(BrandColors.line) }
                if let route = row.route {
                    NavigationLink(value: route) { line(row, linked: true) }
                        .buttonStyle(.cardLink)
                } else {
                    line(row, linked: false)
                }
            }
        }
        .brandCard()
    }

    private func line(_ row: TrainerStrengthWeekRow, linked: Bool) -> some View {
        HStack(spacing: DSSpacing.s2) {
            Text(row.weekday)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(BrandColors.text)
                .frame(width: TrainerConstants.dayDateWidth, alignment: .leading)
            Text(row.title)
                .font(.subheadline)
                .foregroundStyle(BrandColors.text)
                .lineLimit(1)
            Spacer(minLength: DSSpacing.s2)
            DSChip(text: row.origin)
            if linked { CardLinkChevron() }
        }
        .padding(.vertical, DSSpacing.s1)
        .frame(minHeight: TrainerStrengthConstants.weekRowHeight)
        .contentShape(Rectangle())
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
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                if index > 0 { Divider().overlay(BrandColors.line) }
                if index == 0, let onPlan {
                    Button(action: onPlan) { line(row, linked: true) }
                        .buttonStyle(.cardLink)
                } else {
                    line(row, linked: false)
                }
            }
        }
        .brandCard()
    }

    private func line(_ row: TrainerStrengthSourceRow, linked: Bool) -> some View {
        HStack(spacing: DSSpacing.s2) {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title).font(.subheadline).foregroundStyle(BrandColors.text)
                if let detail = row.detail {
                    Text(detail).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: DSSpacing.s2)
            Text(row.value).font(.footnote).foregroundStyle(BrandColors.dim).lineLimit(1).layoutPriority(1)
            if linked { CardLinkChevron() }
        }
        .padding(.vertical, DSSpacing.s1)
        .frame(minHeight: TrainerStrengthConstants.weekRowHeight)
        .contentShape(Rectangle())
    }
}
