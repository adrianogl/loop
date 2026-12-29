import SwiftUI

struct CourseSaveFailureView: View {
    let course: SavedCourse
    let bindings: [String]
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(CourseSaveText.attentionMark + CourseSaveText.failedTitle + ".")
                .font(.headline)
                .foregroundStyle(BrandColors.attentionText)
            Text(CourseSaveText.failedText(course.name)).font(.subheadline).foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            ShareLink(item: CourseSave.gpx(course), preview: SharePreview(course.name + CourseSaveConstants.gpxExtension)) {
                Text(CourseSaveText.exportButton)
            }
            .buttonStyle(.ds(.primary))
            Text(CourseSaveText.exportHint).font(.caption).foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
            Button(CourseSaveText.appOnlyButton, action: onClose)
                .buttonStyle(.ds(.secondary))
        }
        DSSectionTitle(CourseSaveText.savedTitle).padding(.top, DSSpacing.s3)
        CourseSavedCard(course: course, bindings: bindings)
        Text(CourseSaveText.appOnlyNote(course.name)).font(.caption).foregroundStyle(BrandColors.dim)
            .fixedSize(horizontal: false, vertical: true)
    }
}
