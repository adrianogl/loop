import Metrics
import SwiftUI

struct CourseDetailView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let courseId: String
    @State private var name = ""
    @State private var confirmsDelete = false
    @State private var isFindingAltitude = false

    private var model: TrainerModel { app.trainer }
    private var course: SavedCourse? { model.courseLibrary.course(courseId) }

    var body: some View {
        TrainerPlanPageFrame(title: course?.name ?? CourseText.title) {
            if let course {
                header(course)
                DSLaneGroup(title: CourseText.sectionTitle) {
                    DSLane(title: CourseText.nicknameLabel) {
                        TextField(CourseText.nicknameLabel, text: $name)
                            .multilineTextAlignment(.trailing)
                            .foregroundStyle(BrandColors.text)
                            .onSubmit { rename() }
                    }
                    DSLane(title: CourseText.typeLabel) {
                        Picker(CourseText.typeLabel, selection: Binding(get: { course.kind }, set: { kind in
                            var updated = course
                            updated.kind = kind
                            model.updateCourse(updated)
                        })) {
                            ForEach(CourseKind.allCases, id: \.self) { Text(CourseText.kindOption($0)).tag($0) }
                        }
                        .labelsHidden()
                        .tint(BrandColors.text)
                    }
                    CourseKindNote(kind: course.kind)
                    DSLane(title: CourseText.originLabel) {
                        DSChip(text: course.origin == .garmin ? CourseText.garmin : CourseText.appOnly)
                    }
                }
                .onAppear { name = course.name }
                .onDisappear { rename() }
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(CourseText.delete, role: .destructive) { confirmsDelete = true }
                } label: {
                    Image(systemName: TrainerPlanScreenConstants.menuSymbol)
                }
            }
        }
        .task(id: courseId) {
            isFindingAltitude = true
            await model.fillAltitude(of: courseId, using: CourseRunElevation(container: app.container))
            isFindingAltitude = false
        }
        .dsConfirmation(isPresented: $confirmsDelete, content: CourseText.deleteConfirmation) {
            model.removeCourse(courseId)
            dismiss()
        }
    }

    @ViewBuilder
    private func header(_ course: SavedCourse) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            Text(CourseText.nominal(course)).font(BrandFonts.number(CourseConstants.distanceSize)).foregroundStyle(BrandColors.text)
            Text(climb(course)).font(.subheadline).foregroundStyle(BrandColors.dim)
        }
        Text(CourseText.measured(course)).font(.subheadline).foregroundStyle(BrandColors.dim)
        CourseDetailRoute(course: course).equatable()
    }

    private func climb(_ course: SavedCourse) -> String {
        guard let gain = CourseResolver.knownGain(course) else {
            return isFindingAltitude ? CourseEditorText.climbLoading : CourseEditorText.climbUnavailable
        }
        return CourseText.gain(gain)
    }

    private func rename() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, var updated = model.courseLibrary.course(courseId), trimmed != updated.name else { return }
        updated.name = trimmed
        model.updateCourse(updated)
    }
}
