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

function isNewPlan(input: PlanChangeEmailInput): boolean {
  return input.kind === 'newPlan'
}

function heading(input: PlanChangeEmailInput): string {
  return isNewPlan(input) ? COPY.newPlan.heading : COPY.heading
}

export function planChangeEmailSubject(input: PlanChangeEmailInput): string {
  if (!isNewPlan(input)) return `${COPY.subjectPrefix} ${input.reason}`
  const { subjectPrefix, reasonPrefix, sentenceEnd } = COPY.newPlan
  return `${subjectPrefix} ${input.reason.replace(reasonPrefix, '').replace(sentenceEnd, '')}`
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
  const verb = isNewPlan(input) ? COPY.newPlan.createdOn : COPY.changedOn
  const when = `${verb} ${weekday}, ${Number(dayOfMonth)}/${Number(month)}, às ${hour}:${minute}`
  const label = isNewPlan(input) ? null : PLAN_CHANGE_KIND_LABELS[input.kind]
  return [when, label, input.planLabel].filter((item) => item !== null).join(' · ')
}

function workoutDetail(workout: PlanChangeWorkout): string {
  const distance = workout.km === null ? null : `${formatKm(workout.km)} km`
  const km = distance !== null && workout.title.endsWith(` ${distance}`) ? null : distance
  const pace = workout.pace !== null && workout.summary?.includes(workout.pace) === true ? null : workout.pace
  return [workout.summary, km, pace].filter((item) => item !== null).join(' · ')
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

function isFirstWeek(input: PlanChangeEmailInput): boolean {
  return isNewPlan(input) && input.changes.every((change) => change.before === null && change.after !== null)
}

function totalKm(input: PlanChangeEmailInput): string | null {
  const distances = input.changes.map((change) => change.after?.km ?? null).filter((km) => km !== null)
  if (distances.length < input.changes.length) return null
  return `${formatKm(distances.reduce((sum, km) => sum + km, 0))} km`
}

function firstWeekRow({ day, after }: PlanChange): string {
  if (after === null) return ''
  return `<tr><td width="84" style="${cellStyle};width:84px;font-weight:700;white-space:nowrap">${escapeHtml(changeDayLabel(day))}</td><td style="${cellStyle}">${workoutHtml(after, afterStyle, afterDetailStyle)}</td></tr>`
}

function firstWeekHtml(input: PlanChangeEmailInput): string {
  const total = totalKm(input)
  const totalCell = total === null ? '' : `<td align="right" style="font-size:13px;font-weight:700;color:${C.text};white-space:nowrap">${total}</td>`
  const head = table('', `<tr><td style="${labelStyle}">${COPY.newPlan.week}</td>${totalCell}</tr>`)
  return box(head + table('margin-top:10px;table-layout:fixed', input.changes.map(firstWeekRow).join('')))
}

function changesHtml(input: PlanChangeEmailInput): string {
  const head = `<tr><td width="64" style="${headStyle};width:64px"></td><td style="${headStyle}">${COPY.before}</td><td style="${headStyle}">${COPY.after}</td></tr>`
  return box(`<div style="${labelStyle}">${COPY.changesTable}</div>` + table('margin-top:10px;table-layout:fixed', head + input.changes.map(changeRow).join('')))
}

function headingHtml(input: PlanChangeEmailInput): string {
  return `${heading(input)}<br><span style="color:${C.accent}">${escapeHtml(input.reason)}</span>`
}

function html(input: PlanChangeEmailInput, subject: string, siteUrl: string): string {
  const changes = isFirstWeek(input) ? firstWeekHtml(input) : changesHtml(input)
  return htmlDocument(subject, headingHtml(input), occurredLine(input), changes, siteUrl, CTA)
}

function changeLine(change: PlanChange): string {
  const day = changeDayLabel(change.day)
  if (change.before === null && change.after !== null) return `- ${day}: ${COPY.created}: ${workoutText(change.after)}`
  if (change.after === null && change.before !== null) return `- ${day}: ${COPY.removed}: ${workoutText(change.before)}`
  if (change.before === null || change.after === null) return `- ${day}`
  return `- ${day}: ${workoutText(change.before)} → ${workoutText(change.after)}`
}

function changesText(input: PlanChangeEmailInput): string[] {
  if (!isFirstWeek(input)) return [`${COPY.changesTable} (${COPY.before} → ${COPY.after}):`, ...input.changes.map(changeLine)]
  const total = totalKm(input)
  return [
    `${COPY.newPlan.week}${total === null ? '' : ` (${total})`}:`,
    ...input.changes.map(({ day, after }) => `- ${changeDayLabel(day)}: ${after === null ? '' : workoutText(after)}`),
  ]
}

function text(input: PlanChangeEmailInput): string {
  return [
    `${heading(input)} ${input.reason}`,
    occurredLine(input),
    '',
    ...changesText(input),
    ...textFooter(CTA),
  ].join('\n')
}

export function planChangeEmailMail(input: PlanChangeEmailInput, siteUrl: string): MailContent {
  const subject = planChangeEmailSubject(input)
  return { subject, text: text(input), html: html(input, subject, siteUrl) }
}
