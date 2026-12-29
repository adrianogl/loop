import Insights
import SwiftUI
import LoopCore

struct CourseDayCard: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let resolved: ResolvedCourse
    let onChange: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            header
            CourseDayRoute(resolved: resolved).equatable()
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
        DSModalStack {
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
            .dsModalCancel(CourseText.cancel)
        }
    }
}
