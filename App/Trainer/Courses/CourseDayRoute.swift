import SwiftUI

struct CourseDayRoute: View, Equatable {
    let resolved: ResolvedCourse
    let onExpand: () -> Void

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.resolved == rhs.resolved
    }

    var body: some View {
        let drawing = CourseRouteDrawing(resolved)
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            if !resolved.route.legs.isEmpty || isOutside {
                CourseRouteHeadline(resolved: resolved)
                Button(action: onExpand) {
                    map(drawing)
                        .overlay(alignment: .bottomTrailing) {
                            CourseMapButtonLabel(symbol: CourseMapPageConstants.expandSymbol).padding(CourseMapPageConstants.buttonInset)
                        }
                        .contentShape(.dsInner)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(CourseRouteText.mapLabel(resolved))
                .accessibilityHint(CourseMapText.expandHint)
                .accessibilityInputLabels([CourseMapText.expand])
            }
            if let climb = drawing.climb {
                CourseAltitudeView(
                    profile: drawing.chartProfile, segments: drawing.segments, total: drawing.totalMeters,
                    title: altitudeTitle(drawing), turns: drawing.turns, marks: drawing.markPositions,
                    label: CourseRouteText.altitudeLabel(resolved, variation: drawing.variation, climb: climb), fast: resolved.fast
                )
            }
            lanes(drawing)
        }
    }

    private var isOutside: Bool { resolved.hill?.outside != nil }

    @ViewBuilder
    private func lanes(_ drawing: CourseRouteDrawing) -> some View {
        let kinds = isOutside ? [] : [CourseMarkKind.water, .crossing].filter { kind in resolved.course.marks.contains { $0.kind == kind } }
        if drawing.climb != nil || !kinds.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                if let hill = resolved.hill?.hill {
                    DSLane(title: CourseHillText.laneTitle, detail: CourseHillText.note(hill), value: CourseHillText.value(hill), style: .strong)
                } else if let climb = drawing.climb {
                    DSLane(title: CourseRouteText.climbTitle, value: CourseRouteText.climb(climb), style: .strong)
                }
                if let fast = resolved.fast {
                    DSLane(title: CourseFastText.title, value: CourseFastText.value(fast), style: .strong)
                }
                ForEach(kinds, id: \.self) { kind in
                    CourseMarkLane(kind: kind, value: CourseMarkText.onTheWay(kind, drawing.markPositions), isStrong: true)
                }
            }
            .padding(.bottom, -DSLaneConstants.verticalPadding)
        }
    }

    private func altitudeTitle(_ drawing: CourseRouteDrawing) -> String {
        resolved.hill == nil
            ? CourseRouteText.altitudeTitle(variation: drawing.variation)
            : CourseHillText.altitudeTitle(variation: drawing.variation, outside: isOutside)
    }

    private func map(_ drawing: CourseRouteDrawing) -> some View {
        CourseMapView(
            points: drawing.used, segments: drawing.usedSegments, rest: drawing.rest, turn: drawing.turn, finish: drawing.finish, stop: drawing.stop,
            hill: drawing.hill, marks: drawing.marks, showsArrow: drawing.showsDirection, framesRest: drawing.framesRest,
            aspect: CourseConstants.dayMapAspect, label: CourseRouteText.mapLabel(resolved)
        )
        .id(resolved.course)
    }
}

struct CourseRouteHeadline: View {
    let resolved: ResolvedCourse

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(CourseRouteText.headline(resolved)).font(BrandFonts.cardTitle).foregroundStyle(BrandColors.text)
                .accessibilityAddTraits(.isHeader)
            Text(CourseRouteText.detail(resolved)).font(.subheadline).foregroundStyle(BrandColors.dim)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
