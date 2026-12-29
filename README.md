<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/logo-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/assets/logo-light.svg">
    <img alt="loop — Treina. Analisa. Ajusta." src="docs/assets/logo-dark.svg" width="480">
  </picture>
</p>

<p align="center">
  <a href="https://github.com/adrianogl/loop/tags"><img alt="Versão" src="https://img.shields.io/github/v/tag/adrianogl/loop?sort=semver&label=vers%C3%A3o&color=c8f05a&labelColor=07080a"></a>
  <img alt="iOS e iPadOS 26+" src="https://img.shields.io/badge/iOS%20%7C%20iPadOS-26%2B-000000?logo=apple&logoColor=white">
  <img alt="Swift 6.2" src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white">
  <img alt="SwiftUI" src="https://img.shields.io/badge/SwiftUI-SwiftData-0D96F6?logo=swift&logoColor=white">
  <img alt="Foundation Models" src="https://img.shields.io/badge/IA-Foundation%20Models%20no%20aparelho-6E56CF">
  <a href="https://github.com/adrianogl/loop/commits/main"><img alt="Último commit" src="https://img.shields.io/github/last-commit/adrianogl/loop?label=%C3%BAltimo%20commit"></a>
</p>

<p align="center">
  <img alt="Garmin Connect" src="https://img.shields.io/badge/Garmin-Connect-007CC3?logo=garmin&logoColor=white">
  <img alt="Apple Watch" src="https://img.shields.io/badge/Apple%20Watch-WorkoutKit-000000?logo=apple&logoColor=white">
  <img alt="Connect IQ" src="https://img.shields.io/badge/Connect%20IQ-Forerunner%20965-007CC3?logo=garmin&logoColor=white">
  <img alt="Strava" src="https://img.shields.io/badge/Strava-integra%C3%A7%C3%A3o-FC4C02?logo=strava&logoColor=white">
  <img alt="MFIT" src="https://img.shields.io/badge/MFIT-for%C3%A7a-1F8A70">
  <img alt="MCP" src="https://img.shields.io/badge/MCP-Claude-D97757?logo=anthropic&logoColor=white">
</p>

<p align="center">
  <img alt="Node 22" src="https://img.shields.io/badge/Node-22-5FA04E?logo=nodedotjs&logoColor=white">
  <img alt="Vercel" src="https://img.shields.io/badge/Vercel-Functions%20%2B%20Cron-000000?logo=vercel&logoColor=white">
  <img alt="Neon Postgres" src="https://img.shields.io/badge/Postgres-Neon-00E599?logo=postgresql&logoColor=white">
  <img alt="Sem telemetria" src="https://img.shields.io/badge/telemetria-nenhuma-2EA043">
  <img alt="Fora da App Store" src="https://img.shields.io/badge/distribui%C3%A7%C3%A3o-fora%20da%20App%20Store-8F959C">
</p>

<p align="center">
  <img alt="Hoje no iPad, com o menu lateral, no iPhone e o mostrador no Garmin, com números de exemplo" src="docs/assets/cover.png" width="100%">
</p>

O loop é um app nativo de iPhone e iPad para corrida. Lê sono, HRV e treinos do Garmin ou do Apple Watch e calcula, no aparelho, a prontidão do dia, a análise de cada treino, a previsão de prova e um plano com corrida e força.

