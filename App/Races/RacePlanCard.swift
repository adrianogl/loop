import Charts
import GarminAPI
import WorkoutAnalysis
import SwiftUI

struct RacePlanCard: View {
    let comparison: RacePlanComparison
    let resultSeconds: Double?
    let eveSeconds: Double?
    let onChange: () -> Void

    private typealias C = RacePlanConstants

    var body: some View {
        Text(comparison.verdict).font(.subheadline).foregroundStyle(BrandColors.text)
            .fixedSize(horizontal: false, vertical: true)
        DSLaneGroup {
            DSLane(title: C.yourTime, value: resultSeconds.map(WorkoutFormat.clock) ?? C.missing)
            DSLane(title: comparison.sourceName == nil ? C.appStrategyLabel : C.paceProLabel, value: comparison.planSeconds.map(WorkoutFormat.clock) ?? C.missing)
            DSLane(title: C.eveLabel, value: eveSeconds.map(WorkoutFormat.clock) ?? C.missing)
            Button(action: onChange) {
                DSLane(title: C.planPrefix + (comparison.sourceName ?? C.useAppStrategy)) {
                    Text(C.change).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent)
                }
                .frame(minHeight: DSLaneConstants.minHeight)
            }
            .buttonStyle(.plain)
        }
        DSSectionTitle(C.cumulativeTitle).padding(.top, DSLaneConstants.groupTop)
        chart
        DSSectionTitle(C.tableTitle).padding(.top, DSLaneConstants.groupTop)
        table
    }

    private var chart: some View {
        Chart(comparison.rows) { row in
            BarMark(x: .value("Km", "\(row.index + 1)"), y: .value("Diferença", row.cumulative))
                .foregroundStyle(row.cumulative > 0 ? BrandColors.attention : BrandColors.neutralBar)
                .cornerRadius(3)
            RuleMark(y: .value("Plano", 0)).foregroundStyle(BrandColors.marker)
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                AxisValueLabel {
                    if let seconds = value.as(Double.self) { Text(RacePlanComparisonBuilder.signedGap(seconds)).font(.caption2).foregroundStyle(BrandColors.dim) }
                }
            }
        }
        .chartXAxis {
            AxisMarks { _ in AxisValueLabel().foregroundStyle(BrandColors.dim) }
        }
        .frame(height: C.chartHeight)
    }

    private var table: some View {
        Grid(alignment: .trailing, horizontalSpacing: 8, verticalSpacing: 6) {
            GridRow {
                ForEach(Array(C.columns.enumerated()), id: \.offset) { index, title in
                    Text(title).font(.caption2.weight(.semibold)).textCase(.uppercase).foregroundStyle(BrandColors.dim)
                        .frame(maxWidth: .infinity, alignment: index == 0 ? .leading : .trailing)
                        .gridColumnAlignment(index == 0 ? .leading : .trailing)
                }
            }
            ForEach(comparison.rows) { row in
                GridRow {
                    HStack(spacing: 4) {
                        Text("\(row.index + 1)").foregroundStyle(BrandColors.text)
                        if row.hasWater {
                            Text(C.waterTag)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(C.waterColor)
                                .padding(.horizontal, 5)
                                .background(C.waterColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                        }
                    }
                    Text(WorkoutFormat.clock(row.planned)).foregroundStyle(BrandColors.dim)
                    Text(WorkoutFormat.clock(row.done)).foregroundStyle(BrandColors.text)
                    Text(RacePlanComparisonBuilder.signedGap(row.delta)).foregroundStyle(color(row.delta))
                    Text((row.cumulative > 0 ? DSStateTone.attention.mark : C.aheadMark) + DSStateBadgeConstants.separator + RacePlanComparisonBuilder.signedGap(row.cumulative)).foregroundStyle(row.cumulative > 0 ? BrandColors.attentionText : BrandColors.ready)
                }
                .font(BrandFonts.number(13))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func color(_ delta: Double) -> Color {
        delta > C.evenTolerance ? BrandColors.attentionText : delta < -C.evenTolerance ? BrandColors.ready : BrandColors.dim
    }
}

struct RacePlanPickerSheet: View {
    let summaries: [PaceProSummary]
    let selected: Int64?
    let onPick: (Int64?) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                DSLaneGroup {
                    DSLaneCheck(title: RacePlanConstants.useAppStrategy, checked: selected == nil) { onPick(0); dismiss() }
                    ForEach(summaries) { summary in
                        DSLaneCheck(title: summary.name, detail: [RacesText.distanceText(summary.distance), summary.goalSeconds.map(WorkoutFormat.clock)].compactMap { $0 }.joined(separator: RacePlanConstants.detailSeparator), checked: selected == summary.id) {
                            onPick(summary.id)
                            dismiss()
                        }
                    }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
            }
            .background(BrandColors.background)
            .navigationTitle(RacePlanConstants.pickerTitle)
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium])
    }
}
