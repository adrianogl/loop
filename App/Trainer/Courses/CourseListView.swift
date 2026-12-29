import SwiftUI

struct CourseListView: View {
    @Environment(AppModel.self) private var app
    @State private var isCreating = false
    @State private var sketchId: String?

    private var model: TrainerModel { app.trainer }
    private var library: CourseLibrary { model.courseLibrary }
    private var sketches: [CourseSketch] { app.courseSketches.sketches }

    var body: some View {
        TrainerPlanPageFrame(title: CourseText.title) {
            Text(library.courses.isEmpty ? CourseText.empty : CourseText.intro).font(.subheadline).foregroundStyle(BrandColors.text)
            if !sketches.isEmpty {
                DSSectionTitle(CourseSketchText.group).padding(.top, DSSpacing.s2)
                ForEach(sketches) { sketch in
                    Button { sketchId = sketch.id } label: { CourseSketchCardView(sketch: sketch) }
                        .buttonStyle(.cardLink)
                }
                if !library.courses.isEmpty { DSSectionTitle(CourseSketchText.savedGroup).padding(.top, DSSpacing.s2) }
            }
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
        .navigationDestination(item: $sketchId) { id in
            CourseSketchEditorView(id: id) { sketchId = nil }
        }
        .task {
            guard let client = app.garminAccount.client else { return }
            await model.joinAppOnlyCourses(client: client)
        }
    }

    @ViewBuilder
    private var bindings: some View {
        DSLaneGroup(title: CourseText.byTypeGroup) {
            ForEach(CourseWorkoutType.allCases) { type in
                NavigationLink {
                    CourseBindingPickerView(type: type)
                } label: {
                    typeLane(type)
                }
                .buttonStyle(.plain)
            }
        }
        DSLaneGroup(title: CourseText.byDayGroup) {
            ForEach(library.dayBindings) { binding in
                NavigationLink {
                    CourseBindingPickerView(type: binding.type, weekday: binding.weekday)
                } label: {
                    bindingLane(CourseText.dayBindingTitle(binding), courses: library.courses(binding.courseIds))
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

    @ViewBuilder
    private func typeLane(_ type: CourseWorkoutType) -> some View {
        if library.typeBindings[type] == nil, let parent = CourseResolver.inherited(type), library.typeBindings[parent] != nil {
            DSLane(title: CourseText.typeName(type), value: CourseText.inheritedValue(parent), color: BrandColors.dim, style: .text, showsChevron: true)
        } else {
            bindingLane(CourseText.typeName(type), courses: library.courses(library.typeBindings[type] ?? []))
        }
    }

    private func bindingLane(_ title: String, courses: [SavedCourse]) -> some View {
        DSLane(title: title, value: CourseText.bindingValue(courses), color: courses.isEmpty ? BrandColors.dim : BrandColors.text, style: .text, showsChevron: true)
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
                        CourseBindingPickerView(type: day.type, weekday: day.weekday)
                    } label: {
                        DSLane(title: CourseText.dayPickerRow(day.weekday, type: day.type), showsChevron: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
