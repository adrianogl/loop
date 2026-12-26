import { GEMINI } from './narrativeConstants.js'
import { NarrativeError } from './narrativeError.js'
import type { NarrativeEnv, NarrativePrompt } from './narrative.types.js'
import { asObject } from './weeklyEmailValidate.js'

function items(value: unknown): Record<string, unknown>[] {
  return Array.isArray(value) ? value.map(asObject).filter((item) => item !== undefined) : []
}

export function interactionJson(interaction: Record<string, unknown> | undefined): unknown {
  if (interaction?.status !== 'completed') throw new NarrativeError(interaction?.status === 'incomplete' ? 'gemini_incomplete' : 'gemini_not_completed')
  const text = items(interaction.steps)
    .filter((step) => step.type === 'model_output')
    .flatMap((step) => items(step.content))
    .map((content) => (content.type === 'text' && typeof content.text === 'string' ? content.text : ''))
    .join('')
  try {
    return JSON.parse(text)
  } catch {
    throw new NarrativeError('gemini_invalid_output')
  }
}

export function createInteraction(env: NarrativeEnv, apiKey: string, prompt: NarrativePrompt): Promise<Response> {
  return env.fetcher(GEMINI.url, {
    method: 'POST',
    headers: { 'x-goog-api-key': apiKey, 'api-revision': GEMINI.revision, 'content-type': 'application/json' },
    body: JSON.stringify({
      model: GEMINI.model,
      system_instruction: prompt.instructions,
      input: prompt.input,
      store: false,
      generation_config: { thinking_level: GEMINI.thinkingLevel, max_output_tokens: GEMINI.maxOutputTokens },
      response_format: { type: 'text', mime_type: 'application/json', schema: prompt.schema },
    }),
    signal: AbortSignal.timeout(env.timeoutMs),
  })
}
