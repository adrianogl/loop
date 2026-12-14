import SwiftUI
import TrainingCore

struct TrainerAdjustProposalCard: View {
    let proposal: TrainerAdjustProposal
    let showsWatchNote: Bool
    var keptDays: Binding<Set<Day>>? = nil

    private typealias T = TrainerAdjustText
    private typealias C = TrainerAdjustConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(alignment: .firstTextBaseline) {
                DSCardLabel(T.proposal)
                Spacer(minLength: DSSpacing.s2)
                if let scope = proposal.scope {
                    Text(scope).font(.footnote).foregroundStyle(BrandColors.dim)
                }
            }
            Text(proposal.summary).font(.subheadline).foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
            if proposal.choosesDays, let keptDays {
                TrainerAdjustDayChoices(rows: proposal.rows, keptDays: keptDays)
            } else if !proposal.rows.isEmpty {
                VStack(spacing: 0) {
                    line(label: "", before: Text(T.before), after: Text(T.after), divider: false)
                        .font(.footnote)
                        .foregroundStyle(BrandColors.dim)
                    ForEach(proposal.rows) { row in
                        line(label: row.label, before: cell(row.before, accent: false), after: cell(row.after, accent: true), divider: true)
                    }
                }
                if proposal.hiddenRows > 0 {
                    Text(T.hiddenRows(proposal.hiddenRows)).font(.footnote).foregroundStyle(BrandColors.dim)
                }
            }
            if let warning = proposal.warning {
                DSNotice(tone: .attention, title: warning.title, text: warning.text)
            }
            if let note = proposal.note {
                Text(note).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
            if showsWatchNote {
                Text(T.watchNote).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
        .overlay(
            RoundedRectangle(cornerRadius: DSRadius.card, style: .continuous)
                .strokeBorder(BrandColors.accent.opacity(C.proposalBorderOpacity), lineWidth: 1)
        )
    }

    private func line<Before: View, After: View>(label: String, before: Before, after: After, divider: Bool) -> some View {
        VStack(spacing: 0) {
            if divider { Rectangle().fill(BrandColors.line).frame(height: 1) }
            HStack(alignment: .top, spacing: DSSpacing.s2) {
                Text(label).font(.footnote.weight(.bold)).foregroundStyle(BrandColors.text)
                    .frame(width: C.dayColumnWidth, alignment: .leading)
                before.frame(maxWidth: .infinity, alignment: .leading)
                after.frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, DSSpacing.s2)
        }
    }

    private func cell(_ cell: TrainerAdjustCell, accent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(cell.title).font(.footnote).foregroundStyle(accent ? BrandColors.accent : BrandColors.text)
            if !cell.detail.isEmpty {
                Text(cell.detail).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
