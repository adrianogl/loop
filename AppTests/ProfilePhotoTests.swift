import Foundation
import GarminAPI
import RemoteSync
import Synchronization
import Testing
import UIKit
@testable import loop

private final class PhotoServer: HTTPTransport {
    private struct State {
        var stored: Data?
        var offline = false
        var requests: [String] = []
    }

    private let state: Mutex<State>

    init(stored: Data? = nil) {
        state = Mutex(State(stored: stored))
    }

    var stored: Data? { state.withLock { $0.stored } }
    var requests: [String] { state.withLock { $0.requests } }
    func setOffline(_ value: Bool) { state.withLock { $0.offline = value } }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let method = request.httpMethod ?? ""
        let reply = state.withLock { state -> (Int, Data)? in
            state.requests.append(method)
            guard !state.offline else { return nil }
            switch method {
            case "PUT":
                state.stored = request.httpBody
                return (204, Data())
            case "DELETE":
                state.stored = nil
                return (204, Data())
            default:
                return state.stored.map { (200, $0) } ?? (404, Data(#"{"error":"no_photo"}"#.utf8))
            }
        }
        guard let reply else { throw URLError(.notConnectedToInternet) }
        return (reply.1, HTTPURLResponse(url: request.url!, statusCode: reply.0, httpVersion: nil, headerFields: nil)!)
    }
}

@MainActor @Suite struct ProfilePhotoTests {
    private func image(width: CGFloat, height: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            UIColor.blue.setFill()
            context.fill(CGRect(x: (width - min(width, height)) / 2, y: (height - min(width, height)) / 2, width: min(width, height), height: min(width, height)))
        }
    }

    private func pixel(_ image: UIImage, x: Int, y: Int) -> (r: UInt8, b: UInt8) {
        let cg = image.cgImage!
        var data = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(cg, in: CGRect(x: -x, y: -(cg.height - 1 - y), width: cg.width, height: cg.height))
        return (data[0], data[2])
    }

    private func model(_ server: PhotoServer, folder: URL = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)) -> (ProfilePhotoModel, URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: ProfileConstants.fileName)
        let model = ProfilePhotoModel(fileURL: url, defaults: UserDefaults(suiteName: UUID().uuidString)!)
        model.client = { AuthClient(baseURL: URL(string: "https://sync.test")!, token: "sessao", transport: server) }
        return (model, url)
    }

    @Test func cropKeepsTheCenterSquare() throws {
        let square = try #require(ProfilePhoto.squareCrop(image(width: 1200, height: 800)))
        #expect(square.size == CGSize(width: 512, height: 512))
        #expect(square.scale == 1)
        #expect(pixel(square, x: 2, y: 256).b > 200)
        #expect(pixel(square, x: 509, y: 256).b > 200)
        #expect(pixel(square, x: 256, y: 2).r < 50)
    }

    @Test func tallImageIsCroppedVertically() throws {
        let square = try #require(ProfilePhoto.squareCrop(image(width: 600, height: 1500)))
        #expect(square.size == CGSize(width: 512, height: 512))
        #expect(pixel(square, x: 256, y: 2).b > 200)
        #expect(pixel(square, x: 256, y: 509).b > 200)
    }

    @Test func smallImageIsNotEnlarged() throws {
        let square = try #require(ProfilePhoto.squareCrop(image(width: 300, height: 200)))
        #expect(square.size == CGSize(width: 200, height: 200))
    }

    @Test func uploadIsJPEGUpTo512AndUnderTheServerLimit() throws {
        let data = try #require(ProfilePhoto.uploadData(image(width: 3000, height: 4000)))
        #expect(data.prefix(3) == Data([0xFF, 0xD8, 0xFF]))
        #expect(data.count <= ProfileConstants.maxUploadBytes)
        let decoded = try #require(UIImage(data: data))
        #expect(decoded.size.width * decoded.scale == 512)
        #expect(decoded.size.height * decoded.scale == 512)
    }

    @Test func tabIconIsCircularAndKeepsItsColors() {
        let icon = ProfilePhoto.tabIcon(photo: image(width: 100, height: 100), initials: "AG", attention: true, traits: UITraitCollection(userInterfaceStyle: .dark))
        #expect(icon.size == CGSize(width: ProfileConstants.tabSize, height: ProfileConstants.tabSize))
        #expect(icon.renderingMode == .alwaysOriginal)
    }

    @Test func changePhotoOffersCameraAndRemovalOnlyWhenTheyApply() {
        #expect(ProfilePhoto.choices(cameraAvailable: true, hasPhoto: true) == [.library, .camera, .remove])
        #expect(ProfilePhoto.choices(cameraAvailable: false, hasPhoto: false) == [.library])
        #expect(ProfilePhoto.choices(cameraAvailable: true, hasPhoto: false).map(\.title) == ["Escolher da galeria", "Tirar foto"])
    }

    @Test func initialsComeFromTheAccountName() {
        #expect(MoreStatus.initials("Adriano Gonçalves") == "AG")
        #expect(MoreStatus.initials("Ana Maria Souza") == "AS")
        #expect(MoreStatus.initials("thaís") == "T")
        #expect(MoreStatus.initials(nil) == "?")
    }

    @Test func choosingSavesLocallyAndSendsToTheAccount() async throws {
        let server = PhotoServer()
        let (photo, url) = model(server)

        await photo.choose(image(width: 900, height: 600))

        let sent = try #require(server.stored)
        #expect(sent == (try Data(contentsOf: url)))
        #expect(photo.hasPhoto)
        #expect(photo.errorMessage == nil)
    }

    @Test func cachedPhotoShowsOfflineAndUploadRetriesLater() async throws {
        let server = PhotoServer()
        server.setOffline(true)
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: ProfileConstants.fileName)
        let first = ProfilePhotoModel(fileURL: url, defaults: defaults)
        first.client = { AuthClient(baseURL: URL(string: "https://sync.test")!, token: "sessao", transport: server) }

        await first.choose(image(width: 400, height: 400))
        #expect(server.stored == nil)
        #expect(first.errorMessage != nil)

        let reopened = ProfilePhotoModel(fileURL: url, defaults: defaults)
        reopened.client = first.client
        #expect(reopened.hasPhoto)
        server.setOffline(false)
        await reopened.refresh()
        #expect(server.stored == (try Data(contentsOf: url)))
        #expect(server.requests.last == "PUT")
    }

    @Test func refreshDownloadsFromTheAccountAndRemovalDeletesIt() async throws {
        let remote = try #require(ProfilePhoto.uploadData(image(width: 600, height: 600)))
        let server = PhotoServer(stored: remote)
        let (photo, url) = model(server)

        await photo.refresh()
        #expect(photo.hasPhoto)
        #expect((try Data(contentsOf: url)) == remote)

        await photo.remove()
        #expect(!photo.hasPhoto)
        #expect(server.stored == nil)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func refreshClearsTheCacheWhenTheAccountHasNoPhoto() async throws {
        let server = PhotoServer()
        let (photo, url) = model(server)
        try ProfilePhoto.uploadData(image(width: 50, height: 50))!.write(to: url)
        let cached = ProfilePhotoModel(fileURL: url, defaults: UserDefaults(suiteName: UUID().uuidString)!)
        cached.client = photo.client
        #expect(cached.hasPhoto)

        await cached.refresh()

        #expect(!cached.hasPhoto)
    }
}
