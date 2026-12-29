import SwiftUI

struct CourseEditorView: View {
    @Environment(AppModel.self) private var app
    @State private var model: CourseEditorModel?
    let onClose: () -> Void

    var body: some View {
        Group {
            if let model {
                CourseEditorPage(model: model, onClose: onClose)
            } else {
                BrandBackground()
            }
        }
        .navigationTitle(CourseEditorText.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard model == nil else { return }
            let start = await CourseEditorStart.find(container: app.container, courses: app.trainer.courseLibrary.courses)
            model = CourseEditorModel(
                router: AppleCourseRouter(), start: start, elevating: CourseRunElevation(container: app.container),
                crossings: CourseCrossingSource(), store: CourseStore(app: app)
            )
        }
    }
}

struct CourseEditorPage: View {
    let model: CourseEditorModel
    let onClose: () -> Void
    @State private var confirmsDiscard = false

    private typealias C = CourseEditorConstants

    var body: some View {
        CourseEditorFrame {
            CourseDrawingMap(model: model)
        } panel: {
            CourseEditorPanel(model: model)
        }
        .navigationBarBackButtonHidden(model.canUndo)
        .toolbar {
            if model.canUndo {
                ToolbarItem(placement: .topBarLeading) {
                    Button { confirmsDiscard = true } label: { Image(systemName: C.backSymbol) }
                        .tint(BrandColors.text)
                        .accessibilityLabel(CourseEditorText.back)
                }
            }
        }
        .dsConfirmation(isPresented: $confirmsDiscard, content: CourseEditorText.discard) {
            model.stop()
            onClose()
        }
        .onAppear { model.retryElevation() }
        .navigationDestination(isPresented: Binding(get: { model.phase != .drawing }, set: { if !$0 { model.backToDrawing() } })) {
            CourseMarksView(model: model, onClose: onClose)
        }
    }
}
