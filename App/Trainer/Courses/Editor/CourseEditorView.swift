import SwiftUI

struct CourseEditorView: View {
    @Environment(AppModel.self) private var app
    @State private var model: CourseEditorModel?
    var sketch: CourseSketch?
    let onClose: () -> Void

    var body: some View {
        Group {
            if let model {
                CourseEditorPage(model: model, onClose: onClose)
            } else {
                BrandBackground()
            }
        }
        .navigationTitle(sketch.map(CourseSketchText.name) ?? CourseEditorText.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard model == nil else { return }
            var start = sketch?.taps.first?.point
            if start == nil { start = await CourseEditorStart.find(container: app.container, courses: app.trainer.courseLibrary.courses) }
            model = CourseEditorModel(
                router: AppleCourseRouter(), start: start, elevating: CourseRunElevation(container: app.container),
                crossings: CourseCrossingSource(), store: CourseStore(app: app), sketches: app.courseSketches, sketch: sketch
            )
        }
    }
}

struct CourseEditorPage: View {
    let model: CourseEditorModel
    let onClose: () -> Void
    @State private var confirmsLeaving = false

    private typealias C = CourseEditorConstants

    var body: some View {
        CourseEditorFrame {
            CourseDrawingMap(model: model)
        } panel: {
            CourseEditorPanel(model: model, onClose: onClose)
        }
        .navigationBarBackButtonHidden(model.hasUnsavedWork)
        .toolbar {
            if model.hasUnsavedWork {
                ToolbarItem(placement: .topBarLeading) {
                    Button { confirmsLeaving = true } label: { Image(systemName: C.backSymbol) }
                        .tint(BrandColors.text)
                        .accessibilityLabel(CourseEditorText.back)
                }
            }
        }
        .dsConfirmation(isPresented: $confirmsLeaving, content: model.sketch == nil ? CourseSketchText.leaveNew : CourseSketchText.leaveSketch, onSave: {
            if model.saveSketch() { onClose() }
        }, onConfirm: {
            model.stop()
            onClose()
        })
        .modifier(CourseSketchMenu(model: model, onClose: onClose))
        .onAppear { model.retryElevation() }
        .navigationDestination(isPresented: Binding(get: { model.phase != .drawing }, set: { if !$0 { model.backToDrawing() } })) {
            CourseMarksView(model: model, onClose: onClose)
        }
    }
}
