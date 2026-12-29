import SwiftUI

struct CourseSketchEditorView: View {
    @Environment(AppModel.self) private var app
    let id: String
    let onClose: () -> Void
    @State private var opened: CourseSketch?

    var body: some View {
        Group {
            if let sketch = opened ?? app.courseSketches.sketch(id) {
                CourseEditorView(sketch: sketch, onClose: onClose)
            } else {
                BrandBackground()
            }
        }
        .onAppear { if opened == nil { opened = app.courseSketches.sketch(id) } }
    }
}
