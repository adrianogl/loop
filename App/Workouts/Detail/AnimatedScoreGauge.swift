import SwiftUI

struct AnimatedScoreGauge: View, Animatable {
    let score: Int
    var progress: Double
    let size: Double

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        DSTrackOval(
            state: .score(score),
            width: size,
            scale: .workout,
            highlightsPerfect: progress >= 1,
            progress: progress,
            accessibilityName: ScoreConstants.breakdownTitle
        )
        .accessibilityLabel("\(ScoreConstants.breakdownTitle) \(score) de 100")
    }
}
