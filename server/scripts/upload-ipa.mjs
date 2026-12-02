import { readFile } from 'node:fs/promises'
import { head, put } from '@vercel/blob'

const [file, version] = process.argv.slice(2)
if (!file || !/^\d+\.\d+\.\d+$/.test(version ?? '')) {
  console.error('Uso: upload-ipa.mjs <arquivo.ipa> <versão X.Y.Z>')
  process.exit(1)
}
const pathname = `ipa/trAIning-${version}.ipa`
const existing = await head(pathname).catch(() => undefined)
if (existing !== undefined) {
  console.log(`${pathname} já está no Blob (${Math.round(existing.size / 1048576)} MB).`)
  process.exit(0)
}
const body = await readFile(file)
await put(pathname, body, { access: 'private', contentType: 'application/octet-stream', multipart: true })
console.log(`App ${version} enviado para o Blob em ${pathname}.`)
