import SwiftUI

struct RaceCoursePointsCard: View {
    let distance: Double
    let targetSeconds: Double?
    var weather: RaceWeatherReading?
    @AppStorage private var waterText: String
    @AppStorage(GelPreferenceConstants.gramsDefaultsKey) private var gelGrams = GelPreferenceConstants.defaultGrams
    @State private var editingWater = false
    @FocusState private var focused: Bool

    private typealias C = CoursePointsConstants

    init(raceId: UUID, distance: Double, targetSeconds: Double?, weather: RaceWeatherReading?) {
        self.distance = distance
        self.targetSeconds = targetSeconds
        self.weather = weather
        _waterText = AppStorage(wrappedValue: "", C.defaultsPrefix + raceId.uuidString)
    }

    var body: some View {
        let water = CoursePointsBuilder.water(waterText)
        let gels = CoursePointsBuilder.gels(distance: distance, targetSeconds: targetSeconds, gramsPerGel: gelGrams)
        VStack(alignment: .leading, spacing: 0) {
            DSSectionTitle(C.title).padding(.bottom, DSSpacing.s2)
            if !gels.isEmpty {
                DSLane(title: C.gelTitle, detail: RacesText.kmList(gels))
            }
            DSLane(title: C.waterTitle, detail: water.isEmpty ? C.waterEmpty : RacesText.kmList(water)) {
                Button(editingWater ? C.waterDone : (water.isEmpty ? C.waterAdd : C.waterEdit)) {
                    withAnimation(.snappy) { editingWater.toggle() }
                    focused = editingWater
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(BrandColors.accent)
                .frame(minWidth: DSLaneConstants.minHeight, minHeight: DSLaneConstants.minHeight, alignment: .trailing)
                .contentShape(Rectangle())
                .dsLaneControlAlignment()
                .padding(.vertical, -DSLaneConstants.verticalPadding)
            }
            if editingWater {
                VStack(alignment: .leading, spacing: DSSpacing.s1) {
                    Text(C.waterLabel).font(.caption).foregroundStyle(BrandColors.dim)
                    TextField(C.waterPlaceholder, text: $waterText)
                        .keyboardType(.numbersAndPunctuation)
                        .textFieldStyle(.roundedBorder)
                        .focused($focused)
                }
                .padding(.bottom, DSSpacing.s3)
            }
            if let weather {
                DSLane(title: RaceWeatherText.title, detail: RaceWeatherText.context(weather)) {
                    DSLaneValue(text: RaceWeatherText.temperature(weather))
                }
            }
        }
    }
}
