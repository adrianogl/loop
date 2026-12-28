public enum RaceCyclePlacement: Equatable, Sendable {
    case week(Int, cycle: Int)
    case afterPlan
}

public enum RaceCycleAction: Equatable, Sendable {
    case createPlan
    case adjustWeek
}

public struct RaceCycleNotice: Equatable, Sendable {
    public let taperWeeks: Int
    public let action: RaceCycleAction

    public init(taperWeeks: Int, action: RaceCycleAction) {
        self.taperWeeks = taperWeeks
        self.action = action
    }
}
