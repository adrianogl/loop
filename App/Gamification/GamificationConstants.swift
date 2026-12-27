import Foundation
import Insights

enum GamificationConstants {
    static let titleSize: CGFloat = 26
    static let fallbackSymbol = "seal"
    static let tickDoneMark = "✓\u{00A0}"
    static let tickFailedMark = "✕\u{00A0}"
    static let compactSeparator = " · "
    static let badgeSymbols: [PlanBadgeKind: String] = [
        .long: "figure.run", .threshold: "speedometer", .vo2max: "bolt.heart", .strength: "dumbbell",
        .lightWeek: "leaf", .goal: "flag.checkered", .record: "trophy", .planStreak: "calendar", .weekScore: "star.fill",
        .planDone: "checkmark.seal", .totalDistance: "road.lanes", .runCount: "figure.run",
        .longRun: "point.bottomleft.forward.to.point.topright.scurvepath", .totalAscent: "mountain.2", .strengthCount: "dumbbell",
        .runWeeks: "calendar",
    ]
    static let weeksDefaultsKey = "gamification.weeks"
    static let badgesDefaultsKey = "gamification.badges"
    static let challengesDefaultsKey = "gamification.challenges"
    static let analysesDefaultsKey = "gamification.analyses"
    static let ceilingsDefaultsKey = "gamification.ceilings"
    static let challengeWeeksDefaultsKey = "gamification.challengeWeeks"
    static let scoreSize: CGFloat = 52
    static let scoreTotalSize: CGFloat = 30
    static let noticeIdPrefix = "plan-badge-"
    static let noticeLink = "loop://evolucao"
    static let noticeRecentDays = 3
    static let idSeparator = "|"
    static let ringLine: CGFloat = 7
    static let barsHeight: CGFloat = 44
    static let barSpacing: CGFloat = 5
    static let barRadius: CGFloat = 4
    static let badgeColumns = 3
    static let badgeWideColumn: CGFloat = 160
    static let badgeSpacing: CGFloat = 10
    static let badgeRowSpacing: CGFloat = 18
    static let badgePageWidth: CGFloat = 72
    static let badgeNextWidth: CGFloat = 84
    static let badgeSummaryWidth: CGFloat = 56
    static let badgeSymbolRatio = 0.26
    static let badgeClosedOpacity = 0.55
    static let summaryCardColumn: CGFloat = 230
    static let summaryEarnedColumn: CGFloat = 170
    static let summaryEarnedCount = 2
    static let fullWeekdayLimit = 2
    static let tickPadding: CGFloat = 9
    static let tickDoneOpacity = 0.24
    static let tickFailedOpacity = 0.14
    static let achievementsTabWidth: CGFloat = 460
    static let boardNumberSize: CGFloat = 52
    static let secondsPerHour = 3_600
    static let secondsPerMinute = 60
    static let volumeShare = 0.8
    static let strengthShare = 0.5
    static let greatScore = 85
    static let goodScore = 70
    static let fairScore = 50
}
