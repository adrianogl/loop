import { NARRATIVE } from './narrativeConstants.js'
import type { NarrativeBlockInput, NarrativeKind, NarrativeParse } from './narrative.types.js'
import { asObject, isLine } from './weeklyEmailValidate.js'

const L = NARRATIVE.limits

function isKind(value: unknown): value is NarrativeKind {
  return NARRATIVE.kinds.some((kind) => kind === value)
}

function isKey(value: unknown): value is string {
  return typeof value === 'string' && NARRATIVE.keyPattern.test(value)
}

function parseFacts(value: unknown, max: number): string[] | undefined {
  if (!Array.isArray(value) || value.length === 0 || value.length > max) return undefined
  return value.every((fact) => isLine(fact, L.fact)) ? value.map((fact: string) => fact.trim()) : undefined
}

function parseBlock(value: unknown): NarrativeBlockInput | undefined {
  const block = asObject(value)
  if (block === undefined || !isLine(block.id, L.blockId) || !isLine(block.title, L.blockTitle)) return undefined
  const facts = parseFacts(block.facts, L.blockFacts)
  return facts === undefined ? undefined : { id: block.id, title: block.title.trim(), facts }
}

function parseBlocks(value: unknown): NarrativeBlockInput[] | undefined {
  if (!Array.isArray(value) || value.length > L.blocks) return undefined
  const blocks = value.map(parseBlock).filter((block) => block !== undefined)
  const unique = new Set(blocks.map((block) => block.id)).size
  return blocks.length === value.length && unique === value.length ? blocks : undefined
}

export function parseNarrative(text: string): NarrativeParse {
  let raw: unknown
  try {
    raw = JSON.parse(text)
  } catch {
    return { ok: false, error: 'invalid_json' }
  }
  const body = asObject(raw)
  if (body === undefined) return { ok: false, error: 'invalid_json' }
  if (!isKind(body.kind)) return { ok: false, error: 'invalid_kind' }
  if (!isKey(body.key)) return { ok: false, error: 'invalid_key' }
  const facts = parseFacts(body.facts, L.facts)
  if (facts === undefined) return { ok: false, error: 'invalid_facts' }
  const blocks = parseBlocks(body.blocks)
  if (blocks === undefined) return { ok: false, error: 'invalid_blocks' }
  if (body.backfill !== undefined && typeof body.backfill !== 'boolean') return { ok: false, error: 'invalid_backfill' }
  return { ok: true, value: { kind: body.kind, key: body.key, facts, blocks, backfill: body.backfill ?? false } }
}
