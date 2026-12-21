import Testing
@testable import loop

@Suite struct MetricChartDomainTests {
    private let values = [300.0, 310, 320]

    @Test func goalBelowRangeExtendsLowerBound() throws {
        let domain = try #require(MetricChartDomain.extended(values: values, goal: 280))
        #expect(domain.lowerBound < 280)
        #expect(domain.upperBound > 320)
    }

    @Test func goalAboveRangeExtendsUpperBound() throws {
        let domain = try #require(MetricChartDomain.extended(values: values, goal: 340))
        #expect(domain.upperBound > 340)
        #expect(domain.lowerBound < 300)
    }

    @Test func goalInsideRangeKeepsAutomaticDomain() {
        #expect(MetricChartDomain.extended(values: values, goal: 310) == nil)
    }

    @Test func missingGoalKeepsAutomaticDomain() {
        #expect(MetricChartDomain.extended(values: values, goal: nil) == nil)
    }

    @Test func emptyValuesKeepAutomaticDomain() {
        #expect(MetricChartDomain.extended(values: [], goal: 300) == nil)
    }
}
