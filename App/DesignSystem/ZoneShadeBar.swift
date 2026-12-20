import SwiftUI

struct ZoneShadeBar: View {
    let zone: Int

    var body: some View {
        if BrandColors.zoneStriped(zone) {
            Rectangle().dsStriped(BrandColors.zoneShade(zone), stripe: BrandColors.intensityStripe)
        } else {
            Rectangle().fill(BrandColors.zoneShade(zone))
        }
    }
}
