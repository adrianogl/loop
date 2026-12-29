import Metrics
import SwiftUI

struct CourseDetailRoute: View, Equatable {
    let course: SavedCourse

    var body: some View {
        let points = CourseResolver.measured(course)
        let segments = CourseResolver.segments(course)
        let positions = CourseMarks.positions(CourseMarks.passes(course.marks, on: points))
        VStack(alignment: .leading, spacing: CourseConstants.detailSpacing) {
            if points.count > 1 {
                CourseMapView(points: points, segments: segments, finish: course.kind == .pointToPoint ? points.last : nil, marks: course.marks)
                if CourseResolver.hasAltitude(course) {
                    CourseAltitudeView(points: points, segments: segments, kind: course.kind, marks: positions)
                    legends
                }
            }
            marks(positions)
        }
    }

    private var legends: some View {
        HStack(spacing: DSSpacing.s4) {
            legend(CourseText.legendClimb, kind: .climb)
            legend(CourseText.legendFlat, kind: .flat)
            legend(CourseText.legendDescent, kind: .descent)
        }
        .font(.caption)
        .foregroundStyle(BrandColors.dim)
    }

    @ViewBuilder
    private func marks(_ positions: CourseMarkPositions) -> some View {
        let kinds = Set(course.marks.map(\.kind))
        if !kinds.isEmpty {
            DSLaneGroup {
                if kinds.contains(.crossing) {
                    CourseMarkLane(kind: .crossing, value: CourseMarkText.crossings(course.marks), note: CourseMarkText.credit)
                }
                if kinds.contains(.water) {
                    CourseMarkLane(kind: .water, value: CourseMarkText.water(positions))
                }
            }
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
}
