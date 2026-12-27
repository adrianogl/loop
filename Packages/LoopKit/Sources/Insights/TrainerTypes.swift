import Foundation
import LoopCore
import WorkoutAnalysis

public enum TrainerDayKind: String, Codable, Sendable, CaseIterable {
    case easy
    case threshold
    case vo2max
    case optionalEasy
    case long
    case off
    case race
}

public enum TrainerPhase: String, Codable, Sendable, CaseIterable {
    case general
    case base
    case build
    case specific
    case taper

    public init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        self = TrainerPhase(rawValue: value) ?? .base
    }
}

public enum TrainerStepKind: String, Codable, Sendable {
    case warmup
    case work
    case recovery
    case cooldown
    case steady
}

public enum TrainerMethod: String, Codable, Sendable, CaseIterable {
    case cruiseIntervals
    case tempo
    case intervals
    case repetition
    case racePace
    case goalPace
    case strides

    public var title: String { TrainerEngineText.methodTitle(self) }
    public var source: String { TrainerEngineText.methodSource(self) }
    public var label: String { TrainerEngineText.methodLabel(self) }
}

public enum TrainerVariant: String, Codable, Sendable, CaseIterable {
    case strides
    case mediumLong
    case fartlek
    case hills
    case continuousTempo
    case progressiveThreshold
    case progressiveLong
    case fastFinish
    case racePaceLong
    case marathonBlocksLong
    case shortReps
    case referencePace
    case hillSprints
}

public enum TrainerLongMode: String, Codable, Sendable, CaseIterable {
    case continuous
    case blocks
}

public struct TrainerLongSuggestion: Sendable, Equatable {
    public var flagged: Int
    public var total: Int

    public init(flagged: Int, total: Int) {
        self.flagged = flagged
        self.total = total
    }
}

public struct TrainerStep: Codable, Sendable, Equatable {
    public var kind: TrainerStepKind
    public var repeats: Int
    public var meters: Double
    public var restSeconds: Double?
    public var paceLow: Double?
    public var paceHigh: Double?
    public var method: TrainerMethod?
    public var turnsAfter: Bool?
    public var zone: Int?
    public var course: TrainerStepCourse?

    public init(kind: TrainerStepKind, repeats: Int = 1, meters: Double, restSeconds: Double? = nil, paceLow: Double? = nil, paceHigh: Double? = nil, method: TrainerMethod? = nil, turnsAfter: Bool? = nil, zone: Int? = nil, course: TrainerStepCourse? = nil) {
        self.kind = kind
        self.repeats = repeats
        self.meters = meters
        self.restSeconds = restSeconds
        self.paceLow = paceLow
        self.paceHigh = paceHigh
        self.method = method
        self.turnsAfter = turnsAfter
        self.zone = zone
        self.course = course
    }

    public var isMainWork: Bool { kind == .work && method != .repetition && method != .strides }

    public var isStrides: Bool { method == .strides }

    public var isMovingPause: Bool { kind == .recovery && (restSeconds ?? 0) > 0 && (method == .strides || method == .repetition) }
}

public struct TrainerWorkout: Codable, Sendable, Equatable, Identifiable {
    public var day: Day
    public var kind: TrainerDayKind
    public var title: String
    public var totalMeters: Double
    public var steps: [TrainerStep]
    public var paceLow: Double?
    public var paceHigh: Double?
    public var note: String?
    public var rationale: String
    public var method: TrainerMethod?
    public var edited: Bool
    public var variant: TrainerVariant?
    public var context: String?

    public var id: String { day.iso }

    public init(day: Day, kind: TrainerDayKind, title: String, totalMeters: Double, steps: [TrainerStep], paceLow: Double? = nil, paceHigh: Double? = nil, note: String? = nil, rationale: String, method: TrainerMethod? = nil, edited: Bool = false, variant: TrainerVariant? = nil, context: String? = nil) {
        self.day = day
        self.kind = kind
        self.title = title
        self.totalMeters = totalMeters
        self.steps = steps
        self.paceLow = paceLow
        self.paceHigh = paceHigh
        self.note = note
        self.rationale = rationale
        self.method = method
        self.edited = edited
        self.variant = variant
        self.context = context
    }

    private enum CodingKeys: String, CodingKey {
        case day, kind, title, totalMeters, steps, paceLow, paceHigh, note, rationale, method, edited, variant, context
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            day: try container.decode(Day.self, forKey: .day),
            kind: try container.decode(TrainerDayKind.self, forKey: .kind),
            title: try container.decode(String.self, forKey: .title),
            totalMeters: try container.decode(Double.self, forKey: .totalMeters),
            steps: try container.decode([TrainerStep].self, forKey: .steps),
            paceLow: try container.decodeIfPresent(Double.self, forKey: .paceLow),
            paceHigh: try container.decodeIfPresent(Double.self, forKey: .paceHigh),
            note: try container.decodeIfPresent(String.self, forKey: .note),
            rationale: try container.decode(String.self, forKey: .rationale),
            method: try container.decodeIfPresent(TrainerMethod.self, forKey: .method),
            edited: try container.decodeIfPresent(Bool.self, forKey: .edited) ?? false,
            variant: (try? container.decodeIfPresent(String.self, forKey: .variant)).flatMap(TrainerVariant.init(rawValue:)),
            context: try container.decodeIfPresent(String.self, forKey: .context)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(day, forKey: .day)
        try container.encode(kind, forKey: .kind)
        try container.encode(title, forKey: .title)
        try container.encode(totalMeters, forKey: .totalMeters)
        try container.encode(steps, forKey: .steps)
        try container.encodeIfPresent(paceLow, forKey: .paceLow)
        try container.encodeIfPresent(paceHigh, forKey: .paceHigh)
        try container.encodeIfPresent(note, forKey: .note)
        try container.encode(rationale, forKey: .rationale)
        try container.encodeIfPresent(method, forKey: .method)
        if edited { try container.encode(edited, forKey: .edited) }
        try container.encodeIfPresent(variant, forKey: .variant)
        try container.encodeIfPresent(context, forKey: .context)
    }
}

