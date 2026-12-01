import Foundation

enum NotificationPreferencesConstants {
    static let keyPrefix = "notice."
    static let planChangeEmailKey = "planChangeEmail"
    static let defaultEnabled = true

    static let groups: [NoticeGroup: [NoticeKind]] = [
        .workoutDay: [.morning, .missingNight, .longHeat, .workoutFinish, .watchPending, .strengthLive],
        .plan: [.planSignals, .planChanges, .weekOnWatch, .claudeWorkouts, .mfitChange, .strengthPlanEnd, .strengthRecord, .races],
        .account: [.connection, .stravaRuns, .appVersion, .installExpiry],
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
        .races: [RaceNoticeConstants.eveIdPrefix, RaceNoticeConstants.morningIdPrefix],
        .connection: [ConnectionNotifierConstants.idPrefix],
        .stravaRuns: [StravaImportConstants.notificationPrefix],
        .appVersion: [AppUpdateConstants.notificationId, InstallNoticeConstants.notificationId],
        .installExpiry: [InstallExpiryConstants.notificationPrefix],
    ]

    static var syncedKeys: [String] {
        NoticeKind.allCases.map(NotificationPreferences.key).filter { $0.hasPrefix(keyPrefix) } + [planChangeEmailKey]
    }
}
