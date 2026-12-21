import Foundation
import Insights
import SwiftUI
import Testing
@testable import loop

@Suite struct PredictionRecordTests {
    private func record(_ meters: Double, _ seconds: Double) -> PersonalRecord {
        PersonalRecord(label: "", seconds: seconds, date: .now, source: "", meters: meters, activityId: 1)
    }

    @Test func fasterThanTheRecordIsHighlighted() {
        let result = EvolutionText.recordComparison(predicted: 211, meters: 1_000, records: [record(1_000, 218)])
        #expect(result?.text == "★ 7 s abaixo do RP 3:38")
        #expect(result?.beats == true)
        let marathon = EvolutionText.recordComparison(predicted: 11_358, meters: 42_195, records: [record(42_195, 11_645)])
        #expect(marathon?.text == "★ 4:47 abaixo do RP 3:14:05")
    }

    @Test func slowerOrEqualIsPlain() {
        let slower = EvolutionText.recordComparison(predicted: 675, meters: 3_000, records: [record(3_000, 674)])
        #expect(slower?.text == "1 s acima do RP 11:14")
        #expect(slower?.beats == false)
        let equal = EvolutionText.recordComparison(predicted: 674, meters: 3_000, records: [record(3_000, 674)])
        #expect(equal?.text == "igual ao RP 11:14")
        #expect(equal?.beats == false)
    }

    @Test func withoutRecordSaysSo() {
        let none = EvolutionText.recordComparison(predicted: 675, meters: 3_000, records: [record(5_000, 1_179)])
        #expect(none?.text == "sem RP ainda")
        #expect(none?.beats == false)
    }
}
