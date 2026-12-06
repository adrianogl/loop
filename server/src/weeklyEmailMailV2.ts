import { escapeHtml } from './mailTemplates.js'
import type { MailContent } from './mailTemplates.types.js'
import {
  WEEKLY_EMAIL,
  WEEKLY_EMAIL_COLORS as C,
  WEEKLY_EMAIL_COPY as COPY,
  WEEKLY_EMAIL_COPY_DETAILED as COPY2,
  WEEKLY_EMAIL_SOURCE_COLORS,
  WEEKLY_EMAIL_WEEKDAYS_SHORT,
  WEEKLY_EMAIL_ZONE_COLORS,
  WEEKLY_EMAIL_ZONE_NEUTRAL,
} from './weeklyEmailConstants.js'
import {
  box,
  dimStyle,
  formatKm,
  htmlDocument,
  labelStyle,
  nextSummary,
  paragraphs,
  plural,
  progressBar,
  publishedLine,
  shortLabel,
  table,
  textFooter,
  weekdayOf,
} from './weeklyEmailParts.js'
import type {
  WeeklyClosedDay,
  WeeklyClosedStrength,
  WeeklyClosedV2,
  WeeklyEmailV2,
  WeeklyEntry,
  WeeklyRun,
  WeeklyStrengthSession,
  WeeklyStrengthSource,
  WeeklyWatchV2,
  WeeklyWeekScore,
} from './weeklyEmail.types.js'

const rowLine = `border-top:1px solid ${C.line}`
const cellStyle = `padding:11px 10px 11px 0;${rowLine};vertical-align:top;font-size:13px;line-height:1.45;color:${C.text}`
const headStyle = `padding:0 10px 6px 0;font-size:11px;font-weight:600;letter-spacing:1px;text-transform:uppercase;color:${C.muted};text-align:left`
const warnStyle = `color:${C.warn};font-weight:600`
const okStyle = `color:${C.okText};font-weight:600`
const mutedStyle = `color:${C.muted}`
const chipStyle = 'display:inline-block;font-size:11px;font-weight:700;padding:2px 8px;border-radius:999px;white-space:nowrap'

function headingHtml(input: WeeklyEmailV2): string {
  const state = input.watch === null ? COPY2.published : COPY2.onWatch
  return `${escapeHtml(`${shortLabel(input.closed.label)} ${COPY.closedSuffix}.`)}<br><span style="color:${C.accent}">${escapeHtml(`${shortLabel(input.next.label)} ${state}`)}</span>`
}

function headingText(input: WeeklyEmailV2): string {
  const state = input.watch === null ? COPY2.published : COPY2.onWatch
  return `${shortLabel(input.closed.label)} ${COPY.closedSuffix}. ${shortLabel(input.next.label)} ${state}`
}

function labelRest(label: string): string {
  const index = label.indexOf('·')
  return index < 0 ? '' : label.slice(index + 1).trim()
}

function isWarn(day: WeeklyClosedDay): boolean {
  return WEEKLY_EMAIL.warnStatuses.some((status) => status === day.status)
}

function isLowScore(day: WeeklyClosedDay): boolean {
  return isWarn(day) || (day.score !== null && day.score < WEEKLY_EMAIL.lowScore)
}

function shortDate(day: string): string {
  const [, month = '', dayOfMonth = ''] = day.split('-')
  return `${WEEKLY_EMAIL_WEEKDAYS_SHORT[weekdayOf(day)] ?? ''} ${Number(dayOfMonth)}/${Number(month)}`
}

function watchLine(watch: WeeklyWatchV2): string {
  return `No relógio: ${watch.count} ${plural(watch.count, 'treino', 'treinos')}`
}

function watchDetail(watch: WeeklyWatchV2): string {
  const range = watch.from === watch.to ? shortDate(watch.from) : `${shortDate(watch.from)} a ${shortDate(watch.to)}`
  return `${watch.runs} ${plural(watch.runs, 'corrida', 'corridas')} e ${watch.strength} de força, ${range}. ${COPY2.watchRemoved}`
}

function sessionTitle(session: WeeklyStrengthSession): string {
  return `${session.weekday} · ${session.title}${session.minutes === null ? '' : ` · ${session.minutes} min`}`
}

function entryText(entry: WeeklyEntry): string {
  return entry.detail === null ? entry.title : `${entry.title} (${entry.detail})`
}

