import Metrics
import SwiftUI
import WorkoutAnalysis

struct PaceStrategyCard: View {
    let model: NextRaceModel
    @State private var editing: PaceEditTarget?

    private typealias C = RacesConstants

    private var segments: [RaceSegment] { model.segments }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            RaceSectionHeader(title: C.segmentsTitle, detail: model.targetLabel)
            switch model.strategyState {
            case .noTarget:
                notice(C.strategyNoTarget)
            case .infeasible:
                notice(C.strategyInfeasible)
                clearButton(C.clearManual)
            case .noGPX, .ok:
                chart
                if model.strategyState == .noGPX {
                    Text(C.attentionMark + C.strategyNoGPX).font(.footnote).foregroundStyle(BrandColors.attentionText)
                }
                VStack(spacing: 0) {
                    ForEach(segments, id: \.phase) { segmentLane($0) }
                    if !climbs.isEmpty {
                        DSLane(title: CoursePointsConstants.climbsTitle, detail: climbs.joined(separator: "\n"))
                    }
                    DSFold(title: C.kmFoldTitle) { table }
                }
            }
        }
        .sheet(item: $editing) { target in
            PaceEditor(plan: target.plan, model: model)
                .presentationDetents([.height(C.paceEditorHeight)])
        }
    }

    private var climbs: [String] {
        CoursePointsBuilder.climbs(model.profile ?? []).map(RacesText.climb)
    }

    private func notice(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(BrandColors.dim)
    }

    private func clearButton(_ title: String) -> some View {
        Button(title) { model.clearManualPaces() }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(BrandColors.accent)
            .frame(minHeight: DSLaneConstants.minHeight)
    }

    private var chart: some View {
        VStack(spacing: DSSpacing.s1) {
            paceBars
            if model.strategyState == .ok {
                RaceAltitudeChart(points: model.profile ?? [])
            }
            RaceAxisLayout {
                ForEach(RaceAxisBuilder.kilometers(model.strategy.count), id: \.text) { label in
                    Text(label.text)
                        .font(.footnote)
                        .foregroundStyle(BrandColors.dim)
                        .lineLimit(1)
                        .layoutValue(key: RaceAxisPosition.self, value: label.position)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .padding(.bottom, DSSpacing.s2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(RacesText.segmentsSpoken(segments))
    }

    private var paceBars: some View {
        let paces = model.strategy.map(\.pace)
        let slowest = paces.max() ?? 0
        let spread = max(slowest - (paces.min() ?? 0), 1)
        return HStack(alignment: .bottom, spacing: paces.count > C.strategyDenseCount ? C.strategyDenseSpacing : C.strategyBarSpacing) {
            ForEach(model.strategy, id: \.index) { plan in
                UnevenRoundedRectangle(topLeadingRadius: C.strategyBarRadius, topTrailingRadius: C.strategyBarRadius, style: .continuous)
                    .fill(color(racePhase(index: plan.index, kms: paces.count)))
                    .frame(maxWidth: .infinity)
                    .frame(height: C.strategyBarsHeight * (C.strategyBarFloor + (1 - C.strategyBarFloor) * (slowest - plan.pace) / spread))
            }
        }
        .frame(height: C.strategyBarsHeight, alignment: .bottom)
    }

    private func color(_ phase: RacePhase) -> Color {
        switch phase {
        case .warmup: BrandColors.fitness
        case .steady: BrandColors.neutralBar
        case .finish: BrandColors.accentFill
        }
    }

    private func segmentLane(_ segment: RaceSegment) -> some View {
        DSLane(title: C.phaseTitles[segment.phase] ?? "", detail: RacesText.kmRange(segment)) {
            VStack(alignment: .trailing, spacing: DSLaneConstants.detailSpacing) {
                (Text(WorkoutFormat.clock(segment.pace)).foregroundStyle(BrandColors.text)
                    + Text(WorkoutConstants.paceUnit).foregroundStyle(BrandColors.dim))
                    .font(BrandFonts.number(DSLaneConstants.valueSize))
                Text(String(format: C.passesFormat, WorkoutFormat.clock(segment.elapsed)))
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
            }
        }
    }

    private var table: some View {
        VStack(alignment: .leading, spacing: 0) {
            row(C.strategyHeaders, font: .footnote, header: true)
            ForEach(segments, id: \.phase) { segment in
                Text(C.phaseTitles[segment.phase] ?? "")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(BrandColors.dim)
                    .padding(.top, DSSpacing.s4)
                ForEach(segment.plans, id: \.index) { plan in
                    Button { editing = PaceEditTarget(plan: plan) } label: {
                        row(
                            ["\(plan.index + 1)", RacesText.grade(plan.grade), WorkoutFormat.clock(plan.pace), WorkoutFormat.clock(model.elapsed(through: plan.index))],
                            font: .subheadline, manual: plan.manual
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(RacesText.kmSpoken(plan, elapsed: model.elapsed(through: plan.index)))
                    if plan.index != segment.plans.last?.index {
                        Rectangle().fill(BrandColors.line).frame(height: 1)
                    }
                }
            }
            Text(C.strategyFootnote)
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, DSSpacing.s2)
            if !model.manual.isEmpty {
                clearButton(C.recalculateAll)
            }
        }
    }

    private func row(_ cells: [String], font: Font, header: Bool = false, manual: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            Text(cells[0]).fontWeight(header ? .regular : .semibold).frame(maxWidth: .infinity, alignment: .leading)
            Text(cells[1]).foregroundStyle(BrandColors.dim).frame(maxWidth: .infinity, alignment: .trailing)
            Text(cells[2])
                .font(header ? font : BrandFonts.number(DSLaneConstants.valueSize))
                .underline(manual)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(cells[3]).foregroundStyle(BrandColors.dim).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(font.monospacedDigit())
        .foregroundStyle(header ? BrandColors.dim : BrandColors.text)
        .lineLimit(1)
        .minimumScaleFactor(C.numberScale)
        .frame(minHeight: header ? nil : DSLaneConstants.minHeight)
        .contentShape(Rectangle())
    }
}

private struct PaceEditor: View {
    let plan: KmPlan
    let model: NextRaceModel
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 5
    @State private var seconds = 0

    private var chosen: Double { Double(minutes * 60 + seconds) }

    var body: some View {
        VStack(spacing: DSSpacing.s3) {
            Text(RacesText.paceEditorCaption(plan)).font(.caption).foregroundStyle(BrandColors.dim)
            (Text(WorkoutFormat.clock(chosen)).font(BrandFonts.number(RacesConstants.paceEditorNumberSize)).foregroundStyle(BrandColors.text)
                + Text(" " + WorkoutConstants.paceUnit).font(.subheadline).foregroundStyle(BrandColors.dim))
            HStack(spacing: 0) {
                Picker("min", selection: $minutes) {
                    ForEach(RacesConstants.minPaceSeconds / 60...RacesConstants.maxPaceSeconds / 60, id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.wheel)
                Text(":")
                Picker("s", selection: $seconds) {
                    ForEach(0..<60, id: \.self) { Text(String(format: "%02d", $0)).tag($0) }
                }
                .pickerStyle(.wheel)
            }
            .frame(height: RacesConstants.paceEditorWheelHeight)
            Button(String(format: RacesConstants.paceEditorSaveFormat, WorkoutFormat.clock(chosen), plan.index + 1)) {
                model.setManualPace(chosen, at: plan.index)
                dismiss()
            }
            .buttonStyle(.ds(.primary))
            HStack {
                if plan.manual {
                    Button(RacesConstants.paceEditorClear) {
                        model.releaseManualPace(at: plan.index)
                        dismiss()
                    }
                    .foregroundStyle(BrandColors.accent)
                }
                Spacer()
                Button(RacesConstants.cancel) { dismiss() }
                    .foregroundStyle(BrandColors.dim)
            }
            .font(.subheadline.weight(.semibold))
            .frame(minHeight: DSButtonConstants.height)
        }
        .padding(DSSpacing.s5)
        .onAppear {
            let total = Int(plan.pace.rounded())
            minutes = min(max(total / 60, RacesConstants.minPaceSeconds / 60), RacesConstants.maxPaceSeconds / 60)
            seconds = total % 60
        }
    }
}
