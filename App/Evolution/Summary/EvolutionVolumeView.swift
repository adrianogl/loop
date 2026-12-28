import Insights
import LoopCore
import SwiftUI

struct EvolutionVolumeView: View {
    let volume: EvolutionVolume
    let plan: TrainerPlan?

    @AppStorage(EvolutionVolumeConstants.storageKey) private var span = EvolutionVolumeSpan.week
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = 0
    @ScaledMetric(relativeTo: .title) private var numberScale = 1.0

    private typealias C = EvolutionVolumeConstants

    private var summary: EvolutionVolumeSummary { span == .week ? volume.weekly : volume.monthly }
    private var phases: [EvolutionPhaseSegment] { span == .week ? EvolutionVolumeBuilder.phases(bars: summary.bars, plan: plan) : [] }
    private var planned: Double? {
        guard span == .week, let current = summary.bars.last,
              let meters = plan?.plannedMetersByWeek()[current.start], meters > 0 else { return nil }
        return meters / EvolutionSummaryConstants.metersPerKilometer
    }
    private var peak: Double { max(summary.bars.map(\.kilometers).max() ?? 0, planned ?? 0, 1) }
    private var column: CGFloat {
        let limit = typeSize.isAccessibilitySize ? C.visibleBarsLargeType : span == .week ? C.visibleWeeks : C.visibleMonths
        return max(width / min(limit, CGFloat(max(summary.bars.count, 1))), 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            if typeSize.isAccessibilitySize {
                figures
                picker
            } else {
                HStack(alignment: .center, spacing: DSSpacing.s2) {
                    figures
                    Spacer(minLength: DSSpacing.s2)
                    picker.frame(width: C.pickerWidth)
                }
            }
            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: C.phaseTop) {
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(summary.bars) { bar($0) }
                    }
                    if !phases.isEmpty { phaseRow }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .defaultScrollAnchor(.trailing)
            .id(span)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
    }

    private var picker: some View {
        DSSegmentBar(
            options: EvolutionVolumeSpan.allCases.map { DSSegmentOption(value: $0, title: C.spanTitles[$0] ?? "") },
            selection: $span
        )
    }

    private var figures: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            Text(C.title).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
            Text(EvolutionSummaryText.volumeCaption(span: span, average: summary.average))
                .font(.caption)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
            Text(EvolutionSummaryText.kilometers(summary.recent))
                .font(BrandFonts.number(C.valueSize * numberScale))
                .foregroundStyle(BrandColors.text)
            if let change = EvolutionSummaryText.volumeChange(summary) {
                DSDelta(text: change.text, trend: change.trend)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func bar(_ bar: EvolutionVolumeBar) -> some View {
        let isCurrent = bar.id == summary.bars.last?.id
        let isLight = span == .week && plan?.week(displayedFrom: bar.start)?.isRecovery == true
        let outlined = isCurrent ? planned.map { max($0, bar.kilometers) } : nil
        let text = EvolutionSummaryText.barValue(bar.kilometers, planned: isCurrent ? planned : nil)
        let label = span == .week ? EvolutionSummaryText.shortDay(bar.start) : EvolutionSummaryText.month(bar.start)
        return VStack(spacing: DSSpacing.s1) {
            Text(text)
                .foregroundStyle(isCurrent ? BrandColors.text : BrandColors.dim)
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: C.barCorner, style: .continuous)
                    .fill(isCurrent ? BrandColors.text : BrandColors.neutralBar)
                    .opacity(isLight && !isCurrent ? C.lightOpacity : 1)
                    .frame(height: height(bar.kilometers))
                if let outlined {
                    RoundedRectangle(cornerRadius: C.barCorner, style: .continuous)
                        .strokeBorder(BrandColors.dim, style: StrokeStyle(lineWidth: C.outlineWidth, dash: C.outlineDash))
                        .frame(height: height(outlined))
                }
            }
            Text(label)
                .foregroundStyle(isCurrent ? BrandColors.text : BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption2.weight(isCurrent ? .semibold : .regular))
        .lineLimit(1)
        .minimumScaleFactor(C.labelScale)
        .padding(.horizontal, C.barSpacing / 2)
        .frame(width: column)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(format: span == .week ? C.accessibilityFormat : C.accessibilityMonthFormat, label, text))
    }

    private var phaseRow: some View {
        ZStack(alignment: .topLeading) {
            Color.clear.frame(width: column * CGFloat(summary.bars.count), height: C.phaseLineHeight)
            ForEach(phases) { phase in
                VStack(alignment: .leading, spacing: C.phaseLineHeight) {
                    Capsule()
                        .fill(phase.isCurrent ? BrandColors.accentFill : BrandColors.neutralBar)
                        .opacity(phase.isLight && !phase.isCurrent ? C.lightOpacity : 1)
                        .frame(height: C.phaseLineHeight)
                    Text(phase.name)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(phase.isCurrent ? BrandColors.text : BrandColors.dim)
                        .lineLimit(1)
                        .minimumScaleFactor(C.labelScale)
                }
                .padding(.horizontal, C.barSpacing / 2)
                .frame(width: column * CGFloat(phase.count), alignment: .leading)
                .offset(x: column * CGFloat(phase.start))
            }
        }
    }

    private func height(_ kilometers: Double) -> CGFloat {
        max(C.minimumBar, C.barsHeight * kilometers / peak)
    }
}