public struct TrainerWeek: Codable, Sendable, Equatable, Identifiable {
    public var index: Int
    public var start: Day
    public var phase: TrainerPhase
    public var isRecovery: Bool
    public var plannedMeters: Double
    public var targetMeters: Double
    public var longMeters: Double
    public var thresholdFocus: String
    public var vo2Focus: String
    public var baseLongMeters: Double?
    public var calm: Bool
    public var lightKind: TrainerLightKind?
    public var baseMeters: Double?
    public var outAndBack: Bool
    public var cycle: TrainerWeekCycle?
    public var closedNumber: Int?
    public var hills: Bool
    public var easyOnly: Bool
    public var firstDay: Day?
    public var earlierMeters: Double?
    public var returning = false

    public var id: Int { index }

    public var number: Int? { closedNumber ?? (index > 0 ? index : nil) }

    public init(index: Int, start: Day, phase: TrainerPhase, isRecovery: Bool, plannedMeters: Double, targetMeters: Double? = nil, longMeters: Double, thresholdFocus: String, vo2Focus: String, baseLongMeters: Double? = nil, calm: Bool = false, lightKind: TrainerLightKind? = nil, baseMeters: Double? = nil, outAndBack: Bool = false, cycle: TrainerWeekCycle? = nil, closedNumber: Int? = nil, hills: Bool = true, easyOnly: Bool = false, firstDay: Day? = nil, earlierMeters: Double? = nil) {
        self.index = index
        self.start = start
        self.phase = phase
        self.isRecovery = isRecovery
        self.plannedMeters = plannedMeters
        self.targetMeters = targetMeters ?? plannedMeters
        self.longMeters = longMeters
        self.thresholdFocus = thresholdFocus
        self.vo2Focus = vo2Focus
        self.baseLongMeters = baseLongMeters
        self.calm = calm
        self.lightKind = lightKind
        self.baseMeters = baseMeters
        self.outAndBack = outAndBack
        self.cycle = cycle
        self.closedNumber = closedNumber
        self.hills = hills
        self.easyOnly = easyOnly
        self.firstDay = firstDay
        self.earlierMeters = earlierMeters
    }

    private enum CodingKeys: String, CodingKey {
        case index, start, phase, isRecovery, plannedMeters, targetMeters, longMeters, thresholdFocus, vo2Focus, baseLongMeters, calm, lightKind, baseMeters
        case outAndBack, cycle, closedNumber, hills, easyOnly, firstDay, earlierMeters, returning
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let planned = try container.decode(Double.self, forKey: .plannedMeters)
        self.init(
            index: try container.decode(Int.self, forKey: .index),
            start: try container.decode(Day.self, forKey: .start),
            phase: try container.decode(TrainerPhase.self, forKey: .phase),
            isRecovery: try container.decode(Bool.self, forKey: .isRecovery),
            plannedMeters: planned,
            targetMeters: try container.decodeIfPresent(Double.self, forKey: .targetMeters),
            longMeters: try container.decode(Double.self, forKey: .longMeters),
            thresholdFocus: try container.decode(String.self, forKey: .thresholdFocus),
            vo2Focus: try container.decode(String.self, forKey: .vo2Focus),
            baseLongMeters: try container.decodeIfPresent(Double.self, forKey: .baseLongMeters),
            calm: try container.decodeIfPresent(Bool.self, forKey: .calm) ?? false,
            lightKind: try container.decodeIfPresent(TrainerLightKind.self, forKey: .lightKind),
            baseMeters: try container.decodeIfPresent(Double.self, forKey: .baseMeters),
            outAndBack: try container.decodeIfPresent(Bool.self, forKey: .outAndBack) ?? false,
            cycle: try container.decodeIfPresent(TrainerWeekCycle.self, forKey: .cycle),
            closedNumber: try container.decodeIfPresent(Int.self, forKey: .closedNumber),
            hills: try container.decodeIfPresent(Bool.self, forKey: .hills) ?? true,
            easyOnly: try container.decodeIfPresent(Bool.self, forKey: .easyOnly) ?? false,
            firstDay: try container.decodeIfPresent(Day.self, forKey: .firstDay),
            earlierMeters: try container.decodeIfPresent(Double.self, forKey: .earlierMeters)
        )
        returning = try container.decodeIfPresent(Bool.self, forKey: .returning) ?? false
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(index, forKey: .index)
        try container.encode(start, forKey: .start)
        try container.encode(phase, forKey: .phase)
        try container.encode(isRecovery, forKey: .isRecovery)
        try container.encode(plannedMeters, forKey: .plannedMeters)
        try container.encode(targetMeters, forKey: .targetMeters)
        try container.encode(longMeters, forKey: .longMeters)
        try container.encode(thresholdFocus, forKey: .thresholdFocus)
        try container.encode(vo2Focus, forKey: .vo2Focus)
        try container.encodeIfPresent(baseLongMeters, forKey: .baseLongMeters)
        if calm { try container.encode(calm, forKey: .calm) }
        if outAndBack { try container.encode(outAndBack, forKey: .outAndBack) }
        try container.encodeIfPresent(lightKind, forKey: .lightKind)
        try container.encodeIfPresent(baseMeters, forKey: .baseMeters)
        try container.encodeIfPresent(cycle, forKey: .cycle)
        try container.encodeIfPresent(closedNumber, forKey: .closedNumber)
        if !hills { try container.encode(hills, forKey: .hills) }
        if easyOnly { try container.encode(easyOnly, forKey: .easyOnly) }
        try container.encodeIfPresent(firstDay, forKey: .firstDay)
        try container.encodeIfPresent(earlierMeters, forKey: .earlierMeters)
        if returning { try container.encode(true, forKey: .returning) }
    }
}

