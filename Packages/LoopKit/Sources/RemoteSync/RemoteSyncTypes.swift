import Foundation
import LoopCore

public enum RemoteRecordKind: String, Codable, Sendable {
    case race
    case decision
    case goal
    case trainer
    case narrative
    case preference
    case chat
}

public struct RemoteRecord: Codable, Equatable, Sendable {
    public var kind: RemoteRecordKind
    public var id: String
    public var updatedAt: Date
    public var deleted: Bool
    public var payload: String?
    public var seq: Int64?
    public var format: RemotePayloadFormat?

    public init(kind: RemoteRecordKind, id: String, updatedAt: Date, deleted: Bool, payload: String?, seq: Int64? = nil, format: RemotePayloadFormat? = nil) {
        self.kind = kind
        self.id = id
        self.updatedAt = updatedAt
        self.deleted = deleted
        self.payload = payload
        self.seq = seq
        self.format = format
    }

    enum CodingKeys: String, CodingKey {
        case kind, id, updatedAt, deleted, payload, seq, format
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(kind, forKey: .kind)
        try container.encode(id, forKey: .id)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(deleted, forKey: .deleted)
        try container.encode(payload, forKey: .payload)
        try container.encodeIfPresent(seq, forKey: .seq)
        try container.encodeIfPresent(format, forKey: .format)
    }
}

public enum RemotePayloadFormat: String, Codable, Sendable {
    case sealed, plain
}

public struct RemoteRecordKey: Codable, Hashable, Sendable {
    public var kind: RemoteRecordKind
    public var id: String

    public init(kind: RemoteRecordKind, id: String) {
        self.kind = kind
        self.id = id
    }
}

public struct RemoteChangesPage: Codable, Equatable, Sendable {
    public var records: [RemoteRecord]
    public var cursor: Int64
    public var hasMore: Bool
}

public struct RemotePushResult: Codable, Equatable, Sendable {
    public var cursor: Int64
    public var ignored: [RemoteRecordKey]
}

struct RemoteErrorBody: Decodable {
    var error: String
}

struct WatchTokenBody: Encodable {
    var tokenHash: String
}

public struct WatchReadiness: Codable, Equatable, Sendable {
    public var day: String
    public var score: Int?
    public var verdict: String?
    public var face: WatchFace?

    public init(day: String, score: Int?, verdict: String?, face: WatchFace? = nil) {
        let range = RemoteSyncConstants.watchScoreRange
        self.day = day
        if let score, let verdict {
            self.score = min(max(score, range.lowerBound), range.upperBound)
            self.verdict = String(String.UnicodeScalarView(verdict.unicodeScalars.prefix(RemoteSyncConstants.watchVerdictMaxLength)))
        }
        self.face = face
    }
}

public struct WatchEvent: Codable, Equatable, Sendable {
    public var start: Int
    public var title: String

    public init(start: Int, title: String) {
        self.start = start
        self.title = title
    }
}

public struct WatchNextRun: Codable, Equatable, Sendable {
    public var day: String
    public var title: String

    public init(day: String, title: String) {
        self.day = day
        self.title = title
    }
}

public struct WatchNextRace: Codable, Equatable, Sendable {
    public var name: String
    public var day: String
    public var prediction: Int?

    public init(name: String, day: String, prediction: Int?) {
        self.name = name
        self.day = day
        self.prediction = prediction
    }
}

public struct WatchFace: Codable, Equatable, Sendable {
    public var vo2Delta: Double?
    public var weekPlannedKm: Double?
    public var weekDoneKm: Double?
    public var weekGoalKm: Double?
    public var workout: String?
    public var workoutShape: [[Int]]?
    public var workoutTip: String?
    public var raceName: String?
    public var raceDay: String?
    public var raceGoal: Int?
    public var racePrediction: Int?
    public var events: [WatchEvent]?
    public var nextRuns: [WatchNextRun]?
    public var nextRace: WatchNextRace?
    public var trainingStatus: String?
    public var nextWeek: String?
    public var run: WatchFaceRun?
    public var layout: WatchFaceLayout?
    public var badge: WatchFaceBadge?

