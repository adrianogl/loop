import Foundation
import Observation
import RemoteSync
import UIKit

@MainActor @Observable final class ProfilePhotoModel {
    private typealias C = ProfileConstants

    private(set) var image: UIImage?
    private(set) var errorMessage: String?

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored var client: @MainActor () -> AuthClient? = { nil }
    @ObservationIgnored private var localRevision = 0

    init(fileURL: URL, defaults: UserDefaults) {
        self.fileURL = fileURL
        self.defaults = defaults
        self.image = (try? Data(contentsOf: fileURL)).flatMap(UIImage.init(data:))
    }

    var hasPhoto: Bool { image != nil }

    private var pending: ProfilePhotoPending? {
        get { defaults.string(forKey: C.pendingKey).flatMap(ProfilePhotoPending.init(rawValue:)) }
        set { defaults.set(newValue?.rawValue, forKey: C.pendingKey) }
    }

    func refresh() async {
        guard let client = client() else { return }
        if pending != nil {
            await push(client)
            return
        }
        let revision = localRevision
        do {
            let downloaded = try await client.profilePhoto()
            guard revision == localRevision else { return }
            guard let data = downloaded else {
                try? FileManager.default.removeItem(at: fileURL)
                image = nil
                return
            }
            guard let fresh = UIImage(data: data) else { return }
            try data.write(to: fileURL, options: .atomic)
            image = fresh
        } catch {
            C.logger.error("Falha ao baixar a foto: \(String(describing: error), privacy: .public)")
        }
    }

    func choose(_ picked: UIImage) async {
        guard let data = ProfilePhoto.uploadData(picked), let prepared = UIImage(data: data) else {
            errorMessage = ProfileText.failed
            return
        }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            C.logger.error("Falha ao guardar a foto: \(String(describing: error), privacy: .public)")
        }
        localRevision += 1
        image = prepared
        pending = .upload
        if let client = client() { await push(client) }
    }

    func remove() async {
        localRevision += 1
        try? FileManager.default.removeItem(at: fileURL)
        image = nil
        pending = .delete
        if let client = client() { await push(client) }
    }

    private func push(_ client: AuthClient) async {
        do {
            switch pending {
            case .upload:
                guard let data = try? Data(contentsOf: fileURL) else {
                    pending = nil
                    return
                }
                try await client.putProfilePhoto(data)
            case .delete:
                try await client.deleteProfilePhoto()
            case nil:
                return
            }
            pending = nil
            errorMessage = nil
        } catch {
            errorMessage = ProfileText.failed
            C.logger.error("Falha ao enviar a foto: \(String(describing: error), privacy: .public)")
        }
    }
}
