import { describe, expect, it } from 'vitest'
import { olderIpas, publishIpa } from '../scripts/uploadIpa.js'

function fakeBlobs(stored: string[], uploadError?: Error) {
  const calls: string[] = []
  return {
    calls,
    list: async () => stored,
    upload: async (pathname: string) => {
      if (uploadError !== undefined) throw uploadError
      calls.push(`upload ${pathname}`)
    },
    remove: async (pathnames: string[]) => {
      calls.push(`remove ${pathnames.join(' ')}`)
    },
  }
}

describe('envio do .ipa', () => {
  it('envia a versão nova e só depois apaga as antigas', async () => {
    const blobs = fakeBlobs(['ipa/trAIning-1.9.0.ipa', 'ipa/loop-1.10.0.ipa'])
    await publishIpa('1.11.0', blobs)
    expect(blobs.calls).toEqual(['upload ipa/loop-1.11.0.ipa', 'remove ipa/trAIning-1.9.0.ipa ipa/loop-1.10.0.ipa'])
  })

  it('apaga as antigas mesmo quando a versão já foi enviada', async () => {
    const blobs = fakeBlobs(['ipa/loop-1.10.0.ipa', 'ipa/loop-1.11.0.ipa'])
    expect(await publishIpa('1.11.0', blobs)).toEqual({ pathname: 'ipa/loop-1.11.0.ipa', uploaded: false, removed: ['ipa/loop-1.10.0.ipa'] })
  })

  it('não apaga nada quando o envio falha', async () => {
    const blobs = fakeBlobs(['ipa/loop-1.10.0.ipa'], new Error('falhou'))
    await expect(publishIpa('1.11.0', blobs)).rejects.toThrow('falhou')
    expect(blobs.calls).toEqual([])
  })

  it('mantém versão mais nova e arquivo que não é do app', () => {
    expect(olderIpas(['ipa/loop-1.12.0.ipa', 'ipa/loop-1.9.0.ipa', 'ipa/leia-me.txt'], '1.11.0')).toEqual(['ipa/loop-1.9.0.ipa'])
  })
})
