# Servidor de sincronização

API da sincronização entre aparelhos do loop: Vercel Functions (Node 22) com Postgres no Neon. Guarda só `id`, `updatedAt`, a marca de apagado e o payload cifrado no aparelho. Spec: `tasks/sync-servidor-spec.md`.

## Variáveis de ambiente

| Nome | Uso |
| --- | --- |
| `DATABASE_URL` | Connection string do Neon. Usada pelas funções e pelo `npm run migrate`. |
| `ADMIN_EMAILS` | E-mails das contas de administrador, separados por vírgula. Só administra quem confirmou o e-mail da conta. O primeiro cria a conta sem convite; depois que um deles confirma, os outros precisam de convite feito para o próprio e-mail. |
| `MAX_ACCOUNTS` | Limite total de contas (padrão 3; em produção, 20). Acima dele, `POST /api/v1/auth/signup` responde 429 `rate_limited`. |
| `RESEND_API_KEY` | Chave do Resend para os e-mails de confirmação e recuperação de senha. Sem ela, confirmar, recuperar e o e-mail da semana respondem 503 `mail_unavailable`. |
| `MAIL_FROM` | Remetente dos e-mails, de um domínio verificado no Resend. |
| `APP_URL` | Base dos links dos e-mails (`/convite`, `/confirmar`, `/redefinir-senha`). Esses caminhos abrem `landing/link.html`, que leva ao app pelo esquema `loop://`. |
| `DATA_KEY` | Chave de 32 bytes em base64url que cifra a sessão da Garmin (e os dados de saúde, nos próximos módulos). Gerar com `node -e "console.log(require('crypto').randomBytes(32).toString('base64url'))"`. Sem ela, as rotas da Garmin e a nota do relógio respondem 503. Trocar a chave invalida o que já foi cifrado. |
| `BLOB_READ_WRITE_TOKEN` | Token do store privado do Vercel Blob onde fica o `.ipa` (`ipa/loop-X.Y.Z.ipa`, só o da versão mais nova). A Vercel cria ao ligar o store ao projeto. Sem ele, `POST /api/v1/install` responde 500. No Mac, o `npm run deploy` lê o mesmo token de `~/.config/loop/blob-token` para enviar o arquivo. |
| `GEMINI_API_KEY` | Chave da API do Gemini (Google AI Studio) para o texto da análise do treino. Fica só no servidor. Sem ela, `POST /api/v1/narratives/generate` responde 503 `narrative_unavailable`. |
| `GEMINI_CREDIT_USD` | Opcional. Crédito comprado no Google, em dólares, com ponto decimal (ex.: `20.50`). Só alimenta a tela de gasto. |
| `GEMINI_CREDIT_DATE` | Opcional. Dia da compra no horário do Pacífico, `AAAA-MM-DD` (ex.: `2026-10-15`). Sem as duas variáveis, a tela não mostra o crédito. |
| `MAX_ACCOUNT_BYTES` | Cota de payload por conta em bytes (padrão 52428800, 50 MB). Push que passa da cota responde 413 `quota_exceeded` e não grava nada. |

## Comandos

```
npm --prefix server ci
npm --prefix server test          # Vitest contra PGlite, sem rede
npm --prefix server run typecheck
npm --prefix server run test:concurrency   # push concorrente em Postgres 17 real (Docker, imagem postgres:17-alpine já baixada)
DATABASE_URL=... npm --prefix server run migrate
```

## Rotas

Todas exigem `Authorization: Bearer <32 bytes em base64url sem padding>`. A conta é o `sha256` desses bytes. As rotas de conta usam a chave de conta; só o `GET /api/v1/watch/readiness` usa o token do relógio.

| Rota | Resposta |
| --- | --- |
| `DELETE /api/v1/account` | 204; 401 se a conta não existe |
| `PUT /api/v1/account/photo` | Corpo: os bytes do JPEG, com `Content-Type: image/jpeg`, até 300 KB (o app envia 512 × 512). 204; troca a foto anterior. A foto fica cifrada com `DATA_KEY` em `account_photos.sealed` e é apagada junto com a conta. 415 `invalid_photo_type`, 400 `invalid_photo` (não começa com a assinatura JPEG), 413 `photo_too_large`, 503 `storage_unavailable` sem `DATA_KEY` |
| `GET /api/v1/account/photo` | 200 com os bytes do JPEG da própria conta e `Cache-Control: private, no-store`; 404 `no_photo` sem foto. Não existe rota que devolva a foto de outra conta |
| `DELETE /api/v1/account/photo` | 204, com ou sem foto |
| `GET /api/v1/changes?since=<seq>` | `{"records":[...],"cursor":n,"hasMore":bool}`, em ordem de `seq`, até 500 registros e 3 MB de payload por página (sempre pelo menos 1) |
| `POST /api/v1/changes` | `{"cursor":n,"ignored":[{"kind","id"}]}`; até 100 registros, payload até 1 MB, corpo até 4 MB; 413 `quota_exceeded` acima de `MAX_ACCOUNT_BYTES` (push que não aumenta o uso, como tombstone, sempre passa) |
| `PUT /api/v1/watch/token` | Corpo `{"tokenHash":"<sha256 hex minúsculo dos 32 bytes do token do relógio>"}`. 204; troca o token anterior da conta (um por conta). 400 `invalid_token_hash`, 409 `token_conflict` se o hash já é de outra conta |
| `DELETE /api/v1/watch/token` | 204, com ou sem token cadastrado |
| `PUT /api/v1/watch/readiness` | Corpo `{"day":"YYYY-MM-DD","score":63,"verdict":"Moderado"}`. 204; upsert da nota da conta. Nota, veredito e dados do mostrador ficam cifrados com `DATA_KEY` numa coluna só (`readiness.sealed`); só o dia fica em claro. 503 `storage_unavailable` sem `DATA_KEY`. 400 `invalid_day`, `invalid_score` (inteiro 0–100) ou `invalid_verdict` (1 a 24 caracteres) |
| `GET /api/v1/watch/readiness` | `Authorization: Bearer <token do relógio>`. 200 `{"day","score","verdict"}`, 404 `no_readiness` sem nota, 401 token desconhecido ou chave de conta, 503 `storage_unavailable` sem `DATA_KEY` para abrir a nota. Linha gravada antes da cifra é lida das colunas em claro até o próximo envio do app. Sempre `Cache-Control: no-store` |

