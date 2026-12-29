import Metrics
import SwiftUI

struct CourseTracePath: Shape {
    let points: [CoursePoint]

    func path(in rect: CGRect) -> Path {
        let lats = points.map(\.lat)
        let lons = points.map(\.lon)
        guard let minLat = lats.min(), let maxLat = lats.max(), let minLon = lons.min(), let maxLon = lons.max() else { return Path() }
        let scaleX = cos((minLat + maxLat) / 2 * .pi / 180)
        let width = max((maxLon - minLon) * scaleX, .ulpOfOne)
        let height = max(maxLat - minLat, .ulpOfOne)
        let scale = min(rect.width / width, rect.height / height)
        let offsetX = rect.minX + (rect.width - width * scale) / 2
        let offsetY = rect.minY + (rect.height - height * scale) / 2
        var path = Path()
        for (index, point) in points.enumerated() {
            let location = CGPoint(x: offsetX + (point.lon - minLon) * scaleX * scale, y: offsetY + (maxLat - point.lat) * scale)
            if index == 0 { path.move(to: location) } else { path.addLine(to: location) }
        }
        return path
    }
}

struct CourseSparklinePath: Shape {
    let altitudes: [Double]
    var closed = false

    func path(in rect: CGRect) -> Path {
        guard altitudes.count > 1, let low = altitudes.min(), let high = altitudes.max() else { return Path() }
        let span = max(high - low, 1)
        let step = rect.width / Double(altitudes.count - 1)
        var path = Path()
        for (index, altitude) in altitudes.enumerated() {
            let point = CGPoint(x: rect.minX + Double(index) * step, y: rect.maxY - (altitude - low) / span * rect.height)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        if closed {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

struct CourseArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.height * CourseConstants.arrowNotch))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct CourseThumbnail: View {
    let points: [CoursePoint]
    var dash: [CGFloat] = []
    var emptySymbol: String?

    var body: some View {
        CourseTracePath(points: points)
            .stroke(BrandColors.text, style: StrokeStyle(lineWidth: CourseConstants.thumbnailLineWidth, lineCap: .round, lineJoin: .round, dash: dash))
            .overlay {
                if points.count < 2, let emptySymbol { Image(systemName: emptySymbol).font(.title3).foregroundStyle(BrandColors.dim) }
            }
            .padding(CourseConstants.thumbnailInset)
            .frame(width: CourseConstants.thumbnailSize, height: CourseConstants.thumbnailSize)
            .background(BrandColors.iconTile, in: .dsInner)
            .accessibilityHidden(true)
    }
}

struct CourseCardView: View {
    let course: SavedCourse
    let bindings: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: CourseConstants.cardSpacing) {
            HStack(spacing: CourseConstants.cardRowSpacing) {
                CourseThumbnail(points: course.points)
                VStack(alignment: .leading, spacing: CourseConstants.cardTextSpacing) {
                    Text(course.name).font(.headline).foregroundStyle(BrandColors.text)
                    Text(CourseText.summary(course)).font(.footnote).foregroundStyle(BrandColors.dim).monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(CourseConstants.summaryMinimumScale)
                    if CourseResolver.hasAltitude(course) {
                        CourseSparklinePath(altitudes: course.points.compactMap(\.alt))
                            .stroke(BrandColors.dim, lineWidth: 1.5)
                            .frame(width: CourseConstants.sparklineWidth, height: CourseConstants.sparklineHeight)
                            .padding(.top, 4)
                            .accessibilityHidden(true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                CardLinkChevron()
            }
            DSFlowLayout(spacing: CourseConstants.pillSpacing) {
                if bindings.isEmpty {
                    DSChip(text: CourseText.noBinding)
                } else {
                    ForEach(bindings, id: \.self) { DSChip(text: $0) }
                }
                if course.origin == .appOnly { DSChip(text: CourseText.appOnly) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }
}

struct CourseKindNote: View {
    let kind: CourseKind

    var body: some View {
        if let note = CourseText.kindNote(kind) {
            Text(note)
                .font(.caption)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, DSLaneConstants.verticalPadding)
        }
    }
}