function entryHtml(entry: WeeklyEntry): string {
  return escapeHtml(entry.title) + (entry.detail === null ? '' : `<br><span style="font-size:13px;color:${C.muted};font-weight:400">${escapeHtml(entry.detail)}</span>`)
}

function chip(text: string, colors: { background: string; text: string }): string {
  return `<span style="${chipStyle};background:${colors.background};color:${colors.text}">${escapeHtml(text)}</span>`
}

function sourceChip(source: WeeklyStrengthSource): string {
  return chip(source, WEEKLY_EMAIL_SOURCE_COLORS[source])
}

function zoneChip(zone: string): string {
  const level = WEEKLY_EMAIL.zonePattern.exec(zone)?.[1]
  return chip(zone, (level === undefined ? undefined : WEEKLY_EMAIL_ZONE_COLORS[level]) ?? WEEKLY_EMAIL_ZONE_NEUTRAL)
}

function scorePill(day: WeeklyClosedDay): string {
  if (day.score === null) return ''
  const colors = isLowScore(day) ? `background:${C.scoreLow};color:${C.scoreLowText}` : `background:${C.score};color:${C.text}`
  return `<span style="display:inline-block;min-width:28px;text-align:center;font-size:12px;font-weight:800;padding:3px 7px;border-radius:999px;${colors}">${day.score}</span>`
}

function sectionTitle(text: string): string {
  return `<div style="font-size:13px;letter-spacing:2.5px;text-transform:uppercase;color:${C.accent};font-weight:700;margin-top:28px">${escapeHtml(text)}</div>`
}

function cardHeader(left: string, right: string, leftStyle = labelStyle): string {
  const rightCell = right === '' ? '' : `<td align="right" valign="top" style="${dimStyle}">${escapeHtml(right)}</td>`
  return table('', `<tr><td valign="top" style="${leftStyle}">${left}</td>${rightCell}</tr>`)
}

function stat(value: string, unit: string, caption: string): string {
  const small = unit === '' ? '' : `<span style="font-size:15px;font-weight:600;color:${C.muted};letter-spacing:0">${escapeHtml(unit)}</span>`
  return `<td width="33%" valign="top" style="width:33%;padding-right:12px"><div style="font-size:26px;font-weight:800;letter-spacing:-.5px;color:${C.text}">${escapeHtml(value)}${small}</div><div style="${dimStyle}">${escapeHtml(caption)}</div></td>`
}

function closedStats(closed: WeeklyClosedV2): { value: string; unit: string; caption: string }[] {
  const percent = closed.percent === null ? 'corridos' : `${closed.percent}% ${COPY.ofPlanned}`
  const stats = [
    closed.plannedKm === null
      ? { value: formatKm(closed.doneKm), unit: ' km', caption: percent }
      : { value: formatKm(closed.doneKm), unit: `/${formatKm(closed.plannedKm)} km`, caption: percent },
    {
      value: closed.plannedRuns === null ? String(closed.runs) : `${closed.runs}/${closed.plannedRuns}`,
      unit: '',
      caption: plural(closed.plannedRuns ?? closed.runs, 'corrida', 'corridas'),
    },
  ]
  if (closed.quality !== null) stats.push({ value: `${closed.quality.done}/${closed.quality.planned}`, unit: '', caption: 'fortes no alvo' })
  return stats
}

function scoreboardBox(closed: WeeklyClosedV2): string {
  const stats = closedStats(closed)
  return box(
    cardHeader(escapeHtml(`${COPY2.scoreboard} · ${shortLabel(closed.label)}`), labelRest(closed.label)) +
      table('margin-top:12px;table-layout:fixed', `<tr>${stats.map((item) => stat(item.value, item.unit, item.caption)).join('')}</tr>`) +
      (closed.percent === null ? '' : progressBar(closed.percent)),
  )
}

function sleepText(minutes: number): string {
  return `${Math.floor(minutes / 60)}h${String(minutes % 60).padStart(2, '0')}`
}

function weekScoreParts(score: WeeklyWeekScore): string[] {
  return [
    score.execution === null ? '' : `${COPY2.execution} ${score.execution}`,
    score.volume === null ? '' : `${COPY2.volume} ${score.volume}%`,
    score.strength === null ? '' : `${COPY2.strength} ${score.strength.done}/${score.strength.planned}`,
    score.sleepMinutes === null ? '' : `${COPY2.sleep} ${sleepText(score.sleepMinutes)}`,
  ].filter((part) => part !== '')
}

