import { escapeHtml } from './mailTemplates.js'
import type { MailContent } from './mailTemplates.types.js'
import {
  WEEKLY_EMAIL,
  WEEKLY_EMAIL_COLORS as C,
  WEEKLY_EMAIL_COPY as COPY,
  WEEKLY_EMAIL_FONT,
  WEEKLY_EMAIL_MAX_WIDTH,
  WEEKLY_EMAIL_WEEKDAYS,
  WEEKLY_EMAIL_WEEKDAYS_SHORT,
} from './weeklyEmailConstants.js'
import type { WeeklyClosed, WeeklyEmailInput, WeeklyNext, WeeklyWatch } from './weeklyEmail.types.js'

const numberFormat = new Intl.NumberFormat('pt-BR', { maximumFractionDigits: 1 })

export function formatKm(value: number): string {
  return numberFormat.format(Math.round(value * 10) / 10)
}

function shortLabel(label: string): string {
  return label.split('·')[0]?.trim() || label
}

function lowerFirst(value: string): string {
  return value.charAt(0).toLocaleLowerCase('pt-BR') + value.slice(1)
}

function plural(count: number, one: string, many: string): string {
  return count === 1 ? one : many
}

function weekdayOf(day: string): number {
  return new Date(`${day}T00:00:00Z`).getUTCDay()
}

function publishedLine(input: WeeklyEmailInput): string {
  const match = WEEKLY_EMAIL.publishedAtPattern.exec(input.publishedAt)
  const [, year = '', month = '', dayOfMonth = '', hour = '', minute = ''] = match ?? []
  const weekday = WEEKLY_EMAIL_WEEKDAYS[weekdayOf(`${year}-${month}-${dayOfMonth}`)] ?? ''
  return `Publicado ${weekday}, ${dayOfMonth}/${month}, às ${hour}:${minute}, ${COPY.triggers[input.trigger]}.`
}

export function weeklyEmailSubject(input: WeeklyEmailInput): string {
  const { closed } = input
  const done = closed.plannedKm === null ? `${formatKm(closed.doneKm)} km` : `${formatKm(closed.doneKm)} de ${formatKm(closed.plannedKm)} km`
  const nextState = input.watch === null ? COPY.published : COPY.onWatch
  return `${shortLabel(closed.label)} ${COPY.closedSuffix}: ${done} · ${lowerFirst(shortLabel(input.next.label))} ${nextState}`
}

function title(input: WeeklyEmailInput): string {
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

function nextSummary(next: WeeklyNext): string {
  return [next.totalKm === null ? undefined : `${formatKm(next.totalKm)} km`, next.phase ?? undefined].filter((item) => item !== undefined).join(' · ')
}

const table = (style: string, rows: string) =>
  `<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="${style}">${rows}</table>`

const labelStyle = `font-size:11px;letter-spacing:1px;text-transform:uppercase;color:${C.muted};font-weight:700`
const dimStyle = `font-size:14px;color:${C.muted}`

function box(content: string): string {
  return table(
    `margin:16px 0 0 0;background:${C.box};border:1px solid ${C.boxLine};border-radius:16px`,
    `<tr><td style="padding:20px">${content}</td></tr>`,
  )
}

function boxHeader(left: string, right: string): string {
  const rightCell = right === '' ? '' : `<td align="right" style="${dimStyle}">${escapeHtml(right)}</td>`
  return table('', `<tr><td style="${labelStyle}">${escapeHtml(left)}</td>${rightCell}</tr>`)
}

function statRow(stats: [string, string][]): string {
  const width = `${Math.floor(100 / 3)}%`
  const cells = stats
    .map(
      ([value, caption]) =>
        `<td width="${width}" valign="top" style="width:${width};padding-right:12px"><div style="font-size:22px;font-weight:700;color:${C.text}">${escapeHtml(value)}</div><div style="${dimStyle}">${escapeHtml(caption)}</div></td>`,
    )
    .join('')
  return table('margin-top:12px;table-layout:fixed', `<tr>${cells}</tr>`)
}

function progressBar(percent: number): string {
  const width = Math.min(100, Math.max(0, percent))
  return table(
    `margin-top:14px;background:${C.barTrack};border-radius:4px`,
    `<tr><td height="8" style="height:8px;line-height:8px;font-size:0">${table('', `<tr><td width="${width}%" height="8" style="width:${width}%;height:8px;line-height:8px;font-size:0;background:${C.bar};border-radius:4px">&nbsp;</td>${width < 100 ? '<td style="font-size:0">&nbsp;</td>' : ''}</tr>`)}</td></tr>`,
  )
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

function paragraphs(text: string): string[] {
  return text.split(/\n\s*\n|\n/).map((line) => line.trim()).filter((line) => line !== '')
}

function html(input: WeeklyEmailInput, subject: string): string {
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
  return `<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light">
<meta name="supported-color-schemes" content="light">
<title>${escapeHtml(subject)}</title>
</head>
<body style="margin:0;padding:0;background:${C.page};color:${C.text}">
<div style="display:none;max-height:0;overflow:hidden;opacity:0;font-size:1px;line-height:1px;color:${C.page}">${escapeHtml(subject)}</div>
${table(`background:${C.page}`, `<tr><td align="center" style="padding:0">
${table(`max-width:${WEEKLY_EMAIL_MAX_WIDTH}px;margin:0 auto`, `<tr><td style="padding:32px 28px;font-family:${WEEKLY_EMAIL_FONT};font-size:15px;line-height:1.45;color:${C.text}">
<table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr><td width="36" height="36" align="center" valign="middle" style="width:36px;height:36px;border-radius:10px;background:${C.logo}"><div style="width:14px;height:6px;border:3px solid ${C.buttonText};border-radius:8px;margin:0 auto"></div></td><td style="padding-left:10px;font-weight:800;letter-spacing:3px;color:${C.text}">TRAINING</td></tr></table>
<h1 style="margin:20px 0 0;font-size:26px;line-height:1.25;color:${C.text}">${escapeHtml(title(input))}</h1>
<div style="${dimStyle};margin-top:6px">${escapeHtml(publishedLine(input))}</div>
${closedBox}
${analysisBox}
${nextBox}
${watchBox}
<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="margin:20px 0 0 0"><tr><td align="center" bgcolor="${C.button}" style="border-radius:999px;background:${C.button}"><a href="${WEEKLY_EMAIL.appUrl}" style="display:block;padding:14px 22px;border-radius:999px;font-weight:700;font-size:15px;line-height:20px;color:${C.buttonText};text-decoration:none;text-align:center">${COPY.button}</a></td></tr></table>
<div style="${dimStyle};font-size:12px;text-align:center;margin-top:16px">${COPY.footer}</div>
</td></tr>`)}
</td></tr>`)}
</body>
</html>`
}

function text(input: WeeklyEmailInput): string {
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
    '',
    `${COPY.button}: ${WEEKLY_EMAIL.appUrl}`,
    '',
    COPY.footer,
  ].join('\n')
}

export function weeklyEmailMail(input: WeeklyEmailInput): MailContent {
  const subject = weeklyEmailSubject(input)
  return { subject, text: text(input), html: html(input, subject) }
}
