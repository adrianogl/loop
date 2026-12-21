import {
  STRAVA_API_BASE,
  STRAVA_GPX_CONTENT_TYPE,
  STRAVA_ROUTE_HOSTS,
  STRAVA_ROUTE_ID_ONLY,
  STRAVA_ROUTE_ID_PATTERN,
  STRAVA_SHORT_LINK_HOSTS,
  STRAVA_SHORT_LINK_MAX_BYTES,
  STRAVA_SHORT_LINK_MAX_HOPS,
} from './constants.js'
import { StravaError } from './stravaError.js'
import type { Fetcher } from './types.js'

function parseUrl(text: string): URL | undefined {
  try {
    return new URL(/^[a-z][a-z0-9+.-]*:/i.test(text) ? text : `https://${text}`)
  } catch {
    return undefined
  }
}

function isShortLink(url: URL): boolean {
  return url.protocol === 'https:' && (STRAVA_SHORT_LINK_HOSTS as readonly string[]).includes(url.hostname.toLowerCase())
}

export function routeIdFromLink(text: string): string | undefined {
  const trimmed = text.trim()
  if (STRAVA_ROUTE_ID_ONLY.test(trimmed)) {
    return trimmed
  }
  const url = parseUrl(trimmed)
  if (url === undefined) {
    return undefined
  }
  if (url.protocol === 'strava:') {
    return STRAVA_ROUTE_ID_PATTERN.exec(`${url.hostname}${url.pathname}`)?.[1]
  }
  if (!(STRAVA_ROUTE_HOSTS as readonly string[]).includes(url.hostname.toLowerCase())) {
    return undefined
  }
  return STRAVA_ROUTE_ID_PATTERN.exec(url.pathname)?.[1]
}

async function limitedText(response: Response): Promise<string> {
  const text = await response.text().catch(() => '')
  return text.slice(0, STRAVA_SHORT_LINK_MAX_BYTES)
}

async function resolveShortLink(fetcher: Fetcher, start: URL): Promise<string | undefined> {
  let current = start
  for (let hop = 0; hop <= STRAVA_SHORT_LINK_MAX_HOPS; hop += 1) {
    const response = await fetcher(current.toString(), { redirect: 'manual' }).catch(() => undefined)
    if (response === undefined) {
      return undefined
    }
    const location = response.headers.get('location')
    if (location !== null) {
      const target = URL.canParse(location, current) ? new URL(location, current) : undefined
      if (target === undefined) {
        return undefined
      }
      const id = routeIdFromLink(target.toString())
      if (id !== undefined) {
        return id
      }
      if (!isShortLink(target)) {
        return undefined
      }
      current = target
      continue
    }
    if (!response.ok) {
      return undefined
    }
    return STRAVA_ROUTE_ID_PATTERN.exec(await limitedText(response))?.[1]
  }
  return undefined
}

export async function resolveRouteId(fetcher: Fetcher, link: string): Promise<string | undefined> {
  const direct = routeIdFromLink(link)
  if (direct !== undefined) {
    return direct
  }
  const url = parseUrl(link.trim())
  return url !== undefined && isShortLink(url) ? resolveShortLink(fetcher, url) : undefined
}

export async function routeGpx(fetcher: Fetcher, accessToken: string, routeId: string): Promise<string | undefined> {
  const response = await fetcher(`${STRAVA_API_BASE}/routes/${routeId}/export_gpx`, {
    headers: { authorization: `Bearer ${accessToken}`, accept: STRAVA_GPX_CONTENT_TYPE },
  })
  if (response.status === 429) {
    throw new StravaError('rate_limited')
  }
  if (response.status === 401) {
    throw new StravaError('unauthorized')
  }
  if (response.status === 403 || response.status === 404) {
    return undefined
  }
  if (!response.ok) {
    throw new StravaError('unavailable')
  }
  return response.text()
}
