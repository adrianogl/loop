import LoopCore

public struct RacePredictionDTO: Decodable, Equatable, Sendable {
    public var day: Day
    public var time5K: Int?
    public var time10K: Int?
    public var timeHalfMarathon: Int?
    public var timeMarathon: Int?

    public init(day: Day, time5K: Int? = nil, time10K: Int? = nil, timeHalfMarathon: Int? = nil, timeMarathon: Int? = nil) {
        self.day = day
        self.time5K = time5K
        self.time10K = time10K
        self.timeHalfMarathon = timeHalfMarathon
        self.timeMarathon = timeMarathon
    }

    private enum CodingKeys: String, CodingKey {
        case calendarDate, time5K, time10K, timeHalfMarathon, timeMarathon
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        day = try container.decode(Day.self, forKey: .calendarDate)
        time5K = try container.decodeRoundedInt(forKey: .time5K)
        time10K = try container.decodeRoundedInt(forKey: .time10K)
        timeHalfMarathon = try container.decodeRoundedInt(forKey: .timeHalfMarathon)
        timeMarathon = try container.decodeRoundedInt(forKey: .timeMarathon)
    }
}