Erros voltam como `{"error":"<código>"}`.

A criação de conta roda numa transação com advisory lock global: o limite por IP e o `MAX_ACCOUNTS` são checados e gravados sem corrida.

O `face` do `PUT /api/v1/watch/readiness` aceita `weekDoneKm` e `weekPlannedKm` (0 a 1000 km), o km feito e o planejado da semana contados pelo app a partir do primeiro dia escolhido (o app só manda `weekDoneKm` quando a conta Garmin começa a semana em outro dia); fora da faixa, responde 400 `invalid_face`. O `face` também pode trazer `run`, o plano do treino de corrida de hoje para o campo de dados Etapas: `{"v":2,"day","label","total","steps","blocks"}`. `label` é o tipo do treino em maiúsculas, de 1 a 14 caracteres, sem CR nem LF; `steps` e `blocks` são só inteiros, menos o nome do bloco. `steps` tem de 1 a 80 linhas `[k, m, s, slow, fast, block, terrain, rep, reps, 0, zone]` (metros até 50000, segundos até 7200, pace 0 ou de 120 a 900 s/km, `block` de 0 ao último bloco, a posição 9 sempre 0, `zone` de 0 a 5) e `blocks` de 1 a 20 linhas `[kind, metros, slow, fast, reps, nome]` (`kind` de 0 a 4: aquecimento, contínuo, série, trote ou pausa, desaquecimento; `nome` de 1 a 12 caracteres, sem CR nem LF). Chave fora de `v`, `day`, `label`, `total`, `steps` e `blocks` (como `ring` e `heat` da versão 1) derruba o `run`. Um `run` fora desses limites é descartado sozinho: o resto do `face` é gravado e a resposta continua 204. O `GET` devolve o `run` achatado junto dos outros campos do mostrador. O formato completo está em `docs/regras/prescricao.md` ("Plano no relógio").

O `face` aceita também `layout`, as escolhas de Mais › Relógio › Mostrador: `{"middle":"vo2"|"race"|"workout","footer":"agenda"|"workout"|"race","nextWeek":bool,"seconds":bool,"weather":bool}`, com as cinco chaves obrigatórias. Chave a mais é ignorada e não é gravada; valor fora disso responde 400 `invalid_face`. O app só manda `layout` quando a escolha não é o padrão (VO2, agenda, tudo ligado), e o `GET` devolve o campo como veio.

O `face` aceita também `badge`, o selo do bloco ganho no dia, para o rodapé do mostrador comemorar: `{"title","day","streak"}`. `title` tem de 1 a 32 caracteres, sem CR nem LF; `day` é `yyyy-MM-dd`; `streak` é opcional, inteiro de 1 a 520, a sequência de semanas no plano. Chave a mais é ignorada. Um `badge` fora desses limites é descartado sozinho, como o `run`: o resto do `face` é gravado e a resposta continua 204. O `GET` devolve o campo como veio, e o relógio só mostra o selo quando `day` é hoje.

O token do relógio tem o mesmo formato da chave de conta e o servidor guarda só o `sha256` dele em `watch_tokens`. A troca roda numa transação com `pg_advisory_xact_lock(hashtext('watch_token:' || account_id))`, então duas trocas simultâneas deixam um token só. O `GET` do relógio, chamado a cada 15 minutos, resolve token, nota e `request_log` numa única query. Apagar a conta apaga token e nota em cascata.

O push roda numa transação que começa com `pg_advisory_xact_lock(hashtext(account_id))`. Pushes da mesma conta ficam em série, então os `seq` de uma conta aparecem na ordem do commit e o pull nunca passa o cursor por cima de um `seq` menor ainda não commitado.

## Log de requisições

