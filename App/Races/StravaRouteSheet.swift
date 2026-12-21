import RemoteSync
import SwiftUI

struct StravaRouteSheet: View {
    let onPick: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var model: StravaRouteModel

    init(client: StravaClient?, onPick: @escaping (Data) -> Void) {
        self.onPick = onPick
        _model = State(initialValue: StravaRouteModel(client: client))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                StravaRouteForm(model: model) { data in
                    onPick(data)
                    dismiss()
                }
                .padding(.horizontal, BrandConstants.screenPadding)
                .padding(.bottom, DSSpacing.s6)
            }
            .background(BrandBackground())
            .navigationTitle(RacesConstants.stravaRouteTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(RacesConstants.cancel) { dismiss() }
                }
            }
        }
        .task(id: model.link) {
            try? await Task.sleep(for: RacesConstants.stravaRouteDebounce)
            guard !Task.isCancelled else { return }
            await model.load()
        }
    }
}

struct StravaRouteForm: View {
    @Bindable var model: StravaRouteModel
    let onUse: (Data) -> Void

    private typealias C = RacesConstants

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.s4) {
            DSLaneGroup(title: C.stravaRouteField, first: true) {
                DSFieldLane(label: C.stravaRouteField, placeholder: C.stravaRoutePlaceholder, text: $model.link, keyboard: .URL) {
                    PasteButton(payloadType: String.self) { strings in
                        guard let pasted = strings.first else { return }
                        Task { @MainActor in model.link = pasted }
                    }
                    .labelStyle(.titleOnly)
                    .buttonBorderShape(.capsule)
                    .tint(BrandColors.accentFill)
                }
            }
            Text(C.stravaRouteHint)
                .font(.footnote)
                .foregroundStyle(BrandColors.dim)
                .fixedSize(horizontal: false, vertical: true)
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle:
            EmptyView()
        case .loading:
            BrandLoader(size: .regular)
                .frame(maxWidth: .infinity)
                .padding(.vertical, DSSpacing.s5)
        case .failed(let message):
            DSStatusLine(tone: .attention, text: message)
        case .ready(let preview):
            VStack(alignment: .leading, spacing: DSSpacing.s3) {
                Text(preview.name)
                    .font(.headline)
                    .foregroundStyle(BrandColors.text)
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.s5) {
                    DSStat(value: RacesText.km(preview.meters / C.metersPerKm), label: C.stravaRouteKm)
                    DSStat(value: String(format: C.stravaRouteGainFormat, Int(preview.elevationGain.rounded())), label: C.stravaRouteGain)
                    DSStat(value: preview.profile.count.formatted(), label: C.stravaRoutePoints)
                }
                RaceAltitudeChart(points: preview.profile)
                Button(C.stravaRouteUse) { onUse(preview.data) }
                    .buttonStyle(DSButtonStyle(role: .primary))
                    .padding(.top, DSSpacing.s2)
            }
        }
    }
}