    public init(
        vo2Delta: Double? = nil,
        weekPlannedKm: Double? = nil,
        weekDoneKm: Double? = nil,
        weekGoalKm: Double? = nil,
        workout: String? = nil,
        workoutShape: [[Int]]? = nil,
        workoutTip: String? = nil,
        raceName: String? = nil,
        raceDay: String? = nil,
        raceGoal: Int? = nil,
        racePrediction: Int? = nil,
        events: [WatchEvent]? = nil,
        nextRuns: [WatchNextRun] = [],
        nextRace: WatchNextRace? = nil,
        trainingStatus: String? = nil,
        nextWeek: String? = nil,
        run: WatchFaceRun? = nil,
        layout: WatchFaceLayout? = nil,
        badge: WatchFaceBadge? = nil
    ) {
        typealias C = RemoteSyncConstants
        self.run = run
        self.badge = badge
        self.layout = layout == .standard ? nil : layout
        self.trainingStatus = trainingStatus.flatMap(Self.text)
        self.nextWeek = nextWeek.flatMap(Self.text)
        self.vo2Delta = vo2Delta.map { min(max($0, -C.watchFaceVO2DeltaLimit), C.watchFaceVO2DeltaLimit) }
        self.weekPlannedKm = weekPlannedKm.map { min(max($0, 0), C.watchFaceWeekKmLimit) }
        self.weekDoneKm = weekDoneKm.map { min(max($0, 0), C.watchFaceWeekKmLimit) }
        self.weekGoalKm = weekGoalKm.flatMap { $0 > 0 ? min($0, C.watchFaceWeekKmLimit) : nil }
        self.workout = workout.flatMap(Self.text)
        self.workoutShape = workoutShape.flatMap { shape in
            let steps = shape.prefix(C.watchFaceShapeMaxSteps).map { step in
                [
                    min(max(step.first ?? 1, 1), C.watchFaceShapeMaxWeight),
                    min(max(step.last ?? C.watchFaceZoneRange.lowerBound, C.watchFaceZoneRange.lowerBound), C.watchFaceZoneRange.upperBound),
                ]
            }
            return steps.isEmpty ? nil : Array(steps)
        }
        self.workoutTip = workoutTip.flatMap(Self.text)
        self.raceName = raceName.flatMap(Self.text)
        self.raceDay = raceDay
        self.raceGoal = raceGoal.flatMap { (1...C.watchFaceRaceSecondsLimit).contains($0) ? $0 : nil }
        self.racePrediction = racePrediction.flatMap { (1...C.watchFaceRaceSecondsLimit).contains($0) ? $0 : nil }
        let validEvents = (events ?? []).compactMap { event -> WatchEvent? in
            guard (1...C.watchFaceEventStartLimit).contains(event.start), let title = Self.text(event.title) else { return nil }
            return WatchEvent(start: event.start, title: title)
        }
        let validRuns = nextRuns.compactMap { run in Self.text(run.title).map { WatchNextRun(day: run.day, title: $0) } }
        self.nextRuns = validRuns.isEmpty ? nil : Array(validRuns.prefix(C.watchFaceMaxNextRuns))
        self.nextRace = nextRace.flatMap { race in
            Self.text(race.name).map { name in
                WatchNextRace(name: name, day: race.day, prediction: race.prediction.flatMap { (1...C.watchFaceRaceSecondsLimit).contains($0) ? $0 : nil })
            }
        }
        self.events = events == nil ? nil : Array(validEvents.prefix(C.watchFaceMaxEvents))
    }

    private static func text(_ value: String) -> String? {
        let trimmed = String(String.UnicodeScalarView(value.unicodeScalars.prefix(RemoteSyncConstants.watchFaceTextMaxLength)))
        return trimmed.isEmpty ? nil : trimmed
    }
}