function weekScoreHistory(score: WeeklyWeekScore): string {
  return score.history.length < 2 ? '' : `${COPY2.scoreHistory}: ${score.history.join(' · ')}`
}

export function weekScoreBox(score: WeeklyWeekScore): string {
  const color = score.aboveExpected ? C.aboveExpected : C.text
  const tag = score.aboveExpected ? `<div style="${dimStyle};color:${C.aboveExpected};font-weight:700">${COPY2.aboveExpected}</div>` : ''
  const history = weekScoreHistory(score)
  return box(
    table(
      '',
      `<tr><td width="72" valign="middle" style="width:72px;font-size:36px;font-weight:800;letter-spacing:-1px;color:${color}">${score.score}</td><td valign="middle"><div style="${labelStyle}">${COPY2.weekScore}</div><div style="font-size:15px;font-weight:700;color:${C.text}">${escapeHtml(score.headline)}</div>${tag}</td></tr>`,
    ) +
      `<div style="${dimStyle};margin-top:10px">${escapeHtml(weekScoreParts(score).join(' · '))}</div>` +
      (history === '' ? '' : `<div style="${dimStyle};margin-top:4px">${escapeHtml(history)}</div>`),
  )
}

function weekScoreLines(score: WeeklyWeekScore): string[] {
  const history = weekScoreHistory(score)
  return [
    `${COPY2.weekScore}: ${score.score} · ${score.headline}${score.aboveExpected ? ` (${COPY2.aboveExpected})` : ''}`,
    ...(weekScoreParts(score).length === 0 ? [] : [`- ${weekScoreParts(score).join(' · ')}`]),
    ...(history === '' ? [] : [`- ${history}`]),
    '',
  ]
}

function doneCell(day: WeeklyClosedDay): string {
  if (day.done !== null) return `<td style="${cellStyle}${isWarn(day) ? `;${warnStyle}` : ''}">${entryHtml(day.done)}</td>`
  if (isWarn(day)) return `<td style="${cellStyle};${warnStyle}">${COPY2.notDone}</td>`
  if (day.status === 'upcoming') return `<td style="${cellStyle};${mutedStyle}">${COPY2.upcoming}</td>`
  return `<td style="${cellStyle};${mutedStyle}">${COPY2.empty}</td>`
}

function runDayRow(day: WeeklyClosedDay): string {
  const weekday = `<td width="52" style="${cellStyle};width:52px;font-weight:700">${escapeHtml(day.weekday)}</td>`
  if (day.status === 'off') {
    return `<tr>${weekday}<td style="${cellStyle};${mutedStyle}">${COPY2.off}</td><td style="${cellStyle};${mutedStyle}">${COPY2.empty}</td><td style="${cellStyle}"></td></tr>`
  }
  const planned = day.planned === null ? `<td style="${cellStyle};${mutedStyle}">${COPY2.empty}</td>` : `<td style="${cellStyle};color:${C.stepText}">${entryHtml(day.planned)}</td>`
  return `<tr>${weekday}${planned}${doneCell(day)}<td width="40" align="right" style="${cellStyle};width:40px;padding-right:0">${scorePill(day)}</td></tr>`
}

function runsBox(closed: WeeklyClosedV2): string {
  if (closed.days.length === 0) return ''
  const head = `<tr><td width="52" style="${headStyle};width:52px"></td><td style="${headStyle}">${COPY2.planned}</td><td style="${headStyle}">${COPY2.done}</td><td width="40" align="right" style="${headStyle};width:40px;padding-right:0">${COPY2.score}</td></tr>`
  return box(`<div style="${labelStyle}">${escapeHtml(COPY2.runsTable)}</div>` + table('margin-top:10px;table-layout:fixed', head + closed.days.map(runDayRow).join('')))
}

function strengthDone(day: WeeklyClosedStrength): string {
  if (day.done !== null) return `<td align="right" style="${cellStyle};${okStyle};padding-right:0">${escapeHtml(day.done)}</td>`
  if (day.upcoming) return `<td align="right" style="${cellStyle};${mutedStyle};padding-right:0">${COPY2.upcoming}</td>`
  return `<td align="right" style="${cellStyle};${warnStyle};padding-right:0">${COPY2.notDone}</td>`
}

function strengthDayRow(day: WeeklyClosedStrength): string {
  return `<tr><td width="52" style="${cellStyle};width:52px;font-weight:700">${escapeHtml(day.weekday)}</td><td style="${cellStyle};color:${C.stepText}">${escapeHtml(day.title)} ${sourceChip(day.source)}</td>${strengthDone(day)}</tr>`
}

