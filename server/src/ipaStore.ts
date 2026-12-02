import { issueSignedToken, list, presignUrl } from '@vercel/blob'
import { INSTALL } from './constants.js'
import type { IpaFile, IpaStore } from './types.js'

function compareVersions(a: string, b: string): number {
  const left = a.split('.').map(Number)
  const right = b.split('.').map(Number)
  for (let index = 0; index < 3; index += 1) {
    const diff = (left[index] ?? 0) - (right[index] ?? 0)
    if (diff !== 0) return diff
  }
  return 0
}

export function newestIpa(blobs: ReadonlyArray<{ pathname: string; size: number }>): IpaFile | undefined {
  return blobs
    .flatMap((blob) => {
      const version = INSTALL.filePattern.exec(blob.pathname)?.[1]
      return version === undefined ? [] : [{ pathname: blob.pathname, version, bytes: blob.size }]
    })
    .sort((a, b) => compareVersions(b.version, a.version))[0]
}

export function blobIpaStore(): IpaStore {
  return {
    latest: async () => newestIpa((await list({ prefix: INSTALL.blobPrefix })).blobs),
    signedUrl: async (pathname, validUntil) => {
      const token = await issueSignedToken({ pathname, operations: ['get'], validUntil })
      const { presignedUrl } = await presignUrl(token, { operation: 'get', pathname, access: 'private', validUntil })
      return presignedUrl
    },
  }
}
