public func goalProximity(today: Double, target: Double) -> Double {
    guard today > 0, target > 0 else { return 0 }
    let gap = (today - target) / target
    return min(max(1 - gap / GoalProximityConstants.emptyGap, 0), 1)
}
