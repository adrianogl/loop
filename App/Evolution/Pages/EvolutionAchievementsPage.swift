import Insights
import SwiftUI

struct EvolutionAchievementsPage: View {
    let board: PlanBadgeBoard?
    let history: HistoryBadgeBoard?
    let challenge: PhaseChallenge?
    let tally: PhaseChallengeTally

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var tab: AchievementsTab

    private typealias C = GamificationConstants
    private typealias T = GamificationText

    init(board: PlanBadgeBoard?, history: HistoryBadgeBoard?, challenge: PhaseChallenge?, tally: PhaseChallengeTally, tab: AchievementsTab? = nil) {
        self.board = board
        self.history = history
        self.challenge = challenge
        self.tally = tally
        _tab = State(initialValue: tab ?? (board == nil ? .history : .plan))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    Text(T.boardScore(plan: board, history: history?.board))
                        .font(BrandFonts.number(C.boardNumberSize))
                        .foregroundStyle(BrandColors.text)
                    headline
                }
                DSSegmentBar(options: tabs, selection: $tab)
                    .frame(maxWidth: C.achievementsTabWidth)
                    .padding(.top, DSSpacing.s4)
                switch tab {
                case .plan: planSections
                case .history: historySections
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

    private var tabs: [DSSegmentOption<AchievementsTab>] {
        let isLarge = typeSize.isAccessibilitySize
        return [
            DSSegmentOption(value: .plan, title: T.tabTitle(T.planTab, board: isLarge ? nil : board)),
            DSSegmentOption(value: .history, title: T.tabTitle(T.historyTab, board: isLarge ? nil : history?.board)),
        ]
    }

    @ViewBuilder
    private var headline: some View {
        if tab == .history {
            if let history { DSAnswerHeadline(primary: T.historySentence(history.board), secondary: T.historyNext(history.board), level: .subpage) }
        } else if let board {
            DSAnswerHeadline(primary: T.boardSentence(board), secondary: T.boardNext(board), level: .subpage)
        } else {
            DSAnswerHeadline(primary: T.emptyBoardTitle + ".", secondary: T.emptyBoardDetail, level: .subpage)
        }
    }

    @ViewBuilder
    private var planSections: some View {
        if let board {
            section(T.earnedSection, badges: board.earned, hint: board.earned.contains { $0.earned?.activityId != nil } ? T.earnedHint : nil)
            section(T.openSection, badges: board.open)
            section(T.closedSection, badges: board.closed, opacity: C.badgeClosedOpacity)
        }
    }

    @ViewBuilder
    private var historySections: some View {
        if let history {
            ForEach(HistoryBadgeBoard.kinds, id: \.self) { kind in
                section(T.historySection(kind), badges: history.badges(kind), hint: T.historyTotal(kind, history.totals))
            }
        }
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