public enum TrainerStrengthGroup: String, Codable, Sendable, CaseIterable {
    case upper
    case lower
    case fullBody
    case core
    case mobility

    public init(from decoder: any Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: value) ?? .core
    }
}

public enum TrainerStrengthLoad: String, Codable, Sendable, CaseIterable {
    case light
    case heavy
}

public struct TrainerStrengthSession: Codable, Sendable, Equatable, Identifiable {
    public static let defaultMinutes = 45

    public var id: UUID
    public var weekday: Int
    public var group: TrainerStrengthGroup
    public var legLoad: TrainerStrengthLoad
    public var name: String
    public var source: TrainerStrengthSource
    public var intensity: TrainerStrengthIntensity
    public var minutes: Int
    public var place: StrengthPlace

    public init(
        id: UUID = UUID(), weekday: Int, group: TrainerStrengthGroup, legLoad: TrainerStrengthLoad, name: String,
        source: TrainerStrengthSource = .trainer, intensity: TrainerStrengthIntensity = .moderate,
        minutes: Int = TrainerStrengthSession.defaultMinutes, place: StrengthPlace = .gym
    ) {
        self.id = id
        self.weekday = weekday
        self.group = group
        self.legLoad = legLoad
        self.name = name
        self.source = source
        self.intensity = intensity
        self.minutes = minutes
        self.place = place
    }

    enum CodingKeys: String, CodingKey {
        case id, weekday, group, legLoad, name, source, intensity, minutes, place
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        weekday = try container.decode(Int.self, forKey: .weekday)
        group = try container.decode(TrainerStrengthGroup.self, forKey: .group)
        legLoad = try container.decode(TrainerStrengthLoad.self, forKey: .legLoad)
        name = try container.decode(String.self, forKey: .name)
        source = try container.decodeIfPresent(TrainerStrengthSource.self, forKey: .source)
            ?? (id.uuidString.hasPrefix(StrengthSessionConstants.mfitIdPrefix) ? .mfit : .trainer)
        intensity = try container.decodeIfPresent(TrainerStrengthIntensity.self, forKey: .intensity) ?? .moderate
        minutes = try container.decodeIfPresent(Int.self, forKey: .minutes) ?? Self.defaultMinutes
        place = try container.decodeIfPresent(StrengthPlace.self, forKey: .place) ?? .gym
    }
}

public struct TrainerDayPreference: Codable, Sendable, Equatable, Hashable {
    public var runs: Int
    public var optional: Bool
    public var offDays: Set<Int>
    public var longDay: Int

    public static let standard = TrainerDayPreference(runs: 6, optional: true, offDays: [7], longDay: 6)
    public static let runsRange = 3...7

    public init(runs: Int, optional: Bool, offDays: Set<Int>, longDay: Int) {
        self.runs = runs
        self.optional = optional
        self.offDays = offDays
        self.longDay = longDay
    }

    public init(structure: [Int: TrainerDayKind]) {
        let kinds = (1...7).map { structure[$0] ?? .off }
        let runs = kinds.filter { $0 != .off }.count
        self.init(
            runs: min(max(runs, Self.runsRange.lowerBound), Self.runsRange.upperBound),
            optional: kinds.contains(.optionalEasy),
            offDays: Set((1...7).filter { (structure[$0] ?? .off) == .off }),
            longDay: (1...7).first { structure[$0] == .long } ?? Self.standard.longDay
        )
    }

    private enum CodingKeys: String, CodingKey {
        case runs, optional, offDays, longDay
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let standard = Self.standard
        self.init(
            runs: try container.decodeIfPresent(Int.self, forKey: .runs) ?? standard.runs,
            optional: try container.decodeIfPresent(Bool.self, forKey: .optional) ?? standard.optional,
            offDays: try container.decodeIfPresent(Set<Int>.self, forKey: .offDays) ?? standard.offDays,
            longDay: try container.decodeIfPresent(Int.self, forKey: .longDay) ?? standard.longDay
        )
    }
}

public struct TrainerDayWarning: Sendable, Equatable, Hashable {
    public var days: [Int]
    public var text: String
    public var isSoft: Bool
    public var fix: TrainerVolumeFix?

    public init(days: [Int], text: String, isSoft: Bool = false, fix: TrainerVolumeFix? = nil) {
        self.days = days
        self.text = text
        self.isSoft = isSoft
        self.fix = fix
    }
}

public enum TrainerVolumeFix: Sendable, Equatable, Hashable {
    case fixedRun
    case longerEasyRuns
}

public struct TrainerStrengthDone: Sendable, Equatable {
    public var activityId: Int64
    public var day: Day
    public var name: String
    public var seconds: Double

    public init(activityId: Int64, day: Day, name: String, seconds: Double) {
        self.activityId = activityId
        self.day = day
        self.name = name
        self.seconds = seconds
    }
}

