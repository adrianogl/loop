import Foundation
import Insights
import TrainingCore

@MainActor struct GamificationNotifier {
    var scheduler: any NotificationScheduling = NoticeInboxScheduler.standard

    private typealias C = GamificationConstants

    func notify(_ badges: [PlanBadgeEarned], streak: Int, today: Day, defaults: UserDefaults) async {
        guard NotificationPreferences(defaults: defaults).isEnabled(.planBadges) else { return }
        for badge in badges where badge.day >= today.adding(days: -C.noticeRecentDays) {
            await scheduler.schedule(
                id: C.noticeIdPrefix + badge.block + C.idSeparator + badge.id,
                title: GamificationText.badgeNoticeTitle,
                text: GamificationText.badgeNotice(badge, streak: streak),
                link: C.noticeLink,
                at: nil
            )
        }
    }
}
