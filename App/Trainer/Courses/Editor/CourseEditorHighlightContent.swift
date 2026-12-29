import FITReader
import MapKit
import SwiftUI

struct CourseEditorHighlightContent: MapContent {
    @Environment(\.self) private var environment
    let highlight: CourseEditorHighlight
    let replaced: [[Coordinate]]

    private typealias C = CourseEditorConstants

    var body: some MapContent {
        ForEach(Array(replaced.enumerated()), id: \.offset) { _, points in
            MapPolyline(coordinates: points.map(location))
                .stroke(
                    Color(BrandColors.dim.resolve(in: environment)),
                    style: StrokeStyle(lineWidth: C.replacedLineWidth, lineCap: .round, lineJoin: .round, dash: C.replacedDash)
                )
                .mapOverlayLevel(level: .aboveLabels)
        }
        ForEach(Array(highlight.legs.enumerated()), id: \.offset) { _, points in
            MapPolyline(coordinates: points.map(location))
                .stroke(
                    Color(BrandColors.accent.resolve(in: environment)), style: StrokeStyle(lineWidth: C.selectedLineWidth, lineCap: .round, lineJoin: .round)
                )
                .mapOverlayLevel(level: .aboveLabels)
        }
        ForEach(Array(highlight.ends.enumerated()), id: \.offset) { _, end in
            Annotation("", coordinate: location(end)) { CourseEditorDot(size: C.endSize) }
        }
        if let point = highlight.point {
            Annotation("", coordinate: location(point)) {
                CourseEditorDot(size: C.pointSize)
                    .background {
                        Circle()
                            .fill(BrandColors.accent.opacity(C.pointHaloOpacity))
                            .frame(width: C.pointHaloSize, height: C.pointHaloSize)
                    }
            }
        }
    }

    private func location(_ place: Coordinate) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: place.lat, longitude: place.lon)
    }
}

struct CourseEditorDot: View {
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(BrandColors.card)
            .stroke(BrandColors.text, lineWidth: CourseEditorConstants.pointLineWidth)
            .frame(width: size, height: size)
    }
}
