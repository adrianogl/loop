import SwiftUI

struct ScoreBreakdown: View {
    let card: ScoreCardData
    var isWide = false

    var body: some View {
        DSFold(
            title: WorkoutDetailConstants.scoreDisclosureTitle, detail: card.rows.compactMap(\.pointsText).joined(separator: ScoreConstants.pointsSeparator), titleFont: .subheadline
        ) {
            ScoreSummaryCard(card: card, isWide: isWide)
        }
    }
}

struct ScoreSummaryCard: View {
    let card: ScoreCardData
    var isWide = false

    private typealias C = ScoreDetailConstants

    var body: some View {
        let layout = isWide ? AnyLayout(HStackLayout(alignment: .top, spacing: DSSpacing.s6)) : AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s6))
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            VStack(alignment: .leading, spacing: 2) {
                Text(card.lead.title).font(.headline)
                if let text = card.lead.text { Text(text).font(.subheadline) }
            }
            .foregroundStyle(BrandColors.text)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            Rectangle().fill(BrandColors.line).frame(height: 1)
            layout {
                ForEach(card.rows) { part($0) }
            }
            Rectangle().fill(BrandColors.line).frame(height: 1)
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
                Text(card.sum).font(.subheadline.monospacedDigit())
                Spacer(minLength: 0)
                Text("\(card.value)").font(BrandFonts.number(DSLaneConstants.valueSize))
            }
            .foregroundStyle(BrandColors.text)
            .accessibilityElement(children: .combine)
        }
        .padding(DSSpacing.s4)
        .background(BrandColors.card, in: .dsInner)
    }

    private func part(_ row: ScoreRowData) -> some View {
        let detail = card.details[row.part] ?? ScorePartDetail()
        return VStack(alignment: .leading, spacing: DSSpacing.s2) {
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
            .accessibilityElement(children: .combine)
            if let scale = detail.scale {
                ScoreScaleView(scale: scale)
            } else if row.isIncluded {
                DSProgressBar(value: row.points / row.maximum, height: C.scaleHeight).frame(height: C.scaleThumb)
            } else if let reason = row.reasonText {
                Text(reason).font(.footnote).foregroundStyle(BrandColors.dim)
            }
            if let sentence = detail.sentence {
                Text(sentence).font(.subheadline).foregroundStyle(row.isIncluded ? BrandColors.text : BrandColors.dim)
            }
            if let table = detail.table { ScoreTableView(table: table) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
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
