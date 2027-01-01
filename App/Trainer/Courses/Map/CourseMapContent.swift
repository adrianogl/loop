import GarminAPI
import MapKit
import Metrics
import SwiftUI

struct CourseMapLine: MapContent {
    @Environment(\.self) private var environment
    let points: [GarminCoursePoint]
    let segments: [CourseSegment]
    var rest: [GarminCoursePoint] = []
    var hill: [GarminCoursePoint] = []
    var highlight: [GarminCoursePoint] = []

    var body: some MapContent {
        if rest.count > 1 {
            line(rest, color: BrandColors.intensityModerate, width: CourseConstants.restLineWidth, dash: CourseConstants.restDash)
        }
        line(points, color: BrandColors.text, width: CourseConstants.casingLineWidth)
        ForEach(Array(CourseMapView.pieces(points: points, segments: segments).enumerated()), id: \.offset) { _, piece in
            MapPolyline(coordinates: piece.coordinates)
                .stroke(
                    resolved(CourseConstants.color(for: piece.kind)).opacity(highlight.isEmpty ? 1 : CourseMapPageConstants.dimmedOpacity),
                    style: style(CourseConstants.lineWidth(for: piece.kind))
                )
        }
        if hill.count > 1 {
            line(hill, color: BrandColors.accent, width: CourseConstants.mapClimbLineWidth)
        }
        if highlight.count > 1 {
            line(highlight, color: BrandColors.accentFill, width: CourseConstants.mapClimbLineWidth)
        }
    }

    private func line(_ points: [GarminCoursePoint], color: Color, width: CGFloat, dash: [CGFloat] = []) -> some MapContent {
        MapPolyline(coordinates: points.map(CourseMapView.coordinate)).stroke(resolved(color), style: style(width, dash: dash))
    }

    private func style(_ width: CGFloat, dash: [CGFloat] = []) -> StrokeStyle {
        StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash)
    }

    private func resolved(_ color: Color) -> Color {
        Color(color.resolve(in: environment))
    }
}

struct CourseMapPins: MapContent {
    let start: GarminCoursePoint?
    let turn: GarminCoursePoint?
    let stop: GarminCoursePoint?
    let finish: GarminCoursePoint?

    var body: some MapContent {
        if let turn {
            Annotation("", coordinate: CourseMapView.coordinate(turn)) { CourseTurnMarker() }
        }
        if let stop {
            Annotation("", coordinate: CourseMapView.coordinate(stop)) { CourseStopMarker() }
        }
        if let finish {
            Annotation("", coordinate: CourseMapView.coordinate(finish)) { CourseFinishMarker() }
        }
        if let start {
            Annotation("", coordinate: CourseMapView.coordinate(start)) { CourseStartMarker() }
        }
    }
}

struct CourseKilometerAnnotations: MapContent {
    let marks: [CourseKilometerMark]

    private typealias C = CourseMapPageConstants

    var body: some MapContent {
        ForEach(marks) { mark in
            Annotation("", coordinate: CourseMapView.coordinate(mark.point)) {
                Text("\(mark.kilometer)")
                    .font(.system(size: C.kilometerMarkFont, weight: .bold))
                    .foregroundStyle(BrandColors.text)
                    .frame(width: C.kilometerMarkSize, height: C.kilometerMarkSize)
                    .background(Circle().fill(BrandColors.card).stroke(BrandColors.text, lineWidth: C.kilometerMarkBorder))
                    .offset(mark.offset)
                    .accessibilityLabel("km \(mark.kilometer)")
            }
        }
    }
}

struct CourseMapCursor: MapContent {
    let model: CourseMapModel

    private typealias C = CourseMapPageConstants

    var body: some MapContent {
        if let cursor = model.cursor {
            Annotation("", coordinate: CourseMapView.coordinate(cursor)) {
                Circle()
                    .fill(BrandColors.accentFill)
                    .stroke(BrandColors.onAccent, lineWidth: C.mapCursorBorder)
                    .frame(width: C.mapCursorSize, height: C.mapCursorSize)
                    .accessibilityHidden(true)
            }
        }
    }
}
