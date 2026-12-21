import SwiftUI

private typealias C = GarminKeyHelpConstants

struct GarminKeyHelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                GarminKeyHelpContent()
                    .padding(BrandConstants.screenPadding)
            }
            .background(BrandBackground())
            .navigationTitle(C.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(C.done) { dismiss() } }
            }
        }
    }
}

struct GarminKeyHelpContent: View {
    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s3) {
            Text(C.intro).font(.subheadline).foregroundStyle(BrandColors.text).fixedSize(horizontal: false, vertical: true)
            DSLaneGroup {
                ForEach(C.facts, id: \.self) { DSLane(title: $0) }
            }
            DSLaneGroup(title: C.stepsTitle) {
                ForEach(C.steps) { step in stepRow(step) }
            }
            Text(C.caption).font(.caption2).foregroundStyle(BrandColors.dim)
            Link(destination: AppConstants.createKeyURL) {
                Label(C.openButton, systemImage: "arrow.up.forward.app")
            }
            .buttonStyle(.ds(.primary))
        }
    }

    private func stepRow(_ step: GarminKeyHelpStep) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            DSLane(title: C.stepTitle(step), detail: step.detail)
            GarminKeyHelpIllustrationView(illustration: step.illustration)
                .padding(.bottom, DSSpacing.s3)
        }
    }
}
