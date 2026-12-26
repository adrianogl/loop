import SwiftUI

struct WorkoutAnalysisCard: View {
    let topics: [WrittenTopic]
    var more: [WrittenTopic] = []
    var next: AnalysisNext?
    let activityId: Int64
    let goalEntries: [WorkoutGoalEntry]
    var plannedMeters: Double?
    var isByBlock = true

    private typealias C = WorkoutDetailConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            DSSectionTitle(C.analysisTitle)
            SummaryTopicsView(topics: topics, more: more)
            detailedButton
            if let next { nextCard(next) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var detailedButton: some View {
        NavigationLink {
            DetailedAnalysisView(activityId: activityId, goalEntries: goalEntries, plannedMeters: plannedMeters)
        } label: {
            HStack(spacing: DSSpacing.s3) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(DetailedScreenConstants.buttonTitle).font(.callout.weight(.bold)).foregroundStyle(BrandColors.text)
                    Text(isByBlock ? DetailedScreenConstants.buttonBlocksDetail : DetailedScreenConstants.buttonKilometersDetail)
                        .font(.footnote)
                        .foregroundStyle(BrandColors.dim)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: DSSpacing.s2)
                Image(systemName: "chevron.right").font(.subheadline.weight(.bold)).foregroundStyle(BrandColors.text)
            }
            .padding(DSSpacing.s4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BrandColors.accentFill.opacity(C.detailedButtonOpacity), in: .dsInner)
            .contentShape(Rectangle())
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.cardLink)
    }

    private func nextCard(_ next: AnalysisNext) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(next.title).font(.footnote).foregroundStyle(BrandColors.dim)
            Text(next.text).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
        }
        .padding(DSSpacing.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.card, in: .dsInner)
        .accessibilityElement(children: .combine)
    }
}
