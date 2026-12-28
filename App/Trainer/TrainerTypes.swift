import Foundation
import Insights
import Metrics
import LoopCore

enum TrainerWeekItem: Identifiable {
    case planned(TrainerDayRow)
    case done(WorkoutRowData)
    case plannedDone(TrainerDayRow, [WorkoutRowData])

    var id: String {
        switch self {
        case .planned(let row): "plano-\(row.id)"
        case .plannedDone(let row, _): "plano-feito-\(row.id)"
        case .done(let row): "feito-\(row.activityId)"
        }
    }

    var dayIso: String {
        switch self {
        case .planned(let row), .plannedDone(let row, _): row.workout.day.iso
        case .done(let row): row.dayIso
        }
    }

    var day: Day? { Day(iso: dayIso) }

    var rowId: String? {
        switch self {
        case .planned(let row), .plannedDone(let row, _): row.id
        case .done: nil
        }
    }

    var activityIds: [Int64] {
        switch self {
        case .planned: []
        case .plannedDone(_, let runs): runs.map(\.activityId)
        case .done(let run): [run.activityId]
        }
    }

    var isStrength: Bool {
        guard case .done(let run) = self else { return false }
        return run.isStrength
    }

    var isRest: Bool {
        guard case .planned(let row) = self else { return false }
        return row.workout.kind == .off && row.hosted == nil
    }
}

struct TrainerUpNext: Equatable {
    let next: TrainerDayRow
    let following: TrainerDayRow?
}

enum TrainerRoute: Hashable, Codable {
    case workout(Int64)
    case day(String)
    case changes
    case strength
    case cycle
    case goal
    case strengthDay(String, UUID)
    case weeks
    case cycles
    case week(String)
    case strengthPlan
    case courses
    case history
    case planSettings
    case race(UUID)
}

enum TrainerTargetMode: String, CaseIterable, Identifiable, Sendable {
    case race
    case focus
    case paceDistance

    var id: String { rawValue }
}

enum TrainerTone: Equatable {
    case good
    case attention
    case bad
    case dim
}

struct TrainerStatusLabel: Equatable {
    let text: String
    let tone: TrainerTone
}

struct TrainerDayRow: Identifiable, Equatable {
    let workout: TrainerWorkout
    let status: TrainerDayStatus
    let run: TrainerRun?
    let isChanged: Bool
    var strength: [TrainerStrengthLine] = []
    var longStage: Int?
    var estimate: RunTimeRange?
    var postponed: TrainerLongPostponeRole?
    var hosted: TrainerWorkout?

    var id: String { workout.id }
}

enum TrainerLongPostponeRole: Equatable {
    case freed(TrainerLongPostpone)
    case moved(TrainerLongPostpone)
    case movedFrom(TrainerWorkoutMove)
    case movedTo(TrainerWorkoutMove)

    var isMovedHere: Bool {
        switch self {
        case .moved, .movedTo: true
        case .freed, .movedFrom: false
        }
    }
}

enum TrainerDayTagStyle: Equatable {
    case plain
    case strength
    case attention
}

struct TrainerDayTag: Identifiable, Equatable {
    let text: String
    let style: TrainerDayTagStyle

    var id: String { text }
}

struct TrainerDayLine: Equatable {
    let title: String
    let detail: String
    let tags: [TrainerDayTag]
}

struct TrainerStrengthLine: Identifiable, Equatable {
    let id: UUID
    let name: String
    let isDone: Bool
    var source: TrainerStrengthSource = .mfit
    var isClaude = false
    var activityId: Int64?
}

struct TrainerWeekGroup: Identifiable, Equatable {
    let start: Day
    let title: String
    let caption: String
    let rows: [TrainerDayRow]
    var plannedKilometers: Double?
    var isCurrent = false
    var isPast = false
    var isClosed = false

    var id: String { start.iso }
}

struct TrainerWeekLayout: Equatable {
    var focus: TrainerWeekGroup?
    var upcoming: [TrainerWeekGroup] = []
    var past: [TrainerWeekGroup] = []
}

struct TrainerWeekSnapshot {
    var rows: [String: TrainerDayRow] = [:]
    var groups: [TrainerWeekGroup] = []
    var layout = TrainerWeekLayout()
    var scoreboards: [TrainerScoreboard] = []
}

struct TrainerShownPlanKey: Equatable {
    let revision: Int
    let day: Day
}

struct TrainerWeekSnapshotKey: Equatable {
    let revision: Int
    let day: Day
    let weekStart: WeekStart
    let published: Day?
    let claude: Data?
}

struct TrainerHistoryKey: Hashable {
    let day: Day
    let since: Day?
    let weekStart: WeekStart
}

struct TrainerRowContext {
    let today: Day
    let nextLongDay: Day?
    let paceBand: PaceBand?
    let changedDays: Set<Day>
}

struct TrainerStepRow: Identifiable, Equatable {
    let id: Int
    let kind: TrainerStepKind
    var title: String
    var detail: String
    var isHeader = false
    var isNested = false
    var isTurn = false
    var zone: Int?
    var subtitle: String?
    var course: CourseSegmentKind?
    var time: RunTimeRange?
}

struct TrainerShapeBar: Identifiable, Equatable {
    let id: Int
    let kind: TrainerStepKind
    let meters: Double
    var isRest = false
    var turnsAfter = false
    var course: CourseSegmentKind?
    var zone: Int?
}

struct TrainerUpNextHeadline: Equatable {
    let title: String
    let caption: String
}

struct TrainerPhaseShare: Identifiable, Equatable {
    let phase: TrainerPhase
    let name: String
    let share: Double
    let isCurrent: Bool

    var id: TrainerPhase { phase }
}

struct TrainerWeekCell: Identifiable, Equatable {
    let id: Int
    let title: String
    let kilometers: String
    let detail: String
    let phase: TrainerPhase?
    let isCurrent: Bool
    let isPast: Bool
    let isRace: Bool
    var start: Day?
    var isLight = false
    var number: Int?
    var phaseTitle: String?
}

struct TrainerRaceOption: Identifiable, Equatable {
    let id: UUID
    let name: String
    let day: Day
    let distance: Double
    let goalSeconds: Double?
}

struct TrainerNewPlanRequest: Identifiable, Equatable {
    var raceId: UUID?
    let id = UUID()
}

struct TrainerRequestShortcut: Identifiable, Equatable {
    let category: TrainerRequestCategory
    let title: String
    let prefix: String

    var id: TrainerRequestCategory { category }
}

struct TrainerChangeStyle: Equatable {
    let symbol: String
    let tone: TrainerChangeTone
}

enum TrainerChangeTone: Equatable {
    case race
    case attention
    case good
    case info
    case rest
}

struct TrainerStrengthDraft: Identifiable {
    let session: TrainerStrengthSession
    let isNew: Bool

    var id: UUID { session.id }
}

enum TrainerStrengthResult {
    case save(TrainerStrengthSession)
    case remove(UUID)
}

enum TrainerBoardTone: Equatable {
    case done
    case good
    case attention
    case dim
}

struct TrainerBoardStatus: Equatable {
    let text: String
    let tone: TrainerBoardTone
}