Este README é para quem vai rodar ou mexer no código. Para conhecer o app como corredor, veja a landing em [loop.aglv.dev](https://loop.aglv.dev).

Versão atual: `1.165.0` (ver [Versão](#versão)).

**Ir para:** [Arquitetura](#arquitetura) · [Rodar o app](#rodar-o-app) · [Testes](#testes) · [Servidor](#servidor) · [Relógio](#relógio) · [Versão](#versão) · [Privacidade](#privacidade)

## Arquitetura

```mermaid
flowchart LR
  garmin[Garmin Connect] --> app
  saude[Apple Saúde] --> app
  mfit[MFIT] --> app
  subgraph aparelho[iPhone e iPad]
    app[App SwiftUI] <--> kit[LoopKit: sync, cálculos e SwiftData]
    kit --> fm[Foundation Models: texto e conversa]
    kit -. chave da pessoa .-> gemini[Gemini: texto e conversa]
  end
  app -->|treinos da semana| garmin
  app -->|WorkoutKit| watch[Apple Watch]
  app <-->|conta e registros cifrados| server[Servidor na Vercel + Neon]
  server <--> strava[Strava]
  claude[Claude, por MCP] --> server
  server -->|prontidão e treino do dia| relogio[Mostrador e campo Etapas]
  app <-->|Bluetooth| forca[App de força no relógio]
```

- **O cálculo é no aparelho.** Os dados do Garmin e do Apple Saúde vão direto para o app, e a lógica toda fica no `LoopKit`, que roda e é testado no Mac, sem simulador.
- **O servidor não calcula treino.** Guarda a conta, as sessões das integrações e os registros que sincronizam entre aparelhos, cifrados com `DATA_KEY`.
- **O texto parte de números prontos.** Quem escreve e conversa parte do que o `LoopKit` já calculou: o Gemini, com a chave de cada pessoa, o Foundation Models, no aparelho, ou, sem os dois, templates com os mesmos números.
- **As regras são documentadas.** Fórmulas e limites ficam em [`docs/regras/`](docs/regras/), e mudança de regra atualiza o arquivo no mesmo commit.

O caminho de cada dado está em [`docs/dados.md`](docs/dados.md), e o comportamento de cada tela, em [`docs/telas.md`](docs/telas.md).

## Estrutura do repositório

| Pasta | O que tem |
| --- | --- |
| `App/` | App SwiftUI (iPhone e iPad): telas, modelos de tela, conta, ajustes e integrações |
| `Widgets/`, `Shared/` | Widgets da tela inicial e da tela bloqueada, e os tipos que eles dividem com o app |
| `Packages/LoopKit/` | Pacote Swift com a lógica, testável sem o app (módulos abaixo) |
| `Watchface/` | Mostrador Connect IQ para o Forerunner 965 ([README](Watchface/README.md)) |
| `ForcaApp/` | App Connect IQ de força ao vivo para o Forerunner 965 e o Venu 3 ([README](ForcaApp/README.md)) |
| `EtapasField/` | Campo de dados Connect IQ "Etapas" para a corrida do Forerunner 965 ([README](EtapasField/README.md)) |
| `server/` | API na Vercel (Node 22 + Neon Postgres) e a landing em `server/landing/` ([README](server/README.md)) |
| `docs/regras/` | Regras de análise ([`analise.md`](docs/regras/analise.md)) e de prescrição ([`prescricao.md`](docs/regras/prescricao.md)) |
| `docs/` | [Telas](docs/telas.md), [dados](docs/dados.md), [instalação](docs/instalacao.md), [avisos](docs/avisos.md) e [design](docs/design/) |
| `docs/superpowers/` | Specs e planos de design das primeiras versões |
| `scripts/` | `dev-run.sh` (simulador), `release.sh` (versão e `versao.json`), `auto_install.py` (reinstalação automática), `gerar-ipa.sh` (`.ipa` sem assinatura para sideload), `garmin-catalog.py` (catálogo de força a partir da lista da Garmin) e `exercise-media.py` (imagens e passos dos exercícios de força em `App/Strength/Media`) |
| `project.yml` | Projeto do Xcode, gerado pelo XcodeGen. O `.xcodeproj` não fica no git |
| `CLAUDE.md` | Comandos, convenções e cuidados para agentes, na raiz e em `App/`, `Packages/LoopKit/`, `server/`, `Watchface/`, `ForcaApp/` e `EtapasField/` |

| Módulo do `LoopKit` | Papel |
| --- | --- |
| `GarminAPI`, `FITReader`, `HealthImport` | Leitura do Garmin Connect, dos arquivos `.FIT` e do Apple Saúde |
| `Sync`, `Storage` | Sync incremental e persistência em SwiftData |
| `LoopCore`, `Metrics`, `WorkoutAnalysis` | Prontidão, carga, zonas, nota do treino, previsões |
| `Insights`, `Narrative`, `Reports` | Leituras em texto, relatório da semana e avisos |
| `MFIT` | Treinos de força do MFIT Personal |
| `RemoteSync` | Cliente da API do servidor: conta, registros, Garmin e relógio |
| `loopctl` | CLI que roda o sync e reprocessa um `store.sqlite` fora do app |

## Requisitos

- iPhone ou iPad com iOS/iPadOS 26 ou mais novo. O iPhone funciona na horizontal.
- Mac com Xcode e SDK do iOS 26 ou mais novo, e [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).
- Uma conta Apple. A conta gratuita (Personal Team) basta.
- Relógio Garmin com conta no Garmin Connect, ou Apple Watch.
- Para o servidor, Node 22. Para o mostrador, o app de força e o campo Etapas, Java 17 e o Connect IQ SDK. O app de força no iPhone usa o Garmin Connect instalado para escolher o relógio.

## Rodar o app

```bash
git clone https://github.com/adrianogl/loop.git
cd loop
xcodegen generate
open loop.xcodeproj
```

No Xcode, em Signing & Capabilities dos targets `loop` e `TrainingWidgets`, escolha o seu time (com a conta gratuita aparece como "Personal Team"). Se o bundle id `dev.aglv.loop` já estiver em uso por outra conta, troque o prefixo em `project.yml` e gere o projeto de novo.

Conecte o iPhone ou o iPad por cabo, escolha o aparelho como destino e rode. Na primeira vez, o iOS pede para confiar no desenvolvedor em Ajustes › Geral › VPN e Gerenciamento de Dispositivos e para ligar o Modo de Desenvolvedor.

O cadastro é por convite, então um servidor seu precisa do seu e-mail em `ADMIN_EMAILS`. O primeiro uso, as integrações (Strava, MFIT, Claude), a renovação do perfil a cada 7 dias da conta gratuita e a instalação por sideload estão em [`docs/instalacao.md`](docs/instalacao.md).

### Simulador

`scripts/dev-run.sh` gera o projeto, cria um simulador, compila, instala e abre o app. O script copia um banco de `garmin-data/snapshot/` (pasta fora do git) para o simulador; sem ele, use `--snapshot <pasta>` com um `store.sqlite` seu. Se existir `~/.config/garmin/connect-personal-api-key`, a chave vai para o app pela variável `LOOP_API_KEY`.

```bash
scripts/dev-run.sh               # compila e abre no simulador
scripts/dev-run.sh --test        # roda os testes do app
scripts/dev-run.sh --reset-data  # copia o snapshot de novo
```

## Testes

```bash
scripts/dev-run.sh --test                       # app, com snapshots das telas
swift test --package-path Packages/LoopKit  # LoopKit
npm --prefix server ci
npm --prefix server test                        # servidor, contra PGlite, sem rede
npm --prefix server run typecheck
python3 scripts/test_garmin_catalog.py           # script do catálogo de força
python3 scripts/test_exercise_media.py           # script das imagens dos exercícios
python3 scripts/test_release_version_file.py     # versao.json da release
python3 scripts/test_auto_install.py             # datas da reinstalação automática
ForcaApp/test-local.sh                          # app de força no relógio, com o simulador do Connect IQ aberto
EtapasField/test-local.sh                       # campo Etapas no relógio, com o simulador do Connect IQ aberto
```

## Servidor

Vercel Functions (Node 22) com Postgres no Neon. Variáveis de ambiente, rotas e o protocolo de sync estão em [`server/README.md`](server/README.md). Para subir o seu:

```bash
cd server
npm ci
DATABASE_URL=... npm run migrate
npm run deploy
```

O mínimo é `DATABASE_URL`, `DATA_KEY` e `ADMIN_EMAILS`. Os e-mails de convite e senha pedem `RESEND_API_KEY`, `MAIL_FROM` e `APP_URL`; o Strava pede `STRAVA_CLIENT_ID` e `STRAVA_CLIENT_SECRET`; o aviso mensal do catálogo pede `CRON_SECRET`. Depois, aponte `remoteSyncBaseURL` em `App/AppConstants.swift` para o seu domínio.

A landing em `server/landing/` é HTML e CSS estáticos, publicada no mesmo deploy. As fotos do relógio, o cron do catálogo da Garmin e a atualização da lista de exercícios também estão no README do servidor.

## Relógio

| Projeto Connect IQ | Aparelho | O que faz |
| --- | --- | --- |
| [`Watchface/`](Watchface/README.md) | Forerunner 965 | Mostrador com prontidão, VO2max, km da semana e agenda. A coluna do meio e o rodapé são escolhidos no app |
| [`ForcaApp/`](ForcaApp/README.md) | Forerunner 965 e Venu 3 | Treino de força do dia série a série, com descanso, ajuste, fila e pausa. Cada série vai ao iPhone |
| [`EtapasField/`](EtapasField/README.md) | Forerunner 965 | Campo de dados da corrida nativa com o treino inteiro por bloco. Só lê; treino, GPS e gravação continuam nativos |

O mostrador e o campo Etapas leem `GET /api/v1/watch/readiness` com o token do relógio. Cada README explica como compilar, instalar e testar.

## Versão

O app segue semver, a partir da `v1.0.0`. A versão sobe pelos commits desde a última tag `v*`: `feat` sobe o minor, `fix` e `perf` sobem o patch, `!` no tipo ou `BREAKING CHANGE` no corpo sobem o major. `chore`, `docs`, `refactor` e `test` não geram versão.

```bash
scripts/release.sh --dry-run   # mostra a próxima versão e os commits
scripts/release.sh             # grava a versão no project.yml, no README e em server/landing/versao.json
```

Depois: commit `chore(release): vX.Y.Z`, tag `vX.Y.Z`, push com `--tags` e `npm --prefix server run deploy` (o deploy publica o `versao.json`). O badge de versão lê a última tag do GitHub.

A capa (`docs/assets/cover.png`, 2560 × 1640) é o topo da landing em tema escuro, com 1440 px de largura. Quando o desenho do topo mudar, gere a capa de novo.

O aviso de versão nova, as notificações e os e-mails estão em [`docs/avisos.md`](docs/avisos.md).

## Privacidade

- Dados de saúde e treinos da Garmin vão do Garmin Connect direto para o aparelho. Dados do Apple Saúde não saem do aparelho.
- Nada vai ao Google sem você cadastrar a sua chave do Gemini, que fica no Keychain dos seus aparelhos e, cifrada, na sua conta do loop. Com ela, vão números de treino e prova, médias da semana e o que você escreve nas conversas; não vão nome, local, data, sono e HRV de um dia nem dado do Apple Saúde ou do Strava. Detalhes em [`docs/dados.md`](docs/dados.md).
- Os mapas de semáforos e de cruzamentos pedem ao OpenStreetMap só o retângulo de uns 5 km onde houve parada ou passa o percurso desenhado, nunca o trajeto.
- No desenho de um percurso, a Apple recebe os dois pontos de cada trecho que segue as ruas.
- O relevo de um percurso sem altitude vem da AWS em blocos de uns 10 km. O pedido leva só o número do bloco, nunca o trajeto.
- O servidor guarda só o que sincroniza entre aparelhos, os tokens das integrações e a nota que o mostrador lê (prontidão, veredito, treino do dia, prova e agenda), tudo cifrado com `DATA_KEY`. Da nota do relógio, só o dia fica em claro. Quem administra o servidor tem essa chave.
- A senha da Garmin não é guardada, só a sessão, cifrada. Em Você dá para desconectar o Garmin, o MFIT e o Strava (o app pede confirmação antes), revogar o token do Claude e apagar a conta com tudo o que ela tinha no servidor.
- Sem telemetria e sem analytics. O log de requisições guarda método, rota, status e o começo do id da conta por 7 dias, sem payload nem IP.
- Nenhum dado pessoal, chave, `.FIT`, foto ou resposta de API faz parte deste repositório. A foto do mostrador fica fora do git.

## Aviso

Projeto pessoal, fora da App Store, sem vínculo com Garmin, Apple, Strava ou MFIT. Os nomes aparecem só como referência à origem dos dados.
