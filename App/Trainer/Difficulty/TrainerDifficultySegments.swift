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

struct TrainerIntensityPill: View {
    let intensity: TrainerIntensity

    var body: some View {
        HStack(spacing: DSSpacing.s1 + 2) {
            TrainerIntensityFill(intensity: intensity, shape: RoundedRectangle(cornerRadius: TrainerDifficultyConstants.pillSwatchRadius))
                .frame(width: TrainerDifficultyConstants.pillDot, height: TrainerDifficultyConstants.pillDot)
            Text(TrainerDifficultyText.pillTitle(intensity)).font(.footnote.weight(.semibold)).foregroundStyle(BrandColors.text)
        }
        .padding(.horizontal, DSChipConstants.horizontalPadding)
        .frame(height: DSChipConstants.height)
        .background(BrandColors.track, in: Capsule())
        .fixedSize()
    }
}

struct TrainerIntensityLine: View {
    let intensity: TrainerIntensity
    var note: String?

    var body: some View {
        HStack(alignment: .center) {
            Text(TrainerDifficultyConstants.intensityLabel).font(.footnote).foregroundStyle(BrandColors.dim)
            Spacer(minLength: DSSpacing.s2)
            if let note { Text(note).font(.footnote).foregroundStyle(BrandColors.dim) }
            TrainerIntensityPill(intensity: intensity)
        }
        .accessibilityElement(children: .combine)
    }
}

struct TrainerLoadLine: View {
    let score: Int
    var caption: String = TrainerDifficultyConstants.outOf

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(TrainerDifficultyConstants.loadLabel).font(.footnote).foregroundStyle(BrandColors.dim)
            Spacer(minLength: DSSpacing.s2)
            HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s1 + 2) {
                Text("\(score)").font(BrandFonts.number(TrainerDifficultyConstants.blockScoreSize)).foregroundStyle(BrandColors.text)
                Text(caption).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
