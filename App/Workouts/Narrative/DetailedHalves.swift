struct DetailedHalves: Equatable {
    let first: Int
    let second: Int
    let levelChange: Int
    let spread: Double

    private typealias C = DetailedNarrativeFallbackConstants

    var change: Int { second - first }
    var isSlower: Bool { change >= C.halfStep }
    var isEqual: Bool { abs(change) < C.halfStep }
    var isRegular: Bool { spread < C.maximumKilometerRange }
    var descentHelps: Bool { change <= -C.halfStep && levelChange > -C.halfStep }
    var climbExplainsMost: Bool { (change - levelChange) * 2 > change }
    var climbExplainsAll: Bool { levelChange < C.halfStep && climbExplainsMost }
}
