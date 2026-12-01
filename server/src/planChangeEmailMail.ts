import { escapeHtml } from './mailTemplates.js'
import type { MailContent } from './mailTemplates.types.js'
import { PLAN_CHANGE_EMAIL_COPY as COPY, PLAN_CHANGE_KIND_LABELS } from './planChangeEmailConstants.js'
import type { PlanChange, PlanChangeEmailInput, PlanChangeWorkout } from './planChangeEmail.types.js'
import { WEEKLY_EMAIL, WEEKLY_EMAIL_COLORS as C, WEEKLY_EMAIL_WEEKDAYS, WEEKLY_EMAIL_WEEKDAYS_SHORT } from './weeklyEmailConstants.js'
import { box, formatKm, htmlDocument, labelStyle, table, textFooter, weekdayOf } from './weeklyEmailParts.js'

const CTA = { button: COPY.button, footer: COPY.footer }
const rowLine = `border-top:1px solid ${C.line}`
const cellStyle = `padding:11px 10px 11px 0;${rowLine};vertical-align:top;font-size:13px;line-height:1.45;color:${C.text}`
const headStyle = `padding:0 10px 6px 0;font-size:11px;font-weight:600;letter-spacing:1px;text-transform:uppercase;color:${C.muted};text-align:left`
const chipStyle = 'display:inline-block;font-size:11px;font-weight:700;padding:2px 8px;border-radius:999px;white-space:nowrap'

export function planChangeEmailSubject(input: PlanChangeEmailInput): string {
  return `${COPY.subjectPrefix} ${input.reason}`
}

export function changeDayLabel(day: string): string {
  const [, month = '', dayOfMonth = ''] = day.split('-')
  const weekday = WEEKLY_EMAIL_WEEKDAYS_SHORT[weekdayOf(day)] ?? ''
  return `${weekday.charAt(0).toLocaleUpperCase('pt-BR')}${weekday.slice(1)} ${Number(dayOfMonth)}/${Number(month)}`
}

function occurredLine(input: PlanChangeEmailInput): string {
  const match = WEEKLY_EMAIL.publishedAtPattern.exec(input.occurredAt)
  const [, year = '', month = '', dayOfMonth = '', hour = '', minute = ''] = match ?? []
  const weekday = WEEKLY_EMAIL_WEEKDAYS[weekdayOf(`${year}-${month}-${dayOfMonth}`)] ?? ''
  const when = `Mudou ${weekday}, ${Number(dayOfMonth)}/${Number(month)}, às ${hour}:${minute}`
  return [when, PLAN_CHANGE_KIND_LABELS[input.kind], input.planLabel].filter((item) => item !== null).join(' · ')
}

function workoutDetail(workout: PlanChangeWorkout): string {
  return [workout.summary, workout.km === null ? null : `${formatKm(workout.km)} km`, workout.pace].filter((item) => item !== null).join(' · ')
}

function workoutText(workout: PlanChangeWorkout): string {
  const detail = workoutDetail(workout)
  return detail === '' ? workout.title : `${workout.title} (${detail})`
}

function workoutHtml(workout: PlanChangeWorkout, titleStyle: string, detailStyle: string): string {
  const detail = workoutDetail(workout)
  return `<span style="${titleStyle}">${escapeHtml(workout.title)}</span>${detail === '' ? '' : `<br><span style="${detailStyle}">${escapeHtml(detail)}</span>`}`
}

function chip(text: string, background: string, color: string): string {
  return `<span style="${chipStyle};background:${background};color:${color}">${escapeHtml(text)}</span>`
}

const beforeStyle = `color:${C.muted};text-decoration:line-through`
const beforeDetailStyle = `font-size:12px;color:${C.muted};text-decoration:line-through`
const afterStyle = `color:${C.text};font-weight:700`
const afterDetailStyle = `font-size:12px;color:${C.stepText}`

function beforeCell(change: PlanChange): string {
  if (change.before === null) return `<td style="${cellStyle};color:${C.muted}">${COPY.empty}</td>`
  return `<td style="${cellStyle}">${workoutHtml(change.before, beforeStyle, beforeDetailStyle)}</td>`
}

function afterCell(change: PlanChange): string {
  if (change.after === null) return `<td style="${cellStyle}">${chip(COPY.removed, C.scoreLow, C.scoreLowText)}</td>`
  const created = change.before === null ? `<div style="margin-bottom:4px">${chip(COPY.created, C.tag, C.tagText)}</div>` : ''
  return `<td style="${cellStyle}">${created}${workoutHtml(change.after, afterStyle, afterDetailStyle)}</td>`
}

function changeRow(change: PlanChange): string {
  return `<tr><td width="64" style="${cellStyle};width:64px;font-weight:700;white-space:nowrap">${escapeHtml(changeDayLabel(change.day))}</td>${beforeCell(change)}${afterCell(change)}</tr>`
}

function headingHtml(input: PlanChangeEmailInput): string {
  return `${COPY.heading}<br><span style="color:${C.accent}">${escapeHtml(input.reason)}</span>`
}

function html(input: PlanChangeEmailInput, subject: string, siteUrl: string): string {
  const head = `<tr><td width="64" style="${headStyle};width:64px"></td><td style="${headStyle}">${COPY.before}</td><td style="${headStyle}">${COPY.after}</td></tr>`
  const changes = box(`<div style="${labelStyle}">${COPY.changesTable}</div>` + table('margin-top:10px;table-layout:fixed', head + input.changes.map(changeRow).join('')))
  return htmlDocument(subject, headingHtml(input), occurredLine(input), changes, siteUrl, CTA)
}

function changeLine(change: PlanChange): string {
  const day = changeDayLabel(change.day)
  if (change.before === null && change.after !== null) return `- ${day}: ${COPY.created}: ${workoutText(change.after)}`
  if (change.after === null && change.before !== null) return `- ${day}: ${COPY.removed}: ${workoutText(change.before)}`
  if (change.before === null || change.after === null) return `- ${day}`
  return `- ${day}: ${workoutText(change.before)} → ${workoutText(change.after)}`
}

function text(input: PlanChangeEmailInput): string {
  return [
    `${COPY.heading} ${input.reason}`,
    occurredLine(input),
    '',
    `${COPY.changesTable} (${COPY.before} → ${COPY.after}):`,
    ...input.changes.map(changeLine),
    ...textFooter(CTA),
  ].join('\n')
}

export function planChangeEmailMail(input: PlanChangeEmailInput, siteUrl: string): MailContent {
  const subject = planChangeEmailSubject(input)
  return { subject, text: text(input), html: html(input, subject, siteUrl) }
}
