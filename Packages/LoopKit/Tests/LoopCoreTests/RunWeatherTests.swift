import Testing
@testable import LoopCore

@Test func strongRadiationIsSunny() {
    #expect(RunWeather(temperature: 28, dewPoint: 21, radiation: 600).isSunny)
    #expect(!RunWeather(temperature: 28, dewPoint: 21, radiation: 200).isSunny)
    #expect(!RunWeather(temperature: 28, dewPoint: 21).isSunny)
}

@Test func headwindCostsMoreThanTailwindHelps() {
    #expect(WeatherAdjustment.windCost(headwind: 4) > 0)
    #expect(WeatherAdjustment.windCost(headwind: -4) < 0)
    #expect(WeatherAdjustment.windCost(headwind: 4) > -WeatherAdjustment.windCost(headwind: -4))
}
