import SwiftUI

struct WeekKilometers: View {
    let done: Double
    let planned: Double?

    private typealias C = TodayConstants

    var body: some View {
        (Text(TodayText.decimal(done, fractionDigits: 0)).font(BrandFonts.number(C.weekNumberSize)).foregroundStyle(BrandColors.text)
            + Text(planned.map { String(format: C.weekPlannedFormat, TodayText.decimal($0, fractionDigits: 0)) } ?? C.weekUnit)
            .font(BrandFonts.number(C.weekUnitSize)).foregroundStyle(BrandColors.dim))
    }
}
