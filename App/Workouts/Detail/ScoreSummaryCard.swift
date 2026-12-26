import SwiftUI

struct ScoreBreakdown: View {
    let rows: [ScoreRowData]
    var isWide = false

    var body: some View {
        DSFold(
            title: WorkoutDetailConstants.scoreDisclosureTitle, detail: rows.compactMap(\.pointsText).joined(separator: ScoreConstants.pointsSeparator), titleFont: .subheadline
        ) {
            ScoreSummaryCard(rows: rows, isWide: isWide)
        }
    }
}

struct ScoreSummaryCard: View {
    let rows: [ScoreRowData]
    var isWide = false

    var body: some View {
        let layout = isWide ? AnyLayout(HStackLayout(alignment: .top, spacing: DSSpacing.s6)) : AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s4))
        layout {
            ForEach(rows) { part($0) }
        }
        .padding(DSSpacing.s4)
        .background(BrandColors.card, in: .dsInner)
    }

    private func part(_ row: ScoreRowData) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                Text(row.name).font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
                if let points = row.pointsText {
                    Text(points)
                        .font(BrandFonts.number(DSLaneConstants.valueSize))
                        .foregroundStyle(row.points < row.maximum ? BrandColors.text : BrandColors.ready)
                }
            }
            .foregroundStyle(row.isIncluded ? BrandColors.text : BrandColors.dim)
            if row.isIncluded, let detail = ScoreConstants.partDetails[row.part] {
                Text(detail).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            if let reason = row.reasonText {
                Text(reason).font(.footnote).foregroundStyle(row.isIncluded ? BrandColors.text : BrandColors.dim)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct WorkoutScoreOval: View {
    let score: Int
    var activityId: Int64?
    var width = DSTrackOvalConstants.regularWidth
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress = 1.0
    @State private var rippleTrigger = 0

    private var isPerfect: Bool { score >= ScoreConstants.perfectScore }

    var body: some View {
        AnimatedScoreGauge(score: score, progress: progress, size: width)
            .background {
                if isPerfect {
                    ripple(delay: 0)
                    ripple(delay: ScoreConstants.rippleSecondDelay)
                }
            }
            .onAppear(perform: celebrate)
            .sensoryFeedback(.success, trigger: rippleTrigger)
    }

    private func ripple(delay: Double) -> some View {
        DSTrackOvalShape()
            .stroke(BrandColors.accentFill, lineWidth: ScoreConstants.rippleLineWidth)
            .frame(width: width, height: width * DSTrackOvalConstants.heightRatio)
            .keyframeAnimator(initialValue: RippleFrame(), trigger: rippleTrigger) { content, frame in
                content.scaleEffect(frame.scale).opacity(frame.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.opacity) {
                    LinearKeyframe(0, duration: ScoreConstants.fillDuration + delay)
                    LinearKeyframe(ScoreConstants.rippleOpacity, duration: 0.01)
                    LinearKeyframe(0, duration: ScoreConstants.rippleDuration, timingCurve: .easeOut)
                }
                KeyframeTrack(\.scale) {
                    LinearKeyframe(1, duration: ScoreConstants.fillDuration + delay)
                    LinearKeyframe(ScoreConstants.rippleOvalScale, duration: ScoreConstants.rippleDuration, timingCurve: .easeOut)
                }
            }
            .allowsHitTesting(false)
    }

    private func celebrate() {
        guard !reduceMotion, let activityId, ScoreCelebration.claimFirstTime(.detail, activityId: activityId) else { return }
        progress = 0
        withAnimation(.timingCurve(0.3, 0.7, 0.3, 1, duration: ScoreConstants.fillDuration)) {
            progress = 1
        }
        if isPerfect { rippleTrigger += 1 }
    }
}
