import SwiftUI

struct DSTrackOvalShape: Shape {
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let frame = rect.insetBy(dx: inset, dy: inset)
        let radius = frame.height / 2
        var path = Path()
        path.move(to: CGPoint(x: frame.maxX - radius, y: frame.maxY))
        path.addLine(to: CGPoint(x: frame.minX + radius, y: frame.maxY))
        path.addArc(center: CGPoint(x: frame.minX + radius, y: frame.midY), radius: radius, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
        path.addLine(to: CGPoint(x: frame.maxX - radius, y: frame.minY))
        path.addArc(center: CGPoint(x: frame.maxX - radius, y: frame.midY), radius: radius, startAngle: .degrees(270), endAngle: .degrees(450), clockwise: false)
        path.closeSubpath()
        return path
    }
}

struct DSTrackOval: View {
    let state: DSTrackOvalState
    var width: Double = DSTrackOvalConstants.regularWidth
    var scale: DSTrackOvalScale = .readiness
    var color: Color?
    var highlightsPerfect = false
    var progress = 1.0
    var accessibilityName = TodayConstants.readinessTitle

    private typealias C = DSTrackOvalConstants

    var body: some View {
        ZStack {
            if isPerfect { perfectRings }
            switch state {
            case .waiting, .empty:
                DSTrackOvalShape(inset: line / 2)
                    .stroke(BrandColors.dim, style: StrokeStyle(lineWidth: C.waitingLine, dash: C.waitingDash))
            case .preview, .score:
                DSTrackOvalShape(inset: line / 2)
                    .stroke(BrandColors.track, lineWidth: line)
                DSTrackOvalShape(inset: line / 2)
                    .trim(from: 0, to: fraction * min(max(progress, 0), 1))
                    .stroke(fill, style: StrokeStyle(lineWidth: line, lineCap: .round))
                if case .score = state {
                    DSTrackOvalShape(inset: width * C.laneInsetRatio)
                        .fill(isPerfect ? BrandColors.accentGlow : .clear)
                    DSTrackOvalShape(inset: width * C.laneInsetRatio)
                        .stroke(BrandColors.line, lineWidth: C.laneLine)
                }
            }
            if state != .empty {
                Text(numberText)
                    .font(BrandFonts.number(width * C.numberRatio))
                    .foregroundStyle(textColor)
                    .contentTransition(.numericText())
            }
        }
        .frame(width: width, height: width * C.heightRatio)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var line: Double { width * C.lineRatio }

    private var value: Int? {
        switch state {
        case .preview(let value), .score(let value): value
        case .waiting, .empty: nil
        }
    }

    private var shownValue: Int? {
        value.map { Int((Double($0) * min(max(progress, 0), 1)).rounded()) }
    }

    private var numberText: String {
        shownValue.map(String.init) ?? C.placeholder
    }

    private var fraction: Double { min(max(Double(value ?? 0) / 100, 0), 1) }

    private var isPerfect: Bool {
        guard highlightsPerfect, case .score(let value) = state else { return false }
        return value >= C.perfectScore
    }

    private var fill: Color {
        guard case .score(let value) = state else { return BrandColors.neutralBar }
        if let color { return color }
        if value < scale.moderate { return BrandColors.rest }
        if value < scale.hard { return BrandColors.attention }
        return BrandColors.readyFill
    }

    private var textColor: Color {
        switch state {
        case .waiting, .empty: return BrandColors.dim
        case .preview: return BrandColors.neutralText
        case .score(let value):
            if let color { return color }
            if value < scale.moderate { return BrandColors.rest }
            if value < scale.hard { return BrandColors.attentionText }
            return BrandColors.ready
        }
    }

    private var perfectRings: some View {
        ZStack {
            DSTrackOvalShape(inset: -width * C.outerRingRatio)
                .stroke(BrandColors.accentFill.opacity(C.nearRingOpacity), lineWidth: C.ringLine)
            DSTrackOvalShape(inset: -width * C.farRingRatio)
                .stroke(BrandColors.accentFill.opacity(C.farRingOpacity), lineWidth: C.ringLine)
        }
    }

    private var accessibilityText: String {
        switch state {
        case .waiting: "\(accessibilityName), \(C.waitingAccessibility)"
        case .empty: accessibilityName
        case .preview(let value): "\(accessibilityName) \(value) de 100, \(C.previewBadge)"
        case .score(let value): "\(accessibilityName) \(value) de 100"
        }
    }
}

struct DSTrackOvalPreviewBadge: View {
    var body: some View {
        DSChip(text: DSTrackOvalConstants.previewBadge, tone: .neutral)
    }
}