public enum TrainerTargetKind: String, Codable, Sendable {
    case race
    case text
    case paceDistance
}

public struct TrainerTarget: Codable, Sendable, Equatable {
    public var kind: TrainerTargetKind
    public var name: String
    public var raceId: UUID?
    public var date: Day?
    public var distanceMeters: Double?
    public var goalSeconds: Double?
    public var text: String?
    public var goalPace: Double?
    public var cycle: TrainerCycleSettings?
    public var longerEasyRuns: Bool?

    public init(kind: TrainerTargetKind, name: String, raceId: UUID? = nil, date: Day? = nil, distanceMeters: Double? = nil, goalSeconds: Double? = nil, text: String? = nil, goalPace: Double? = nil, cycle: TrainerCycleSettings? = nil, longerEasyRuns: Bool? = nil) {
        self.kind = kind
        self.name = name
        self.raceId = raceId
        self.date = date
        self.distanceMeters = distanceMeters
        self.goalSeconds = goalSeconds
        self.text = text
        self.goalPace = goalPace
        self.cycle = cycle
        self.longerEasyRuns = longerEasyRuns
    }

    public var allowsLongerEasyRuns: Bool {
        get { longerEasyRuns == true }
        set { longerEasyRuns = newValue ? true : nil }
    }

    var easyMaximumSeconds: Double {
        allowsLongerEasyRuns ? TrainerEngineConstants.easyLongerMaximumSeconds : TrainerEngineConstants.easyMaximumSeconds
    }

    func isSameGoal(as other: TrainerTarget) -> Bool {
        var other = other
        other.longerEasyRuns = longerEasyRuns
        return self == other
    }
}

public enum TrainerPaceSource: String, Codable, Sendable, Equatable {
    case work
    case prediction
    case history
    case fallback
    case manual

    public init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        self = TrainerPaceSource(rawValue: value) ?? .fallback
    }
}

public enum TrainerPaceKind: String, Codable, Sendable, CaseIterable {
    case easy
    case long
    case threshold
    case vo2max
    case race
}

public struct TrainerPaces: Codable, Sendable, Equatable {
    public var easy: Double
    public var long: Double
    public var threshold: Double
    public var vo2max: Double
    public var race: Double?
    public var marathon: Double?
    public var easyRuns: Int
    public var thresholdRuns: Int
    public var vo2Runs: Int
    public var thresholdSource: TrainerPaceSource?
    public var vo2Source: TrainerPaceSource?
    public var thresholdWorkRuns: Int?
    public var vo2WorkRuns: Int?

    public init(easy: Double, long: Double, threshold: Double, vo2max: Double, race: Double? = nil, marathon: Double? = nil, easyRuns: Int = 0, thresholdRuns: Int = 0, vo2Runs: Int = 0, thresholdSource: TrainerPaceSource? = nil, vo2Source: TrainerPaceSource? = nil, thresholdWorkRuns: Int? = nil, vo2WorkRuns: Int? = nil) {
        self.easy = easy
        self.long = long
        self.threshold = threshold
        self.vo2max = vo2max
        self.race = race
        self.marathon = marathon
        self.easyRuns = easyRuns
        self.thresholdRuns = thresholdRuns
        self.vo2Runs = vo2Runs
        self.thresholdSource = thresholdSource
        self.vo2Source = vo2Source
        self.thresholdWorkRuns = thresholdWorkRuns
        self.vo2WorkRuns = vo2WorkRuns
    }
}

public enum TrainerRequestCategory: String, Codable, Sendable, CaseIterable {
    case travel
    case pain
    case fatigue
    case moreTime
    case goalChanged
    case other
}

public struct TrainerRequest: Codable, Sendable, Equatable {
    public var category: TrainerRequestCategory
    public var text: String
    public var from: Day
    public var until: Day?

    public init(category: TrainerRequestCategory, text: String, from: Day, until: Day? = nil) {
        self.category = category
        self.text = text
        self.from = from
        self.until = until
    }
}

public enum TrainerTrigger: Codable, Sendable, Equatable {
    case created
    case weekEnded(Int)
    case weekRevisited(Int)
    case workout(activityId: Int64, day: Day)
    case request(TrainerRequest)
    case strengthChanged
    case lightWeek(Day)
    case longModeChanged
    case edited(TrainerEdit)
    case readiness(day: Day, score: Int)

    public var closesWeek: Bool {
        if case .weekEnded = self { true } else { false }
    }

    var isAutomatic: Bool {
        switch self {
        case .weekEnded, .weekRevisited, .readiness: true
        default: false
        }
    }
}

public struct TrainerEdit: Codable, Sendable, Equatable {
    public var target: TrainerTarget?
    public var startMeters: Double?
    public var peakMeters: Double?
    public var structure: [Int: TrainerDayKind]?
    public var strength: [TrainerStrengthSession]?
    public var longMode: TrainerLongMode?
    public var paceOverrides: [TrainerPaceKind: Double]?
    public var days: [Day]
    public var dayPreference: TrainerDayPreference?
    public var outAndBack: Bool?
    public var hills: Bool?

    public init(
        target: TrainerTarget? = nil, startMeters: Double? = nil, peakMeters: Double? = nil, structure: [Int: TrainerDayKind]? = nil,
        strength: [TrainerStrengthSession]? = nil, longMode: TrainerLongMode? = nil, paceOverrides: [TrainerPaceKind: Double]? = nil,
        days: [Day] = [], dayPreference: TrainerDayPreference? = nil, outAndBack: Bool? = nil, hills: Bool? = nil
    ) {
        self.target = target
        self.startMeters = startMeters
        self.peakMeters = peakMeters
        self.structure = structure
        self.strength = strength
        self.longMode = longMode
        self.paceOverrides = paceOverrides
        self.days = days
        self.dayPreference = dayPreference
        self.outAndBack = outAndBack
        self.hills = hills
    }
}