Cada request autenticado das rotas v1 grava uma linha em `request_log` (401 e 429 não gravam): método, rota, status, contagem de registros e os 8 primeiros caracteres da conta. Payload, Bearer e IP não entram. Linhas com mais de 7 dias são apagadas na gravação seguinte.

## Deploy

`.vercelignore` envia só `api/`, `src/`, `public/`, `landing/`, `migrations/`, `scripts/`, `package.json`, `package-lock.json`, `tsconfig.json` e `vercel.json`. O `vercel.json` fixa `framework: null` e `outputDirectory: "public"`, que recebe a landing (`landing/`) no build, incluindo `link.html` para os links dos e-mails. Sem isso, o preset "Other" serve a raiz do projeto como arquivo estático.

O projeto responde em `loop.aglv.dev`, `training.aglv.dev` e `training-sync-ashy.vercel.app`. Em `training.aglv.dev`, toda página redireciona com 308 para o mesmo caminho e query em `loop.aglv.dev`; `/api/*` e `/mcp` respondem direto, porque um redirect para outra origem descarta o `Authorization` e pode trocar POST por GET. O `vercel.app` continua servindo tudo para os apps e o mostrador já instalados.

Depois de cada deploy de preview:

```
curl -i https://<preview>/package.json    # esperado: 404
curl -i https://<preview>/src/db.ts       # esperado: 404
```

## Conta (e-mail e senha)

Spec: `tasks/conta-spec.md`. O token de sessão tem o formato da chave de conta (32 bytes base64url) e vale em todas as rotas de conta, sync e relógio. A chave antiga continua aceita até o app migrar. Sessão expira após 90 dias sem uso.

| Rota | Resposta |
| --- | --- |
| `POST /api/v1/auth/signup` | Corpo `{"name","email","password","device","legacyKey"?}`. 201 `{"token","user"}`; 409 `email_taken` ou `legacy_unavailable`; 400 `invalid_*`; 429 com `MAX_ACCOUNTS` atingido |
| `POST /api/v1/auth/login` | Corpo `{"email","password","device"}`. 200 `{"token","user"}`; 401 `invalid_credentials`; 429 depois de 10 tentativas erradas por IP em 15 min |
| `POST /api/v1/auth/logout` | 204 |
| `GET`/`PATCH /api/v1/auth/me` | 200 `{"user"}`; o `PATCH` troca o `name` |
| `POST /api/v1/auth/password` | Corpo `{"current","next","endOtherSessions"?}`. 204; 401 `invalid_credentials` |
| `POST /api/v1/auth/forgot` | Corpo `{"email"}`. Sempre 204; só envia para conta confirmada |
| `POST /api/v1/auth/reset` | Corpo `{"token","password"}`. 204 e encerra as sessões; 400 `invalid_token` |
| `POST /api/v1/auth/verify` | Corpo `{"token"}`. 204; 400 `invalid_token`, também para conta com e-mail de `ADMIN_EMAILS` criada sem convite depois que outro administrador confirmou |
| `POST /api/v1/auth/resend-verification` | 204; 503 `mail_unavailable` |
| `GET`/`DELETE /api/v1/auth/sessions` | Lista as sessões; `DELETE ?id=` encerra uma |

## Provas e metas

As provas, as metas e as decisões de resultado ficam na tabela `records`, no mesmo protocolo de sync. Registros com `"format":"plain"` chegam em JSON e o servidor cifra com `DATA_KEY` antes de gravar; no pull eles voltam decifrados com `format`. Registros sem `format` são os antigos, cifrados no aparelho, e passam intactos. Com o mesmo `updatedAt`, `plain` substitui o antigo, para o reenvio do app atualizado valer. Previsão, estratégia e análise são calculadas só no app.

## Pedido de convite

| Rota | Resposta |
| --- | --- |
| `POST /api/v1/invite-requests` | Pública. Corpo `{"name","email","watch":"garmin"|"apple"|"other"|"none","message"}`. 202; cifra e guarda o pedido e avisa os `ADMIN_EMAILS` por e-mail. 400 `invalid_name`, `invalid_email`, `invalid_watch`, `invalid_message`; 429 com mais de 3 pedidos por hora do mesmo IP ou 100 pendentes. O campo `website` é isca para robô: preenchido, responde 202 sem guardar |
| `POST /api/v1/admin/invite-requests/action` | Administrador. `{"id","action":"invite"|"decline"}`. Convidar cria o convite com nome e e-mail do pedido e envia como os outros convites |

Os pedidos pendentes aparecem em `GET /api/v1/admin/overview`, no campo `requests`.

## Garmin

O login é o mesmo do app (SSO mobile da Garmin, com código por e-mail quando a conta pede). Entre o login e o código, os cookies do SSO ficam cifrados em `garmin_pending_logins` por 10 minutos. A sessão fica cifrada (AES-256-GCM com `DATA_KEY`) em `garmin_connections` e é renovada quando faltam menos de 15 minutos para vencer. A senha da Garmin não é guardada.

