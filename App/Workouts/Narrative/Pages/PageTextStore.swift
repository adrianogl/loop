import Foundation

struct PageTextStore {
    let texts: GeneratedTextStore

    init(defaults: UserDefaults = AccountScope.current.defaults) {
        texts = GeneratedTextStore(defaults: defaults)
    }

    func text(_ kind: PageKind, key: String) -> PageText? {
        texts.text(for: Self.key(kind, key)).flatMap { try? JSONDecoder().decode(PageText.self, from: Data($0.utf8)) }
    }

    func text(_ source: PageSource) -> PageText? {
        text(source.kind, key: source.key).flatMap { $0.version == source.version ? $0 : nil }
    }

    func save(_ text: PageText, _ kind: PageKind, key: String) {
        guard let data = try? JSONEncoder().encode(text) else { return }
        texts.save(String(decoding: data, as: UTF8.self), for: Self.key(kind, key))
    }

    private static func key(_ kind: PageKind, _ key: String) -> [String] {
        [PageTextConstants.storeKey, kind.rawValue, key]
    }
}
