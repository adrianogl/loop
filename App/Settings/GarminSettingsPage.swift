import Storage
import SwiftData
import SwiftUI

struct GarminSettingsPage: View {
    @Environment(AppModel.self) private var model
    @Query private var syncStates: [SyncState]
    @State private var showsKeyHelp = false

    private typealias T = GarminSettingsText

    var body: some View {
        MoreForm(title: MoreText.garmin) {
            GarminAccountSection(model: model.garminAccount)
            syncSection
            Section {
                NavigationLink(value: MorePage.garminZones) {
                    LabeledContent(MoreText.garminZonesRow, value: model.garminZones.enabled ? MoreText.garminZonesOn : MoreText.garminZonesOff)
                }
                NavigationLink(value: MorePage.garminKey) {
                    LabeledContent(MoreText.garminKeyRow, value: model.hasKey ? MoreText.garminKeySaved : MoreText.garminKeyMissing)
                }
            } header: {
                DSSectionTitle(MoreText.garminOnWatch)
            }
        }
        .task { model.garminZones.load(container: model.container) }
        .sheet(isPresented: $showsKeyHelp) { GarminKeyHelpView() }
    }

    private var syncSection: some View {
        Section {
            if case .running(let progress) = model.syncStatus {
                ProgressView(value: progress) {
                    Text(T.syncing(progress))
                }
                Button(T.cancel, role: .cancel) { model.cancelSync() }
            } else {
                Button(T.syncNow) {
                    Task { await model.syncNow(.settings) }
                }
            }
            if case .failed(let failure) = model.syncStatus {
                FailureView(failure: failure) { showsKeyHelp = true }
            }
            LabeledContent(T.lastSync, value: lastSyncText)
        } header: {
            DSSectionTitle(T.syncTitle)
        }
    }

    private var lastSyncText: String {
        guard let date = syncStates.first?.lastSync else { return T.never }
        return date.formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(WorkoutConstants.locale))
    }
}

struct GarminZonesPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        MoreForm(title: MoreText.garminZonesRow) {
            GarminZonesSection(model: model.garminZones) {
                Task { await model.garminZones.sync(container: model.container, client: model.garminAccount.client) }
            }
        }
        .task { model.garminZones.load(container: model.container) }
    }
}

struct GarminKeyPage: View {
    @Environment(AppModel.self) private var model
    @State private var pastedKey = ""
    @State private var keyMessage: String?
    @State private var showsKeyHelp = false

    private typealias T = GarminSettingsText

    var body: some View {
        MoreForm(title: MoreText.garminKeyRow) {
            keySection
            connectionSection
        }
        .sheet(isPresented: $showsKeyHelp) { GarminKeyHelpView() }
    }

    private var keySection: some View {
        Section {
            SecureField(T.keyPlaceholder, text: $pastedKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button(T.saveKey) { saveKey() }
                .disabled(pastedKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            if let keyMessage {
                Text(keyMessage).font(.footnote).foregroundStyle(BrandColors.dim)
            }
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text(model.hasKey ? T.keyStored : T.keyMissing)
                Button(GarminKeyHelpConstants.openLink) { showsKeyHelp = true }
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(BrandColors.accent)
            }
        }
    }

    private var connectionSection: some View {
        Section {
            Button(T.testConnection) {
                Task { await model.testConnection() }
            }
            .disabled(model.connectionStatus == .testing)
            switch model.connectionStatus {
            case .untested:
                EmptyView()
            case .testing:
                HStack(spacing: 8) {
                    ProgressView()
                    Text(T.testing).foregroundStyle(BrandColors.dim)
                }
            case .connected(let date):
                Label(T.connectedAt(date), systemImage: "checkmark.circle.fill")
                    .foregroundStyle(BrandColors.accent)
            case .failed(let failure):
                FailureView(failure: failure) { showsKeyHelp = true }
            }
        } header: {
            DSSectionTitle(T.connectionTitle)
        }
    }

    private func saveKey() {
        do {
            try model.saveKey(pastedKey)
            pastedKey = ""
            keyMessage = T.keySaved
        } catch {
            keyMessage = T.keyNotSaved(error)
        }
    }
}
