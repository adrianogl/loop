import Insights
import SwiftUI

struct ChallengesPageContent: View {
    let subtitle: String?
    let challenge: PhaseChallenge?
    let weeks: [PhaseChallengeWeek]
    let tally: PhaseChallengeTally

    private typealias C = GamificationConstants
    private typealias T = GamificationText

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                section(T.challengesThisWeek)
                thisWeek
                section(T.challengesPrevious)
                previous
                section(T.challengesKinds)
                Text(T.challengesKindsIntro)
                    .font(.footnote)
                    .foregroundStyle(BrandColors.dim)
                    .padding(.bottom, DSSpacing.s3)
                kinds
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.bottom, 32)
        }
        .background(BrandBackground())
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            if let subtitle {
                Text(subtitle).font(.subheadline).foregroundStyle(BrandColors.dim)
            }
            Text(T.challengesTitle).font(.title2.bold()).foregroundStyle(BrandColors.text)
            DSStatGrid(items: [
                DSStatItem(value: "\(tally.done)", caption: T.doneCaption(tally.done)),
                DSStatItem(value: "\(tally.missed)", caption: T.missedCaption(tally.missed)),
                DSStatItem(value: "\(tally.streak)", caption: T.streakCaption(tally.streak)),
            ], columns: C.challengeStatColumns)
            .padding(.top, DSSpacing.s3)
        }
    }

    private func section(_ title: String) -> some View {
        DSSectionTitle(title)
            .padding(.top, DSSpacing.sectionTop)
            .padding(.bottom, DSSpacing.sectionBottom)
    }

    @ViewBuilder
    private var thisWeek: some View {
        if let challenge {
            NavigationLink {
                ChallengeDetailView(challenge: challenge)
            } label: {
                ChallengeCardContent(challenge: challenge, label: T.challengeLabel(challenge))
            }
            .buttonStyle(.cardLink)
        } else {
            Text(T.challengesNone)
                .font(.subheadline)
                .foregroundStyle(BrandColors.dim)
                .frame(maxWidth: .infinity, alignment: .leading)
                .brandCard()
        }
    }

    @ViewBuilder
    private var previous: some View {
        let closed = Array(PhaseChallengeHistory.closed(weeks).reversed())
        if closed.isEmpty {
            DSEmptyState(symbol: C.challengeEmptySymbol, title: T.challengesHistoryEmptyTitle, text: T.challengesHistoryEmpty)
                .brandCard()
        } else {
            VStack(spacing: 0) {
                ForEach(Array(closed.enumerated()), id: \.element.id) { offset, week in
                    if offset > 0 { Rectangle().fill(BrandColors.line).frame(height: 1) }
                    row(week)
                        .padding(.top, offset == 0 ? 0 : C.challengeRowPadding)
                        .padding(.bottom, offset == closed.count - 1 ? 0 : C.challengeRowPadding)
                }
            }
            .brandCard()
        }
    }

    private func row(_ week: PhaseChallengeWeek) -> some View {
        let color = week.isDone ? BrandColors.accent : BrandColors.attention
        let textColor = week.isDone ? BrandColors.accent : BrandColors.attentionText
        let fill = week.isDone ? BrandColors.accentFill : BrandColors.attention
        return NavigationLink {
            ChallengeDetailView(challenge: week.challenge, weekLabel: TrainerText.weekTitle(index: week.weekIndex, start: week.weekStart))
        } label: {
            HStack(spacing: DSSpacing.s3) {
                Image(systemName: week.isDone ? C.challengeDoneSymbol : C.challengeMissedSymbol)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(color)
                    .frame(width: C.challengeResultSize, height: C.challengeResultSize)
                    .background(fill.opacity(C.tickFillOpacity), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(T.challengeShortGoal(week)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                    Text(T.challengeWeekLine(week)).font(.caption).foregroundStyle(BrandColors.dim)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: DSSpacing.s2)
                Text(week.isDone ? T.challengeDone : T.challengeMissed).font(.caption.weight(.semibold)).foregroundStyle(textColor)
            }
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
    }

    private var kinds: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            ForEach(PhaseChallengeKind.allCases, id: \.self) { kind in
                HStack(alignment: .top, spacing: DSSpacing.s3) {
                    Image(systemName: C.challengeKindSymbols[kind] ?? C.challengeEmptySymbol)
                        .font(.body)
                        .foregroundStyle(BrandColors.neutralText)
                        .frame(width: C.challengeKindTileSize, height: C.challengeKindTileSize)
                        .background(BrandColors.iconTile, in: RoundedRectangle(cornerRadius: DSRadius.medium, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(T.challengeName(kind)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                        Text(T.challengeSummary(kind)).font(.footnote).foregroundStyle(BrandColors.dim)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}
