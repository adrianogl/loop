enum GeminiCost {
    private typealias C = GeminiConstants

    static func micros(input: Int, output: Int) -> Int {
        let nanos = input * C.inputNanosPerToken + output * C.outputNanosPerToken
        return (nanos + C.nanosPerMicro - 1) / C.nanosPerMicro
    }

    static func worstCase(bodyBytes: Int, maxOutputTokens: Int) -> Int {
        micros(input: bodyBytes, output: maxOutputTokens)
    }

    static func charge(_ usage: GeminiUsage?) -> GeminiCharge {
        guard let usage, let input = usage.total_input_tokens, input > 0, let output = usage.total_output_tokens, output >= 0,
              usage.total_thought_tokens != nil || usage.total_tokens != nil else { return .worstCase }
        let billed = max(output + max(usage.total_thought_tokens ?? 0, 0), (usage.total_tokens ?? 0) - input)
        return .measured(micros(input: input, output: billed))
    }
}
