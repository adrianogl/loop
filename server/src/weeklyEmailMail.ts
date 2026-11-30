import { escapeHtml } from './mailTemplates.js'
import type { MailContent } from './mailTemplates.types.js'
import { WEEKLY_EMAIL_COLORS as C, WEEKLY_EMAIL_COPY as COPY, WEEKLY_EMAIL_SITE_URL, WEEKLY_EMAIL_WEEKDAYS_SHORT } from './weeklyEmailConstants.js'
import { weeklyEmailMailDetailed } from './weeklyEmailMailV2.js'
import {
  box,
  boxHeader,
  dimStyle,
  formatKm,
  htmlDocument,
  labelStyle,
  lowerFirst,
  nextSummary,
  paragraphs,
  plural,
  progressBar,
  publishedLine,
  shortLabel,
  statRow,
  table,
  textFooter,
  weekdayOf,
} from './weeklyEmailParts.js'
import type { WeeklyClosed, WeeklyEmailInput, WeeklyEmailV1, WeeklyNext, WeeklyWatch } from './weeklyEmail.types.js'

export { formatKm }

export function weeklyEmailSubject(input: WeeklyEmailInput): string {
  const { closed } = input
  const done = closed.plannedKm === null ? `${formatKm(closed.doneKm)} km` : `${formatKm(closed.doneKm)} de ${formatKm(closed.plannedKm)} km`
  const nextState = input.watch === null ? COPY.published : COPY.onWatch
  return `${shortLabel(closed.label)} ${COPY.closedSuffix}: ${done} · ${lowerFirst(shortLabel(input.next.label))} ${nextState}`
}

function title(input: WeeklyEmailV1): string {
  const next = input.watch === null ? COPY.titlePublished : COPY.titleOnWatch
  return `${shortLabel(input.closed.label)} ${COPY.closedSuffix}. A ${lowerFirst(shortLabel(input.next.label))} ${next}`
}

function closedStats(closed: WeeklyClosed): { top: [string, string][]; bottom: [string, string][] } {
  const top: [string, string][] = [
    [`${formatKm(closed.doneKm)} km`, closed.plannedKm === null ? 'corridos' : `de ${formatKm(closed.plannedKm)} km`],
    [String(closed.runs), `${plural(closed.runs, 'corrida', 'corridas')}${closed.plannedRuns === null ? '' : ` de ${closed.plannedRuns}`}`],
  ]
  if (closed.quality !== null) {
    top.push([`${closed.quality.done} de ${closed.quality.planned}`, `${plural(closed.quality.planned, 'treino forte', 'treinos fortes')} no alvo`])
  }
  const bottom: [string, string][] = []
  if (closed.long !== null) bottom.push([`${formatKm(closed.long.doneKm)} km`, `longão de ${formatKm(closed.long.plannedKm)} km`])
  if (closed.bestScore !== null) bottom.push([String(closed.bestScore), 'melhor nota'])
  bottom.push([String(closed.strength), plural(closed.strength, 'sessão de força', 'sessões de força')])
  return { top, bottom }
}

function watchLine(watch: WeeklyWatch): string {
  const from = WEEKLY_EMAIL_WEEKDAYS_SHORT[weekdayOf(watch.from)] ?? ''
  const to = WEEKLY_EMAIL_WEEKDAYS_SHORT[weekdayOf(watch.to)] ?? ''
  const range = watch.from === watch.to ? `na ${from}` : `de ${from} a ${to}`
  return `No relógio: ${watch.count} ${plural(watch.count, 'treino', 'treinos')} ${range}`
}

function watchRemovedLine(closed: WeeklyClosed): string {
  return `Os treinos da ${lowerFirst(shortLabel(closed.label))} ${COPY.watchRemoved}`
}

