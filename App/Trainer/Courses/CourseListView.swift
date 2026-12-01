import SwiftUI

struct CourseListView: View {
    @Environment(AppModel.self) private var app

    private var model: TrainerModel { app.trainer }
    private var library: CourseLibrary { model.courseLibrary }

    var body: some View {
        TrainerPlanSheetFrame(title: CourseText.title) {
            Text(library.courses.isEmpty ? CourseText.empty : CourseText.intro).font(.footnote).foregroundStyle(BrandColors.dim)
            ForEach(library.courses) { course in
                NavigationLink { CourseDetailView(courseId: course.id) } label: {
                    CourseCardView(course: course, bindings: CourseResolver.bindingLabels(course, library: library))
                }
                .buttonStyle(.cardLink)
            }
            if !library.courses.isEmpty { bindingsCard }
            NavigationLink { CourseImportView() } label: {
                HStack {
                    Text(CourseText.addFromGarmin).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.subheadline.weight(.bold))
                }
                .foregroundStyle(BrandColors.accent)
                .contentShape(Rectangle())
            }
            .buttonStyle(.cardLink)
            .brandCard()
        }
        .task {
            guard let client = app.garminAccount.client else { return }
            await model.joinAppOnlyCourses(client: client)
        }
    }

    private var bindingsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            DSCardLabel(CourseText.bindingsLabel).padding(.bottom, 6)
            ForEach(model.planCourseTypes) { type in
                NavigationLink {
                    CoursePickerView(title: CourseText.typeName(type), courses: library.courses, selected: library.typeBindings[type]) { choice in
                        model.bindCourse(choice.courseId, type: type)
                    }
                } label: {
                    TrainerPlanRow(title: CourseText.typeName(type), value: library.course(library.typeBindings[type])?.name ?? CourseText.rowValueNone, showsChevron: true)
                }
                .buttonStyle(.plain)
            }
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
                    TrainerPlanRow(title: CourseText.dayBindingTitle(binding), value: library.course(binding.courseId)?.name ?? CourseText.rowValueNone, showsChevron: true)
                }
                .buttonStyle(.plain)
            }
            if !model.planCourseDays.isEmpty {
                NavigationLink { CourseDayBindingView() } label: {
                    TrainerPlanRow(title: CourseText.addDayBinding, value: nil, showsChevron: true)
                }
                .buttonStyle(.plain)
            }
            Text(CourseText.raceNote).font(.caption).foregroundStyle(BrandColors.dim).padding(.top, 6)
        }
        .brandCard()
    }
}

struct CourseDayBindingView: View {
    @Environment(AppModel.self) private var app

    private var model: TrainerModel { app.trainer }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(Array(model.planCourseDays.enumerated()), id: \.offset) { index, day in
                    NavigationLink {
                        CoursePickerView(
                            title: CourseText.dayPickerRow(day.weekday, type: day.type), courses: model.courseLibrary.courses, selected: nil
                        ) { choice in
                            model.bindCourse(choice.courseId, weekday: day.weekday, type: day.type)
                        }
                    } label: {
                        TrainerPlanRow(title: CourseText.dayPickerRow(day.weekday, type: day.type), value: nil, showsChevron: true, showsDivider: index > 0)
                    }
                    .buttonStyle(.plain)
                }
            }
            .brandCard()
            .padding(.horizontal, BrandConstants.screenPadding)
            .padding(.top, 8)
        }
        .background(BrandBackground())
        .navigationTitle(CourseText.chooseDayTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}
