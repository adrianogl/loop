import Foundation
import Insights
import Metrics
import TrainingCore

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
}

struct TrainerUpNext: Equatable {
    let next: TrainerDayRow
    let following: TrainerDayRow?
}

struct TrainerWeekSplit {
    let past: [TrainerWeekItem]
    let upcoming: [TrainerWeekItem]
}

enum TrainerRoute: Hashable, Codable {
    case workout(Int64)
    case day(String)
    case changes
    case strength
    case cycle
    case goal
    case strengthDay(String, UUID)
}

enum TrainerTargetMode: String, CaseIterable, Identifiable {
    case race
    case text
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

struct TrainerWeekSnapshotKey: Equatable {
    let revision: Int
    let day: Day
    let weekStart: WeekStart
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
}

struct TrainerWeekCell: Identifiable, Equatable {
    let id: Int
    let title: String
    let kilometers: String
    let detail: String
    let phase: TrainerPhase?
    let isCurrent: Bool
    let isPast: Bool
    let isChanged: Bool
    let isRace: Bool
    var start: Day?
    var isLight = false
}

struct TrainerRaceOption: Identifiable, Equatable {
    let id: UUID
    let name: String
    let day: Day
    let distance: Double
    let goalSeconds: Double?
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

struct TrainerHeatHour: Equatable, Identifiable {
    let hour: Int
    let temperature: Double
    let dewPoint: Double?
    let heat: TrainerHeat

    var id: Int { hour }
}

struct TrainerHeatDay: Equatable {
    let hours: [TrainerHeatHour]
    let usualHour: Int
    let suggestedHour: Int?
    let hotSessions: Int

    func hour(_ value: Int) -> TrainerHeatHour? {
        hours.first { $0.hour == value }
    }

    func laterHot(after value: Int) -> TrainerHeatHour? {
        hours.first { $0.hour > value && $0.heat.isHot }
    }
}