| Rota | Resposta |
| --- | --- |
| `POST /api/v1/garmin/connect` | Corpo `{"email","password"}`. 200 `{"status":"connected"}` ou `{"status":"needs_code","method"}`; 400 `garmin_invalid_credentials`; 429 `garmin_rate_limited`; 502 `garmin_unavailable` |
| `POST /api/v1/garmin/verify` | Corpo `{"code"}`. 200 `{"status":"connected"}`; 400 `garmin_invalid_code`; 409 `garmin_login_expired` |
| `GET`/`DELETE /api/v1/garmin/status` | `{"connected","connectedAt"}`; `DELETE` desconecta |
| `GET /api/v1/garmin/session` | A sessão da Garmin para o app (`accessToken`, `refreshToken`, `clientId`, `expiresAt`); 404 `garmin_not_connected` |

## Convites e administração

O cadastro é só por convite. Criam conta sem convite apenas o primeiro e-mail de `ADMIN_EMAILS` (até um deles confirmar o e-mail) e quem envia a chave antiga de sync (`legacyKey`) de uma conta que já existe. Um e-mail de `ADMIN_EMAILS` só entra por convite feito para ele, para que ninguém cadastre o e-mail de outra pessoa e espere ela confirmar. Quem entra por convite vira `guest` e usa o app normalmente. Quem não usa o Mac do administrador instala por sideload: o convite traz um código de instalação (`TRN-XXXX-XX`) que libera o download do `.ipa` na página `/instalar`.

| Rota | Resposta |
| --- | --- |
| `GET /api/v1/admin/overview` | Métricas, contas e convites. Só administrador (403 `forbidden` para os outros) |
| `POST /api/v1/admin/invites` | Corpo `{"name","channel":"email"|"whatsapp"|"link","email"?}`. 200 `{"invite","link","installCode","installLink","message","mailed"}`; o canal e-mail envia pelo Resend |
| `POST /api/v1/admin/invites/action` | Corpo `{"id","action":"cancel"|"renew"|"install"}`. `renew` gera link e código novos; `install` gera só um código novo para convite já aceito e manda o e-mail de instalação (409 `not_accepted` se o convite não foi aceito) |
| `DELETE /api/v1/admin/invites?id=` | Exclui o registro de um convite pendente, cancelado ou vencido; o link e o código de instalação deixam de valer. 204; 404 `not_found`; 409 `already_accepted` para convite aceito |
| `DELETE /api/v1/admin/users?id=` | Remove a conta de um convidado e os dados dela; 409 para administrador |
| `GET /api/v1/invites/preview?c=` | Nome, e-mail e quem convidou, para a tela de convite do app; 404 `invalid_invite` |
| `POST /api/v1/install` | Sem sessão. Corpo `{"code","download"?}`. 200 `{"name","version","bytes"}`; com `download: true`, também `url`, um link assinado do Blob que vale 5 minutos, e conta o download no convite. 404 `invalid_code`; 429 `rate_limited` depois de 10 códigos errados do mesmo IP em 1 hora; 503 `ipa_unavailable` sem `.ipa` no Blob |

O link do convite vale 7 dias e uma conta. O código de instalação vale enquanto o convite não for cancelado e a conta criada por ele existir. `POST /api/v1/auth/signup` aceita `inviteToken`; sem ele, responde 403 `invite_required`.

## E-mail da semana

No sábado, quando o app fecha a semana e publica a próxima, ele pede o e-mail com o resultado. Toda regra e todo texto de análise vêm prontos do app; o servidor só valida, monta o HTML e o texto puro e envia pelo Resend.

| Rota | Resposta |
| --- | --- |
| `POST /api/v1/weekly-email` (também `/api/weekly-email`) | Exige sessão de usuário (`Authorization: Bearer <token da sessão>`); a chave antiga de sync responde 401. Corpo `{"version":1\|2,"weekStart","publishedAt","trigger":"long"\|"run"\|"time","closed","analysis","next","watch"}`, até 32 KB na versão 1 e 48 KB na versão 2. 200 `{"sent":true}` ou `{"sent":false,"reason":"already_sent"\|"disabled"\|"unverified"}`; 400 `invalid_json`, `invalid_version`, `invalid_week_start` (segunda ou domingo, conforme o primeiro dia da semana escolhido no app), `invalid_published_at` (ISO com fuso), `invalid_trigger`, `invalid_closed`, `invalid_analysis`, `invalid_next` (até 8 dias), `invalid_watch`; 413 `body_too_large`; 429 `rate_limited` com mais de 3 envios em 24 h; 502 `mail_failed`; 503 `mail_unavailable` sem `RESEND_API_KEY`/`MAIL_FROM` |

O destinatário é o e-mail do usuário da sessão, e só se estiver confirmado: sem confirmação, responde `unverified` sem gravar nada. O botão abre sempre `https://loop.aglv.dev/app/treinos`, que abre a aba Treinos no app; o campo `appUrl` do corpo é aceito e ignorado. `closed.label` e `next.label` não aceitam quebra de linha. A chamada ao Resend leva `Idempotency-Key: weekly-<userId>-<weekStart>`. A tabela `weekly_emails` guarda `(user_id, week_start)`, com `week_start` sempre na segunda da semana do plano (domingo vira a segunda seguinte), o mesmo valor da `Idempotency-Key`: o mesmo usuário recebe no máximo um e-mail por semana fechada, e o registro sai quando o Resend falha, para o app tentar de novo. Campo opcional ausente conta como `null`.

