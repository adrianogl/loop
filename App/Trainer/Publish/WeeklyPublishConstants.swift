import Foundation

enum WeeklyPublishConstants {
    static let publishHour = 20
    static let saturdayOffset = 5
    static let sundayOffset = 6
    static let mondayOffset = 0
    static let daysPerWeek = 7
    static let publishedWeekKey = "weeklyPublishedWeek"
    static let pendingEmailKey = "weeklyPendingEmail"
    static let emailKey = "weeklyEmail"
    static let emailStampKey = "weeklyEmailUpdatedAt"
    static let emailSyncedKey = "weeklyEmailSyncedAt"
    static let emailPausedTokenKey = "weeklyEmailPausedToken"
    static let unauthorizedStatus = 401
    static let emailUnverifiedKey = "weeklyEmailUnverified"
    static let unverifiedReason = "unverified"
    static let disabledReason = "disabled"
    static let emailSentWeekKey = "weeklyEmailSentWeek"
    static let emailBlobId = "weeklyEmail"
    static let emailPath = "api/v1/weekly-email"
    static let emailVersion = 1
    static let appUrl = "training://treinos"
    static let noticeLink = "training://treinador"
    static let noticeIdPrefix = "weekly-publish-"
    static let metersPerKilometer = 1_000.0
    static let runLimit = 120
    static let analysisLimit = 4_000
    static let reasonLimit = 500
    static let tagLimit = 40
    static let tagsPerDay = 6
    static let droppedStatuses: Set<Int> = [400, 413, 422]
}
