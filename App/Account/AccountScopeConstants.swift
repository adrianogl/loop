import Foundation

enum AccountScopeConstants {
    static let accountsFolderName = "Accounts"
    static let suitePrefix = "dev.aglv.loop.account."
    static let testHostId = "test-host"
    static let signedOutId = "signed-out"
    static let idByteCount = 16
    static let keychainSeparator = "."
    static let migratedOwnerDefaultsKey = "accountScope.legacyOwner"

    static let keychainAccounts = [
        AppConstants.keychainAccount,
        AppConstants.remoteSyncKeychainAccount,
        AppConstants.watchTokenKeychainAccount,
        AppConstants.garminSessionKeychainAccount,
        AppConstants.mfitTokenKeychainAccount,
        GeminiConstants.keychainAccount,
    ]

    static var legacySupportItems: [String] {
        let store = AppConstants.storeFileName
        let base = (store as NSString).deletingPathExtension
        return [
            store, store + "-shm", store + "-wal", "." + base + "_SUPPORT",
            TrainerConstants.storeFileName,
            WorkoutChatConstants.folderName,
            WorkoutChatConstants.raceFolderName,
            WorkoutChatConstants.evolutionFolderName,
            WorkoutChatConstants.plannedFolderName,
            TrainerChatConstants.folderName,
        ]
    }

    static let legacyCacheItems = [ScreenSnapshotConstants.directoryName]

    static let scopedDefaultsKeys: Set<String> = [
        AppConstants.weeklyGoalDefaultsKey,
        WeekStartConstants.defaultsKey,
        WeekStartConstants.garminSeenDefaultsKey,
        WeekStartConstants.garminFailedDefaultsKey,
        WeeklyPublishConstants.publishMinutesKey,
        WatchFaceConstants.layoutDefaultsKey,
        NotificationPreferencesConstants.eveMinutesKey,
        NotificationPreferencesConstants.silenceEnabledKey,
        NotificationPreferencesConstants.silenceStartKey,
        NotificationPreferencesConstants.silenceEndKey,
        AppConstants.plannedWeeksDefaultsKey,
        AppConstants.garminReadinessDefaultsKey,
        AppConstants.readinessPreviewDefaultsKey,
        AppConstants.watchReadinessDefaultsKey,
        BackgroundConstants.noticeEnabledDefaultsKey,
        BackgroundConstants.noticeMinimumMinutesDefaultsKey,
        BackgroundConstants.notifiedDayDefaultsKey,
        BackgroundConstants.readyDayDefaultsKey,
        BackgroundConstants.readyAtDefaultsKey,
        BackgroundConstants.lastAppOpenDefaultsKey,
        WorkoutNoticeConstants.enabledKey,
        WorkoutNoticeConstants.enabledAtKey,
        WorkoutNoticeConstants.notifiedKey,
        WorkoutNoticeConstants.pendingKey,
        StravaConstants.ledgerDefaultsKey,
        TrainerConstants.seenVersionDefaultsKey,
        TrainerConstants.strengthMigratedDefaultsKey,
        TrainerConstants.syncUpdatedAtDefaultsKey,
        TrainerConstants.syncDeletedDefaultsKey,
        TrainerConstants.syncNeedsPushDefaultsKey,
        ShareStudioConstants.formatDefaultsKey,
        ShareStudioConstants.aspectDefaultsKey,
        ShareStudioConstants.coloringDefaultsKey,
        ShareStudioConstants.hidesEndsDefaultsKey,
        ShareConstants.templateDefaultsKey,
        ShareConstants.fieldsDefaultsKey,
    ]

    static let scopedDefaultsPrefixes = [
        GeneratedTextConstants.keyPrefix,
        CoursePointsConstants.defaultsPrefix,
        "remoteSync.",
    ]
}