A versão 2 é o e-mail detalhado: "1 · A semana que fechou" com planejado × feito por dia e força, análise em seções, e "2 · A semana que começa" com os passos de cada corrida e os exercícios de cada sessão de força. O app manda os textos prontos; o servidor valida os limites, escapa e monta o HTML e o texto puro. Campos que mudam em relação à versão 1:

```json
{
  "version": 2,
  "closed": {
    "label": "…", "doneKm": 66.6, "plannedKm": 68, "percent": 98, "runs": 6, "plannedRuns": 6,
    "quality": { "done": 2, "planned": 2 }, "long": null, "bestScore": 95, "strength": 1,
    "days": [{ "day": "2026-11-23", "weekday": "Seg 23",
               "planned": { "title": "Rodagem 12 km", "detail": "4:50–5:04" },
               "done": { "title": "12,3 km · 5:08", "detail": "FC 155" },
               "score": 95, "status": "done" }],
    "strengthDays": [{ "day": "2026-11-23", "weekday": "Seg 23", "source": "MFIT", "title": "Superiores", "done": "49 min · FC 95" }],
    "strengthSummary": "1 de 5 sessões de força.",
    "weekScore": { "score": 84, "headline": "Boa semana, longão encurtado", "aboveExpected": false,
                   "execution": 92, "volume": 93, "strength": { "done": 0, "planned": 6 }, "sleepMinutes": 405,
                   "history": [55, 70, 96, 62, 84] }
  },
  "analysis": [{ "title": "O que foi bem", "text": "…" }],
  "next": {
    "label": "…", "totalKm": 70, "phase": "base", "reason": null,
    "runs": [{ "day": "2026-12-01", "weekday": "Ter 1", "title": "Limiar 11 km",
               "steps": [{ "text": "8 × 1 km · 4:00–4:06/km", "zone": "Z4 · 164–175" }] }],
    "restDays": "Domingo 6: folga.",
    "strength": [{ "day": "2026-11-30", "weekday": "Seg 30", "title": "Superiores", "source": "MFIT", "minutes": null,
                   "exercises": ["Supino reto 4 × 10"] }]
  },
  "watch": { "count": 11, "runs": 6, "strength": 5, "from": "2026-11-30", "to": "2026-12-05" }
}
```

| Campo | Regra |
| --- | --- |
| `closed.days` | até 8; `status` é `done`, `partial`, `missed`, `off`, `extra` ou `upcoming`. `partial` e `missed` saem em laranja; `upcoming` sem `done` mostra "a fazer" em cinza; `off` mostra "Folga"; nota abaixo de 85, ou em dia `partial`/`missed`, sai em âmbar; `planned`, `done` e `score` (0–100) podem ser `null`. `title` até 80, `detail` até 120 |
| `closed.strengthDays` | até 14; `source` é `MFIT` ou `Treinador`, `title` até 60, `done` até 80 ou `null` ("não feito" em laranja); `upcoming: true` opcional troca o "não feito" por "a fazer" em cinza |
| `closed.strengthSummary` | até 200 ou `null` |
| `closed.weekScore` | opcional ou `null`. Nota da semana calculada no app: `score` 0–100, `headline` até 80 sem quebra, `aboveExpected` booleano (a nota sai em azul com "acima do esperado"), `execution` 0–100, `volume` 0–999 (%), `strength` `{done, planned}` e `sleepMinutes` até 1440, cada um podendo ser `null`; `history` com até 5 notas (0–100) das últimas semanas. Vai num card no topo de "A semana que fechou", antes do placar |
| `analysis` | de 1 a 4 seções; `title` até 40, `text` até 1200 |
| `next.runs` | até 7; `title` até 80; `steps` até 16, `text` até 120, `zone` até 30 ou `null`. A cor do chip vem do `Z1`–`Z5` no início de `zone`; sem isso, chip neutro |
| `next.restDays` | até 200 ou `null` |
| `next.strength` | até 14 sessões; `title` até 60, `minutes` inteiro ou `null`, `exercises` até 15 de até 80 |
| `watch` | `runs` e `strength` obrigatórios, além dos campos da versão 1 |

Na versão 2, `next.days` é ignorado. Listas ausentes contam como vazias. Nenhum campo de linha única (`weekday`, títulos, passos, zonas, exercícios, resumos) aceita quebra de linha; só o `text` das seções da análise aceita. Os códigos de erro são os mesmos da versão 1. O assunto é o mesmo; o título usa o trecho antes do primeiro `·` de cada label: "Semana 2 de 14 fechada. Semana 3 de 14 no relógio." (ou "publicada." sem `watch`).

