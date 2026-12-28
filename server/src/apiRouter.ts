import { installRoute } from './installRoutes.js'
import { inviteRequestActionRoute, inviteRequestRoute } from './inviteRequestRoutes.js'
import {
  changePasswordRoute,
  forgotPasswordRoute,
  loginRoute,
  logoutRoute,
  meRoute,
  resendVerificationRoute,
  resetPasswordRoute,
  sessionsRoute,
  signupRoute,
  verifyEmailRoute,
} from './authRoutes.js'
import { adminCreateInviteRoute, adminDeleteInviteRoute, adminDeleteUserRoute, adminInviteActionRoute, adminOverviewRoute, invitePreviewRoute } from './adminRoutes.js'
import { API_PATH_PREFIX, API_ROUTER_QUERY } from './constants.js'
import type { Sql } from './db.js'
import {
  garminConnectRoute,
  garminSessionRoute,
  garminStatusRoute,
  garminVerifyRoute,
} from './garminRoutes.js'
import { stravaCallbackRoute, stravaConnectRoute, stravaDescribeRoute, stravaRunsRoute,
  stravaRouteGpxRoute, stravaRunStreamsRoute, stravaStatusRoute } from './stravaRoutes.js'
import {
  createAccountRoute,
  deleteAccountRoute,
  deleteMcpTokenRoute,
  deletePhotoRoute,
  deleteWatchTokenRoute,
  getPhotoRoute,
  getWatchReadinessRoute,
  pullChangesRoute,
  pushChangesRoute,
  putWatchReadinessRoute,
  putMcpTokenRoute,
  putPhotoRoute,
  putWatchTokenRoute,
} from './routes.js'
import { narrativeRoute, narrativeSpendingRoute } from './narrativeRoutes.js'
import { planChangeEmailRoute } from './planChangeEmailRoutes.js'
import { sendLeaseRoute } from './sendLeaseRoutes.js'
import { weeklyEmailRoute } from './weeklyEmailRoutes.js'

type Handler = (request: Request, sql: Sql) => Promise<Response>

const ROUTES: Record<string, Partial<Record<string, Handler>>> = {
  account: { POST: (request, sql) => createAccountRoute(request, sql), DELETE: deleteAccountRoute },
  'account/photo': { GET: (request, sql) => getPhotoRoute(request, sql), PUT: (request, sql) => putPhotoRoute(request, sql), DELETE: deletePhotoRoute },
  changes: { GET: pullChangesRoute, POST: (request, sql) => pushChangesRoute(request, sql) },
  'watch/token': { PUT: putWatchTokenRoute, DELETE: deleteWatchTokenRoute },
  'mcp/token': { PUT: putMcpTokenRoute, DELETE: deleteMcpTokenRoute },
  'watch/readiness': { GET: getWatchReadinessRoute, PUT: putWatchReadinessRoute },
  'auth/signup': { POST: (request, sql) => signupRoute(request, sql) },
  'auth/login': { POST: (request, sql) => loginRoute(request, sql) },
  'auth/logout': { POST: (request, sql) => logoutRoute(request, sql) },
  'auth/me': { GET: (request, sql) => meRoute(request, sql), PATCH: (request, sql) => meRoute(request, sql) },
  'auth/password': { POST: (request, sql) => changePasswordRoute(request, sql) },
  'auth/forgot': { POST: (request, sql) => forgotPasswordRoute(request, sql) },
  'auth/reset': { POST: (request, sql) => resetPasswordRoute(request, sql) },
  'auth/verify': { POST: (request, sql) => verifyEmailRoute(request, sql) },
  'auth/resend-verification': { POST: (request, sql) => resendVerificationRoute(request, sql) },
  'auth/sessions': { GET: (request, sql) => sessionsRoute(request, sql), DELETE: (request, sql) => sessionsRoute(request, sql) },
  'garmin/connect': { POST: (request, sql) => garminConnectRoute(request, sql) },
  'garmin/verify': { POST: (request, sql) => garminVerifyRoute(request, sql) },
  'garmin/status': { GET: (request, sql) => garminStatusRoute(request, sql), DELETE: (request, sql) => garminStatusRoute(request, sql) },
  'garmin/session': { GET: (request, sql) => garminSessionRoute(request, sql) },
  'strava/connect': { GET: (request, sql) => stravaConnectRoute(request, sql) },
  'strava/callback': { GET: (request, sql) => stravaCallbackRoute(request, sql) },
  'strava/describe': { POST: (request, sql) => stravaDescribeRoute(request, sql) },
  'strava/runs': { GET: (request, sql) => stravaRunsRoute(request, sql) },
  'strava/run-streams': { GET: (request, sql) => stravaRunStreamsRoute(request, sql) },
  'strava/route-gpx': { GET: (request, sql) => stravaRouteGpxRoute(request, sql) },
  strava: {
    GET: (request, sql) => stravaStatusRoute(request, sql),
    PATCH: (request, sql) => stravaStatusRoute(request, sql),
    DELETE: (request, sql) => stravaStatusRoute(request, sql),
  },
  'admin/overview': { GET: (request, sql) => adminOverviewRoute(request, sql) },
  'admin/invites': {
    POST: (request, sql) => adminCreateInviteRoute(request, sql),
    DELETE: (request, sql) => adminDeleteInviteRoute(request, sql),
  },
  'admin/invites/action': { POST: (request, sql) => adminInviteActionRoute(request, sql) },
  'invite-requests': { POST: (request, sql) => inviteRequestRoute(request, sql) },
  'admin/invite-requests/action': { POST: (request, sql) => inviteRequestActionRoute(request, sql) },
  'admin/users': { DELETE: (request, sql) => adminDeleteUserRoute(request, sql) },
  'invites/preview': { GET: (request, sql) => invitePreviewRoute(request, sql) },
  install: { POST: (request, sql) => installRoute(request, sql) },
  'weekly-email': { POST: (request, sql) => weeklyEmailRoute(request, sql) },
  'plan-change-email': { POST: (request, sql) => planChangeEmailRoute(request, sql) },
  'send-lease': { POST: (request, sql) => sendLeaseRoute(request, sql), DELETE: (request, sql) => sendLeaseRoute(request, sql) },
  'narratives/generate': { POST: (request, sql) => narrativeRoute(request, sql) },
  'narratives/spending': { GET: (request, sql) => narrativeSpendingRoute(request, sql) },
}

export function routeKey(request: Request): string {
  const url = new URL(request.url)
  const fromQuery = url.searchParams.get(API_ROUTER_QUERY)
  const path = fromQuery ?? (url.pathname.startsWith(API_PATH_PREFIX) ? url.pathname.slice(API_PATH_PREFIX.length) : '')
  return path.replace(/^\/+|\/+$/g, '')
}

export function dispatch(request: Request, sql: Sql): Promise<Response> {
  const routes = ROUTES[routeKey(request)]
  if (routes === undefined) {
    return Promise.resolve(Response.json({ error: 'not_found' }, { status: 404 }))
  }
  const handler = routes[request.method]
  if (handler === undefined) {
    return Promise.resolve(
      Response.json({ error: 'method_not_allowed' }, { status: 405, headers: { allow: Object.keys(routes).join(', ') } }),
    )
  }
  return handler(request, sql)
}