function closedStrengthBox(closed: WeeklyClosedV2): string {
  if (closed.strengthDays.length === 0) return ''
  return box(cardHeader(escapeHtml(COPY2.strengthTable), closed.strengthSummary ?? '') + table('margin-top:10px', closed.strengthDays.map(strengthDayRow).join('')))
}

function analysisBox(input: WeeklyEmailV2): string {
  const sections = input.analysis
    .map(
      (section) =>
        `<div style="margin-top:14px"><div style="font-size:14px;font-weight:700;color:${C.text}">${escapeHtml(section.title)}</div>${paragraphs(section.text)
          .map((line) => `<p style="margin:4px 0 0;font-size:14px;line-height:1.55;color:${C.stepText}">${escapeHtml(line)}</p>`)
          .join('')}</div>`,
    )
    .join('')
  return box(`<div style="${labelStyle};color:${C.accent}"><span style="font-size:16px;letter-spacing:0">${COPY2.analysisMark}</span>&nbsp; ${COPY.analysis}</div>${sections}`)
}

function item(content: string, first: boolean): string {
  return `<div style="padding:12px 0;${first ? '' : rowLine}">${content}</div>`
}

function itemHeader(left: string, right: string): string {
  const rightCell = right === '' ? '' : `<td align="right" valign="middle" style="white-space:nowrap;padding-left:8px">${right}</td>`
  return table('', `<tr><td valign="middle" style="font-size:15px;font-weight:700;color:${C.text}">${escapeHtml(left)}</td>${rightCell}</tr>`)
}

function runItem(run: WeeklyRun, index: number): string {
  const steps =
    run.steps.length === 0
      ? ''
      : table(
          'margin-top:4px',
          run.steps
            .map(
              (step) =>
                `<tr><td valign="top" style="padding:3px 0;font-size:13px;line-height:1.5;color:${C.stepText}">${escapeHtml(step.text)}</td><td align="right" valign="top" style="padding:3px 0 3px 8px;white-space:nowrap">${step.zone === null ? '' : zoneChip(step.zone)}</td></tr>`,
            )
            .join(''),
        )
  return item(itemHeader(`${run.weekday} · ${run.title}`, '') + steps, index === 0)
}

function sessionItem(session: WeeklyStrengthSession, index: number): string {
  const exercises = session.exercises.length === 0 ? '' : `<div style="font-size:13px;color:${C.stepText};line-height:1.6;margin-top:6px">${escapeHtml(session.exercises.join(' · '))}</div>`
  return item(itemHeader(sessionTitle(session), sourceChip(session.source)) + exercises, index === 0)
}

function nextRunsLabel(input: WeeklyEmailV2): string {
  return `${COPY2.runsPrefix} · ${shortLabel(input.next.label)}`
}

function nextStrengthLabel(input: WeeklyEmailV2): string {
  return `${COPY2.strengthPrefix} · ${shortLabel(input.next.label)}`
}

function sessionsCount(count: number): string {
  return `${count} ${plural(count, 'sessão', 'sessões')}`
}

function watchBox(watch: WeeklyWatchV2): string {
  const icon = `<td width="42" height="42" align="center" valign="middle" bgcolor="${C.tag}" style="width:42px;height:42px;background:${C.tag};border-radius:12px"><div style="width:6px;height:3px;background:${C.accent};margin:0 auto"></div><div style="width:8px;height:10px;border:2px solid ${C.accent};border-radius:4px;margin:0 auto"></div><div style="width:6px;height:3px;background:${C.accent};margin:0 auto"></div></td>`
  return box(
    `<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%"><tr>${icon}<td valign="middle" style="padding-left:14px"><div style="font-size:15px;font-weight:700;color:${C.text}">${escapeHtml(watchLine(watch))}</div><div style="${dimStyle}">${escapeHtml(watchDetail(watch))}</div></td></tr></table>`,
  )
}