As duas versões usam o mesmo cabeçalho, sempre em tema claro: o logo vem de `/email-logo.png` na origem do `APP_URL` (sem o caminho `/app`) (`landing/email-logo.png`, 144 px, gerado do `AppIcon.png` com `sips -Z 144`), com `https://loop.aglv.dev` quando `APP_URL` não está definida.

Para desligar, o app sincroniza a preferência `weeklyEmail` (registro `kind: "preference"`, `format: "plain"`) com `false` ou `0`; o servidor responde `disabled` e não envia. Sem a preferência, ou sem `DATA_KEY` para ler, envia.

## E-mail de mudança no plano

A cada mudança no plano (automática ou do usuário), o app manda um evento e o servidor envia um e-mail com o motivo e o antes × depois de cada treino alterado. O app só chama com "E-mail a cada mudança no plano" ligado (Mais › Avisos); o servidor também respeita a preferência `planChangeEmail` (registro `kind: "preference"`, `format: "plain"`) com `false` ou `0`.

| Rota | Resposta |
| --- | --- |
| `POST /api/v1/plan-change-email` | Exige sessão de usuário. Corpo `{"eventId","occurredAt","kind","reason","planLabel","changes"}`, até 32 KB. 200 `{"sent":true}` ou `{"sent":false,"reason":"already_sent"\|"disabled"\|"unverified"}`; 400 `invalid_json`, `invalid_event_id` (UUID), `invalid_occurred_at` (ISO com fuso), `invalid_kind`, `invalid_reason`, `invalid_plan_label`, `invalid_changes`; 413 `body_too_large`; 429 `rate_limited` com mais de 12 envios em 24 h; 502 `mail_failed`; 503 `mail_unavailable` |

```json
{
  "eventId": "6f1c2b0a-8d4e-4c1a-9b2f-3e5d7a9c1b20",
  "occurredAt": "2026-12-01T07:12:00-03:00",
  "kind": "signals",
  "reason": "HRV baixo três dias seguidos",
  "planLabel": "semana 3 de 14",
  "changes": [
    { "day": "2026-12-05",
      "before": { "title": "Longão 20 km", "summary": "5 × 4 km em blocos", "km": 20, "pace": "4:28–4:42/km" },
      "after": { "title": "Longão 16 km", "summary": "contínuo", "km": 16, "pace": "4:50–5:04/km" } },
    { "day": "2026-12-03", "before": { "title": "VO2 9 km" }, "after": null }
  ]
}
```

| Campo | Regra |
| --- | --- |
| `kind` | `signals` (sinais/semana leve), `dayAdjust` (troca por prontidão, só em versões antigas do plano), `eve` (troca na véspera), `postponeLong` (adiar longão), `adjustPlan` (Ajustar plano), `manualEdit` (edição manual) ou `newPlan` (plano novo ou refeito) |
| `reason` | até 120, sem quebra de linha; vai no assunto "Plano atualizado: <reason>" |
| `planLabel` | até 60 ou `null` |
| `changes` | de 1 a 30, ordenadas por dia no e-mail; `day` é `YYYY-MM-DD`; `before` ou `after` `null` mostra "criado" ou "removido", os dois `null` é inválido. `title` até 80, `summary` até 160 ou `null`, `km` de 0 a 200 ou `null`, `pace` até 30 ou `null`, nenhum com quebra de linha |

O destinatário é o e-mail confirmado da sessão; sem confirmação, responde `unverified` sem gravar nada. A tabela `plan_change_emails` guarda `(user_id, event_id)`: cada evento gera no máximo um e-mail, e o registro sai quando o Resend falha. A chamada ao Resend leva `Idempotency-Key: plan-change-<userId>-<eventId>`. O botão abre sempre `loop://treinos`. O visual é o do e-mail da semana versão 2.

## Reserva de envio

iPhone e iPad podem enviar a semana. Antes de escrever na Garmin, o aparelho pega uma reserva aqui; o outro espera. A tabela `send_leases` guarda uma linha por `(user_id, name)`, com o aparelho dono (`holder`) e a validade.

| Rota | Resposta |
| --- | --- |
| `POST /api/v1/send-lease` | Exige sessão de usuário. Corpo `{"name":"garmin","holder","ttlSeconds"?,"renew"?}`, até 1 KB. 200 `{"granted":true,"takenOver","expiresAt"}` ou `{"granted":false,"takenOver":false,"expiresAt":null}` quando outro aparelho tem a reserva; 400 `invalid_json`, `invalid_name`, `invalid_holder` (UUID), `invalid_ttl` (inteiro positivo), `invalid_renew` (booleano); 401 `unauthorized`; 413 `body_too_large` |
| `DELETE /api/v1/send-lease?name=garmin&holder=` | Exige sessão de usuário. 200 `{"released":true}`, ou `false` se a reserva não existe ou é de outro aparelho; 400 `invalid_name`, `invalid_holder`; 401 `unauthorized` |

