# loop

App de corrida para iPhone e iPad (SwiftUI + SwiftData), com a lógica no pacote `Packages/LoopKit`, um servidor na Vercel (`server/`) e um mostrador Connect IQ (`Watchface/`). O `README.md` explica o produto, o fluxo de dados e como rodar cada parte. O nome do app é loop, sempre em minúsculas, e é também o nome do target, do scheme, do módulo e do produto do Xcode, com bundle id `dev.aglv.loop`. O esquema de URL é `loop://`. Este arquivo guarda só o que um agente precisa para trabalhar aqui sem redescobrir o projeto.

Cada pasta tem o seu `CLAUDE.md` com as regras locais: `App/`, `Packages/LoopKit/`, `server/`, `Watchface/`, `ForcaApp/` e `EtapasField/`.

## Mapa

| Pasta | O que é | Comando de teste |
| --- | --- | --- |
| `App/`, `Widgets/`, `Shared/` | App, widgets e tipos que os dois dividem | `xcodebuild test` (ver `App/CLAUDE.md`) |
| `Packages/LoopKit/` | Garmin, FIT, sync, SwiftData e todos os cálculos | `swift test --package-path Packages/LoopKit --filter <Suite>` |
| `server/` | API (Node 22, Neon), MCP e landing estática | `npm --prefix server test` |
| `Watchface/` | Mostrador Monkey C do Forerunner 965 | `Watchface/build-local.sh` |
| `ForcaApp/` | App Monkey C de força ao vivo (965 e Venu 3) | `ForcaApp/test-local.sh` |
| `EtapasField/` | Campo de dados Monkey C "Etapas" na corrida do 965 | `EtapasField/test-local.sh` |
| `scripts/` | Simulador, release, reinstalação automática, catálogo de força | `python3 scripts/test_*.py` |
| `docs/regras/` | Regras de análise e de prescrição, fonte da verdade | — |
| `docs/superpowers/` | Specs e planos antigos, só referência | — |

O `.xcodeproj` é gerado pelo XcodeGen e não entra no git. Depois de criar, mover ou apagar arquivo Swift, rodar `xcodegen generate`.

## Verificação rápida

Rode só a parte que a mudança tocou, filtrada. A suíte inteira do app leva minutos e compila tudo do zero numa pasta de DerivedData nova.

- Lógica (`Packages/LoopKit`): `swift test --package-path Packages/LoopKit --filter TrainerEngineTests`. É o caminho mais rápido, roda no Mac, sem simulador.
- App: `-only-testing:AppTests/<Suite>` no `xcodebuild` (ver `App/CLAUDE.md`).
- Servidor: `npm --prefix server test -- test/<arquivo>.test.ts` e `npm --prefix server run typecheck`.
- Use sempre `-derivedDataPath DerivedData` no `xcodebuild`. Cada pasta nova (`DerivedData-xyz`) refaz o build inteiro e ocupa perto de 1 GB.

## Regras do projeto

- **Regras de negócio em `docs/regras/`.** Análise (prontidão, nota do treino, texto gerado, força) fica em `analise.md`; prescrição do treinador em `prescricao.md`. Mudança de regra atualiza o arquivo no mesmo commit.
- **Motor de treino com o modelo mais forte.** Mudar ou revisar o motor (`TrainerEngine*`, geração e progressão de força, regras de `prescricao.md`) é sempre com o modelo mais forte disponível, hoje o Fable (`model: fable` no subagente ou `/model` na sessão). Sem acesso a ele, avise e espere a decisão em vez de usar um menor.
- **Cantos concêntricos.** Raio interno = raio externo − padding. Tokens e regra em `docs/design/cantos.md`; leia antes de mexer em layout.
- **Cores pela proporção áurea.** Cor de estado segue a sequência de 137,5° a partir do accent. Regra, exceções e onde cada hex se repete em `docs/design/cores.md`.
- **Mock antes de código.** Funcionalidade nova e mudança de layout (app, landing, mostrador) passam por um mock aprovado antes da implementação. Mostre atual × proposta só no trecho que mudou e espere a aprovação do layout antes de propor commit.
- **README e landing acompanham o código.** Mudança no que o `README.md` descreve (estrutura, integração, script, variável de ambiente, fluxo de dados) vai no mesmo commit. O README fica curto: tela vai em `docs/telas.md`, dado em `docs/dados.md`, instalação em `docs/instalacao.md` e aviso, notificação ou e-mail em `docs/avisos.md`. Mudança no que o app faz para quem usa ajusta `server/landing/index.html`.
- **Sem versão web.** Só app e landing. Não implementar paridade de regra no servidor.
- **Repositório público.** Nunca commitar dado pessoal, `.FIT`, resposta de API, foto, token, UDID de aparelho ou logo de terceiros. Foto do mostrador, token do relógio, logos e as fotos do relógio da landing ficam em `~/.config/loop/` e entram só no build ou no deploy.

