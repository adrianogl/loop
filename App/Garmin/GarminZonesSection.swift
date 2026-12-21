import SwiftUI

struct GarminZonesSection: View {
    @Bindable var model: GarminZonesModel
    let retry: () -> Void
    private typealias C = GarminZonesConstants

    var body: some View {
        DSLaneGroup {
            DSLaneToggle(title: C.toggle, isOn: $model.enabled)
        }
        if let threshold = model.threshold {
            DSLaneGroup(title: C.groupTitle(threshold)) {
                ForEach(Array(model.ranges().enumerated()), id: \.element.name) { index, zone in
                    DSLane(title: zone.name) {
                        ZoneColorBar(zone: index + C.firstZone)
                            .frame(width: C.swatchSize, height: C.swatchSize)
                            .clipShape(.rect(cornerRadius: C.swatchCorner))
                            .accessibilityHidden(true)
                        DSLaneValue(text: zone.text)
                    }
                }
            }
            if model.enabled {
                DSLaneGroup(title: C.garminGroup) {
                    if model.failed {
                        DSLane(title: C.updatedShort) { DSStateBadge(tone: .bad, text: C.failedBadge) }
                    } else {
                        DSLane(title: C.updatedShort) {
                            DSStateBadge(tone: model.updatedAt == nil ? .neutral : .good, text: model.updatedAt.map { $0.formatted(.relative(presentation: .named)) } ?? C.never)
                        }
                    }
                }
                if model.failed {
                    Button(C.retry, action: retry)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(BrandColors.accent)
                        .buttonStyle(.plain)
                        .frame(minHeight: DSLaneConstants.minHeight)
                        .disabled(model.isWorking)
                }
            }
        } else {
            DSStatusLine(tone: nil, text: C.noThreshold)
        }
        Text(C.note).font(.footnote).foregroundStyle(BrandColors.dim)
    }
}