- O pedido é um único SQL. Concede quando não há reserva, quando ela venceu ou quando já é do mesmo `holder`.
- `ttlSeconds` vale 120 por padrão e fica entre 15 e 300: valor fora disso é ajustado para o limite.
- `takenOver: true` avisa que a reserva era de outro aparelho e venceu sem ser liberada, então o envio dele pode ter parado no meio. O valor continua `true` até alguém liberar.
- `renew: true` só estende uma reserva que ainda é do `holder`. Se outro aparelho a assumiu, mesmo que já tenha liberado, responde `granted: false`.

## Texto da análise do treino

O app manda os fatos do treino já calculados e o servidor pede o texto ao Gemini. As instruções ficam em `src/narrativePrompt.ts`; o app não envia prompt.

| Rota | Resposta |
| --- | --- |
| `POST /api/v1/narratives/generate` | Exige sessão de usuário; a chave antiga de sync responde 401. Corpo `{"kind":"workout","key":"…","facts":["…"],"blocks":[{"id","title","facts":["…"]}]}`, até 32 KB; `blocks` é obrigatório e vai vazio em rodagem e longão. `backfill: true` marca corrida antiga. 200 `{"summary","blocks":[{"id","text"}],"model"}`, com os blocos na ordem enviada; 400 `invalid_json`, `invalid_kind`, `invalid_key`, `invalid_facts`, `invalid_blocks`, `invalid_backfill`; 413 `body_too_large`; 409 `narrative_in_progress` ou `narrative_already_generated` para a mesma corrida; 429 `narrative_monthly_limit` ou `narrative_daily_limit` (todas as contas) ou `narrative_account_limit` (a conta), e `narrative_backfill_limit` para corrida antiga; 502 `narrative_failed` quando o Gemini falha, passa de 100 s ou responde fora do formato; 503 `narrative_unavailable` sem `GEMINI_API_KEY` |
| `GET /api/v1/narratives/spending` | Gasto do Gemini. Só administrador (403 `forbidden` para os outros). 200 `{"month","spentUsd","limitUsd","texts","textLimit","averageUsd","failed","estimated","history":[{"month","spentUsd","texts"}],"credit":{"totalUsd","remainingUsd","expiresOn"}}`; `credit` vem `null` sem as variáveis do crédito |

| Campo | Regra |
| --- | --- |
| `kind` | só `workout` |
| `key` | obrigatória, 64 caracteres hexadecimais minúsculos: o SHA-256 de um texto fixo do app com o id da atividade. Identifica a corrida na conta. O banco guarda só o SHA-256 dela com o id da conta, que não dá para ligar à atividade depois que a conta é apagada. Não vai ao Google |
| `facts` | de 1 a 80, cada um com até 240 caracteres e sem quebra de linha |
| `blocks` | até 20; `id` único de até 64, `title` até 80, `facts` de 1 a 20 com o mesmo limite de tamanho |
| `backfill` | opcional, booleano; ausente ou `false` = corrida nova |

O limite é de 40 gerações e US$ 3,20 por mês, o que vier primeiro, e de 3 por dia no total e 2 por dia em cada conta. O dia e o mês viram à meia-noite do Pacífico (4h ou 5h de Brasília). Toda chamada feita ao Google conta, mesmo quando falha. Pedido inválido ou sem chave não conta. Apagar a conta não devolve as gerações dela aos limites.

Dois aparelhos da conta podem pedir a mesma corrida. Dentro do mesmo lock dos limites, o servidor procura por conta e `key`:

| Situação | Resposta |
| --- | --- |
| geração pendente ou com sucesso, iniciada há menos de 10 minutos | 409 `narrative_in_progress` |
| já há 2 gerações, com sucesso ou não, em qualquer mês guardado | 409 `narrative_already_generated` |

A ordem das recusas é: `narrative_in_progress`, `narrative_already_generated` e depois os limites. Para corrida nova, `narrative_monthly_limit`, `narrative_daily_limit` e `narrative_account_limit`; para corrida antiga, sempre `narrative_backfill_limit`. Nenhuma recusa grava linha nem conta nos limites ou no gasto. A mesma `key` em outra conta não interfere. Uma geração que falhou libera a segunda na hora.

Corrida antiga (`backfill: true`) não passa pelos limites do dia nem conta para eles, mas conta no mês e no gasto. Ela só é aceita se sobrar cota para as corridas novas do resto do mês: `ceil(dias restantes, contando hoje, × 6/7)` textos. O dinheiro segue a mesma conta, com o custo médio dos textos do mês que deram certo e têm custo confirmado, ou o pior caso enquanto não houver nenhum. Por isso, sem média, a carga pode ser recusada no primeiro dia de um mês de 31 dias.

### Gasto

