import Charts
import SwiftUI

struct RaceTextContent: View {
    let summary: CompletedRaceSummary
    let phases: [RacePhaseReading]
    let page: WrittenPage

    private typealias C = WrittenViewConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSLaneConstants.groupTop) {
            WrittenTextView(title: C.coachTitle, texts: [page.parts[RacePageConstants.summary]].compactMap { $0 })
            if phases.count > 1 {
                VStack(alignment: .leading, spacing: DSSpacing.s2) {
                    VStack(alignment: .leading, spacing: 0) {
                        DSSectionTitle(C.phasesTitle)
                        Text(goalPace.map { String(format: C.phasesGoalFormat, RacesText.paceText($0)).unbrokenPace } ?? C.phasesCaption)
                            .font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                    }
                    RacePhasesChart(splits: summary.splits, goalPace: goalPace)
                    ForEach(phases) { reading in
                        if reading.id != phases.first?.id { Rectangle().fill(BrandColors.line).frame(height: 1) }
                        row(reading)
                    }
                    WrittenMarkLabel(sources: phases.compactMap { page.parts[$0.id]?.source })
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var goalPace: Double? { PageSource.goalPace(summary) }

    private func row(_ reading: RacePhaseReading) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(RacePageConstants.phaseTitles[reading.phase] ?? "")
                    Spacer(minLength: DSSpacing.s2)
                    Text(RacesText.paceText(reading.pace)).monospacedDigit()
                }
                .font(.callout.weight(.semibold))
                .foregroundStyle(BrandColors.text)
                Text(caption(reading)).font(.caption).foregroundStyle(BrandColors.dim)
            }
            if let text = page.parts[reading.id]?.text {
                Text(text.unbrokenPace).font(.callout).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, DSSpacing.s2)
        .accessibilityElement(children: .combine)
    }

    private func caption(_ reading: RacePhaseReading) -> String {
        let range = reading.first == reading.last ? String(format: C.phaseSingleFormat, reading.first) : String(format: C.phaseRangeFormat, reading.first, reading.last)
        let climb = reading.climb.flatMap { $0 >= RacePageConstants.minimumClimb ? String(format: C.phaseClimbFormat, Int($0.rounded())) : nil } ?? ""
        return range + climb
    }
}

struct RacePhasesChart: View {
    let splits: [RaceSplit]
    let goalPace: Double?

    private typealias C = WrittenViewConstants

    var body: some View {
        let paces = splits.map(\.pace) + [goalPace].compactMap { $0 }
        let fastest = paces.min() ?? 0
        let slowest = paces.max() ?? 1
        let floor = slowest + max(slowest - fastest, 1) * C.barFloorShare
        Chart {
            ForEach(splits) { split in
                BarMark(x: .value(C.kilometerLabel, String(split.index + 1)), yStart: .value(C.paceLabel, floor), yEnd: .value(C.paceLabel, split.pace))
                    .foregroundStyle(BrandColors.zone(C.raceZone))
                    .cornerRadius(C.barRadius)
                    .accessibilityLabel("\(C.kilometerLabel) \(split.index + 1)")
                    .accessibilityValue(RacesText.paceText(split.pace))
            }
            if let goalPace {
                RuleMark(y: .value(C.paceLabel, goalPace))
                    .foregroundStyle(BrandColors.marker)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
        }
        .chartYScale(domain: .automatic(includesZero: false, reversed: true))
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: ticks) { _ in AxisValueLabel().foregroundStyle(BrandColors.dim) }
        }
        .frame(height: C.chartHeight)
    }

    private var ticks: [String] {
        let step = max(1, Int((Double(splits.count) / Double(C.maxKilometerTicks)).rounded(.up)))
        return splits.map { $0.index + 1 }.filter { step == 1 || $0 % step == 0 }.map(String.init)
    }
}