public enum WatchFaceMiddle: String, Codable, Equatable, Sendable, CaseIterable {
    case vo2, race, workout
}

public enum WatchFaceFooter: String, Codable, Equatable, Sendable, CaseIterable {
    case agenda, workout, race
}

public struct WatchFaceLayout: Codable, Equatable, Sendable {
    public var middle: WatchFaceMiddle
    public var footer: WatchFaceFooter
    public var nextWeek: Bool
    public var seconds: Bool
    public var weather: Bool

    public static let standard = WatchFaceLayout(middle: .vo2, footer: .agenda, nextWeek: true, seconds: true, weather: true)

    public init(middle: WatchFaceMiddle, footer: WatchFaceFooter, nextWeek: Bool, seconds: Bool, weather: Bool) {
        self.middle = middle
        self.footer = footer
        self.nextWeek = nextWeek
        self.seconds = seconds
        self.weather = weather
    }
}

public struct WatchFaceBadge: Codable, Equatable, Sendable {
    public var title: String
    public var day: String
    public var streak: Int?

    public init?(title: String, day: String, streak: Int?) {
        typealias C = RemoteSyncConstants
        let trimmed = String(String.UnicodeScalarView(title.unicodeScalars.prefix(C.watchFaceBadgeTitleMaxLength)))
        guard Day(iso: day) != nil, !trimmed.isEmpty, !trimmed.contains(where: \.isNewline) else { return nil }
        self.title = trimmed
        self.day = day
        self.streak = streak.flatMap { $0 > 0 ? min($0, C.watchFaceBadgeStreakLimit) : nil }
    }
}

public struct WatchFaceRun: Codable, Equatable, Sendable {
    public var v: Int
    public var day: String
    public var label: String
    public var total: Int
    public var steps: [[Int]]
    public var blocks: [WatchFaceRunBlock]

    public init?(day: String, label: String, total: Int, steps: [[Int]], blocks: [WatchFaceRunBlock]) {
        typealias C = RemoteSyncConstants
        guard Day(iso: day) != nil, (1...C.watchRunLabelMaxLength).contains(label.count), !label.contains(where: \.isNewline), C.watchRunTotalMeters.contains(total),
              (1...C.watchRunMaxSteps).contains(steps.count), (1...C.watchRunMaxBlocks).contains(blocks.count),
              steps.allSatisfy({ Self.isStep($0, blockCount: blocks.count) }), blocks.allSatisfy(\.isValid)
        else { return nil }
        self.v = C.watchRunVersion
        self.day = day
        self.label = label
        self.total = total
        self.steps = steps
        self.blocks = blocks
    }

    private static func isStep(_ step: [Int], blockCount: Int) -> Bool {
        typealias C = RemoteSyncConstants
        guard step.count == C.watchRunStepFields else { return false }
        return C.watchRunStepKinds.contains(step[0]) && C.watchRunStepMeters.contains(step[1]) && C.watchRunStepSeconds.contains(step[2])
            && WatchFaceRunBlock.isPace(step[3]) && WatchFaceRunBlock.isPace(step[4]) && (0..<blockCount).contains(step[5])
            && C.watchRunTerrains.contains(step[6]) && (0...C.watchRunMaxSteps).contains(step[7]) && (0...C.watchRunMaxSteps).contains(step[8])
            && step[9] == C.watchRunStepReserved && C.watchRunZoneRange.contains(step[10])
    }
}

public struct WatchFaceRunBlock: Codable, Equatable, Sendable {
    public var kind: Int
    public var meters: Int
    public var slow: Int
    public var fast: Int
    public var reps: Int
    public var name: String

    public init(kind: Int, meters: Int, slow: Int, fast: Int, reps: Int, name: String) {
        self.kind = kind
        self.meters = meters
        self.slow = slow
        self.fast = fast
        self.reps = reps
        self.name = name
    }

