export const PLAN_CHANGE_EMAIL = {
  route: 'plan-change-email',
  maxBodyBytes: 32 * 1024,
  preferenceId: 'planChangeEmail',
  disabledValues: ['false', '0'],
  maxPerDay: 12,
  idempotencyPrefix: 'plan-change',
  eventIdPattern: /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i,
  kinds: ['signals', 'dayAdjust', 'eve', 'postponeLong', 'adjustPlan', 'manualEdit', 'newPlan'],
  limits: {
    reason: 200,
    planLabel: 60,
    changes: 30,
    title: 80,
    summary: 160,
    pace: 30,
    km: 200,
  },
} as const

export const PLAN_CHANGE_KIND_LABELS = {
  signals: 'Sinais do corpo',
  dayAdjust: 'Ajuste do dia',
  eve: 'Troca na véspera',
  postponeLong: 'Longão adiado',
  adjustPlan: 'Ajustar plano',
  manualEdit: 'Edição manual',
  newPlan: 'Plano novo',
} as const

export const PLAN_CHANGE_EMAIL_COPY = {
  subjectPrefix: 'Plano atualizado:',
  heading: 'Plano atualizado.',
  changedOn: 'Mudou',
  newPlan: {
    subjectPrefix: 'Plano novo:',
    heading: 'Plano novo.',
    createdOn: 'Criado',
    week: 'Primeira semana',
    reasonPrefix: /^Plano de /,
    sentenceEnd: /\.\s.*$|\.$/,
  },
  changesTable: 'O que mudou',
  before: 'Antes',
  after: 'Depois',
  created: 'criado',
  removed: 'removido',
  empty: '—',
  button: 'Abrir os treinos no app',
  footer: 'Você recebe este e-mail a cada mudança no plano. Para desligar: Você › Avisos no app.',
} as const