function dayRows(next: WeeklyNext): string {
  return next.days
    .map((day) => {
      const run = day.run === null ? `<span style="color:${C.muted}">${COPY.rest}</span>` : escapeHtml(day.run)
      const tags = day.strength
        .map((tag) => `<span style="display:inline-block;margin:0 0 2px 4px;font-size:11px;font-weight:700;padding:2px 8px;border-radius:999px;background:${C.tag};color:${C.tagText}">${escapeHtml(tag)}</span>`)
        .join('')
      return `<tr><td width="64" valign="top" style="width:64px;padding:11px 10px 11px 0;border-top:1px solid ${C.line};font-size:14px;font-weight:700;color:${C.text}">${escapeHtml(day.weekday)}</td><td valign="top" style="padding:11px 0;border-top:1px solid ${C.line};font-size:14px;color:${C.text}">${run}</td><td align="right" valign="top" style="padding:11px 0;border-top:1px solid ${C.line}">${tags}</td></tr>`
    })
    .join('')
}

function html(input: WeeklyEmailV1, subject: string, siteUrl: string): string {
  const { closed, next, watch } = input
  const stats = closedStats(closed)
  const closedBox = box(
    boxHeader(closed.label, closed.percent === null ? '' : `${closed.percent}% ${COPY.ofPlanned}`) +
      statRow(stats.top) +
      (closed.percent === null ? '' : progressBar(closed.percent)) +
      statRow(stats.bottom),
  )
  const analysisBox = box(
    `<div style="${labelStyle}">${COPY.analysis}</div>` +
      paragraphs(input.analysis)
        .map((line) => `<p style="margin:8px 0 0;font-size:15px;line-height:1.55;color:${C.text}">${escapeHtml(line)}</p>`)
        .join(''),
  )
  const reason = next.reason === null ? '' : `<div style="${dimStyle};margin-top:10px">${COPY.reasonPrefix} ${escapeHtml(next.reason)}</div>`
  const nextBox = box(boxHeader(next.label, nextSummary(next)) + (next.days.length === 0 ? '' : table('margin-top:10px', dayRows(next))) + reason)
  const watchBox =
    watch === null
      ? ''
      : box(`<div style="font-size:15px;font-weight:700;color:${C.text}">${escapeHtml(watchLine(watch))}</div><div style="${dimStyle}">${escapeHtml(watchRemovedLine(closed))}</div>`)
  return htmlDocument(subject, escapeHtml(title(input)), publishedLine(input), [closedBox, analysisBox, nextBox, watchBox].join('\n'), siteUrl)
}

function text(input: WeeklyEmailV1): string {
  const { closed, next, watch } = input
  const stats = closedStats(closed)
  const statLines = [...stats.top, ...stats.bottom].map(([value, caption]) => `- ${value} ${caption}`)
  const dayLines = next.days.map((day) => {
    const tags = day.strength.length === 0 ? '' : ` [${day.strength.join(', ')}]`
    return `- ${day.weekday}: ${day.run ?? COPY.rest}${tags}`
  })
  const summary = nextSummary(next)
  return [
    title(input),
    publishedLine(input),
    '',
    `${closed.label}${closed.percent === null ? '' : ` (${closed.percent}% ${COPY.ofPlanned})`}`,
    ...statLines,
    '',
    `${COPY.analysis}:`,
    ...paragraphs(input.analysis),
    '',
    `${next.label}${summary === '' ? '' : ` (${summary})`}`,
    ...dayLines,
    ...(next.reason === null ? [] : [`${COPY.reasonPrefix} ${next.reason}`]),
    ...(watch === null ? [] : ['', watchLine(watch), watchRemovedLine(closed)]),
    ...textFooter(),
  ].join('\n')
}

export function weeklyEmailMail(input: WeeklyEmailInput, siteUrl: string = WEEKLY_EMAIL_SITE_URL): MailContent {
  const subject = weeklyEmailSubject(input)
  if (input.version === 2) return weeklyEmailMailDetailed(input, subject, siteUrl)
  return { subject, text: text(input), html: html(input, subject, siteUrl) }
}
