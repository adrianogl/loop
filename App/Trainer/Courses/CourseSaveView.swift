import GarminAPI
import MapKit
import Metrics
import SwiftUI

struct CourseSaveView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let options: CourseSaveOptions
    let subtitle: String
    @State private var draft: CourseDraft
    @State private var saving = false
    @State private var failed: SavedCourse?

    init(options: CourseSaveOptions, subtitle: String) {
        self.options = options
        self.subtitle = subtitle
        _draft = State(initialValue: CourseSave.draft(options))
    }

    private var model: TrainerModel { app.trainer }
    private var points: [GarminCoursePoint] { CourseSave.points(options, span: draft.span) }

    var body: some View {
        DSModalStack {
            ScrollView {
                VStack(alignment: .leading, spacing: CourseConstants.cardSpacing) {
                    if let failed { failure(failed) } else { form }
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(BrandBackground())
            .navigationTitle(CourseSaveText.title)
            .navigationBarTitleDisplayMode(.inline)
            .dsModalCancel(CourseText.cancel)
            .toolbar {
                if failed == nil {
                }
            }
        }
    }

    @ViewBuilder
    private var form: some View {
        Text(subtitle).font(.footnote).foregroundStyle(BrandColors.dim)
        VStack(alignment: .leading, spacing: CourseConstants.cardSpacing) {
            CourseSaveMap(points: points, approach: draft.span == .lap ? options.approach : nil)
            CourseAltitudeView(points: points, segments: CourseResolver.segments(points: points), kind: draft.kind)
        }
        spanPicker
        fields
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Button {
                Task { await save() }
            } label: {
                Text(saving ? CourseSaveText.saving : CourseSaveText.saveButton)
            }
            .buttonStyle(.ds(.primary))
            .disabled(saving || draft.name.trimmingCharacters(in: .whitespaces).isEmpty || points.count < 2)
            Text(CourseSaveText.saveHint).font(.caption).foregroundStyle(BrandColors.dim)
        }
    }

    @ViewBuilder
    private var spanPicker: some View {
        if let lap = options.lap {
            VStack(alignment: .leading, spacing: DSSpacing.s2) {
                DSSegmentBar(
                    options: [
                        DSSegmentOption(value: CourseSpan.lap, title: CourseSaveText.spanTitle(CourseSaveText.lapOption, meters: lap.last?.distance ?? 0)),
                        DSSegmentOption(value: CourseSpan.whole, title: CourseSaveText.spanTitle(CourseSaveText.wholeOption, meters: options.track.last?.distance ?? 0)),
                    ],
                    selection: Binding(get: { draft.span }, set: { span in
                        draft.span = span
                        draft.kind = CourseSave.kind(CourseSave.points(options, span: span))
                    }),
                    neutral: true
                )
                Text(CourseSaveText.lapsNote(options.lapCount, hasApproach: options.approach != nil))
                    .font(.caption).foregroundStyle(BrandColors.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var fields: some View {
        DSLaneGroup {
            DSLane(title: CourseSaveText.nameLabel) {
                TextField(CourseSaveText.namePlaceholder, text: $draft.name)
                    .textInputAutocapitalization(.words)
                    .multilineTextAlignment(.trailing)
                    .frame(minHeight: CourseSaveConstants.fieldHeight)
                    .accessibilityLabel(CourseSaveText.nameLabel)
            }
            DSLane(title: CourseSaveText.kindLabel) {
                Picker(CourseSaveText.kindLabel, selection: $draft.kind) {
                    ForEach(CourseKind.allCases, id: \.self) { Text(CourseText.kindOption($0)).tag($0) }
                }
                .pickerStyle(.menu)
                .tint(BrandColors.text)
            }
            CourseKindNote(kind: draft.kind)
            DSLane(title: CourseSaveText.bindingLabel) {
                Picker(CourseSaveText.bindingLabel, selection: $draft.binding) {
                    Text(CourseText.none).tag(CourseWorkoutType?.none)
                    ForEach(model.planCourseTypes) { Text(CourseText.typeName($0)).tag(Optional($0)) }
                }
                .pickerStyle(.menu)
                .tint(BrandColors.text)
            }
        }
    }

    @ViewBuilder
    private func failure(_ course: SavedCourse) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            Text(CourseSaveText.attentionMark + CourseSaveText.failedTitle + ".")
                .font(.headline)
                .foregroundStyle(BrandColors.attentionText)
            Text(CourseSaveText.failedText(course.name)).font(.subheadline).foregroundStyle(BrandColors.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            ShareLink(item: CourseSave.gpx(course), preview: SharePreview(course.name + CourseSaveConstants.gpxExtension)) {
                Text(CourseSaveText.exportButton)
            }
            .buttonStyle(.ds(.primary))
            Text(CourseSaveText.exportHint).font(.caption).foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
            Button(CourseSaveText.appOnlyButton) { dismiss() }
                .buttonStyle(.ds(.secondary))
        }
        DSSectionTitle(CourseSaveText.savedTitle).padding(.top, DSSpacing.s3)
        CourseSavedCard(course: course, bindings: CourseResolver.bindingLabels(course, library: model.courseLibrary))
        Text(CourseSaveText.appOnlyNote(course.name)).font(.caption).foregroundStyle(BrandColors.dim)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let create: (@Sendable (String, [GarminCoursePoint]) async throws -> GarminCourseSummary)?
        if let client = app.garminAccount.client {
            create = { name, points in try await GarminCourses.create(client: client, name: name, points: points) }
        } else {
            create = nil
        }
        let result = await CourseSave.save(draft, options: options, create: create)
        model.addSavedCourse(result.course, binding: draft.binding)
        switch result {
        case .garmin: dismiss()
        case .appOnly(let course): failed = course
        }
    }
}

struct CourseSavedCard: View {
    let course: SavedCourse
    let bindings: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: CourseConstants.cardSpacing) {
            HStack(spacing: 12) {
                CourseThumbnail(course: course)
                VStack(alignment: .leading, spacing: 2) {
                    Text(course.name).font(.headline).foregroundStyle(BrandColors.text)
                    Text(CourseText.summary(course)).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
                }
                Spacer(minLength: 0)
            }
            DSFlowLayout(spacing: CourseConstants.pillSpacing) {
                if course.origin == .appOnly { DSChip(text: CourseText.appOnly) }
                if bindings.isEmpty {
                    DSChip(text: CourseText.noBinding)
                } else {
                    ForEach(bindings, id: \.self) { DSChip(text: $0) }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}

struct CourseSaveMap: View {
    let points: [GarminCoursePoint]
    let approach: [GarminCoursePoint]?

    var body: some View {
        let coordinates = points.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
        let approachCoordinates = (approach ?? []).map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
        Map(initialPosition: .rect(Self.frame(coordinates + approachCoordinates)), interactionModes: []) {
            if approachCoordinates.count > 1 {
                MapPolyline(coordinates: approachCoordinates)
                    .stroke(BrandColors.dim, style: StrokeStyle(lineWidth: CourseSaveConstants.approachLineWidth, lineCap: .round, dash: CourseSaveConstants.approachDash))
            }
            ForEach(Array(CourseMapView.pieces(points: points, segments: CourseResolver.segments(points: points)).enumerated()), id: \.offset) { _, piece in
                MapPolyline(coordinates: piece.coordinates)
                    .stroke(CourseConstants.color(for: piece.kind), style: StrokeStyle(lineWidth: CourseConstants.lineWidth(for: piece.kind), lineCap: .round, lineJoin: .round))
            }
            if let start = coordinates.first {
                Annotation("", coordinate: start) {
                    Circle()
                        .fill(BrandColors.accent)
                        .stroke(BrandColors.onAccent, lineWidth: 2)
                        .frame(width: CourseConstants.markerSize, height: CourseConstants.markerSize)
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .frame(height: CourseConstants.mapHeight)
        .clipShape(.dsInner)
        .allowsHitTesting(false)
        .accessibilityLabel(CourseSaveText.mapLabel)
    }

    private static func frame(_ points: [CLLocationCoordinate2D]) -> MKMapRect {
        let mapPoints = points.map(MKMapPoint.init)
        guard let first = mapPoints.first else { return .world }
        let rect = mapPoints.dropFirst().reduce(MKMapRect(origin: first, size: MKMapSize(width: 0, height: 0))) { rect, point in
            rect.union(MKMapRect(origin: point, size: MKMapSize(width: 0, height: 0)))
        }
        let padding = WorkoutDetailConstants.routeFramePadding
        return rect.insetBy(dx: -max(rect.width * padding, 1), dy: -max(rect.height * padding, 1))
    }
}
