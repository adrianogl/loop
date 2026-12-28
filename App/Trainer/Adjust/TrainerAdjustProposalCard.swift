import SwiftUI
import LoopCore

struct TrainerAdjustProposalCard: View {
    @Environment(AppModel.self) private var app: AppModel?
    let proposal: TrainerAdjustProposal
    let showsWatchNote: Bool
    var keptDays: Binding<Set<Day>>? = nil

    private typealias T = TrainerAdjustText

    private var endWeekNote: String {
        guard let app else { return TrainerEndWeekText.watchNote }
        return TrainerEndWeekText.sendNote(
            sendsHere: app.trainer.garminSends.sendsFromThisDevice, hasGarmin: app.watchKind == .appleWatch || app.garminAccount.isSignedIn
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(alignment: .firstTextBaseline) {
                Text(T.proposal).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Spacer(minLength: DSSpacing.s2)
                if let hint = proposal.choosesDays && keptDays != nil ? T.chooseHint : proposal.scope {
                    Text(hint).font(.caption).foregroundStyle(BrandColors.dim)
                }
            }
            if proposal.choosesDays, let keptDays {
                TrainerAdjustDayChoices(rows: proposal.rows, keptDays: keptDays)
            } else if !proposal.rows.isEmpty {
                VStack(spacing: 0) {
                    ForEach(proposal.rows) { row in
                        VStack(alignment: .leading, spacing: DSSpacing.s1) {
                            TrainerAdjustChangeLine(row: row)
                            if !row.after.detail.isEmpty {
                                Text(row.after.detail).font(.caption).foregroundStyle(BrandColors.dim)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, DSSpacing.s3)
                        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
                    }
                }
                if proposal.hiddenRows > 0 {
                    Text(T.hiddenRows(proposal.hiddenRows)).font(.footnote).foregroundStyle(BrandColors.dim)
                }
            }
            if let warning = proposal.warning {
                (Text(T.warningMark + warning.title).fontWeight(.semibold) + Text(warning.text.isEmpty ? "" : " " + warning.text))
                    .font(.footnote)
                    .foregroundStyle(BrandColors.attentionText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let note = proposal.note {
                Text(note).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
            if showsWatchNote {
                Text(proposal.action.endsWeek ? endWeekNote : T.watchNote).font(.caption).foregroundStyle(BrandColors.dim)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}
