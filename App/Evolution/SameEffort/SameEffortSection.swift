import Insights
import SwiftUI

struct SameEffortSection: View {
    let report: SameEffortReport
    let comparison: String

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    private typealias C = SameEffortViewConstants
    private var sideBySide: Bool { sizeClass == .regular && !typeSize.isAccessibilitySize }

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            DSExplainedTitle(C.title, items: ExplanationConstants.sameEffort, trailing: comparison)
            VStack(spacing: 0) {
                if sideBySide {
                    if !report.progress.isEmpty {
                        HStack(spacing: 0) {
                            ForEach(report.progress, id: \.kind) { progress in
                                let isLeading = progress.kind == report.progress.first?.kind
                                SameEffortBlock(progress: progress)
                                    .padding(.leading, isLeading ? 0 : DSSpacing.s5)
                                    .padding(.trailing, isLeading && report.progress.count > 1 ? DSSpacing.s5 : 0)
                                    .overlay(alignment: .leading) {
                                        if !isLeading { Rectangle().fill(BrandColors.line).frame(width: EvolutionBlockConstants.lineWidth) }
                                    }
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .overlay(alignment: .top) { line }
                    }
                } else {
                    ForEach(report.progress, id: \.kind) { progress in
                        SameEffortBlock(progress: progress).overlay(alignment: .top) { line }
                    }
                }
                if let endurance = report.endurance {
                    LongRunBlock(endurance: endurance, isWide: sideBySide).overlay(alignment: .top) { line }
                }
            }
        }
    }

    private var line: some View { Rectangle().fill(BrandColors.line).frame(height: EvolutionBlockConstants.lineWidth) }
}
