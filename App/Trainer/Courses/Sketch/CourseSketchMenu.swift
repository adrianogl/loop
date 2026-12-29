import SwiftUI

struct CourseSketchMenu: ViewModifier {
    let model: CourseEditorModel
    let onClose: () -> Void
    @State private var confirmsDelete = false

    func body(content: Content) -> some View {
        content
            .toolbar {
                if model.sketch != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button(CourseSketchText.delete, role: .destructive) { confirmsDelete = true }
                        } label: {
                            Image(systemName: TrainerPlanScreenConstants.menuSymbol)
                        }
                        .accessibilityLabel(CourseSketchText.menu)
                        .disabled(model.isLocked)
                    }
                }
            }
            .dsConfirmation(isPresented: $confirmsDelete, content: CourseSketchText.deleteConfirmation) {
                if model.removeSketch() { onClose() }
            }
    }
}

struct CourseSketchButton: View {
    let model: CourseEditorModel
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Button(CourseSketchText.save) {
                if model.saveSketch() { onClose() }
            }
            .buttonStyle(.ds(.text))
            .frame(maxWidth: .infinity, minHeight: CourseEditorConstants.toolHeight)
            .contentShape(Rectangle())
            .disabled(!model.canSaveSketch)
            if model.sketchFailed {
                DSStatusLine(tone: .bad, text: CourseSketchText.saveFailed)
            }
        }
    }
}
