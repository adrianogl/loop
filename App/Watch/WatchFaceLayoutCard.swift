import RemoteSync
import SwiftUI

struct WatchFaceLayoutCard: View {
    @Environment(AppModel.self) private var app
    @State private var layout = WatchFaceLayoutStore().layout()

    private typealias T = WatchFaceLayoutText

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            label(T.middle)
            Picker(T.middle, selection: binding(\.middle)) {
                ForEach(WatchFaceMiddle.allCases, id: \.self) { Text(T.middleName($0)).tag($0) }
            }
            .pickerStyle(.segmented)
            label(T.footer)
            Picker(T.footer, selection: binding(\.footer)) {
                ForEach(WatchFaceFooter.allCases, id: \.self) { Text(T.footerName($0)).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.bottom, TrainerPlanScreenConstants.rowsTop)
            toggle(T.nextWeek, \.nextWeek)
            toggle(T.seconds, \.seconds)
            toggle(T.weather, \.weather)
        }
        .brandCard()
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(BrandColors.dim)
            .padding(.top, TrainerPlanScreenConstants.rowsTop)
            .padding(.bottom, TrainerPlanScreenConstants.rowsTop)
    }

    private func toggle(_ title: String, _ key: WritableKeyPath<WatchFaceLayout, Bool>) -> some View {
        TrainerPlanRow(title: title) {
            Toggle(title, isOn: binding(key)).labelsHidden().tint(BrandColors.accentFill)
        }
    }

    private func binding<Value>(_ key: WritableKeyPath<WatchFaceLayout, Value>) -> Binding<Value> {
        Binding(get: { layout[keyPath: key] }, set: { value in
            var next = layout
            next[keyPath: key] = value
            WatchFaceLayoutStore().save(next)
            layout = next
            app.remoteSync.scheduleSync()
            Task { await app.republishWatchReadiness() }
        })
    }
}
