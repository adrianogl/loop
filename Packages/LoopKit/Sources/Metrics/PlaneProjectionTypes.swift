public struct PlanePoint: Equatable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct PlaneFoot: Equatable, Sendable {
    public let fraction: Double
    public let offset: Double
}
