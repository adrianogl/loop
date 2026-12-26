import RemoteSync

enum NarrativeCreditStatus {
    case available, low, spent, expired
}

enum NarrativeSpendingState: Equatable {
    case loading, failed
    case loaded(NarrativeSpending)
}
