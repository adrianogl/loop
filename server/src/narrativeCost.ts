import { GEMINI, NANOS_PER_MICRO } from './narrativeConstants.js'
import type { NarrativeCharge } from './narrative.types.js'
import { asObject } from './weeklyEmailValidate.js'

function costMicros(inputTokens: number, outputTokens: number): number {
  return Math.ceil((inputTokens * GEMINI.inputNanosPerToken + outputTokens * GEMINI.outputNanosPerToken) / NANOS_PER_MICRO)
}

export const WORST_CASE_CHARGE: NarrativeCharge = {
  inputTokens: null,
  outputTokens: null,
  costMicros: costMicros(GEMINI.maxInputTokens, GEMINI.maxOutputTokens),
  estimated: true,
}

export const NOT_BILLED_CHARGE: NarrativeCharge = { inputTokens: 0, outputTokens: 0, costMicros: 0, estimated: false }

function tokens(value: unknown): number | undefined {
  return typeof value === 'number' && Number.isSafeInteger(value) && value >= 0 ? value : undefined
}

export function chargeFromUsage(raw: unknown): NarrativeCharge {
  const usage = asObject(raw)
  const input = tokens(usage?.total_input_tokens)
  const output = tokens(usage?.total_output_tokens)
  const thought = tokens(usage?.total_thought_tokens)
  const total = tokens(usage?.total_tokens)
  if (input === undefined || input === 0 || output === undefined) return WORST_CASE_CHARGE
  if (thought === undefined && total === undefined) return WORST_CASE_CHARGE
  const outputTokens = Math.max(output + (thought ?? 0), (total ?? 0) - input)
  return { inputTokens: input, outputTokens, costMicros: costMicros(input, outputTokens), estimated: false }
}
