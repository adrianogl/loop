import { BlobStoreSuspendedError, del, list, put } from '@vercel/blob'
import { readFile } from 'node:fs/promises'
import { pathToFileURL } from 'node:url'
import type { IpaBlobs, IpaPublication } from './uploadIpaTypes.js'

function versionOf(pathname: string): string | undefined {
  return /^ipa\/(?:trAIning|loop)-(\d+\.\d+\.\d+)\.ipa$/.exec(pathname)?.[1]
}

export function olderIpas(pathnames: string[], version: string): string[] {
  return pathnames.filter((pathname) => {
    const candidate = versionOf(pathname)
    return candidate !== undefined && candidate.localeCompare(version, 'en', { numeric: true }) < 0
  })
}

export async function publishIpa(version: string, blobs: IpaBlobs): Promise<IpaPublication> {
  const pathname = `ipa/loop-${version}.ipa`
  const stored = await blobs.list()
  const uploaded = !stored.includes(pathname)
  if (uploaded) await blobs.upload(pathname)
  const removed = olderIpas(stored, version)
  if (removed.length > 0) await blobs.remove(removed)
  return { pathname, uploaded, removed }
}

async function main(): Promise<void> {
  const [file, version] = process.argv.slice(2)
  if (!file || !version || !/^\d+\.\d+\.\d+$/.test(version)) {
    throw new Error('Uso: uploadIpa.ts <arquivo.ipa> <versão X.Y.Z>')
  }
  try {
    const { pathname, uploaded, removed } = await publishIpa(version, {
      list: async () => (await list({ prefix: 'ipa/' })).blobs.map((blob) => blob.pathname),
      upload: async (target) => {
        await put(target, await readFile(file), { access: 'private', contentType: 'application/octet-stream', multipart: true })
      },
      remove: (pathnames) => del(pathnames),
    })
    console.log(uploaded ? `${pathname} enviado para o Blob.` : `${pathname} já está no Blob.`)
    if (removed.length > 0) console.log(`Apagados do Blob: ${removed.join(', ')}.`)
  } catch (error) {
    if (!(error instanceof BlobStoreSuspendedError)) throw error
    console.warn('AVISO: o Vercel Blob está suspenso. O .ipa não foi atualizado e o download em /instalar não funciona até ele voltar.')
  }
}

if (process.argv[1] !== undefined && import.meta.url === pathToFileURL(process.argv[1]).href) {
  await main()
}