public enum TrainerChangeKind: String, Codable, Sendable {
    case changed
    case added
    case removed
    case moved
    case unchanged
    case skeleton
    case newWeek
}

public struct TrainerChange: Codable, Sendable, Equatable {
    public var kind: TrainerChangeKind
    public var day: Day?
    public var weekIndex: Int?
    public var title: String
    public var before: String?
    public var after: String?
    public var reason: String

    public init(kind: TrainerChangeKind, day: Day? = nil, weekIndex: Int? = nil, title: String, before: String? = nil, after: String? = nil, reason: String) {
        self.kind = kind
        self.day = day
        self.weekIndex = weekIndex
        self.title = title
        self.before = before
        self.after = after
        self.reason = reason
    }
}

public struct TrainerVersion: Codable, Sendable, Equatable {
    public var number: Int
    public var createdAt: Date
    public var trigger: TrainerTrigger
    public var summary: String
    public var changes: [TrainerChange]
    public var closing: TrainerClosingState?

    public init(number: Int, createdAt: Date, trigger: TrainerTrigger, summary: String, changes: [TrainerChange], closing: TrainerClosingState? = nil) {
        self.number = number
        self.createdAt = createdAt
        self.trigger = trigger
        self.summary = summary
        self.changes = changes
        self.closing = closing
    }
}

public struct TrainerPlan: Codable, Sendable, Equatable {
    public var target: TrainerTarget
    public var structure: [Int: TrainerDayKind]
    public var paces: TrainerPaces
    public var weeks: [TrainerWeek]
    public var workouts: [TrainerWorkout]
    public var versions: [TrainerVersion]
    public var processedActivityIds: [Int64]
    public var strength: [TrainerStrengthSession]
    public var startMeters: Double?
    public var peakMeters: Double?
    public var lightWeeks: [Day]
    public var earlyLightWeeks: [Day: TrainerLightKind]
    public var calmWeeks: [Day]
    public var longMode: TrainerLongMode
    public var longStage: Int
    public var longStageStreak: Int
    public var longStageMisses: Int
    public var paceOverrides: [TrainerPaceKind: Double]
    public var dayPreference: TrainerDayPreference
    public var endedOn: Day?
    public var outAndBack: Bool
    public var rulesVersion: Int?
    public var postponedLongs: [Day]
    public var movedWorkouts: [TrainerWorkoutMove]
    public var courseOverrides: [Day: CourseChoice]
    public var heldLongs: [Day: Double]
    public var fatigueWeeks: [Day: Double]
    public var skippedLongs: [Day: Day]
    public var cappedLongs: [Day: Double]
    public var weekOriginals: [Day: [TrainerWorkout]]
    public var cycleNumber: Int
    public var cycleRecords: [TrainerCycleRecord]
    public var next: TrainerNextPlan?
    public var startsOn: Day?
    public var hills: Bool
    public var replacedDays: [Day]
    public var longFinish: TrainerLongFinish?
    public var longFinishMisses: Int
    public var cycleChoices: [TrainerCycleChoice]
    public var renewalChoice: TrainerRenewalChoice?
    public var comeback: TrainerComeback?

    public init(target: TrainerTarget, structure: [Int: TrainerDayKind], paces: TrainerPaces, weeks: [TrainerWeek], workouts: [TrainerWorkout], versions: [TrainerVersion], processedActivityIds: [Int64] = [], strength: [TrainerStrengthSession] = [], startMeters: Double? = nil, peakMeters: Double? = nil, lightWeeks: [Day] = [], earlyLightWeeks: [Day: TrainerLightKind] = [:], calmWeeks: [Day] = [], longMode: TrainerLongMode = .continuous, longStage: Int = 1, longStageStreak: Int = 0, longStageMisses: Int = 0, paceOverrides: [TrainerPaceKind: Double] = [:], dayPreference: TrainerDayPreference? = nil, endedOn: Day? = nil, outAndBack: Bool = false, rulesVersion: Int? = nil, postponedLongs: [Day] = [], movedWorkouts: [TrainerWorkoutMove] = [], courseOverrides: [Day: CourseChoice] = [:], heldLongs: [Day: Double] = [:], fatigueWeeks: [Day: Double] = [:], skippedLongs: [Day: Day] = [:], cappedLongs: [Day: Double] = [:], weekOriginals: [Day: [TrainerWorkout]] = [:], cycleNumber: Int = 1, cycleRecords: [TrainerCycleRecord] = [], next: TrainerNextPlan? = nil, startsOn: Day? = nil, hills: Bool = true, replacedDays: [Day] = [], longFinish: TrainerLongFinish? = nil, longFinishMisses: Int = 0, cycleChoices: [TrainerCycleChoice] = [], renewalChoice: TrainerRenewalChoice? = nil, comeback: TrainerComeback? = nil) {
        self.target = target
        self.structure = structure
        self.paces = paces
        self.weeks = weeks
        self.workouts = workouts
        self.versions = versions
        self.processedActivityIds = processedActivityIds
        self.strength = strength
        self.startMeters = startMeters
        self.peakMeters = peakMeters
        self.lightWeeks = lightWeeks
        self.earlyLightWeeks = earlyLightWeeks
        self.calmWeeks = calmWeeks
        self.longMode = longMode
        self.longStage = longStage
        self.longStageStreak = longStageStreak
        self.longStageMisses = longStageMisses
        self.paceOverrides = paceOverrides
        self.dayPreference = dayPreference ?? TrainerDayPreference(structure: structure)
        self.endedOn = endedOn
        self.outAndBack = outAndBack
        self.rulesVersion = rulesVersion
        self.postponedLongs = postponedLongs
        self.movedWorkouts = movedWorkouts
        self.courseOverrides = courseOverrides
        self.heldLongs = heldLongs
        self.fatigueWeeks = fatigueWeeks
        self.skippedLongs = skippedLongs
        self.cappedLongs = cappedLongs
        self.weekOriginals = weekOriginals
        self.cycleNumber = cycleNumber
        self.cycleRecords = cycleRecords
        self.next = next
        self.startsOn = startsOn
        self.hills = hills
        self.replacedDays = replacedDays
        self.longFinish = longFinish
        self.longFinishMisses = longFinishMisses
        self.cycleChoices = cycleChoices
        self.renewalChoice = renewalChoice
        self.comeback = comeback
    }

