public struct ReliefTile: Hashable, Sendable {
    public let x: Int
    public let y: Int

    public init(x: Int, y: Int) {
        self.x = x
        self.y = y
    }
}

public struct ReliefPixel: Equatable, Sendable {
    public let tile: ReliefTile
    public let column: Int
    public let row: Int
    public let weight: Double
}
