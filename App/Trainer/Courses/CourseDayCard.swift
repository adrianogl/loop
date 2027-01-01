import Insights
import SwiftUI
import LoopCore

struct CourseDayCard: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let resolved: ResolvedCourse
    let onChange: () -> Void
    let onExpand: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            header
            CourseDayRoute(resolved: resolved, onExpand: onExpand).equatable()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private var header: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s2))
            : AnyLayout(HStackLayout(alignment: .center, spacing: DSSpacing.s2))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(resolved.course.name).font(.headline).foregroundStyle(BrandColors.text)
                Text(CourseRouteText.caption(resolved)).font(.caption).foregroundStyle(BrandColors.dim)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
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
        let workout = model.visibleRow(for: day.iso)?.workout
        let options = model.courseOptions(on: day)
        DSModalStack {
            CoursePickerView(
                title: CourseText.dayTitle(day), courses: model.courseLibrary.courses, selected: override.map(\.courseId) ?? resolvedId,
                bound: CoursePicker.bound(options, meters: workout?.totalMeters ?? 0),
                subtitle: workout.map { TrainerText.dayLine($0).title },
                footnote: CourseText.altitudeNote
            ) { choice in
                model.setCourseChoice(CoursePicker.choice(choice, standard: options?.picked?.id), on: day)
            }
            .dsModalCancel(CourseText.cancel)
        }
    }
}