    private enum CodingKeys: String, CodingKey {
        case target, structure, paces, weeks, workouts, versions, processedActivityIds, strength, startMeters, peakMeters, weeklyMeters, lightWeeks
        case earlyLightWeeks, calmWeeks, longMode, longStage, longStageStreak, longStageMisses, paceOverrides, dayPreference, endedOn, outAndBack, rulesVersion
        case postponedLongs, movedWorkouts, courseOverrides, heldLongs, fatigueWeeks, skippedLongs, cappedLongs, weekOriginals
        case cycleNumber, cycleRecords, next, startsOn, hills, replacedDays, longFinish, longFinishMisses, cycleChoices, renewalChoice, comeback
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let legacyMeters = try container.decodeIfPresent(Double.self, forKey: .weeklyMeters)
        let start = try container.decodeIfPresent(Double.self, forKey: .startMeters) ?? legacyMeters
        let peak = try container.decodeIfPresent(Double.self, forKey: .peakMeters)
            ?? legacyMeters.map { TrainerEngineConstants.legacyPeak(from: $0) }
        let early = try container.decodeIfPresent([String: TrainerLightKind].self, forKey: .earlyLightWeeks) ?? [:]
        let courses = try container.decodeIfPresent([String: CourseChoice].self, forKey: .courseOverrides) ?? [:]
        let held = try container.decodeIfPresent([String: Double].self, forKey: .heldLongs) ?? [:]
        let fatigue = (try? container.decodeIfPresent([String: Double].self, forKey: .fatigueWeeks)) ?? [:]
        let skipped = (try? container.decodeIfPresent([String: String].self, forKey: .skippedLongs)) ?? [:]
        let capped = (try? container.decodeIfPresent([String: Double].self, forKey: .cappedLongs)) ?? [:]
        let originals = (try? container.decodeIfPresent([String: [TrainerWorkout]].self, forKey: .weekOriginals)) ?? [:]
        self.init(
            target: try container.decode(TrainerTarget.self, forKey: .target),
            structure: try container.decode([Int: TrainerDayKind].self, forKey: .structure),
            paces: try container.decode(TrainerPaces.self, forKey: .paces),
            weeks: try container.decode([TrainerWeek].self, forKey: .weeks),
            workouts: try container.decode([TrainerWorkout].self, forKey: .workouts),
            versions: try container.decode([TrainerVersion].self, forKey: .versions),
            processedActivityIds: try container.decodeIfPresent([Int64].self, forKey: .processedActivityIds) ?? [],
            strength: try container.decodeIfPresent([TrainerStrengthSession].self, forKey: .strength) ?? [],
            startMeters: start, peakMeters: peak,
            lightWeeks: try container.decodeIfPresent([Day].self, forKey: .lightWeeks) ?? [],
            earlyLightWeeks: Dictionary(early.compactMap { key, kind in Day(iso: key).map { ($0, kind) } }, uniquingKeysWith: { first, _ in first }),
            calmWeeks: try container.decodeIfPresent([Day].self, forKey: .calmWeeks) ?? [],
            longMode: try container.decodeIfPresent(TrainerLongMode.self, forKey: .longMode) ?? .continuous,
            longStage: try container.decodeIfPresent(Int.self, forKey: .longStage) ?? 1,
            longStageStreak: try container.decodeIfPresent(Int.self, forKey: .longStageStreak) ?? 0,
            longStageMisses: try container.decodeIfPresent(Int.self, forKey: .longStageMisses) ?? 0,
            paceOverrides: try container.decodeIfPresent([TrainerPaceKind: Double].self, forKey: .paceOverrides) ?? [:],
            dayPreference: try container.decodeIfPresent(TrainerDayPreference.self, forKey: .dayPreference),
            endedOn: try container.decodeIfPresent(Day.self, forKey: .endedOn),
            outAndBack: try container.decodeIfPresent(Bool.self, forKey: .outAndBack) ?? false,
            rulesVersion: try container.decodeIfPresent(Int.self, forKey: .rulesVersion),
            postponedLongs: try container.decodeIfPresent([Day].self, forKey: .postponedLongs) ?? [],
            movedWorkouts: try container.decodeIfPresent([TrainerWorkoutMove].self, forKey: .movedWorkouts) ?? [],
            courseOverrides: Dictionary(courses.compactMap { key, choice in Day(iso: key).map { ($0, choice) } }, uniquingKeysWith: { first, _ in first }),
            heldLongs: Dictionary(held.compactMap { key, meters in Day(iso: key).map { ($0, meters) } }, uniquingKeysWith: { first, _ in first }),
            fatigueWeeks: Dictionary(fatigue.compactMap { key, scale in Day(iso: key).map { ($0, scale) } }, uniquingKeysWith: { first, _ in first }),
            skippedLongs: Dictionary(
                skipped.compactMap { key, week in Day(iso: key).flatMap { day in Day(iso: week).map { (day, $0) } } }, uniquingKeysWith: { first, _ in first }
            ),
            cappedLongs: Dictionary(capped.compactMap { key, meters in Day(iso: key).map { ($0, meters) } }, uniquingKeysWith: { first, _ in first }),
            weekOriginals: Dictionary(originals.compactMap { key, week in Day(iso: key).map { ($0, week) } }, uniquingKeysWith: { first, _ in first }),
            cycleNumber: try container.decodeIfPresent(Int.self, forKey: .cycleNumber) ?? 1,
            cycleRecords: try container.decodeIfPresent([TrainerCycleRecord].self, forKey: .cycleRecords) ?? [],
            next: try container.decodeIfPresent(TrainerNextPlan.self, forKey: .next),
            startsOn: try container.decodeIfPresent(Day.self, forKey: .startsOn),
            hills: try container.decodeIfPresent(Bool.self, forKey: .hills) ?? true,
            replacedDays: try container.decodeIfPresent([Day].self, forKey: .replacedDays) ?? [],
            longFinish: (try? container.decodeIfPresent(TrainerLongFinish.self, forKey: .longFinish)) ?? nil,
            longFinishMisses: try container.decodeIfPresent(Int.self, forKey: .longFinishMisses) ?? 0,
            cycleChoices: (try? container.decodeIfPresent([TrainerCycleChoice].self, forKey: .cycleChoices)) ?? [],
            renewalChoice: (try? container.decodeIfPresent(TrainerRenewalChoice.self, forKey: .renewalChoice)) ?? nil,
            comeback: (try? container.decodeIfPresent(TrainerComeback.self, forKey: .comeback)) ?? nil
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(target, forKey: .target)
        try container.encode(structure, forKey: .structure)
        try container.encode(paces, forKey: .paces)
        try container.encode(weeks, forKey: .weeks)
        try container.encode(workouts, forKey: .workouts)
        try container.encode(versions, forKey: .versions)
        try container.encode(processedActivityIds, forKey: .processedActivityIds)
        try container.encode(strength, forKey: .strength)
        try container.encodeIfPresent(startMeters, forKey: .startMeters)
        try container.encodeIfPresent(peakMeters, forKey: .peakMeters)
        try container.encode(lightWeeks, forKey: .lightWeeks)
        if !earlyLightWeeks.isEmpty {
            try container.encode(Dictionary(uniqueKeysWithValues: earlyLightWeeks.map { ($0.key.iso, $0.value) }), forKey: .earlyLightWeeks)
        }
        if !calmWeeks.isEmpty { try container.encode(calmWeeks, forKey: .calmWeeks) }
        if !heldLongs.isEmpty {
            try container.encode(Dictionary(uniqueKeysWithValues: heldLongs.map { ($0.key.iso, $0.value) }), forKey: .heldLongs)
        }
        if !fatigueWeeks.isEmpty {
            try container.encode(Dictionary(uniqueKeysWithValues: fatigueWeeks.map { ($0.key.iso, $0.value) }), forKey: .fatigueWeeks)
        }
        if !skippedLongs.isEmpty {
            try container.encode(Dictionary(uniqueKeysWithValues: skippedLongs.map { ($0.key.iso, $0.value.iso) }), forKey: .skippedLongs)
        }
        if !cappedLongs.isEmpty {
            try container.encode(Dictionary(uniqueKeysWithValues: cappedLongs.map { ($0.key.iso, $0.value) }), forKey: .cappedLongs)
        }
        if !weekOriginals.isEmpty {
            try container.encode(Dictionary(uniqueKeysWithValues: weekOriginals.map { ($0.key.iso, $0.value) }), forKey: .weekOriginals)
        }
        try container.encode(longMode, forKey: .longMode)
        try container.encode(longStage, forKey: .longStage)
        try container.encode(longStageStreak, forKey: .longStageStreak)
        try container.encode(longStageMisses, forKey: .longStageMisses)
        if !paceOverrides.isEmpty { try container.encode(paceOverrides, forKey: .paceOverrides) }
        try container.encode(dayPreference, forKey: .dayPreference)
        try container.encodeIfPresent(endedOn, forKey: .endedOn)
        if outAndBack { try container.encode(outAndBack, forKey: .outAndBack) }
        try container.encodeIfPresent(rulesVersion, forKey: .rulesVersion)
        if cycleNumber != 1 { try container.encode(cycleNumber, forKey: .cycleNumber) }
        if !cycleRecords.isEmpty { try container.encode(cycleRecords, forKey: .cycleRecords) }
        try container.encodeIfPresent(next, forKey: .next)
        try container.encodeIfPresent(startsOn, forKey: .startsOn)
        if !hills { try container.encode(hills, forKey: .hills) }
        try container.encodeIfPresent(longFinish, forKey: .longFinish)
        if longFinishMisses != 0 { try container.encode(longFinishMisses, forKey: .longFinishMisses) }
        if !cycleChoices.isEmpty { try container.encode(cycleChoices, forKey: .cycleChoices) }
        try container.encodeIfPresent(renewalChoice, forKey: .renewalChoice)
        try container.encodeIfPresent(comeback, forKey: .comeback)
        if !replacedDays.isEmpty { try container.encode(replacedDays, forKey: .replacedDays) }
        if !postponedLongs.isEmpty { try container.encode(postponedLongs, forKey: .postponedLongs) }
        if !movedWorkouts.isEmpty { try container.encode(movedWorkouts, forKey: .movedWorkouts) }
        if !courseOverrides.isEmpty {
            try container.encode(Dictionary(uniqueKeysWithValues: courseOverrides.map { ($0.key.iso, $0.value) }), forKey: .courseOverrides)
        }
    }
}

public struct TrainerRun: Sendable, Equatable {
    public var activityId: Int64
    public var day: Day
    public var meters: Double
    public var seconds: Double
    public var kind: RunKind
    public var averageHeartRate: Double?
    public var fadeKm: Int?
    public var pauses: Int?
    public var firstPauseKm: Int?
    public var activeOnTarget: Int?
    public var activeTotal: Int?
    public var activeOnTargetMeters: Double?
    public var activeMeters: Double?
    public var workPaceSeconds: Double?
    public var workFractioned: Bool
    public var score: Int?
    public var blocksPaceSeconds: Double?
    public var blocksHeartRate: Double?
    public var pausesExcludeRests: Bool
    public var crossingStops: Int?
    public var driftPercent: Double?
    public var zoneSeconds: [Double]?
    public var isFree: Bool
    public var isMarathonPace: Bool
    var combinedIds: [Int64] = []