`narrative_generations` guarda por geração o dia, a hora de início, a conta, o SHA-256 da `key` com a conta, os tokens de entrada e de saída e o custo em microdólares (US$ 1 = 1.000.000), por 12 meses além do atual. Fatos e textos não são gravados. Os preços ficam em `src/narrativeConstants.ts`: US$ 1,50 por milhão de tokens de entrada e US$ 7,50 por milhão de saída, raciocínio incluído ([preços](https://aistudio.google.com/docs/pricing)). O desconto de cache implícito não é aplicado, então o valor pode ficar um pouco acima da fatura. Impostos não entram.

Antes da chamada, o servidor reserva o pior caso, US$ 0,116736: 36.864 tokens de entrada (32 KB de corpo mais 4 KB de instruções e schema, contando um token por byte) e 8.192 de saída. A checagem e a reserva rodam na mesma transação, com advisory lock. Quando a resposta chega, a reserva vira o custo real:

| Resultado | Custo gravado |
| --- | --- |
| Resposta com `usage`, inclusive `incomplete` ou fora do formato | o real |
| Timeout, queda de conexão ou resposta sem `usage` | o pior caso, como estimado |
| Erro HTTP 4xx ou 5xx do Google | zero, porque o Google [não cobra](https://aistudio.google.com/docs/billing) |
| Função interrompida ou falha ao gravar o custo | a reserva continua, como estimada |

Em `spending`, `texts` são todas as gerações do mês, com falhas e corridas antigas; `failed` e `estimated` são quantas delas falharam e quantas têm custo estimado; `averageUsd` é `spentUsd / texts`. `history` vem do mês mais recente para o mais antigo, sem os meses que não tiveram geração.

`credit.remainingUsd` é `GEMINI_CREDIT_USD` menos o custo das gerações com dia igual ou posterior a `GEMINI_CREDIT_DATE`, nunca abaixo de 0. `expiresOn` é a data da compra mais 1 ano (29/02 vence em 28/02). A retenção de 12 meses além do atual cobre toda a validade. Variável em formato inválido vira `null` e loga `narrative_credit_invalid`. O valor é uma estimativa para a tela: não muda o teto de US$ 3,20 nem bloqueia pedido. Numa compra nova, troque as duas variáveis; a conta considera uma compra só.

A chamada usa a Interactions API com o modelo `gemini-helium`, raciocínio `medium`, saída em JSON com schema, `store: false` e nenhuma ferramenta. Vão só os fatos e os títulos dos blocos, sem nome, e-mail, id da conta, `key` nem `id` de bloco. Fatos e resposta não vão para o log nem para o banco; o log de falha leva só um código. O projeto do Google precisa estar com faturamento ativo: nesse plano, os termos dizem que o conteúdo enviado não é usado para melhorar produtos. No gratuito, o uso é permitido e revisores humanos podem ler o conteúdo.

Com raciocínio `medium`, a resposta ainda pode levar dezenas de segundos. A função usa a duração padrão da Vercel com Fluid compute, 300 s, então o limite de 100 s da chamada cabe sem `maxDuration`. O cliente precisa de um timeout maior que 100 s.

## MCP

O endpoint `/mcp` serve o Claude Desktop e o Claude Code com o token gerado em Ajustes › Claude. As ferramentas de força são `contexto_forca`, `validar_treinos` e `salvar_treinos`. Só para contas administradoras, `avaliacoes_imagens` lista as avaliações "Não corresponde" das imagens dos exercícios e `resolver_avaliacao` registra a resolução, com a nota do que mudou.

## Aviso do catálogo da Garmin

Um Vercel Cron chama `/api/cron/garmin-catalog` no dia 1 de cada mês, às 9h de Brasília. Ele compara a lista de exercícios da Garmin com o retrato em `server/src/garminCatalogSnapshot.ts` e, se algo mudou, manda e-mail para `ADMIN_EMAILS` com os exercícios novos, removidos e renomeados. Para atualizar:

```bash
python3 scripts/garmin-catalog.py   # baixa a lista, regenera o catálogo do app e o retrato, e mostra o que mudou
cd Packages/LoopKit && WRITE_FIXTURES=1 swift test --filter StrengthCatalogFixtureTests
```

Revise a classificação dos novos (correções em `scripts/garmin-catalog-overrides.json`), faça o commit e o deploy. Depois do deploy, o aviso para.

## Landing

O build da Vercel roda as migrations e copia `server/landing/` para `public/`. A landing é HTML e CSS estáticos; `link.html` atende os links de e-mail (`/convite`, `/confirmar`, `/redefinir-senha`) com o botão "Abrir no app".

O hero, a seção do relógio e "Em todo lugar" usam fotos de produto do Forerunner 970 com a tela do app aplicada, a cinza no tema escuro e a marfim no claro: `970-cinza.webp` e `970-marfim.webp` com o mostrador, `treino-cinza.webp` e `treino-marfim.webp` com o treino de força agendado. Como são imagens da Garmin, ficam fora do repositório, em `~/.config/loop/landing/`. `npm run deploy` roda `scripts/landing-fotos.sh`, que copia as fotos para `server/landing/relogio/` (ignorada pelo git) antes do `vercel deploy --prod`. Sem a pasta, o hero e a seção do relógio mostram o desenho do relógio, e "Em todo lugar" fica sem o relógio. A foto da seção "Quem fez" segue o mesmo caminho: `autor.webp` na mesma pasta vai para `server/landing/autor.webp`, também ignorada pelo git. Sem ela, a seção mostra as iniciais.