    public init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        kind = try container.decode(Int.self)
        meters = try container.decode(Int.self)
        slow = try container.decode(Int.self)
        fast = try container.decode(Int.self)
        reps = try container.decode(Int.self)
        name = try container.decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.unkeyedContainer()
        try container.encode(kind)
        try container.encode(meters)
        try container.encode(slow)
        try container.encode(fast)
        try container.encode(reps)
        try container.encode(name)
    }

    var isValid: Bool {
        typealias C = RemoteSyncConstants
        return C.watchRunBlockKinds.contains(kind) && C.watchRunTotalMeters.contains(meters) && Self.isPace(slow) && Self.isPace(fast)
            && (0...C.watchRunMaxSteps).contains(reps) && C.watchRunBlockNameLength.contains(name.count) && !name.contains(where: \.isNewline)
    }

    static func isPace(_ value: Int) -> Bool {
        value == 0 || RemoteSyncConstants.watchRunPaceRange.contains(value)
    }
}

struct RemotePushBody: Encodable {
    var records: [RemoteRecord]
}

public struct RemoteDecisionPayload: Codable, Equatable, Sendable {
    public var activityId: Int64
    public var decision: String

    public init(activityId: Int64, decision: String) {
        self.activityId = activityId
        self.decision = decision
    }
}

public enum RemoteMergeAction: Equatable, Sendable {
    case insert
    case replace
    case delete
    case keepLocal
    case ignore
}

public struct RemoteSyncReport: Equatable, Sendable {
    public var pushed: Int
    public var pulled: Int
    public var applied: Int
    public var tooLarge: [RemoteRecordKey] = []
    public var quotaExceeded = false
    public var trainerChanged = false
    public var narrativesChanged = false
    public var changedKinds: Set<RemoteRecordKind> = []
}

public struct RemoteTrainerState: Equatable, Sendable {
    public var data: Data?
    public var updatedAt: Date

    public init(data: Data?, updatedAt: Date) {
        self.data = data
        self.updatedAt = updatedAt
    }

    public var deleted: Bool { data == nil }
}

public protocol RemoteTrainerStore: Sendable {
    func pending() -> RemoteTrainerState?
    func updatedAt() -> Date?
    func markPending()
    func markPushed(updatedAt: Date)
    func apply(_ remote: RemoteTrainerState) -> Bool
}

public struct RemoteNarrative: Equatable, Sendable {
    public var id: String
    public var text: String
    public var updatedAt: Date

    public init(id: String, text: String, updatedAt: Date) {
        self.id = id
        self.text = text
        self.updatedAt = updatedAt
    }
}

public protocol RemoteNarrativeStore: Sendable {
    func pendingNarratives() -> [RemoteNarrative]
    func narrativeUpdatedAt(id: String) -> Date?
    func markNarrativesPushed(_ narratives: [RemoteNarrative])
    func apply(_ narrative: RemoteNarrative) -> Bool
}

public struct RemoteBlob: Equatable, Sendable {
    public var id: String
    public var data: Data
    public var updatedAt: Date

    public init(id: String, data: Data, updatedAt: Date) {
        self.id = id
        self.data = data
        self.updatedAt = updatedAt
    }
}

public protocol RemoteBlobStore: Sendable {
    var kind: RemoteRecordKind { get }
    func pendingBlobs() -> [RemoteBlob]
    func markBlobsPushed(_ blobs: [RemoteBlob])
    func apply(_ blob: RemoteBlob) -> Bool
    func handles(_ id: String) -> Bool
    var needsHistory: Bool { get }
    func markHistoryRead()
}

public extension RemoteBlobStore {
    func handles(_ id: String) -> Bool { true }
    var needsHistory: Bool { false }
    func markHistoryRead() {}
}

struct RemoteBlobPayload: Codable {
    var data: String
}
