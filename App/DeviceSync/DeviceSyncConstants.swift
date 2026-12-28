import Foundation

enum DeviceSyncConstants {
    static let preferenceStateKey = "deviceSync.preferences"
    static let chatStateKey = "deviceSync.chats"
    static let strengthStateKey = "deviceSync.strength"
    static let strengthId = "strengthProgram"
    static let chatIndexName = WorkoutChatConstants.indexName
    static let chatFileExtension = "json"
    static let plistValueKey = "v"
    static let plistJoinedKey = "joined"
    static let workoutTag = "workout"
    static let raceTag = "race"
    static let evolutionTag = "evolution"
    static let plannedTag = "planned"
    static let trainerTag = "trainer"
    static let trackedKeys = [
        AppConstants.weeklyGoalDefaultsKey,
        WeekStartConstants.defaultsKey,
        StrengthConstants.weekdaysDefaultsKey,
        StrengthConstants.mfitPausesDefaultsKey,
        TrainerConstants.cycleSummariesDefaultsKey,
        TrainerMFITConstants.keptDefaultsKey,
        StravaConstants.ledgerDefaultsKey,
        TrainerConstants.seenVersionDefaultsKey,
        TrainerConstants.seenCycleEndDefaultsKey,
        BackgroundConstants.notifiedDayDefaultsKey,
        WorkoutNoticeConstants.notifiedKey,
        StrengthConstants.recordNotifiedKey,
        TrainerSignalNotifierConstants.notifiedDefaultsKey,
        RacePlanConstants.choiceDefaultsKey,
        BackgroundConstants.noticeEnabledDefaultsKey,
        BackgroundConstants.noticeMinimumMinutesDefaultsKey,
        WorkoutNoticeConstants.enabledKey,
        ShareStudioConstants.formatDefaultsKey,
        ShareStudioConstants.aspectDefaultsKey,
        ShareStudioConstants.coloringDefaultsKey,
        ShareStudioConstants.hidesEndsDefaultsKey,
        ShareConstants.templateDefaultsKey,
        ShareConstants.fieldsDefaultsKey,
        GarminZonesConstants.enabledDefaultsKey,
        TrainerSendConstants.settingsKey,
        WeeklyPublishConstants.publishedWeekKey,
        WeeklyPublishConstants.emailSentWeekKey,
        TrainerStrengthConstants.prefsKey,
        ClaudeConstants.storeKey,
        WeeklyPublishConstants.publishMinutesKey,
        WatchFaceConstants.layoutDefaultsKey,
        GamificationConstants.weeksDefaultsKey,
        GamificationConstants.badgesDefaultsKey,
        GamificationConstants.challengesDefaultsKey,
        GamificationConstants.analysesDefaultsKey,
        GamificationConstants.ceilingsDefaultsKey,
        GamificationConstants.challengeWeeksDefaultsKey,
        DetailedNarrativeConstants.enabledKey,
        DetailedNarrativeConstants.firstDayKey,
        GeminiConstants.creditKey,
        GelPreferenceConstants.gramsDefaultsKey,
    ] + NotificationPreferencesConstants.syncedKeys
    static let unionKeys: Set<String> = [
        WorkoutNoticeConstants.notifiedKey,
        StrengthConstants.recordNotifiedKey,
        TrainerSignalNotifierConstants.notifiedDefaultsKey,
        GamificationConstants.weeksDefaultsKey,
        GamificationConstants.badgesDefaultsKey,
        GamificationConstants.challengesDefaultsKey,
        GamificationConstants.analysesDefaultsKey,
        GamificationConstants.ceilingsDefaultsKey,
        GamificationConstants.challengeWeeksDefaultsKey,
    ]
    static let earliestKeys: Set<String> = [DetailedNarrativeConstants.firstDayKey]
    static let latestKeys: Set<String> = [WeeklyPublishConstants.publishedWeekKey, WeeklyPublishConstants.emailSentWeekKey]
    static let baselineKeys: Set<String> = [TrainerStrengthConstants.prefsKey, ClaudeConstants.storeKey]
    static let stampStep: TimeInterval = 0.001
    static let phoneBaseline = Date(timeIntervalSince1970: 2)
    static let otherBaseline = Date(timeIntervalSince1970: 1)
    static let watchTokenId = "watchToken"
    static let mfitTokenId = "mfitToken"
    static let garminKeyId = "garminApiKey"
    static let geminiKeyId = "geminiApiKey"
    static let credentialStatePrefix = "deviceSync.credential."
    static let credentialHistoryPrefix = "deviceSync.credentialHistory."
    static let credentialClosedPrefix = "deviceSync.credentialClosed."
    static let trackedPrefixes = [CoursePointsConstants.defaultsPrefix, GeminiConstants.ledgerPrefix]
}
