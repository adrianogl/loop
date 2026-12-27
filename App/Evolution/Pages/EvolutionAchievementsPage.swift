import Insights
import SwiftUI

struct EvolutionAchievementsPage: View {
    let board: PlanBadgeBoard?
    let challenge: PhaseChallenge?
    let tally: PhaseChallengeTally

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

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
                        DSAnswerHeadline(primary: T.boardSentence(board), secondary: T.boardNext(board), level: .subpage)
                    } else {
                        DSAnswerHeadline(primary: T.emptyBoardTitle + ".", secondary: T.emptyBoardDetail, level: .subpage)
                    }
                }
                if let board {
                    section(T.earnedSection, badges: board.earned, hint: board.earned.contains { $0.earned?.activityId != nil } ? T.earnedHint : nil)
                    section(T.openSection, badges: board.open)
                    section(T.closedSection, badges: board.closed, opacity: C.badgeClosedOpacity)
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
    private func section(_ title: String, badges: [PlanBadge], hint: String? = nil, opacity: Double = 1) -> some View {
        if !badges.isEmpty {
            VStack(alignment: .leading, spacing: DSSpacing.s4) {
                DSSectionHeader(title: title, trailing: hint)
                LazyVGrid(columns: columns, spacing: C.badgeRowSpacing) {
                    ForEach(badges) { badge in
                        BadgeWorkoutLink(badge: badge) { label(badge) }
                    }
                }
                .opacity(opacity)
            }
            .padding(.top, DSSpacing.s5)
            .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            .padding(.top, DSSpacing.s6)
        }
    }

    private var columns: [GridItem] {
        if sizeClass == .regular || typeSize.isAccessibilitySize {
            return [GridItem(.adaptive(minimum: C.badgeWideColumn), spacing: C.badgeSpacing, alignment: .top)]
        }
        return Array(repeating: GridItem(.flexible(), spacing: C.badgeSpacing, alignment: .top), count: C.badgeColumns)
    }

    private func label(_ badge: PlanBadge) -> some View {
        VStack(spacing: DSSpacing.s1) {
            BadgeIcon(badge: badge, width: C.badgePageWidth)
            Text(badge.title).font(.caption).foregroundStyle(BrandColors.text)
            Text(T.badgeStatus(badge)).font(.caption2).foregroundStyle(BrandColors.dim)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: DSButtonConstants.height, alignment: .top)
        .accessibilityElement(children: .combine)
        .accessibilityValue(badge.earned == nil ? "" : T.earnedValue)
    }
}
