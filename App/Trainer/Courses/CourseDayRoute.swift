import SwiftUI

struct CourseDayRoute: View, Equatable {
    let resolved: ResolvedCourse

    var body: some View {
        let drawing = CourseRouteDrawing(resolved)
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            if !resolved.route.legs.isEmpty {
                cut
                map(drawing)
            }
            if let climb = drawing.climb {
                CourseAltitudeView(
                    profile: drawing.chartProfile, segments: drawing.segments, total: drawing.totalMeters,
                    title: CourseRouteText.altitudeTitle(variation: drawing.variation), turns: drawing.turns, marks: drawing.markPositions,
                    label: CourseRouteText.altitudeLabel(resolved, variation: drawing.variation, climb: climb)
                )
            }
            lanes(drawing)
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

    @ViewBuilder
    private func lanes(_ drawing: CourseRouteDrawing) -> some View {
        let kinds = [CourseMarkKind.water, .crossing].filter { kind in resolved.course.marks.contains { $0.kind == kind } }
        if drawing.climb != nil || !kinds.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                if let climb = drawing.climb {
                    DSLane(title: CourseRouteText.climbTitle, value: CourseRouteText.climb(climb), style: .strong)
                }
                ForEach(kinds, id: \.self) { kind in
                    CourseMarkLane(kind: kind, value: CourseMarkText.onTheWay(kind, drawing.markPositions), isStrong: true)
                }
            }
            .padding(.bottom, -DSLaneConstants.verticalPadding)
        }
    }

    private func map(_ drawing: CourseRouteDrawing) -> some View {
        CourseMapView(
            points: drawing.used, segments: drawing.usedSegments, rest: drawing.rest, turn: drawing.turn, finish: drawing.finish, stop: drawing.stop,
            marks: drawing.marks,
            aspect: CourseConstants.dayMapAspect, label: CourseRouteText.mapLabel(resolved)
        )
        .id(resolved.course)
    }
}