function html(input: WeeklyEmailV2, subject: string, siteUrl: string): string {
  const { closed, next, watch } = input
  const restDays = next.restDays === null ? '' : `<div style="${dimStyle};margin-top:8px">${escapeHtml(next.restDays)}</div>`
  const reason = next.reason === null ? '' : `<div style="${dimStyle};margin-top:8px">${COPY.reasonPrefix} ${escapeHtml(next.reason)}</div>`
  const nextRunsBox = box(cardHeader(escapeHtml(nextRunsLabel(input)), nextSummary(next)) + `<div style="margin-top:4px">${next.runs.map(runItem).join('')}</div>` + restDays + reason)
  const nextStrengthBox =
    next.strength.length === 0
      ? ''
      : box(cardHeader(escapeHtml(nextStrengthLabel(input)), sessionsCount(next.strength.length)) + `<div style="margin-top:4px">${next.strength.map(sessionItem).join('')}</div>`)
  return htmlDocument(
    subject,
    headingHtml(input),
    publishedLine(input),
    [
      sectionTitle(COPY2.closedSection),
      closed.weekScore === null ? '' : weekScoreBox(closed.weekScore),
      scoreboardBox(closed),
      runsBox(closed),
      closedStrengthBox(closed),
      analysisBox(input),
      sectionTitle(COPY2.nextSection),
      nextRunsBox,
      nextStrengthBox,
      watch === null ? '' : watchBox(watch),
    ].join('\n'),
    siteUrl,
  )
}

function runDayLine(day: WeeklyClosedDay): string {
  if (day.status === 'off') return `- ${day.weekday}: ${COPY2.off}`
  const planned = day.planned === null ? COPY2.empty : entryText(day.planned)
  const done = day.done !== null ? entryText(day.done) : isWarn(day) ? COPY2.notDone : day.status === 'upcoming' ? COPY2.upcoming : COPY2.empty
  const score = day.score === null ? '' : ` | ${COPY2.score} ${day.score}`
  return `- ${day.weekday}: ${planned} | ${COPY2.done}: ${done}${score}`
}

function strengthDayLine(day: WeeklyClosedStrength): string {
  const done = day.done ?? (day.upcoming ? COPY2.upcoming : COPY2.notDone)
  return `- ${day.weekday}: ${day.title} [${day.source}] | ${COPY2.done}: ${done}`
}

function text(input: WeeklyEmailV2): string {
  const { closed, next, watch } = input
  const summary = nextSummary(next)
  const rest = labelRest(closed.label)
  const runLines = next.runs.flatMap((run) => [`${run.weekday} · ${run.title}`, ...run.steps.map((step) => `  - ${step.text}${step.zone === null ? '' : ` (${step.zone})`}`)])
  const strengthLines = next.strength.flatMap((session) => [
    `${sessionTitle(session)} [${session.source}]`,
    ...(session.exercises.length === 0 ? [] : [`  ${session.exercises.join(' · ')}`]),
  ])
  return [
    headingText(input),
    publishedLine(input),
    '',
    COPY2.closedSection,
    '',
    ...(closed.weekScore === null ? [] : weekScoreLines(closed.weekScore)),
    `${COPY2.scoreboard} · ${shortLabel(closed.label)}${rest === '' ? '' : ` (${rest})`}`,
    ...closedStats(closed).map((item) => `- ${item.value}${item.unit} ${item.caption}`),
    ...(closed.days.length === 0 ? [] : ['', `${COPY2.runsTable}:`, ...closed.days.map(runDayLine)]),
    ...(closed.strengthDays.length === 0
      ? []
      : ['', `${COPY2.strengthTable}${closed.strengthSummary === null ? '' : ` (${closed.strengthSummary})`}:`, ...closed.strengthDays.map(strengthDayLine)]),
    '',
    `${COPY2.analysisMark} ${COPY.analysis}:`,
    ...input.analysis.flatMap((section) => ['', section.title, ...paragraphs(section.text)]),
    '',
    COPY2.nextSection,
    '',
    `${nextRunsLabel(input)}${summary === '' ? '' : ` (${summary})`}`,
    ...runLines,
    ...(next.restDays === null ? [] : [next.restDays]),
    ...(next.reason === null ? [] : [`${COPY.reasonPrefix} ${next.reason}`]),
    ...(next.strength.length === 0 ? [] : ['', `${nextStrengthLabel(input)} (${sessionsCount(next.strength.length)})`, ...strengthLines]),
    ...(watch === null ? [] : ['', watchLine(watch), watchDetail(watch)]),
    ...textFooter(),
  ].join('\n')
}

export function weeklyEmailMailDetailed(input: WeeklyEmailV2, subject: string, siteUrl: string): MailContent {
  return { subject, text: text(input), html: html(input, subject, siteUrl) }
}
