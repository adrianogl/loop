import SwiftUI

struct ZoneColorBar: View {
    let zone: Int

    var body: some View {
        if BrandColors.zoneStriped(zone) {
            Rectangle().dsStriped(BrandColors.zone(zone), stripe: BrandColors.zoneStripe)
        } else {
            Rectangle().fill(BrandColors.zone(zone))
        }
    }
}