    var activityIds: [Int64] { combinedIds.isEmpty ? [activityId] : combinedIds }

    public init(activityId: Int64, day: Day, meters: Double, seconds: Double, kind: RunKind, averageHeartRate: Double? = nil, fadeKm: Int? = nil, driftPercent: Double? = nil, pauses: Int? = nil, firstPauseKm: Int? = nil, pausesExcludeRests: Bool = false, crossingStops: Int? = nil, activeOnTarget: Int? = nil, activeTotal: Int? = nil, activeOnTargetMeters: Double? = nil, activeMeters: Double? = nil, workPaceSeconds: Double? = nil, workFractioned: Bool = false, score: Int? = nil, blocksPaceSeconds: Double? = nil, blocksHeartRate: Double? = nil, zoneSeconds: [Double]? = nil, isFree: Bool = false, isMarathonPace: Bool = false) {
        self.activityId = activityId
        self.day = day
        self.meters = meters
        self.seconds = seconds
        self.kind = kind
        self.averageHeartRate = averageHeartRate
        self.fadeKm = fadeKm
        self.driftPercent = driftPercent
        self.pauses = pauses
        self.firstPauseKm = firstPauseKm
        self.pausesExcludeRests = pausesExcludeRests
        self.crossingStops = crossingStops
        self.activeOnTarget = activeOnTarget
        self.activeTotal = activeTotal
        self.activeOnTargetMeters = activeOnTargetMeters
        self.activeMeters = activeMeters
        self.workPaceSeconds = workPaceSeconds
        self.workFractioned = workFractioned
        self.score = score
        self.blocksPaceSeconds = blocksPaceSeconds
        self.blocksHeartRate = blocksHeartRate
        self.zoneSeconds = zoneSeconds
        self.isFree = isFree
        self.isMarathonPace = isMarathonPace
    }

