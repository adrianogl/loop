import { createHash, randomInt } from 'node:crypto'
import { INSTALL } from './constants.js'

export function newInstallCode(): string {
  const chars = Array.from({ length: INSTALL.length }, () => INSTALL.alphabet[randomInt(INSTALL.alphabet.length)])
  return `${INSTALL.prefix}-${chars.slice(0, INSTALL.groupAt).join('')}-${chars.slice(INSTALL.groupAt).join('')}`
}

export function normalizeInstallCode(input: string): string | undefined {
  const compact = input.toUpperCase().replace(/[^A-Z0-9]/g, '')
  const prefix = [INSTALL.prefix, ...INSTALL.legacyPrefixes].find((candidate) => compact.startsWith(candidate) && compact.length === candidate.length + INSTALL.length)
  const body = prefix ? compact.slice(prefix.length) : compact
  if (body.length !== INSTALL.length || [...body].some((char) => !INSTALL.alphabet.includes(char))) return undefined
  return body
}

export function installCodeHash(code: string): string | undefined {
  const body = normalizeInstallCode(code)
  return body === undefined ? undefined : createHash('sha256').update(`${INSTALL.hashNamespace}:${body}`).digest('hex')
}

export function installLink(appUrl: string, code: string): string {
  return `${new URL(appUrl).origin}${INSTALL.path}?${INSTALL.query}=${code}`
}
