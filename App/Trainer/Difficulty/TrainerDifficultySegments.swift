import Insights
import SwiftUI

struct TrainerDifficultySegments: View {
    let score: Int
    let color: Color
    var height: CGFloat = TrainerDifficultyConstants.segmentHeight
    var spacing: CGFloat = TrainerDifficultyConstants.segmentSpacing
    var emptyColor: Color = BrandColors.line

    var body: some View {
        let C = TrainerDifficultyConstants.self
        HStack(spacing: spacing) {
            ForEach(0..<C.segments, id: \.self) { index in
                Capsule()
                    .fill(index < score ? color : emptyColor)
                    .frame(height: height)
            }
        }
        .accessibilityHidden(true)
    }
}
