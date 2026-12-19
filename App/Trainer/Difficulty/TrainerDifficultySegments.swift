import SwiftUI

struct TrainerDifficultySegments: View {
    let score: Int
    let color: Color

    var body: some View {
        let C = TrainerDifficultyConstants.self
        HStack(spacing: C.segmentSpacing) {
            ForEach(0..<C.segments, id: \.self) { index in
                Capsule()
                    .fill(index < score ? color : BrandColors.line)
                    .frame(height: C.segmentHeight)
            }
        }
        .accessibilityHidden(true)
    }
}

struct TrainerDifficultyScoreLine: View {
    let label: String
    let score: Int?
    let caption: String?
    var size: CGFloat = TrainerDifficultyConstants.blockScoreSize

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.footnote).foregroundStyle(BrandColors.dim)
            Spacer(minLength: DSSpacing.s2)
            if let score {
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s1 + 2) {
                    Text("\(score)").font(BrandFonts.number(size)).foregroundStyle(TrainerDifficultyStyle.text(score))
                    if let caption { Text(caption).font(.footnote).foregroundStyle(BrandColors.dim) }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
