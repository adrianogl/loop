import SwiftUI

struct CourseEditorPanel: View {
    @Bindable var model: CourseEditorModel
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            CourseEditorSummary(model: model, showsStrip: model.selection == nil)
            if model.selection == nil { drawing } else { CourseSelectionPanel(model: model) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: model.straightLegs) { old, new in
            if new > old { AccessibilityNotification.Announcement(CourseEditorText.routeFailed).post() }
        }
    }

    private var drawing: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            if let notice = CourseEditorText.straightNotice(count: model.straightLegs, isLast: model.lastLegIsStraight) {
                DSStatusLine(tone: .attention, text: notice)
            }
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSSegmentBar(options: CourseEditorText.kindOptions, selection: $model.kind, neutral: true)
                Text(CourseEditorText.kindNote(model.kind))
                    .font(.footnote)
                    .foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: DSSpacing.s1) {
                Button(CourseEditorText.continueButton) { model.continueToMarks() }
                    .buttonStyle(.ds(.primary))
                    .disabled(!model.canContinue)
                CourseSketchButton(model: model, onClose: onClose)
            }
        }
    }
}
