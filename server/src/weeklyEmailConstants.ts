export const WEEKLY_EMAIL = {
  route: 'weekly-email',
  version: 1,
  maxBodyBytes: 32 * 1024,
  preferenceId: 'weeklyEmail',
  disabledValues: ['false', '0'],
  maxPerDay: 3,
  triggers: ['long', 'time'],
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
} as const

export const WEEKLY_EMAIL_COLORS = {
  page: '#F3F4F0',
  box: '#FFFFFF',
  boxLine: '#E1E4DC',
  line: '#EAECE6',
  text: '#14181C',
  muted: '#5C636C',
  bar: '#9CC421',
  barTrack: '#EAECE6',
  tag: '#EEF4DA',
  tagText: '#3C5214',
  logo: '#0B0E12',
  button: '#0D1014',
  buttonText: '#C8F05A',
} as const

export const WEEKLY_EMAIL_FONT = "-apple-system,BlinkMacSystemFont,'Segoe UI',Inter,Arial,sans-serif"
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
  footer: 'Você recebe este e-mail toda vez que a semana é publicada. Para desligar: Treinos › Plano › Relógio no app.',
} as const
