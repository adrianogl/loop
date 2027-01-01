import GarminAPI
import MapKit
import SwiftUI

struct CourseMapCanvas: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var camera: MapCameraPosition
    @State private var size = CGSize.zero
    @State private var visible: MKMapRect
    let model: CourseMapModel
    let label: String

    private typealias C = CourseMapPageConstants

    init(model: CourseMapModel, label: String) {
        self.model = model
        self.label = label
        let frame = Self.frame(model.framed)
        _camera = State(initialValue: .rect(frame))
        _visible = State(initialValue: frame)
    }

    var body: some View {
        let drawing = model.plan.drawing
        Map(position: $camera, interactionModes: [.pan, .zoom]) {
            if let scene = model.scene {
                CourseMapLine(
                    points: scene.points, segments: scene.segments, rest: scene.rest, hill: scene.hill,
                    highlight: model.selected.map(model.plan.path) ?? []
                )
                CourseMarkAnnotations(marks: CourseMapView.marks(scene.marks, clearOf: covers, scale: scale))
                CourseKilometerAnnotations(
                    marks: CourseKilometerMarks.marks(scene.kilometerPath, avoiding: pins, pointsPerMeter: pointsPerMeter)
                )
            }
            CourseMapPins(start: model.plan.start, turn: drawing.turn, stop: drawing.stop, finish: drawing.finish)
            CourseMapCursor(model: model)
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .mapControlVisibility(.hidden)
        .safeAreaPadding(.top, C.headerMapInset)
        .onMapCameraChange(frequency: .onEnd) { visible = $0.rect }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .onChange(of: model.framing) {
            let target = MapCameraPosition.rect(Self.frame(model.framed))
            if reduceMotion { camera = target } else { withAnimation(.easeInOut(duration: C.cameraSeconds)) { camera = target } }
        }
        .accessibilityLabel(label)
    }

    private var pins: [GarminCoursePoint] {
        let drawing = model.plan.drawing
        return [model.plan.start, drawing.turn, drawing.stop, drawing.finish].compactMap { $0 }
    }

    private var covers: [CourseMapCover] {
        pins.map { CourseMapCover(coordinate: CourseMapView.coordinate($0), points: CourseConstants.startCrossingClearance) }
    }

    private var scale: Double {
        visible.width > 0 ? size.width / visible.width : 0
    }

    private var pointsPerMeter: Double {
        scale * MKMapPointsPerMeterAtLatitude(MKMapPoint(x: visible.midX, y: visible.midY).coordinate.latitude)
    }

    static func frame(_ points: [GarminCoursePoint]) -> MKMapRect {
        let frame = CourseMapView.frame(points.map(CourseMapView.coordinate))
        let minimum = C.minimumFrameMeters * MKMapPointsPerMeterAtLatitude(points.first?.latitude ?? 0)
        return frame.insetBy(dx: min((frame.width - minimum) / 2, 0), dy: min((frame.height - minimum) / 2, 0))
    }
}
