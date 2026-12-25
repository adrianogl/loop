import SwiftUI

struct ZoneColorBar: View {
    let zone: Int

    var body: some View {
        Rectangle().fill(BrandColors.zone(zone))
    }
}
