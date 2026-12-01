import Metrics
import SwiftUI

struct CourseDetailView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let courseId: String
    @State private var name = ""
    @State private var confirmsDelete = false

    private var model: TrainerModel { app.trainer }
    private var course: SavedCourse? { model.courseLibrary.course(courseId) }

    var body: some View {
        ScrollView {
            if let course {
                VStack(alignment: .leading, spacing: CourseConstants.cardSpacing) {
                    CourseCardView(course: course, bindings: CourseResolver.bindingLabels(course, library: model.courseLibrary))
                    VStack(spacing: 0) {
                        TrainerPlanRow(title: CourseText.nicknameLabel, showsDivider: false) {
                            TextField(CourseText.nicknameLabel, text: $name)
                                .multilineTextAlignment(.trailing)
                                .foregroundStyle(BrandColors.text)
                                .onSubmit { rename() }
                        }
                        TrainerPlanRow(title: CourseText.typeLabel) {
                            Picker(CourseText.typeLabel, selection: Binding(get: { course.kind }, set: { kind in
                                var updated = course
                                updated.kind = kind
                                model.updateCourse(updated)
                            })) {
                                ForEach(CourseKind.allCases, id: \.self) { Text(CourseText.kindName($0)).tag($0) }
                            }
                            .labelsHidden()
                        }
                        TrainerPlanRow(title: CourseText.originLabel, value: course.origin == .garmin ? CourseText.garmin : CourseText.appOnly)
                    }
                    .brandCard()
                    Button(CourseText.delete, role: .destructive) { confirmsDelete = true }
                        .buttonStyle(.ds(.destructive))
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .onAppear { name = course.name }
                .onDisappear { rename() }
            }
        }
        .background(BrandBackground())
        .navigationTitle(course?.name ?? CourseText.title)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(CourseText.delete, isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button(CourseText.delete, role: .destructive) {
                model.removeCourse(courseId)
                dismiss()
            }
            Button(CourseText.cancel, role: .cancel) {}
        } message: {
            Text(CourseText.deleteMessage)
        }
    }

    private func rename() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, var updated = model.courseLibrary.course(courseId), trimmed != updated.name else { return }
        updated.name = trimmed
        model.updateCourse(updated)
    }
}
