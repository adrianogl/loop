extension GeminiSchema: Encodable {
    private struct Key: CodingKey {
        let stringValue: String
        var intValue: Int? { nil }
        init(_ value: String) { stringValue = value }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: Key.self)
        switch self {
        case .text:
            try container.encode("string", forKey: Key("type"))
        case .integer:
            try container.encode("integer", forKey: Key("type"))
        case .choice(let values):
            try container.encode("string", forKey: Key("type"))
            try container.encode(values, forKey: Key("enum"))
        case let .list(item, min, max):
            try container.encode("array", forKey: Key("type"))
            try container.encode(item, forKey: Key("items"))
            try container.encode(min, forKey: Key("minItems"))
            try container.encode(max, forKey: Key("maxItems"))
        case .object(let fields):
            try container.encode("object", forKey: Key("type"))
            var properties = container.nestedContainer(keyedBy: Key.self, forKey: Key("properties"))
            for field in fields { try properties.encode(field.schema, forKey: Key(field.name)) }
            try container.encode(fields.map(\.name), forKey: Key("required"))
            try container.encode(false, forKey: Key("additionalProperties"))
        }
    }
}
