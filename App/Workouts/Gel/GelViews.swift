import Insights
import SwiftUI

struct GelCircle: View {
    let text: String
    var size: CGFloat = GelViewConstants.circleSize
    var line: CGFloat = GelViewConstants.circleLine
    var filled = false

    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .foregroundStyle(BrandColors.text)
            .frame(width: size, height: size)
            .background(Circle().fill(filled ? BrandColors.background : Color.clear))
            .overlay(Circle().strokeBorder(BrandColors.text, lineWidth: line))
    }
}

struct GelTodayLine: View {
    let plan: GelPlan

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s1) {
            HStack(alignment: .center, spacing: DSSpacing.s2) {
                GelCircle(text: GelPlanText.countLabel(plan))
                Text(GelPlanText.todayTitle(plan)).font(.subheadline).foregroundStyle(BrandColors.text)
                Spacer(minLength: DSSpacing.s2)
                Text(GelPlanText.kilometers(plan)).font(BrandFonts.number(15)).foregroundStyle(BrandColors.text)
            }
            Text(GelPlanText.todayNote(plan)).font(.caption).foregroundStyle(BrandColors.dim)
        }
        .padding(.top, DSSpacing.s2)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}

struct GelRouteLine: View {
    let plan: GelPlan

    private typealias C = GelViewConstants

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let total = max(plan.totalMeters, 1)
            let lineY = C.routeCircleSize / 2
            ZStack(alignment: .topLeading) {
                Capsule().fill(BrandColors.track)
                    .frame(width: width, height: C.routeLineHeight)
                    .offset(y: lineY - C.routeLineHeight / 2)
                ForEach(Array(plan.blocks.enumerated()), id: \.offset) { _, block in
                    let start = width * block.startMeters / total
                    let end = width * block.endMeters / total
                    Capsule().fill(BrandColors.intensityModerate)
                        .frame(width: max(0, end - start), height: C.routeBlockHeight)
                        .offset(x: start, y: lineY - C.routeBlockHeight / 2)
                }
                ForEach(plan.gels) { gel in
                    let x = width * gel.km * WorkoutConstants.metersPerKilometer / total
                    GelCircle(text: GelPlanText.circleLabel(gel), size: C.routeCircleSize, line: C.routeCircleLine, filled: true)
                        .offset(x: x - C.routeCircleSize / 2)
                    label(String(format: GelPlanTextConstants.kilometerFormat, GelPlanText.kilometer(gel.km)), x: x, width: width, anchor: .center)
                }
                label(GelPlanText.startLabel(), x: 0, width: width, anchor: .leading)
                label(GelPlanText.endLabel(plan), x: width, width: width, anchor: .trailing)
            }
        }
        .frame(height: C.routeHeight)
        .accessibilityHidden(true)
    }

    private func label(_ text: String, x: CGFloat, width: CGFloat, anchor: HorizontalAlignment) -> some View {
        let C = GelViewConstants.self
        let left: CGFloat = switch anchor {
        case .leading: 0
        case .trailing: width - C.routeLabelWidth
        default: min(max(0, x - C.routeLabelWidth / 2), width - C.routeLabelWidth)
        }
        let alignment: Alignment = switch anchor {
        case .leading: .leading
        case .trailing: .trailing
        default: .center
        }
        return Text(text)
            .font(.caption2)
            .foregroundStyle(BrandColors.dim)
            .frame(width: C.routeLabelWidth, alignment: alignment)
            .offset(x: left, y: C.routeCircleSize + 2)
    }
}

struct GelSection: View {
    let plan: GelPlan
    @AppStorage(GelPreferenceConstants.gramsDefaultsKey) private var storedGrams = GelPreferenceConstants.defaultGrams

    private typealias T = GelPlanTextConstants

    var body: some View {
        VStack(alignment: .leading, spacing: GelViewConstants.rowSpacing) {
            GelRouteLine(plan: plan)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(plan.gels) { gel in
                    HStack(alignment: .center, spacing: DSSpacing.s2) {
                        GelCircle(text: GelPlanText.circleLabel(gel))
                        Text(GelPlanText.laneTitle(gel)).font(.subheadline).foregroundStyle(BrandColors.text)
                        Spacer(minLength: DSLaneConstants.spacing)
                        DSLaneValue(text: GelPlanText.minutes(gel))
                    }
                    .padding(.vertical, DSLaneConstants.verticalPadding)
                    .padding(.horizontal, DSLaneConstants.horizontalPadding)
                    .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(GelPlanText.laneAccessibility(gel))
                }
                DSLane(title: T.totalTitle, value: GelPlanText.total(plan))
                DSStepperLane(
                    title: T.gramsTitle, value: GelPlanText.grams(grams),
                    canDecrement: grams > GelPlanner.gramsPerGel.lowerBound, canIncrement: grams < GelPlanner.gramsPerGel.upperBound,
                    onDecrement: { storedGrams = grams - 1 }, onIncrement: { storedGrams = grams + 1 }
                )
                .fixedSize(horizontal: false, vertical: true)
                Text(T.gramsHelp).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, DSLaneConstants.horizontalPadding)
                    .padding(.bottom, DSLaneConstants.verticalPadding)
            }
            .overlay(alignment: .bottom) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            if let fade = GelPlanText.fadeNote(plan) {
                Text(fade).font(.caption).foregroundStyle(BrandColors.attentionText).fixedSize(horizontal: false, vertical: true)
            } else {
                Text(GelPlanText.rule(plan)).font(.caption).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var grams: Int { plan.gramsPerGel }
}
