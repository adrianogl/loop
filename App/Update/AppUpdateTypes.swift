import Foundation

struct AppRelease: Codable, Equatable, Sendable {
    let versao: String
    let build: Int
    let versao_app: String
    let notas: [String]
    var novidades: [AppHighlight]? = nil
    var historico: [AppReleaseNotes]? = nil
    var loop: AppLoopRelease? = nil

    func loopURL(bundleId: String?) -> URL? {
        guard bundleId == LoopNoticeConstants.legacyBundleId, let loop, loop.disponivel,
              let url = loop.instalar.flatMap(URL.init(string:)), url.scheme == LoopNoticeConstants.urlScheme, url.host != nil
        else { return nil }
        return url
    }
}

struct AppLoopRelease: Codable, Equatable, Sendable {
    var disponivel = false
    var instalar: String? = nil

    init(disponivel: Bool, instalar: String? = nil) {
        self.disponivel = disponivel
        self.instalar = instalar
    }

    init(from decoder: any Decoder) throws {
        let container = try? decoder.container(keyedBy: CodingKeys.self)
        disponivel = (try? container?.decodeIfPresent(Bool.self, forKey: .disponivel)) ?? false
        instalar = try? container?.decodeIfPresent(String.self, forKey: .instalar)
    }
}

struct AppReleaseNotes: Codable, Equatable, Sendable {
    let versao: String
    let notas: [String]
    var novidades: [AppHighlight]? = nil
    var data: String? = nil

    var highlights: [AppHighlight] {
        if let novidades, !novidades.isEmpty { return novidades }
        return notas.map { AppHighlight(title: $0) }
    }
}

struct AppHighlight: Codable, Equatable, Hashable, Sendable {
    let title: String
    var detail: String? = nil
    var place: String? = nil

    enum CodingKeys: String, CodingKey {
        case title = "titulo"
        case detail = "detalhe"
        case place = "onde"
    }

    var section: AppSection? {
        url.flatMap(AppSection.init(url:))
    }

    var url: URL? {
        guard let place, !place.isEmpty, let url = URL(string: AppUpdateConstants.linkScheme + place), url.host() != nil else { return nil }
        return url
    }
}

struct AppUpdate: Equatable, Sendable {
    let latest: String
    let installed: String
    let highlights: [AppHighlight]
}

struct AppVersionEntry: Equatable, Sendable, Identifiable {
    let version: String
    let day: String?
    let highlights: [AppHighlight]

    var id: String { version }
}

struct AppVersionSummary: Equatable, Sendable {
    let installed: String
    let latest: String?
    let hasUpdate: Bool
    let entries: [AppVersionEntry]
}
