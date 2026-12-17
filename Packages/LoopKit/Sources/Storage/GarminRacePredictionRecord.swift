import Foundation
import SwiftData

@Model
public final class GarminRacePredictionRecord {
    public var day: String = ""
    public var time5K: Int? = nil
    public var time10K: Int? = nil
    public var timeHalfMarathon: Int? = nil
    public var timeMarathon: Int? = nil
    public var updatedAt: Date = Date.now

    public init(day: String, time5K: Int? = nil, time10K: Int? = nil, timeHalfMarathon: Int? = nil, timeMarathon: Int? = nil, updatedAt: Date = .now) {
        self.day = day
        self.time5K = time5K
        self.time10K = time10K
        self.timeHalfMarathon = timeHalfMarathon
        self.timeMarathon = timeMarathon
        self.updatedAt = updatedAt
    }
}
