import { escapeHtml } from './mailTemplates.js'
import {
  WEEKLY_EMAIL,
  WEEKLY_EMAIL_COLORS as C,
  WEEKLY_EMAIL_COPY as COPY,
  WEEKLY_EMAIL_FONT,
  WEEKLY_EMAIL_LOGO,
  WEEKLY_EMAIL_MAX_WIDTH,
  WEEKLY_EMAIL_TAGLINE,
  WEEKLY_EMAIL_WEEKDAYS,
} from './weeklyEmailConstants.js'
import type { MailCta, WeeklyEmailInput, WeeklyNext, WeeklyNextV2 } from './weeklyEmail.types.js'

const WEEKLY_CTA: MailCta = { button: COPY.button, footer: COPY.footer }

const numberFormat = new Intl.NumberFormat('pt-BR', { maximumFractionDigits: 1 })

export function formatKm(value: number): string {
  return numberFormat.format(Math.round(value * 10) / 10)
}

export function shortLabel(label: string): string {
  return label.split('·')[0]?.trim() || label
}

export function lowerFirst(value: string): string {
  return value.charAt(0).toLocaleLowerCase('pt-BR') + value.slice(1)
}

export function plural(count: number, one: string, many: string): string {
  return count === 1 ? one : many
}

export function weekdayOf(day: string): number {
  return new Date(`${day}T00:00:00Z`).getUTCDay()
}

export function publishedLine(input: WeeklyEmailInput): string {
  const match = WEEKLY_EMAIL.publishedAtPattern.exec(input.publishedAt)
  const [, year = '', month = '', dayOfMonth = '', hour = '', minute = ''] = match ?? []
  const weekday = WEEKLY_EMAIL_WEEKDAYS[weekdayOf(`${year}-${month}-${dayOfMonth}`)] ?? ''
  return `Publicado ${weekday}, ${dayOfMonth}/${month}, às ${hour}:${minute}, ${COPY.triggers[input.trigger]}.`
}

export function nextSummary(next: WeeklyNext | WeeklyNextV2): string {
  return [next.totalKm === null ? undefined : `${formatKm(next.totalKm)} km`, next.phase ?? undefined].filter((item) => item !== undefined).join(' · ')
}

export function paragraphs(text: string): string[] {
  return text.split(/\n\s*\n|\n/).map((line) => line.trim()).filter((line) => line !== '')
}

export const table = (style: string, rows: string) =>
  `<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="${style}">${rows}</table>`

export const labelStyle = `font-size:11px;letter-spacing:2px;text-transform:uppercase;color:${C.muted};font-weight:600`
export const dimStyle = `font-size:13px;color:${C.muted}`

export function box(content: string): string {
  return `<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" bgcolor="${C.box}" style="margin:14px 0 0 0;background:${C.box};border:1px solid ${C.boxLine};border-radius:26px;border-collapse:separate"><tr><td style="padding:20px">${content}</td></tr></table>`
}

export function boxHeader(left: string, right: string): string {
  const rightCell = right === '' ? '' : `<td align="right" style="${dimStyle}">${escapeHtml(right)}</td>`
  return table('', `<tr><td style="${labelStyle}">${escapeHtml(left)}</td>${rightCell}</tr>`)
}

export function statRow(stats: [string, string][]): string {
  const width = `${Math.floor(100 / 3)}%`
  const cells = stats
    .map(
      ([value, caption]) =>
        `<td width="${width}" valign="top" style="width:${width};padding-right:12px"><div style="font-size:22px;font-weight:700;color:${C.text}">${escapeHtml(value)}</div><div style="${dimStyle}">${escapeHtml(caption)}</div></td>`,
    )
    .join('')
  return table('margin-top:12px;table-layout:fixed', `<tr>${cells}</tr>`)
}

export function progressBar(percent: number): string {
  const width = Math.min(100, Math.max(0, percent))
  return table(
    `margin-top:14px;background:${C.barTrack};border-radius:4px`,
    `<tr><td height="8" style="height:8px;line-height:8px;font-size:0">${table('', `<tr><td width="${width}%" height="8" style="width:${width}%;height:8px;line-height:8px;font-size:0;background:${C.bar};border-radius:4px">&nbsp;</td>${width < 100 ? '<td style="font-size:0">&nbsp;</td>' : ''}</tr>`)}</td></tr>`,
  )
}

export function htmlDocument(subject: string, headingHtml: string, published: string, body: string, siteUrl: string, cta: MailCta = WEEKLY_CTA): string {
  return `<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light">
<meta name="supported-color-schemes" content="light">
<title>${escapeHtml(subject)}</title>
</head>
<body bgcolor="${C.page}" style="margin:0;padding:0;background:${C.page};color:${C.text}">
<div style="display:none;max-height:0;overflow:hidden;opacity:0;font-size:1px;line-height:1px;color:${C.page}">${escapeHtml(subject)}</div>
<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" bgcolor="${C.page}" style="background:${C.page}"><tr><td align="center" style="padding:0">
${table(`max-width:${WEEKLY_EMAIL_MAX_WIDTH}px;margin:0 auto`, `<tr><td style="padding:32px 24px;font-family:${WEEKLY_EMAIL_FONT};font-size:15px;line-height:1.45;color:${C.text}">
<table role="presentation" cellpadding="0" cellspacing="0" border="0"><tr><td width="${WEEKLY_EMAIL_LOGO.size}" valign="middle" style="width:${WEEKLY_EMAIL_LOGO.size}px"><img src="${escapeHtml(siteUrl)}${WEEKLY_EMAIL_LOGO.path}" width="${WEEKLY_EMAIL_LOGO.size}" height="${WEEKLY_EMAIL_LOGO.size}" alt="${WEEKLY_EMAIL_LOGO.alt}" style="display:block;width:${WEEKLY_EMAIL_LOGO.size}px;height:${WEEKLY_EMAIL_LOGO.size}px;border:0;border-radius:14px"></td><td valign="middle" style="padding-left:14px"><div style="font-size:26px;font-weight:900;letter-spacing:5px;line-height:1;color:${C.text}">TR<span style="color:${C.accent}">AI</span>NING</div><div style="${dimStyle};margin-top:4px">${WEEKLY_EMAIL_TAGLINE}</div></td></tr></table>
<h1 style="margin:24px 0 0;font-size:30px;font-weight:800;line-height:1.15;letter-spacing:-.5px;color:${C.text}">${headingHtml}</h1>
<div style="${dimStyle};margin-top:8px">${escapeHtml(published)}</div>
${body}
<table role="presentation" cellpadding="0" cellspacing="0" border="0" width="100%" style="margin:20px 0 0 0"><tr><td align="center" bgcolor="${C.button}" style="border-radius:999px;background:${C.button}"><a href="${WEEKLY_EMAIL.appUrl}" style="display:block;padding:16px 22px;border-radius:999px;font-weight:800;font-size:16px;line-height:20px;color:${C.buttonText};text-decoration:none;text-align:center">${escapeHtml(cta.button)}</a></td></tr></table>
<div style="${dimStyle};font-size:12px;text-align:center;margin-top:16px">${escapeHtml(cta.footer)}</div>
</td></tr>`)}
</td></tr></table>
</body>
</html>`
}

export function textFooter(cta: MailCta = WEEKLY_CTA): string[] {
  return ['', `${cta.button}: ${WEEKLY_EMAIL.appUrl}`, '', cta.footer]
}
