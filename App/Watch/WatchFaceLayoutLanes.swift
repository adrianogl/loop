import RemoteSync
import SwiftUI

struct WatchFaceLayoutLanes: View {
    @Environment(AppModel.self) private var app
    @State private var layout = WatchFaceLayoutStore().layout()

    private typealias T = WatchFaceLayoutText

    var body: some View {
        menuLane(T.middle, selection: binding(\.middle), options: WatchFaceMiddle.allCases, name: T.middleName)
        menuLane(T.footer, selection: binding(\.footer), options: WatchFaceFooter.allCases, name: T.footerName)
        DSLaneToggle(title: T.nextWeek, isOn: binding(\.nextWeek))
        DSLaneToggle(title: T.seconds, isOn: binding(\.seconds))
        DSLaneToggle(title: T.weather, isOn: binding(\.weather))
    }

    private func menuLane<Value: Hashable>(_ title: String, selection: Binding<Value>, options: [Value], name: @escaping (Value) -> String) -> some View {
        DSLane(title: title) {
            Picker(title, selection: selection) {
                ForEach(options, id: \.self) { Text(name($0)).tag($0) }
            }
            .labelsHidden()
            .tint(BrandColors.text)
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
