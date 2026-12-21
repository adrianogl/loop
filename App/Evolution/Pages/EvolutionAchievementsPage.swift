import Insights
import SwiftUI

struct EvolutionAchievementsPage: View {
    let board: PlanBadgeBoard?
    let challenge: PhaseChallenge?
    let tally: PhaseChallengeTally

    private typealias C = GamificationConstants
    private typealias T = GamificationText

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    Text(board.map(T.boardScore) ?? T.emptyBoardScore)
                        .font(BrandFonts.number(C.boardNumberSize))
                        .foregroundStyle(BrandColors.text)
                    if let board {
                        DSAnswerHeadline(primary: T.boardSentence(board), secondary: T.boardNext(board), size: DSAnswerHeadlineConstants.detailSize)
                    } else {
                        DSAnswerHeadline(primary: T.emptyBoardTitle + ".", secondary: T.emptyBoardDetail, size: DSAnswerHeadlineConstants.detailSize)
                    }
                }
                if let board {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: C.badgeSpacing), count: C.badgeColumns), spacing: C.badgeSpacing) {
                        ForEach(board.badges) { cell($0) }
                    }
                    .padding(.top, DSSpacing.s5)
                    if let next = board.next, next.progress != nil {
                        DSLaneGroup(title: T.nextLabel) {
                            DSLane(title: next.title, detail: T.nextDetail(next))
                        }
                    }
                }
                DSLaneGroup(title: T.challengeThisWeekTitle) {
                    if let challenge {
                        DSLane(title: T.challengeGoal(challenge), detail: T.compactLine(challenge))
                    } else {
                        DSLane(title: T.challengesNone, dimmed: true)
                    }
                    NavigationLink { ChallengesPage() } label: {
                        DSLaneLink(title: T.challengesAll, trailing: T.tally(tally))
                    }
                    .buttonStyle(.cardLink)
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
            .padding(.bottom, DSSpacing.s6)
        }
        .background(BrandBackground())
        .navigationTitle(T.achievementsTab)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func cell(_ badge: PlanBadge) -> some View {
        if let earned = badge.earned, let id = earned.activityId {
            NavigationLink {
                if badge.kind == .strength { StrengthActivityDetailView(activityId: id) } else { WorkoutDetailView(activityId: id) }
            } label: {
                label(badge)
            }
            .buttonStyle(.plain)
        } else {
            label(badge)
        }
    }

    private func label(_ badge: PlanBadge) -> some View {
        VStack(spacing: DSSpacing.s1) {
            BadgeIcon(kind: badge.kind, earned: badge.earned != nil)
            Text(badge.title)
                .font(.caption)
                .foregroundStyle(badge.earned != nil ? BrandColors.text : BrandColors.dim)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            Text(badge.earned.map { T.shortDate($0.day) } ?? T.missing)
                .font(.caption2)
                .foregroundStyle(BrandColors.dim)
        }
        .frame(maxWidth: .infinity, minHeight: DSButtonConstants.height)
        .accessibilityElement(children: .combine)
    }
}