    public var blocksOffTarget: Bool {
        WorkoutAnalysis.blocksOffTarget(onTarget: activeOnTarget, total: activeTotal, onTargetMeters: activeOnTargetMeters, meters: activeMeters)
    }
}

public struct TrainerHistory: Sendable, Equatable {
    public var runs: [TrainerRun]
    public var readiness: [Day: Int]
    public var predictions: [Double: Double]
    public var strength: [TrainerStrengthDone]
    public var predictionSeries: [Day: [Double: Double]]
    public var hrv: [Day: Double]
    public var restingHeartRate: [Day: Int]
    public var sleepSeconds: [Day: Int]
    public var dailyLoad: [Day: Double]
    public var syncedOn: Day?

    public init(
        runs: [TrainerRun], readiness: [Day: Int] = [:], predictions: [Double: Double] = [:], strength: [TrainerStrengthDone] = [],
        predictionSeries: [Day: [Double: Double]] = [:], hrv: [Day: Double] = [:], restingHeartRate: [Day: Int] = [:],
        sleepSeconds: [Day: Int] = [:], dailyLoad: [Day: Double] = [:], syncedOn: Day? = nil
    ) {
        self.runs = runs
        self.readiness = readiness
        self.predictions = predictions
        self.strength = strength
        self.predictionSeries = predictionSeries
        self.hrv = hrv
        self.restingHeartRate = restingHeartRate
        self.sleepSeconds = sleepSeconds
        self.dailyLoad = dailyLoad
        self.syncedOn = syncedOn
    }
}

public enum TrainerDayStatus: String, Sendable, Equatable {
    case planned
    case done
    case partial
    case offTarget
    case missed
    case skipped
    case today
}

public struct TrainerWorkoutDraft: Sendable, Equatable {
    public var isQuality: Bool
    public var repeats: Int
    public var blockMeters: Double
    public var pace: Double
    public var restSeconds: Double
    public var totalMeters: Double

    public init(isQuality: Bool, repeats: Int, blockMeters: Double, pace: Double, restSeconds: Double, totalMeters: Double) {
        self.isQuality = isQuality
        self.repeats = repeats
        self.blockMeters = blockMeters
        self.pace = pace
        self.restSeconds = restSeconds
        self.totalMeters = totalMeters
    }
}
