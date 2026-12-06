import { MAIL_SITE_HOST } from './mailConstants.js'

export const WEEKLY_EMAIL = {
  route: 'weekly-email',
  version: 1,
  versionDetailed: 2,
  maxBodyBytes: 32 * 1024,
  maxBodyBytesDetailed: 48 * 1024,
  preferenceId: 'weeklyEmail',
  disabledValues: ['false', '0'],
  maxPerDay: 3,
  triggers: ['long', 'time'],
  weekStartDays: [1, 0] as readonly number[],
  sundayDay: 0,
  dayMs: 24 * 60 * 60 * 1000,
  appUrl: 'training://treinos',
  idempotencyPrefix: 'weekly',
  lineBreakPattern: /[\r\n]/,
  publishedAtPattern: /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})(?::\d{2}(?:\.\d{1,9})?)?(?:Z|[+-]\d{2}:\d{2})$/,
  limits: {
    label: 60,
    analysis: 4000,
    phase: 40,
    reason: 500,
    weekday: 12,
    run: 120,
    strengthTag: 40,
    strengthTags: 6,
    days: 8,
    km: 1000,
    longKm: 200,
    percent: 999,
    runs: 50,
    quality: 20,
    score: 100,
    strength: 50,
    watchCount: 100,
  },
  limitsDetailed: {
    closedDays: 8,
    entryTitle: 80,
    entryDetail: 120,
    strengthDays: 14,
    strengthTitle: 60,
    strengthDone: 80,
    summary: 200,
    sectionsMin: 1,
    sectionsMax: 4,
    sectionTitle: 40,
    sectionText: 1200,
    runs: 7,
    runTitle: 80,
    steps: 16,
    stepText: 120,
    zone: 30,
    restDays: 200,
    sessions: 14,
    minutes: 600,
    exercises: 15,
    exercise: 80,
  },
  dayStatuses: ['done', 'partial', 'missed', 'off', 'extra', 'upcoming'],
  lowScore: 85,
  zonePattern: /^Z([1-5])/,
  warnStatuses: ['partial', 'missed'],
  strengthSources: ['MFIT', 'Treinador'],
} as const

export const WEEKLY_EMAIL_COLORS = {
  page: '#F3F4F0',
  box: '#FFFFFF',
  boxLine: 'rgba(20,24,28,.09)',
  line: 'rgba(20,24,28,.09)',
  text: '#14181C',
  muted: '#5C636C',
  bar: '#9CC421',
  barTrack: '#EAECE6',
  tag: '#EEF4DA',
  tagText: '#3C5214',
  accent: '#4E6A00',
  warn: '#B4540F',
  stepText: '#2A3036',
  score: '#9CC421',
  scoreLow: '#FBE7C6',
  scoreLowText: '#8A4A08',
  okText: '#4E6A00',
  button: '#14181C',
  buttonText: '#C8F05A',
} as const

export const WEEKLY_EMAIL_FONT = "-apple-system,BlinkMacSystemFont,'SF Pro Text','Segoe UI',Inter,Arial,sans-serif"
export const WEEKLY_EMAIL_SITE_URL = `https://${MAIL_SITE_HOST}`
export const WEEKLY_EMAIL_LOGO = { path: '/email-logo.png', size: 56, alt: 'loop' } as const
export const WEEKLY_EMAIL_TAGLINE = 'Treina. Analisa. Ajusta.'

export const WEEKLY_EMAIL_ZONE_COLORS: Record<string, { background: string; text: string }> = {
  '1': { background: '#E4E9EF', text: '#4A5868' },
  '2': { background: '#DDF3E8', text: '#1F7A4D' },
  '3': { background: '#FBEBC8', text: '#8A5A06' },
  '4': { background: '#FBE0D2', text: '#A8461A' },
  '5': { background: '#F9D6D6', text: '#A12A2A' },
}
export const WEEKLY_EMAIL_ZONE_NEUTRAL = { background: '#EAECE6', text: '#5C636C' } as const

export const WEEKLY_EMAIL_SOURCE_COLORS = {
  MFIT: { background: '#E1EAFB', text: '#2D5BB8' },
  Treinador: { background: '#EEF4DA', text: '#3C5214' },
} as const
export const WEEKLY_EMAIL_MAX_WIDTH = 640

export const WEEKLY_EMAIL_WEEKDAYS = ['domingo', 'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado'] as const
export const WEEKLY_EMAIL_WEEKDAYS_SHORT = ['dom', 'seg', 'ter', 'qua', 'qui', 'sex', 'sáb'] as const

export const WEEKLY_EMAIL_COPY = {
  closedSuffix: 'fechada',
  onWatch: 'no relógio',
  published: 'publicada',
  titleOnWatch: 'já está no relógio.',
  titlePublished: 'foi publicada.',
  triggers: { long: 'depois que o longão sincronizou', time: 'no horário de fechamento da semana' },
  ofPlanned: 'do planejado',
  analysis: 'Análise',
  rest: 'Descanso',
  reasonPrefix: 'Por que mudou:',
  watchRemoved: 'saíram da biblioteca da Garmin.',
  button: 'Abrir a semana no app',
  footer: 'Você recebe este e-mail toda vez que a semana é publicada. Para desligar: Mais › Avisos no app.',
} as const

export const WEEKLY_EMAIL_COPY_DETAILED = {
  onWatch: 'no relógio.',
  published: 'publicada.',
  closedSection: 'A semana que fechou',
  nextSection: 'A semana que começa',
  scoreboard: 'Placar',
  analysisMark: '✦',
  upcoming: 'a fazer',
  runsTable: 'Corrida · planejado × feito',
  strengthTable: 'Força',
  day: 'Dia',
  planned: 'Planejado',
  done: 'Feito',
  score: 'Nota',
  off: 'Folga',
  empty: '—',
  notDone: 'não feito',
  runsPrefix: 'Corrida',
  strengthPrefix: 'Força',
  watchRemoved: 'A semana anterior saiu da Garmin.',
} as const
