import { describe, expect, it } from 'vitest'
import { storedWorkoutKey } from '../src/narratives.js'

describe('chave guardada da corrida', () => {
  const key = 'a'.repeat(64)

  it('é estável na conta e diferente entre contas', () => {
    expect(storedWorkoutKey('conta-a', key)).toBe(storedWorkoutKey('conta-a', key))
    expect(storedWorkoutKey('conta-a', key)).not.toBe(storedWorkoutKey('conta-b', key))
  })

  it('não guarda a chave recebida', () => {
    expect(storedWorkoutKey('conta-a', key)).toMatch(/^[0-9a-f]{64}$/)
    expect(storedWorkoutKey('conta-a', key)).not.toBe(key)
  })
})