## Git e sessões paralelas

Várias sessões trabalham neste repositório ao mesmo tempo, e o checkout principal pode trocar de branch sem aviso.

- Para mudança que vai virar commit, use um worktree próprio em `.claude/worktrees/<nome>` a partir da `main`. Antes de `git add` e `git commit`, confira `git branch --show-current` e `git status`.
- Não apague `~/Code/pessoal/loop-autoinstall`: o LaunchAgent da reinstalação automática roda de lá.
- Não apague nem reaproveite uma pasta `DerivedData*` que outra sessão esteja usando (`ps -axo command | grep xcodebuild`).
- Hooks de outras ferramentas às vezes criam `App/**/.omc/`. O XcodeGen inclui essas pastas como recurso e o build para aparelho falha com "Multiple commands produce". Apague antes de compilar.
- Em script que roda `rm -rf`, `rsync --delete` ou cópia para caminho vindo de variável, use `${X:?}` e confira que o diretório existe. Em 19/11 um container de simulador vazio virou `/`.

## Release

Semver pelos commits desde a última tag `v*` (`feat` → minor, `fix`/`perf` → patch). Depois de merge na `main` com `feat`, `fix` ou `perf`:

1. `git fetch` e trazer `origin/main` para a `main` local. Outra sessão pode ter lançado uma versão.
2. `scripts/release.sh --dry-run`, mostrar a versão e, com aprovação, `scripts/release.sh`. O script atualiza `project.yml`, a linha "Versão atual" do README e `server/landing/versao.json`.
3. Commit `chore(release): vX.Y.Z`, tag `vX.Y.Z`, push com `--tags`, sempre com aprovação.
4. Só depois do push: `npm --prefix server run deploy`, que copia as fotos do relógio para a landing, publica o `versao.json` e roda as migrations.
5. Compilar e instalar nos aparelhos. A reinstalação automática só age quando o perfil está perto de vencer, então a versão nova não chega sozinha.

Commit `feat` ou `fix` que muda o app leva no corpo o texto do aviso de versão, para quem usa: `Novidade:` (título curto), `Detalhe:` (uma ou duas frases do que muda e por quê) e `Onde:` (caminho do deep link sem `loop://`, como `treinos` ou `treinador/forca`). Sem essas linhas, o aviso mostra o assunto do commit.

Escopos de commit em uso: `treinador`, `treinos`, `forca`, `hoje`, `analise`, `sync`, `provas`, `ajustes`, `relogio`, `mostrador`, `landing`, `mcp`, `servidor`, `app`, `ui`, `release`.

## Aparelhos

Instalação é só por cabo ou mesma rede (conta Apple gratuita, perfil vence 7 dias depois de criado).

- Build para aparelho: `xcodebuild -project loop.xcodeproj -scheme loop -configuration Release -destination generic/platform=iOS -derivedDataPath DerivedData -allowProvisioningUpdates build`. Release porque o Debug roda sem otimização do compilador e deixa o app várias vezes mais lento. Apague `DerivedData/Build/Products/Release-iphoneos` antes e confira `BUILD SUCCEEDED`. Sem isso, o `devicectl` instala um build antigo sem avisar.
- Depois de instalar: `xcrun devicectl device process launch --no-activate --device <UDID> dev.aglv.loop`, para o app disparar o aviso de versão instalada. Confira o resultado: essa abertura também agenda o sync em segundo plano, que o iOS descarta na atualização. Se falhar (aparelho bloqueado), avise que o aviso da manhã só volta quando o app for aberto.
- Não instale nos aparelhos entre 22h e 7h. Uma instalação de madrugada que não consegue abrir o app deixa a manhã sem o aviso de prontidão; deixe para depois das 7h.
- Erro 4016 no `devicectl` significa aparelho bloqueado ou fora da rede. Avise qual ficou de fora.
- Antes de apagar perfis de provisionamento, confira se a Apple ID está no Xcode (`defaults read com.apple.dt.Xcode DVTDeveloperAccountManagerAppleIDLists`). Sem conta, o build para com "No Accounts".
- Para ver a mensagem de um crash no aparelho, rode `devicectl device process launch --terminate-existing --console` em background e peça para reproduzir. O `.ips` não traz o texto do `fatalError`.
