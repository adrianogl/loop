import { it } from 'vitest'
import { mkdirSync, writeFileSync } from 'node:fs'
import { installMail, inviteMail, inviteRequestMail, resetPasswordMail, verifyEmailMail } from '../src/mailTemplates.js'

const OUTPUT_DIR = new URL('../.email-preview/', import.meta.url)
const BASE = 'https://training.aglv.dev'

const previews = {
  'confirmar-email': verifyEmailMail(`${BASE}/confirmar?token=exemplo`),
  'redefinir-senha': resetPasswordMail(`${BASE}/redefinir-senha?token=exemplo`),
  convite: inviteMail({
    name: 'Marina',
    inviter: 'Adriano',
    link: `${BASE}/convite?c=exemplo`,
    installCode: 'TRN-4K7Q-M2',
    installLink: `${BASE}/instalar?codigo=TRN-4K7Q-M2`,
    message: 'Oi, Marina! Adriano te convidou.',
  }),
  instalacao: installMail({ name: 'Marina', installCode: 'TRN-4K7Q-M2', installLink: `${BASE}/instalar?codigo=TRN-4K7Q-M2` }),
  'pedido-de-convite': inviteRequestMail({
    name: 'Marina Souza',
    email: 'marina@exemplo.com',
    watch: 'Forerunner 265',
    message: 'Corro com um grupo de BH e queria testar antes da meia de março.',
    link: `${BASE}/convites`,
  }),
}

it('grava os previews', () => {
  mkdirSync(OUTPUT_DIR, { recursive: true })
  for (const [name, mail] of Object.entries(previews)) {
    writeFileSync(new URL(`${name}.html`, OUTPUT_DIR), mail.html)
  }
})
