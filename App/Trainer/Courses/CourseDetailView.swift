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
                            ForEach(CourseKind.allCases, id: \.self) { Text(CourseText.kindName($0)).tag($0) }
                        }
                        .labelsHidden()
                        .tint(BrandColors.text)
                    }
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

    @ViewBuilder
    private func header(_ course: SavedCourse) -> some View {
        let points = CourseResolver.measured(course)
        let segments = CourseResolver.segments(course)
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s2) {
            Text(CourseText.kilometers(course.meters)).font(BrandFonts.number(CourseConstants.distanceSize)).foregroundStyle(BrandColors.text)
            Text(CourseText.gain(course.gain)).font(.subheadline).foregroundStyle(BrandColors.dim)
        }
        Text(CourseText.kindName(course.kind)).font(.subheadline).foregroundStyle(BrandColors.dim)
        if points.count > 1 {
            CourseMapView(points: points, segments: segments)
            CourseAltitudeView(points: points, segments: segments, kind: course.kind)
            HStack(spacing: DSSpacing.s4) {
                legend(CourseText.legendClimb, kind: .climb)
                legend(CourseText.legendFlat, kind: .flat)
                legend(CourseText.legendDescent, kind: .descent)
            }
            .font(.caption)
            .foregroundStyle(BrandColors.dim)
        }
    }

    private func legend(_ title: String, kind: CourseSegmentKind) -> some View {
        HStack(spacing: DSSpacing.s1) {
            Capsule().fill(CourseConstants.color(for: kind))
                .frame(width: CourseConstants.legendSwatchWidth, height: kind == .climb ? CourseConstants.legendSwatchHeight * 2 : CourseConstants.legendSwatchHeight)
                .accessibilityHidden(true)
            Text(title)
        }
    }

    private func rename() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, var updated = model.courseLibrary.course(courseId), trimmed != updated.name else { return }
        updated.name = trimmed
        model.updateCourse(updated)
    }
}
