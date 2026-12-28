import Foundation
import LoopCore

struct TrainerQualityBlock: Equatable {
    var repeats: Int
    var meters: Double
}

struct TrainerQualitySession: Equatable {
    var kind: TrainerDayKind
    var method: TrainerMethod
    var blocks: [TrainerQualityBlock]
    var closing: Bool
    var variant: TrainerVariant? = nil
    var turnAfterRep: Int? = nil
    var tailMeters = 0.0
    var warmupExtraMeters = 0.0
}

struct TrainerSkeletonContext {
    var total: Int
    var taperWeeks: Int
    var openEnded: Bool
    var longCap: Double
    var longCapByVolume: ((Double) -> Double)? = nil
    var peakVolume: Double
    var lightWeeks: [Day] = []
    var earlyLightWeeks: [Day: TrainerLightKind] = [:]
    var calmWeeks: [Day] = []
    var generalWeeks = 0
    var outAndBack = false
    var hills = true
    var firstDay: Day?
    var earlierMeters = 0.0

    func longCap(at volume: Double) -> Double {
        longCapByVolume.map { max(longCap, $0(volume)) } ?? longCap
    }
}

struct TrainerSkeletonState {
    var volume: Double
    var long: Double
    var stage: Int
    var weeksAtStage: Int
    var started: Bool
    var returning = false
    var lastRecovery: Int?
    var taperVolume: Double?
}

struct TrainerSkeletonAdjustment {
    var holdProgression = false
    var longCap: Double?
    var fatigueWeeks: [Day: Double] = [:]
    var heldLongs: [Day: Double] = [:]
}

enum TrainerWeekHold: Equatable {
    case days
    case goal
}

struct TrainerBuildProgress {
    var plan: TrainerPlan
    var changesStart: Bool
    var requests: [TrainerRequest] = []
    var adjustment = TrainerSkeletonAdjustment()
    var longCaps: [Day: Double] = [:]
}

struct TrainerQualityMiss: Equatable {
    var kind: TrainerDayKind
    var day: Day
    var onTarget: Int
    var total: Int
    var name: TrainerWorkoutName?
    var earlier: TrainerWorkoutName?

    static func == (lhs: TrainerQualityMiss, rhs: TrainerQualityMiss) -> Bool {
        lhs.kind == rhs.kind && lhs.day == rhs.day && lhs.onTarget == rhs.onTarget && lhs.total == rhs.total
    }
}

struct TrainerQualityRaise: Equatable {
    var kind: TrainerDayKind
    var first: Day
    var second: Day
    var firstName: TrainerWorkoutName?
    var secondName: TrainerWorkoutName?

    static func == (lhs: TrainerQualityRaise, rhs: TrainerQualityRaise) -> Bool {
        lhs.kind == rhs.kind && lhs.first == rhs.first && lhs.second == rhs.second
    }
}

enum TrainerMissConfirmation: Equatable {
    case repeated
    case signals([TrainerSignal])
}

struct TrainerFindings {
    var longPlanned: Double?
    var longDone: Double?
    var longDay: Day?
    var longFailed = false
    var longReduced = false
    var longPaused = false
    var longFaded = false
    var longSkipped = false
    var skipResolved: Day?
    var misses: [TrainerQualityMiss] = []
    var fatigue = false
    var signals: [TrainerSignal] = []
}

enum TrainerSignalDecision: Equatable {
    case early(TrainerLightKind)
    case calm
}

struct TrainerChangeReasons {
    var override: String?
    var long: String?
    var volume: String?
    var quality: [TrainerDayKind: String] = [:]
    var requests: [ClosedRange<Day>] = []
}

struct TrainerEasyShare {
    var meters: Double
    var optional: Double
    var base: Double
    var fromHistory: Bool
    var first: Double? = nil
    var firstDay: Int? = nil
    var mediumLong: Double? = nil
    var mediumLongDay: Int? = nil
    var fartlek = false
}

enum TrainerVo2Format: Equatable {
    case hills
    case oneKm
    case eightHundred
    case longReps
    case shortReps
    case pyramid
}

enum TrainerThresholdFormat: Equatable {
    case ladder
    case continuous
    case progressive
}

enum TrainerLongStimulus: Equatable {
    case progressive
    case fastFinish
    case marathonBlocks
    case racePace
}

enum TrainerLongRole: Equatable {
    case plain
    case longest
    case stimulus(TrainerLongStimulus)
}

struct TrainerStrengthKind {
    var group: TrainerStrengthGroup
    var load: TrainerStrengthLoad
    var matched: Bool
}

struct TrainerGoalPaceNote {
    var pace: Double
    var goal: Double?
    var threshold: Double
    var previousClosed: Bool?
    var grows = true
    var shortfall: String?
}

struct TrainerLongEvidence: Equatable {
    var count: Int
    var km: Int
}

struct TrainerLongPlan: Equatable {
    var mode: TrainerLongMode = .continuous
    var evidence: TrainerLongEvidence?
    var stage = 1
    var streak = 0
    var misses = 0
    var finish = TrainerLongFinish.progressive
    var finishMisses = 0
    var pendingFrom: Day?
}

struct TrainerLongMiss: Equatable {
    var short: Bool
    var paused: Bool
    var fadeKm: Int?

    var closed: Bool { !short && !paused && fadeKm == nil }
}

struct TrainerLongOutcome {
    var long: TrainerLongPlan
    var sentences: [String] = []
    var changes: [TrainerChange] = []
}
