import MapKit
import SwiftUI

struct CourseMarkIcon: View {
    private typealias C = CourseMarksConstants

    let kind: CourseMarkKind
    var isOnMap = false

    var body: some View {
        switch kind {
        case .water:
            Image(systemName: C.waterSymbol)
                .font(.system(size: C.waterSymbolSize, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: C.waterSize, height: C.waterSize)
                .background(Circle().fill(BrandColors.fitness))
                .overlay { if isOnMap { Circle().stroke(BrandColors.background, lineWidth: CourseConstants.markerBorder) } }
        case .crossing:
            RoundedRectangle(cornerRadius: C.crossingCorner, style: .continuous)
                .fill(isOnMap ? BrandColors.background : .clear)
                .stroke(BrandColors.text, lineWidth: C.crossingBorder)
                .frame(width: C.crossingSize, height: C.crossingSize)
                .rotationEffect(.degrees(45))
        }
    }
}

struct CourseMarkAnnotations: MapContent {
    let marks: [CourseMark]

    var body: some MapContent {
        ForEach(marks.filter { $0.kind == .crossing }) { annotation($0) }
        ForEach(marks.filter { $0.kind == .water }) { annotation($0) }
    }

    private func annotation(_ mark: CourseMark) -> some MapContent {
        Annotation("", coordinate: CLLocationCoordinate2D(latitude: mark.lat, longitude: mark.lon)) {
            CourseMarkIcon(kind: mark.kind, isOnMap: true)
        }
    }
}

struct CourseMarkLane: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let kind: CourseMarkKind
    let value: String
    var note: String?
    var isStrong = false
    var showsLine = true

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.s1))
            : AnyLayout(HStackLayout(alignment: .center, spacing: DSLaneConstants.spacing))
        layout {
            HStack(spacing: DSSpacing.s2) {
                CourseMarkIcon(kind: kind)
                    .frame(width: CourseMarksConstants.iconWidth)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: DSLaneConstants.detailSpacing) {
                    Text(CourseMarkText.rowTitle(kind)).font(.subheadline).foregroundStyle(BrandColors.text)
                    if let note { Text(note).font(.caption).foregroundStyle(BrandColors.dim) }
                }
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            Text(value)
                .font(isStrong ? .subheadline.weight(.semibold) : .subheadline)
                .foregroundStyle(isStrong ? BrandColors.text : BrandColors.dim)
                .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, DSLaneConstants.verticalPadding)
        .overlay(alignment: .top) { if showsLine { Rectangle().fill(BrandColors.line).frame(height: 1) } }
        .accessibilityElement(children: .combine)
    }
}
