import SwiftUI

struct ScoreSummaryCard: View {
    let value: Int
    let rows: [ScoreRowData]
    var showsLabel = true

    var body: some View {
        DSLaneGroup(title: showsLabel ? String(format: ScoreConstants.groupTitleFormat, value) : nil) {
            ForEach(rows) { row in
                if row.isIncluded {
                    DSLane(title: row.name, detail: row.reasonText, value: row.pointsText ?? "", color: row.points < row.maximum ? BrandColors.text : BrandColors.ready)
                } else {
                    DSLane(title: row.name, detail: row.reasonText, dimmed: true)
                }
            }
        }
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
