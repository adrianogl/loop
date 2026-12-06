import Foundation

enum NotificationPreferencesConstants {
    static let keyPrefix = "notice."
    static let planChangeEmailKey = "planChangeEmail"
    static let defaultEnabled = true
    static let eveMinutesKey = "eveNoticeMinutes"
    static let silenceEnabledKey = "nightSilenceEnabled"
    static let silenceStartKey = "nightSilenceStartMinutes"
    static let silenceEndKey = "nightSilenceEndMinutes"
    static let minutesPerHour = 60
    static let minutesPerDay = 24 * 60
    static let defaultEveMinutes = 20 * 60
    static let defaultSilence = NightSilence(enabled: true, start: 22 * 60, end: 6 * 60)
    static let silenceExempt: [NoticeKind] = [.workoutFinish, .strengthLive, .races, .longHeat, .watchPending]

    static let groups: [NoticeGroup: [NoticeKind]] = [
        .workoutDay: [.morning, .missingNight, .longHeat, .workoutFinish, .watchPending, .strengthLive],
        .plan: [.planSignals, .planChanges, .weekOnWatch, .claudeWorkouts, .mfitChange, .strengthPlanEnd, .strengthRecord, .planBadges, .races],
        .account: [.connection, .stravaRuns, .appVersion, .loopApp, .installExpiry],
    ]

    static let idPrefixes: [NoticeKind: [String]] = [
        .morning: [BackgroundConstants.notificationIdPrefix],
        .missingNight: [MissingNightNotifierConstants.idPrefix],
        .longHeat: [LongHeatNotifierConstants.idPrefix],
        .workoutFinish: [WorkoutNoticeConstants.idPrefix],
        .watchPending: [WatchPendingNotifierConstants.idPrefix],
        .strengthLive: [WatchLinkConstants.startedNotificationId],
        .planSignals: [TrainerSignalNotifierConstants.idPrefix],
        .planChanges: [TrainerChangeNotifierConstants.idPrefix],
        .weekOnWatch: [WeeklyPublishConstants.noticeIdPrefix],
        .claudeWorkouts: [ClaudeConstants.inboxNotificationId],
        .mfitChange: [MFITChangeNotifierConstants.idPrefix],
        .strengthPlanEnd: [StrengthPlanEndConstants.notificationId],
        .strengthRecord: [StrengthConstants.recordIdPrefix],
        .planBadges: [GamificationConstants.noticeIdPrefix],
        .races: [RaceNoticeConstants.eveIdPrefix, RaceNoticeConstants.morningIdPrefix],
        .connection: [ConnectionNotifierConstants.idPrefix],
        .stravaRuns: [StravaImportConstants.notificationPrefix],
        .appVersion: [AppUpdateConstants.notificationId, InstallNoticeConstants.notificationId],
        .loopApp: [LoopNoticeConstants.notificationId],
        .installExpiry: [InstallExpiryConstants.notificationPrefix],
    ]

    static var syncedKeys: [String] {
        NoticeKind.allCases.map(NotificationPreferences.key).filter { $0.hasPrefix(keyPrefix) } + [planChangeEmailKey, eveMinutesKey, silenceEnabledKey, silenceStartKey, silenceEndKey]
    }
}
