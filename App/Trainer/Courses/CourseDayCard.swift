import Insights
import SwiftUI
import LoopCore

struct CourseDayCard: View {
    let resolved: ResolvedCourse
    let onChange: () -> Void

    var body: some View {
        let points = CourseResolver.measured(resolved.course)
        let segments = CourseResolver.segments(resolved.course)
        VStack(alignment: .leading, spacing: CourseConstants.cardSpacing) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(CourseText.laps(resolved)).font(.headline).foregroundStyle(BrandColors.text)
                    Text(CourseText.source(resolved.source)).font(.caption).foregroundStyle(BrandColors.dim)
                }
                Spacer(minLength: 8)
                Button(action: onChange) {
                    Text(CourseText.change)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(BrandColors.text)
                        .padding(.horizontal, 14)
                        .frame(minHeight: CourseConstants.changeButtonHeight)
                        .background(BrandColors.iconTile, in: RoundedRectangle(cornerRadius: DSRadius.control, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            if points.count > 1 {
                CourseMapView(points: points, segments: segments)
                CourseAltitudeView(points: points, segments: segments, kind: resolved.course.kind)
            }
            Text(CourseText.startHint).font(.caption).foregroundStyle(BrandColors.dim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}

struct CourseDayPickerSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let day: Day
    let resolvedId: String?

    private var model: TrainerModel { app.trainer }

    var body: some View {
        let override = model.plan?.courseOverrides[day]
        NavigationStack {
            CoursePickerView(
                title: CourseText.dayTitle(day), courses: model.courseLibrary.courses, selected: override.map(\.courseId) ?? resolvedId,
                showsDefault: true, isDefault: override == nil,
                subtitle: model.visibleRow(for: day.iso).map { TrainerText.dayLine($0.workout).title },
                footnote: CourseText.altitudeNote
            ) { choice in
                switch choice {
                case .standard: model.setCourseChoice(nil, on: day)
                case .none: model.setCourseChoice(CourseChoice.none, on: day)
                case .course(let id): model.setCourseChoice(.course(id), on: day)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(CourseText.cancel) { dismiss() } }
            }
        }
    }
}
