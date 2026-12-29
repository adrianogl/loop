import SwiftUI

struct CourseSketchCardView: View {
    let sketch: CourseSketch

    private typealias C = CourseSketchConstants

    var body: some View {
        HStack(spacing: CourseConstants.cardRowSpacing) {
            CourseThumbnail(points: CourseEditorGeometry.outline(sketch), dash: C.traceDash, emptySymbol: C.emptySymbol)
            VStack(alignment: .leading, spacing: CourseConstants.cardTextSpacing) {
                Text(CourseSketchText.name(sketch)).font(.headline).foregroundStyle(BrandColors.text)
                Text(CourseSketchText.detail(sketch)).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            CardLinkChevron()
        }
        .brandCard()
    }
}
