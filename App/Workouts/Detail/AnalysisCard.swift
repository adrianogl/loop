import SwiftUI

struct AnalysisCard: View {
    let columns: AnalysisColumns
    let onDevice: Bool
    var title = WorkoutDetailConstants.analysisTitle
    var expectedTitle = WorkoutDetailConstants.analysisExpected
    var showsLabel = true

    private typealias C = WorkoutDetailConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showsLabel || onDevice {
                HStack {
                    if showsLabel { DSSectionTitle(title) }
                    Spacer()
                    if onDevice { OnDeviceCaption() }
                }
                .padding(.bottom, DSSpacing.s2)
            }
            DSLaneGroup {
                if columns.negative.isEmpty, columns.positive.isEmpty, columns.expected.isEmpty {
                    DSLane(title: C.analysisNone)
                }
                ForEach(columns.negative) { item in lane(item, mark: C.analysisNegativeMark, color: BrandColors.attentionText) }
                ForEach(columns.positive) { item in lane(item, mark: C.analysisPositiveMark, color: BrandColors.accent) }
                ForEach(columns.expected) { item in lane(item, mark: C.analysisExpectedMark, color: BrandColors.dim) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func lane(_ item: AnalysisItem, mark: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s3) {
            Text(mark)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(color)
                .frame(width: C.analysisMarkWidth, alignment: .leading)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DSSpacing.s1) {
                Text(item.text)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let evidence = item.evidence {
                    Text(evidence)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(BrandColors.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(item.why)
                    .font(.caption)
                    .foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .padding(.horizontal, DSLaneConstants.horizontalPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}
