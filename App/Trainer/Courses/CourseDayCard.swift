import Insights
import SwiftUI
import LoopCore

struct CourseDayCard: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let resolved: ResolvedCourse
    let onChange: () -> Void

    var body: some View {
        let drawing = CourseRouteDrawing(resolved)
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            header
            if !resolved.route.legs.isEmpty {
                cut
                map(drawing)
            }
            if let climb = drawing.climb {
                CourseAltitudeView(
                    profile: drawing.chartProfile, segments: drawing.segments, total: drawing.totalMeters,
                    title: CourseRouteText.altitudeTitle(variation: drawing.variation), turns: drawing.turns,
                    label: CourseRouteText.altitudeLabel(resolved, variation: drawing.variation, climb: climb)
                )
                DSLane(title: CourseRouteText.climbTitle, value: CourseRouteText.climb(climb), style: .strong)
                    .padding(.bottom, -DSLaneConstants.verticalPadding)
            }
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

    private var cut: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(CourseRouteText.headline(resolved)).font(BrandFonts.cardTitle).foregroundStyle(BrandColors.text)
                .accessibilityAddTraits(.isHeader)
            Text(CourseRouteText.detail(resolved)).font(.subheadline).foregroundStyle(BrandColors.dim)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func map(_ drawing: CourseRouteDrawing) -> some View {
        CourseMapView(
            points: drawing.used, segments: drawing.usedSegments, rest: drawing.rest, turn: drawing.turn,
            aspect: CourseConstants.dayMapAspect, label: CourseRouteText.mapLabel(resolved)
        )
        .id(resolved.course)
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
