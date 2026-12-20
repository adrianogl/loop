import Foundation
import Insights

enum GamificationConstants {
    static let titleSize: CGFloat = 26
    static let ringTextSize: CGFloat = 18
    static let partValueSize: CGFloat = 17
    static let badgeSymbolSize: CGFloat = 15
    static let fallbackSymbol = "seal"
    static let fullScore = 100.0
    static let tickDoneMark = "✓\u{00A0}"
    static let tickFailedMark = "✕\u{00A0}"
    static let compactSeparator = " · "
    static let badgeSymbols: [PlanBadgeKind: String] = [
        .long: "figure.run", .threshold: "speedometer", .vo2max: "bolt.heart", .strength: "dumbbell",
        .lightWeek: "leaf", .goal: "flag.checkered", .record: "trophy",
    ]
    static let weeksDefaultsKey = "gamification.weeks"
    static let badgesDefaultsKey = "gamification.badges"
    static let challengesDefaultsKey = "gamification.challenges"
    static let analysesDefaultsKey = "gamification.analyses"
    static let ceilingsDefaultsKey = "gamification.ceilings"
    static let challengeWeeksDefaultsKey = "gamification.challengeWeeks"
    static let challengeDoneSymbol = "checkmark"
    static let challengeMissedSymbol = "xmark"
    static let challengeEmptySymbol = "flag"
    static let challengeKindSymbols: [PhaseChallengeKind: String] = [.easyHeartRate: "heart", .qualityOnTarget: "bolt", .longComplete: "flag"]
    static let challengeResultSize: CGFloat = 28
    static let challengeKindTileSize: CGFloat = 36
    static let challengeRowPadding: CGFloat = 12
    static let challengeStatColumns = 3
    static let challengeAllLinkBorderOpacity = 0.35
    static let noticeIdPrefix = "plan-badge-"
    static let noticeLink = "loop://evolucao"
    static let noticeRecentDays = 3
    static let idSeparator = "|"
    static let lapsShown = 8
    static let lapWidth: CGFloat = 26
    static let lapHeight: CGFloat = 18
    static let lapLine: CGFloat = 3
    static let lapSpacing: CGFloat = 5
    static let ringSize: CGFloat = 64
    static let ringLine: CGFloat = 7
    static let barsHeight: CGFloat = 44
    static let barSpacing: CGFloat = 5
    static let barRadius: CGFloat = 4
    static let barMinimumShare = 0.08
    static let tickHeight: CGFloat = 30
    static let tickSpacing: CGFloat = 6
    static let tickFillOpacity = 0.16
    static let badgeColumns = 3
    static let badgeSpacing: CGFloat = 10
    static let badgeIconSize: CGFloat = 64
    static let badgeAspect: CGFloat = 36.0 / 52.0
    static let badgeLine: CGFloat = 5
    static let badgeFillOpacity = 0.12
    static let progressHeight: CGFloat = 8
    static let partsColumns = 2
    static let partsSpacing: CGFloat = 8
    static let secondsPerHour = 3_600
    static let secondsPerMinute = 60
    static let volumeShare = 0.8
    static let strengthShare = 0.5
    static let greatScore = 85
    static let goodScore = 70
    static let fairScore = 50
}
