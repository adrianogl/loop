public struct RunWeather: Sendable, Equatable, Codable {
    public var temperature: Double
    public var dewPoint: Double?
    public var windSpeed: Double?
    public var windFrom: Double?
    public var radiation: Double?

    public init(temperature: Double, dewPoint: Double?, windSpeed: Double? = nil, windFrom: Double? = nil, radiation: Double? = nil) {
        self.temperature = temperature
        self.dewPoint = dewPoint
        self.windSpeed = windSpeed
        self.windFrom = windFrom
        self.radiation = radiation
    }

    public var isSunny: Bool { (radiation ?? 0) >= RunWeatherConstants.sunnyRadiation }
}
