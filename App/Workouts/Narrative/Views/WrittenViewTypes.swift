import LoopCore

struct ClosedWeekTextKey: Equatable {
    let start: Day
    let data: SyncDataToken
    let isOn: Bool
}

struct WrittenSummaryKey: Equatable {
    let activityId: Int64
    let isReady: Bool
}

struct EvolutionPageKey: Equatable {
    let input: EvolutionPageInput
    let isOn: Bool
}

struct EvePageKey: Equatable {
    let input: EvePageInput
    let isOn: Bool
}
