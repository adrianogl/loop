import SwiftUI

struct CourseBindingPickerView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let type: CourseWorkoutType
    var weekday: Int?

    private var model: TrainerModel { app.trainer }
    private var library: CourseLibrary { model.courseLibrary }

    var body: some View {
        let binding = weekday.flatMap { library.dayBinding(weekday: $0, type: type) }
        let marked = weekday == nil ? library.typeBindings[type] ?? [] : binding?.courseIds ?? []
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                Text(CourseText.bindingNote(type, weekday: weekday)).font(.subheadline).foregroundStyle(BrandColors.text)
                    .fixedSize(horizontal: false, vertical: true)
                DSLaneGroup {
                    if let weekday {
                        DSLaneCheck(title: CourseText.noneOption, checked: binding != nil && marked.isEmpty) {
                            model.bindNoCourse(weekday: weekday, type: type)
                        }
                        DSLaneCheck(title: CourseText.defaultOption, detail: CourseText.defaultDetail, checked: binding == nil) {
                            model.unbindDay(weekday: weekday, type: type)
                            dismiss()
                        }
                    }
                    ForEach(library.courses) { course in
                        DSLaneCheck(title: course.name, detail: detail(course), checked: marked.contains(course.id)) {
                            toggle(course.id)
                        }
                    }
                }
            }
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, DSSpacing.s2)
        }
        .background(BrandBackground())
        .navigationTitle(weekday.map { CourseText.dayPickerRow($0, type: type) } ?? CourseText.typeName(type))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func detail(_ course: SavedCourse) -> String {
        guard let need = model.hillNeed(type) else { return CourseText.summary(course) }
        return CourseText.hillSummary(course, hill: CourseResolver.hill(course, need: need))
    }

    private func toggle(_ courseId: String) {
        if let weekday {
            model.toggleCourse(courseId, weekday: weekday, type: type)
        } else {
            model.toggleCourse(courseId, type: type)
        }
    }
}
