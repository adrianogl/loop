import SwiftUI

struct CourseListView: View {
    @Environment(AppModel.self) private var app
    @State private var isCreating = false

    private var model: TrainerModel { app.trainer }
    private var library: CourseLibrary { model.courseLibrary }

    var body: some View {
        TrainerPlanPageFrame(title: CourseText.title) {
            Text(library.courses.isEmpty ? CourseText.empty : CourseText.intro).font(.subheadline).foregroundStyle(BrandColors.text)
            ForEach(library.courses) { course in
                NavigationLink { CourseDetailView(courseId: course.id) } label: {
                    CourseCardView(course: course, bindings: CourseResolver.bindingLabels(course, library: library))
                }
                .buttonStyle(.cardLink)
            }
            Button(CourseEditorText.create) { isCreating = true }
                .buttonStyle(.ds(.primary))
            NavigationLink { CourseImportView() } label: {
                Text(CourseText.addFromGarmin)
            }
            .buttonStyle(.ds(.secondary))
            if !library.courses.isEmpty { bindings }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { isCreating = true } label: { Image(systemName: CourseConstants.addSymbol) }
                    .accessibilityLabel(CourseEditorText.create)
            }
        }
        .navigationDestination(isPresented: $isCreating) {
            CourseEditorView { isCreating = false }
        }
        .task {
            guard let client = app.garminAccount.client else { return }
            await model.joinAppOnlyCourses(client: client)
        }
    }

    @ViewBuilder
    private var bindings: some View {
        DSLaneGroup(title: CourseText.byTypeGroup) {
            ForEach(model.planCourseTypes) { type in
                NavigationLink {
                    CoursePickerView(title: CourseText.typeName(type), courses: library.courses, selected: library.typeBindings[type]) { choice in
                        model.bindCourse(choice.courseId, type: type)
                    }
                } label: {
                    bindingLane(CourseText.typeName(type), course: library.course(library.typeBindings[type]))
                }
                .buttonStyle(.plain)
            }
        }
        DSLaneGroup(title: CourseText.byDayGroup) {
            ForEach(library.dayBindings) { binding in
                NavigationLink {
                    CoursePickerView(title: CourseText.dayBindingTitle(binding), courses: library.courses, selected: binding.courseId, showsDefault: true) { choice in
                        if choice == .standard {
                            model.unbindDay(binding)
                        } else {
                            model.bindCourse(choice.courseId, weekday: binding.weekday, type: binding.type)
                        }
                    }
                } label: {
                    bindingLane(CourseText.dayBindingTitle(binding), course: library.course(binding.courseId))
                }
                .buttonStyle(.plain)
            }
            if !model.planCourseDays.isEmpty {
                NavigationLink { CourseDayBindingView() } label: {
                    DSLaneLink(title: CourseText.addDayBinding)
                }
                .buttonStyle(.plain)
            }
        }
        Text(CourseText.raceNote).font(.footnote).foregroundStyle(BrandColors.dim)
    }

    private func bindingLane(_ title: String, course: SavedCourse?) -> some View {
        DSLane(title: title, value: course?.name ?? CourseText.rowValueNone, color: course == nil ? BrandColors.dim : BrandColors.text, style: .text, showsChevron: true)
    }
}

struct CourseDayBindingView: View {
    @Environment(AppModel.self) private var app

    private var model: TrainerModel { app.trainer }

    var body: some View {
        TrainerPlanPageFrame(title: CourseText.chooseDayTitle) {
            DSLaneGroup(first: true) {
                ForEach(Array(model.planCourseDays.enumerated()), id: \.offset) { _, day in
                    NavigationLink {
                        CoursePickerView(
                            title: CourseText.dayPickerRow(day.weekday, type: day.type), courses: model.courseLibrary.courses, selected: nil
                        ) { choice in
                            model.bindCourse(choice.courseId, weekday: day.weekday, type: day.type)
                        }
                    } label: {
                        DSLane(title: CourseText.dayPickerRow(day.weekday, type: day.type), showsChevron: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
