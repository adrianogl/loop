import SwiftUI
import WorkoutAnalysis

struct RouteStopsList: View {
    let stops: [WorkoutStop]
    @State private var expanded = false
    @State private var showsRests: Bool

    private typealias C = RouteStopsConstants

    init(stops: [WorkoutStop], showsRests: Bool = false) {
        self.stops = stops
        _showsRests = State(initialValue: showsRests)
    }

    var body: some View {
        let rests = RouteStopsText.rests(stops)
        let unplanned = RouteStopsText.unplanned(stops)
        VStack(alignment: .leading, spacing: 0) {
            if !rests.isEmpty {
                restsRow(rests, unplanned: unplanned)
                if showsRests {
                    ForEach(rests, id: \.number) { row($0) }
                }
            }
            ForEach(expanded ? unplanned : Array(unplanned.prefix(C.visibleStops)), id: \.number) { stop in
                row(stop)
            }
            if unplanned.count > C.visibleStops {
                Button {
                    withAnimation(.snappy) { expanded.toggle() }
                } label: {
                    HStack(spacing: DSSpacing.tight) {
                        Text(expanded ? C.less : RouteStopsText.more(unplanned.count - C.visibleStops))
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).rotationEffect(.degrees(expanded ? 180 : 0))
                    }
                    .foregroundStyle(BrandColors.accent)
                    .frame(maxWidth: .infinity, minHeight: DSFoldConstants.rowHeight, alignment: .leading)
                    .contentShape(Rectangle())
                    .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func restsRow(_ rests: [WorkoutStop], unplanned: [WorkoutStop]) -> some View {
        Button {
            withAnimation(.snappy) { showsRests.toggle() }
        } label: {
            HStack(spacing: DSSpacing.s2) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(RouteStopsText.restTitle(rests)).font(.subheadline).foregroundStyle(BrandColors.text)
                    Text(RouteStopsText.unplannedText(unplanned)).font(.footnote).foregroundStyle(BrandColors.dim)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: DSSpacing.s2)
                Text(RouteStopsText.total(rests)).font(BrandFonts.number(C.valueSize)).foregroundStyle(BrandColors.text)
                CardDisclosure(expanded: showsRests)
            }
            .padding(.vertical, DSSpacing.s3)
            .contentShape(Rectangle())
            .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
            .accessibilityElement(children: .combine)
        }
        .buttonStyle(.plain)
        .accessibilityValue(showsRests ? DSFoldConstants.open : DSFoldConstants.closed)
    }

    private func row(_ stop: WorkoutStop) -> some View {
        HStack(spacing: DSSpacing.s3) {
            RouteStopPin(stops: [stop])
            VStack(alignment: .leading, spacing: 1) {
                Text(RouteStopsText.kilometer(stop)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Text(RouteStopsText.reason(stop)).font(.footnote).foregroundStyle(BrandColors.dim).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: DSSpacing.s2)
            Text(WorkoutFormat.clock(stop.seconds)).font(BrandFonts.number(C.valueSize)).foregroundStyle(BrandColors.text)
        }
        .padding(.vertical, DSSpacing.s2)
        .overlay(alignment: .top) { Rectangle().fill(BrandColors.line).frame(height: 1) }
        .accessibilityElement(children: .combine)
    }
}
