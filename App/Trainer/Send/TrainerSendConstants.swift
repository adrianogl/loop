import Foundation
import Insights

enum TrainerSendConstants {
    static let rowSpacing: CGFloat = 12
    static let secondsPerRep = 4
    static let scheduledHour = 6
    static let recordsKey = "trainerSendRecords"
    static let settingsKey = "trainerSendSettings"
    static let ledgerKey = "trainerSendLedger"
    static let ledgerBlobId = "trainer-send-ledger"
    static let ledgerSyncedStampKey = "trainerSendLedgerSyncedStamp"
    static let ledgerDocumentStampKey = "trainerSendLedgerDocumentStamp"
    static let ledgerKeepDays = 45
    static let stampStep: TimeInterval = 0.001
    static let readinessRank = 2
    static let externalRank = 1
    static let recentActivitySync: TimeInterval = 60 * 60
    static let orphanRetryDelay: TimeInterval = 30 * 60
    static let latestRunSearch = 40
    static let legacyNamePrefix = "trAIning · "
    static let legacyCleanupDays = 180
    static let windowDays = 7
    static let weekLastOffset = 6
    static let sundayISOWeekday = 7
    static let metersPerKilometer = 1_000.0
    static let lastFailureKey = "trainerSendLastFailure"
    static let perSideSuffix = " - cada lado"
    static let skippedKinds: Set<TrainerDayKind> = [.off, .race]
    static let exactJogVariants: Set<TrainerVariant> = [.racePaceLong, .marathonBlocksLong, .fartlek]
    static let runKeyPrefix = "run|"
    static let strengthKeyPrefix = "strength|"
    static let mfitKeyPrefix = "mfit|"
    static let mfitFallbackCategory = "TOTAL_BODY"
    static let mfitDaysWithoutEnd = 28
    static let countSize: CGFloat = 64
    static let filterOptions = TrainerSendFilter.allCases.map { DSSegmentOption(value: $0, title: TrainerSendText.filterName($0)) }
}
