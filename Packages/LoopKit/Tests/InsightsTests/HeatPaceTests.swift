import Foundation
import Testing
@testable import Insights

@Suite struct HeatPaceTests {
    @Test func weatherPicksClosestHour() {
        let hours: [(hour: Int, temperature: Double, dewPoint: Double?)] = [(5, 10, 8), (6, 11, 9), (9, 15, nil)]
        #expect(HeatPace.weather(at: 7, in: hours)?.temperature == 11)
        #expect(HeatPace.weather(at: 9, in: hours)?.dewPoint == nil)
        #expect(HeatPace.weather(at: 7, in: []) == nil)
        let tie: [(hour: Int, temperature: Double, dewPoint: Double?)] = [(8, 20, 1), (6, 10, 2)]
        #expect(HeatPace.weather(at: 7, in: tie)?.temperature == 10)
    }

    @Test func offsetIgnoresTinyHeat() {
        #expect(HeatPace.offset(300, share: 0.001) == 0)
        #expect(HeatPace.offset(300, share: 0.03) == 9)
    }
}
