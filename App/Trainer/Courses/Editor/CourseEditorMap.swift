import FITReader
import MapKit
import SwiftUI

struct CourseEditorMap: View {
    @Environment(\.self) private var environment
    let model: CourseEditorModel
    var marks: [CourseMark]?
    var label = CourseEditorText.mapLabel
    var isEditable = false
    let onTap: (Coordinate, Double) -> Void

    private typealias C = CourseEditorConstants

    var body: some View {
        let coordinates = model.path.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
        let highlight = isEditable ? model.highlight : nil
        MapReader { proxy in
            Map(initialPosition: coordinates.count > 1 ? .rect(Self.frame(coordinates)) : .region(Self.region(model.start)), interactionModes: [.pan, .zoom]) {
                if coordinates.count > 1 {
                    line(coordinates, color: BrandColors.background, width: CourseConstants.casingLineWidth)
                    line(coordinates, color: BrandColors.text.opacity(highlight == nil ? 1 : C.dimmedOpacity), width: CourseConstants.mapLineWidth)
                }
                if let highlight { CourseEditorHighlightContent(highlight: highlight, replaced: model.replaced) }
                ForEach(Array(model.pendingPoints.enumerated()), id: \.offset) { _, point in
                    Annotation("", coordinate: CLLocationCoordinate2D(latitude: point.lat, longitude: point.lon)) {
                        Circle()
                            .fill(BrandColors.dim)
                            .stroke(BrandColors.background, lineWidth: CourseConstants.markerBorder)
                            .frame(width: C.pendingMarkerSize, height: C.pendingMarkerSize)
                    }
                }
                CourseMarkAnnotations(marks: marks ?? [])
                if coordinates.count > 1, let end = coordinates.last {
                    if model.kind == .outAndBack { Annotation("", coordinate: end) { CourseTurnMarker() } }
                    if model.kind == .pointToPoint { Annotation("", coordinate: end) { CourseFinishMarker() } }
                }
                if let start = coordinates.first {
                    Annotation("", coordinate: start) { CourseStartMarker() }
                }
            }
            .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
            .mapControlVisibility(.hidden)
            .safeAreaPadding([.leading, .bottom], C.legalPadding)
            .onTapGesture(coordinateSpace: .local) { location in
                guard let point = proxy.convert(location, from: .local) else { return }
                onTap(Coordinate(lat: point.latitude, lon: point.longitude), Self.metersPerPoint(proxy, at: location))
            }
            .gesture(
                CourseHoldGesture(isEnabled: isEditable) { location in
                    guard let place = Self.place(proxy, at: location) else { return }
                    model.select(near: place, metersPerPoint: Self.metersPerPoint(proxy, at: location))
                } onDrag: { location in
                    if let place = Self.place(proxy, at: location) { model.drag(to: place) }
                } onEnd: { isDone in
                    if isDone { model.drop() } else { model.cancelDrag() }
                }
            )
            .sensoryFeedback(.selection, trigger: model.selection) { _, new in new != nil }
            .accessibilityLabel(label)
        }
        .clipShape(.rect(cornerRadius: DSRadius.card, style: .continuous))
    }

    private func line(_ coordinates: [CLLocationCoordinate2D], color: Color, width: CGFloat) -> some MapContent {
        MapPolyline(coordinates: coordinates)
            .stroke(Color(color.resolve(in: environment)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            .mapOverlayLevel(level: .aboveLabels)
    }

    private static func place(_ proxy: MapProxy, at location: CGPoint) -> Coordinate? {
        proxy.convert(location, from: .local).map { Coordinate(lat: $0.latitude, lon: $0.longitude) }
    }

    private static func metersPerPoint(_ proxy: MapProxy, at location: CGPoint) -> Double {
        let beside = CGPoint(x: location.x + C.scaleProbe, y: location.y)
        guard let start = proxy.convert(location, from: .local), let end = proxy.convert(beside, from: .local) else { return 0 }
        return CourseEditorGeometry.meters(Coordinate(lat: start.latitude, lon: start.longitude), Coordinate(lat: end.latitude, lon: end.longitude)) / C.scaleProbe
    }

    private static func frame(_ coordinates: [CLLocationCoordinate2D]) -> MKMapRect {
        let drawn = CourseMapView.frame(coordinates)
        return MKMapRect(
            x: drawn.minX, y: drawn.minY, width: drawn.width * (1 + C.toolsWidthShare), height: drawn.height * (1 + C.hintHeightShare)
        )
    }

    private static func region(_ start: Coordinate?) -> MKCoordinateRegion {
        guard let start else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: C.countryLatitude, longitude: C.countryLongitude),
                span: MKCoordinateSpan(latitudeDelta: C.countrySpanDegrees, longitudeDelta: C.countrySpanDegrees)
            )
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: start.lat, longitude: start.lon), latitudinalMeters: C.startSpanMeters, longitudinalMeters: C.startSpanMeters
        )
    }
}

struct CourseDrawingMap: View {
    let model: CourseEditorModel

    private typealias C = CourseEditorConstants

    var body: some View {
        CourseEditorMap(model: model, isEditable: true) { point, metersPerPoint in
            if model.selection == nil {
                Task { await model.tap(point) }
            } else {
                model.select(near: point, metersPerPoint: metersPerPoint)
            }
        }
            .overlay(alignment: .topTrailing) { tools }
            .overlay(alignment: .bottomLeading) { hint }
    }

    private var tools: some View {
        CourseEditorTools {
            Button { model.undo() } label: {
                Label(CourseEditorText.undo, systemImage: C.undoSymbol)
            }
            .buttonStyle(CourseEditorToolStyle())
            .disabled(!model.canUndo)
            if model.selection == nil {
                Button(CourseEditorText.freehand) { model.isFreehand.toggle() }
                    .buttonStyle(CourseEditorToolStyle(tone: model.isFreehand ? .active : .plain))
                    .accessibilityHint(CourseEditorText.freehandHint)
                    .accessibilityAddTraits(model.isFreehand ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private var hint: some View {
        if model.selection == nil || model.isRouting {
            Text(CourseEditorText.hint(
                hasStart: model.hasDrawing, isFreehand: model.isFreehand, isRouting: model.isRouting, hasPath: model.path.count > 1
            ))
            .font(.footnote)
            .foregroundStyle(BrandColors.text)
            .modifier(CourseEditorTile())
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding([.horizontal, .top], C.overlayPadding)
            .padding(.bottom, C.hintBottomPadding)
            .allowsHitTesting(false)
        }
    }
}
