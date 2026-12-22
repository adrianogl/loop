import SwiftUI
import WorkoutAnalysis

struct RouteStopsList: View {
    let stops: [WorkoutStop]
    @State private var expanded = false

    private typealias C = RouteStopsConstants

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(expanded ? stops : Array(stops.prefix(C.visibleStops)), id: \.number) { stop in
                row(stop)
            }
            if stops.count > C.visibleStops {
                Button {
                    withAnimation(.snappy) { expanded.toggle() }
                } label: {
                    HStack(spacing: DSSpacing.tight) {
                        Text(expanded ? C.less : RouteStopsText.more(stops.count - C.visibleStops))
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
