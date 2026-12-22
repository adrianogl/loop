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
  <img alt="Hoje no iPad e no iPhone e o mostrador no Garmin, com números de exemplo" src="docs/assets/cover.png" width="100%">
</p>

O loop é um app nativo de iPhone e iPad para corrida. Lê sono, HRV e treinos do Garmin ou do Apple Watch e calcula no aparelho a prontidão do dia, a análise de cada treino, a evolução, a previsão de prova e um plano com corrida e força. O que o app faz para quem usa está na landing, em [loop.aglv.dev](https://loop.aglv.dev). Este README é para quem vai rodar ou mexer no código.

Versão atual: `1.135.1` (ver [Versão](#versão)).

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

## Como os dados andam

- **Garmin:** o login com a conta Garmin passa pelo servidor (SSO mobile da Garmin, com código por e-mail quando a conta pede). O servidor guarda a sessão cifrada e não guarda a senha. O app pega a sessão em `GET /api/v1/garmin/session` e busca os dados direto no Garmin Connect.
- **Apple Watch:** o app lê o Apple Saúde (treinos, rotas, FC, HRV, sono e FC de repouso) e manda os treinos do plano para o relógio pelo WorkoutKit. Nada do Apple Saúde vai para o servidor.
- **Strava:** o servidor guarda o token e, a pedido do app, lista as corridas do Strava (Run, TrailRun e VirtualRun) que não vieram de um aparelho Garmin (`GET /api/v1/strava/runs`) e busca as séries da corrida aprovada (`GET /api/v1/strava/run-streams`). No cadastro da prova, "Importar percurso do Strava" recebe o link de uma rota (do site, `strava://` ou o curto `strava.app.link`, que o servidor segue até achar o id) e o servidor devolve o GPX da rota (`GET /api/v1/strava/route-gpx`), que entra como o GPX importado. Rota privada de outra pessoa não abre com a conexão atual (`strava_route_unavailable`). A corrida é montada no aparelho e entra como uma do Garmin, com carga, análise e nota. Se a mesma corrida chegar depois pelo Garmin, a do Strava sai.
- **No aparelho:** dados diários, atividades e tudo o que é calculado ficam em SwiftData. Os `.FIT` são baixados, processados e descartados.
- **No servidor:** conta e sessões, convites, a sessão da Garmin, o token do Strava, a nota que o mostrador lê, os tokens do MCP e os registros que sincronizam entre aparelhos (provas, metas, decisões, plano do treinador, treinos já enviados ao Garmin, leituras, preferências e conversas). Os registros chegam em JSON e o servidor cifra com `DATA_KEY` (AES-256-GCM) antes de gravar.
- **Catálogo de força:** o treinador, a troca de exercício e os treinos do Claude usam o catálogo oficial de exercícios da Garmin (cerca de 1.350 exercícios, com nome em pt-BR e id `CATEGORIA/EXERCICIO`), embutido no app. O `scripts/garmin-catalog.py` gera o catálogo e deriva equipamento, padrão de movimento e região de dor. Os treinos do MFIT seguem com os exercícios do professor.
- **Imagens e passos dos exercícios:** a tela do exercício mostra um carrossel com as fotos do free-exercise-db (do próprio exercício e do equivalente), as imagens da wger e, por último, um desenho animado do padrão de movimento (16 padrões). 462 dos 1.358 exercícios do catálogo têm fotos revisadas, e os passos de execução estão em português.
- **Avaliação das imagens:** em cada imagem, "Corresponde" ou "Não corresponde" grava a avaliação no aparelho na hora e sincroniza. Ao recusar, dá para escolher outra foto do free-exercise-db, buscar na wger, usar o desenho ou descrever o que está diferente. O `scripts/exercise-media.py` monta o `exercise-media.json` e a pasta `Images/` em `App/Strength/Media`. Licenças e autores: [`CREDITS.md`](App/Strength/Media/CREDITS.md) (free-exercise-db em Unlicense, wger em CC-BY-SA).
- **Plano de força:** o plano de força tem objetivo (Performance na corrida, Força, Prevenção, Mobilidade para corrida ou Manutenção), equipamento disponível em casa, dias, validade (até a prova, de 1 a 24 semanas ou até uma data), início e quem monta (Treinador ou Claude). Os treinos aparecem só entre o início e o fim, e o MFIT segue em paralelo: no dia com os dois, a semana mostra os cards "MFIT" e "Plano". No fim, o iPhone avisa "Plano de <objetivo> terminou" e a tela Força oferece montar o próximo ou repetir o mesmo. Mobilidade é um foco próprio, sem carga. As regras estão em [`docs/regras/prescricao.md`](docs/regras/prescricao.md).
- **MFIT no relógio:** com "Enviar os treinos do MFIT" ligado no detalhe do envio (Você › Relógio), os treinos do professor da semana publicada vão para o calendário do Garmin, com o exercício do catálogo da Garmin quando o nome casa e o nome do professor quando não casa. O envio automático leva junto.
- **Excluir treino:** no detalhe do treino, o menu "…" tem "Excluir treino". O treino sai do app e das contas, e o id vai para uma lista de excluídos que sincroniza entre os aparelhos e que o sync do Garmin pula. Atividade gravada pelo app de força (`loop`) é apagada também no Garmin Connect e pede confirmação antes, porque não dá para desfazer; as outras continuam lá e saem com uma faixa de 6 segundos para desfazer. A exclusão só acontece quando a faixa fecha.
- **Menu lateral no iPhone:** arrastar da borda esquerda, na tela inicial de cada aba, abre o mesmo painel do iPad por cima, com as seções, os cartões da semana e da prova-alvo e o perfil; as abas de baixo somem enquanto ele está aberto. Tocar fora ou arrastar para a esquerda fecha.
- **Aba Plano:** um controle no topo alterna Semana e Mês, com o menu ⋯ no topo do iPhone ou na mesma linha no iPad (editar plano, dias, longão, zonas, semanas leves, objetivo, plano de força, percursos, envio ao relógio, horário de publicação no Garmin, semana leve, histórico, análise do ciclo, ciclos anteriores, novo plano, encerrar o ciclo e apagar o plano). Plano de força e Percursos aparecem também sem plano de corrida. A Semana abre com o cartão da meta (o objetivo e o limiar que ele pede, com link para a tela do Objetivo), a semana atual como título e o bloco da carga da semana, de 1 a 10, com os km feitos contra o planejado e um traço na média das últimas 8 semanas. Depois vem o quadro em sete linhas: dia da semana e do mês, treino com a força na mesma linha e a carga numa barra com o valor ao lado ("carga 7/10"; prevista e feita depois da corrida), km com o tempo (previsto antes, real depois) e o estado (✓, ! não feito, = pulado, hoje). Embaixo do quadro vêm o próximo treino com as etapas e o que vem depois, "Ajustar plano" e as raias de Semanas do ciclo (a barra de fases, a semana atual e as que passaram, com o placar) e de O que mudou no plano. O app mostra uma semana por vez: a próxima aparece no fechamento da atual, depois da última corrida ou no horário de publicação, e o quadro passa para ela, com um cartão que abre a semana fechada. O treinador continua calculando o ciclo inteiro; os treinos que ainda não saíram não aparecem no Hoje, na conversa, no Ajustar plano, no histórico de mudanças nem no e-mail de mudança. Sem plano do treinador, a aba abre em Mês. O dia abre numa tela só com o seletor Planejado | Feito, já na aba do que foi tocado: Planejado é o dia do plano e Feito é a análise do treino, com troca entre as corridas quando o dia tem mais de uma. O Planejado abre com a carga, a distância, os minutos e os km da parte principal, uma linha por etapa e o botão "Mudar este treino". O Feito abre com o resultado no título, a nota ao lado da carga feita × prevista e os números da corrida; depois vêm a análise, os blocos com a faixa do alvo, o esforço, o percurso com as paradas e o motivo de cada uma, e o histórico. No iPad deitado, a semana fica à esquerda e o treino à direita em duas colunas. No fim da Semana, "Ajustar plano" é a porta única para mudar o plano: em cima, a faixa da semana para escolher o dia; no meio, as ações em três grupos, cada uma com uma frase do que faz (Mudar dias: Adiar treino, Trocar dia, Adiar longão e Reorganizar semana; Ajustar a carga: Estou com dor, Pouco tempo e Semana mais leve; Mudar o plano: Mudar paces e Mudar prova ou meta); no fim, o campo "Outra coisa?" com dois botões: Perguntar abre a conversa com o treinador, com o texto escrito ou vazia, e Pedir mudança, ativo só com texto, monta a proposta. No iPad os três grupos ficam lado a lado e a folha tem a altura do conteúdo. Pedido, semana leve e troca de dias detectada no texto mostram a proposta com o antes × depois de cada dia, e o plano só muda em Aplicar. Trocar dia e Pouco tempo abrem a edição do dia escolhido, Mudar paces e Mudar prova ou meta abrem o formulário do plano. A aba Planejado do dia tem "Mudar este treino", que abre a mesma tela com o dia já escolhido. "Adiar longão" leva à proposta de fazer o longão no domingo só naquela semana, também no domingo, quando o sábado passou sem corrida; na Semana, o domingo mostra o longão "adiado" com "Voltar para sábado". Um treino da semana que passou sem corrida, ou um que ainda vem, pode ser adiado: ele vai para um dia de folga ou de rodagem opcional até domingo, o dia de origem mostra "Adiado para <dia>" e o novo dia leva a etiqueta "adiado" com "Desfazer". Longão, limiar ou VO2 feito em outro dia da mesma semana aparece no dia planejado com o dia em que foi feito ("feito dom ✓" e "Feito no domingo · 18,3 km"), e o dia em que foi feito diz "O longão de sábado foi feito aqui", com a rodagem dele marcada como "trocado". A configuração do treinador fica no menu ⋯ do Plano: Plano de força (objetivo, validade, dias do treinador e do MFIT e quem monta, Treinador ou Claude) e Percursos abrem a página deles, e os ajustes de corrida abrem cada um a sua folha. Os links antigos `loop://mais/forca`, `loop://mais/percursos` e `loop://mais/historico` abrem essas páginas pela aba Plano, e `loop://mais/corrida` abre a própria aba Plano. O Mês abre com o nome e os km do mês e o calendário dos treinos feitos: um ícone azul marca corrida, um halter roxo marca força, e cada linha termina com os km da semana dentro do mês. Tocar num dia lista os treinos dele, com km, pace, FC e nota; tocar no total seleciona a semana, e segurar um dia e arrastar seleciona um período, com km, corridas, tempo e pace médio. O treino planejado e ainda não feito aparece com o mesmo ícone em tom mais fraco, só até o fim da semana que já saiu, e o toque no dia mostra o que está previsto; os totais somam só o que foi corrido. Sem plano do treinador, os planejados vêm do Garmin, do MFIT e do plano de força.
- **Hoje:** abre com o treino do dia e o veredito, depois a prontidão com HRV, sono, carga e Body Battery em quatro colunas, a recuperação, o treino em barras com pace e zona por bloco, a semana dia a dia, o último treino e as metas com quanto falta. No iPad, em duas colunas.
- **Análise detalhada:** compara o treino com até 8 parecidos dos últimos 90 dias: título com o resultado, pace, FC e distância com a diferença, gráfico por data, km a km em barras, o que o histórico mostra e um texto do treinador só sobre o treino.
- **Você:** a quinta aba é o perfil. O ícone da aba é a foto em círculo (ou as iniciais do nome da conta), com o ponto de atenção quando uma conexão precisa de você. A página abre com a foto ao lado do nome; tocar nela (ou no botão de câmera) abre galeria, câmera e remover. Embaixo vêm o ano corrente (km, corridas e horas de corrida; séries, treinos e horas de força), Conexões, Ajustes e Conta. As séries vêm do Garmin, uma busca por treino, e ficam guardadas em `strength-set-counts.json` na pasta da conta; enquanto faltar algum treino, a página não mostra o total. A foto é recortada no quadrado central, reduzida para 512 × 512 em JPEG e salva na conta (`PUT /api/v1/account/photo`), cifrada com `DATA_KEY`; o app guarda uma cópia para mostrar sem rede e baixa a da conta ao entrar. No iPad, as abas Hoje, Plano, Evolução e Provas ficam no topo, com o botão da barra e o nome do app à esquerda e o sino e a foto (que abre o Você) à direita. O botão (ou ⌃⌘S) abre a barra lateral: um painel de vidro próprio, solto da borda (`SidebarPanel`), com o ícone e o nome do app, a prontidão ao lado de Hoje, três cartões (a semana em barras por dia, a prova-alvo com os dias que faltam e a previsão, e as outras metas com quanto falta) e o perfil no rodapé. Com a tela larga (1000 pt ou mais) o painel empurra o conteúdo; mais estreita, ele fica por cima e fecha ao tocar fora ou escolher uma seção. As páginas de ajustes limitam o conteúdo a 680 pt de largura. No iPhone, a barra de título do Hoje mostra o nome do app no lugar de "Hoje".
- **Aba Evolução:** abre com a resposta (melhor, estável ou pior que no início do período) e segue em gráficos. O período do topo (Plano, 6M, 1 ano, 2 anos ou Tudo) vale para a página inteira; com plano ativo ela abre em Plano, sem plano em 6M. A previsão tem um botão por distância, com a da prova-alvo primeiro e as outras em ordem crescente, a linha até hoje, o alvo tracejado e o recorde em dourado. Depois vêm Atividades (calendário de corrida e força, que no Plano vai até o dia da prova), Indicadores (pace de limiar, pace na Z2, VO2max e fitness, com a linha do período e toque para o detalhe), o volume por Semana ou Mês contra a média, Tempo por zona (o período contra o período anterior de mesmo tamanho), Força e Conquistas. O título das três últimas abre a página de cada uma. No iPad a página tem duas colunas. A lista de Provas é uma linha do tempo com a meta e a previsão de cada prova, as metas sem prova e as concluídas recolhidas. A Próxima prova tem duas partes, Preparo (o que falta em "Estou pronto?" e os km por semana até a prova) e No dia (ritmo em três trechos, tabela km a km, água e gel e o envio ao Garmin). O seletor abre em Preparo e, na semana da prova, em No dia; no iPad deitado as duas aparecem lado a lado. A Prova concluída abre com o tempo, a régua da véspera × resultado × meta e as parciais em tinta (acima da média em claro, abaixo em cinza).
- **Observações e carga sugerida:** cada exercício guarda observações permanentes, de qualquer origem (treinador, Claude ou MFIT), e elas entram no contexto de força do Claude. As observações das séries do MFIT aparecem só para leitura. Nos treinos do Treinador e do Claude, o exercício com carga que você nunca fez recebe uma carga sugerida pelo histórico do mesmo padrão de movimento ou da mesma categoria da Garmin, e o app mostra a conta. Treino do MFIT mantém a carga do professor, a não ser no app de força no relógio: depois de um treino com todas as séries fechadas, o próximo começa com a carga que subiu, se ela passar a do professor. A regra está em [`docs/regras/prescricao.md`](docs/regras/prescricao.md).
- **Força ao vivo:** o app `loop` no relógio roda o treino de força do dia, que o iPhone manda depois de cada sync (o de hoje e o de amanhã). Cada série vai ao iPhone pelo Bluetooth (Connect IQ Mobile SDK), em 1 a 3 s, e aparece na tela ao vivo (Plano › Força e um card na aba Hoje) e num Live Activity com ilha dinâmica. Quando o treino começa e o app não está na tela, o iPhone mostra uma notificação; o Live Activity aparece quando o app abre, porque o iOS só deixa criar com o app na tela. Ao salvar, o iPhone envia as séries para a atividade no Garmin Connect, que só recebe o envio se ainda não tiver nenhuma série, e grava a carga real no histórico. Cada série vai com o exercício do catálogo da Garmin; nos treinos do MFIT, o nome do professor é casado com o catálogo (`StrengthCatalogMatch`) e, sem casamento seguro, vai só a categoria. Nada disso passa pelo servidor.
- **Gel no longão:** treino com 75 min ou mais previstos mostra quantos géis levar e em que km, no card do treino de hoje e na seção Gel do dia planejado: um a cada 40 min, puxado para a pausa parada anterior no treino em blocos, sem gel nos últimos 15 min. O treino enviado ao relógio não muda. Regras em `docs/regras/prescricao.md`.
- **Sequência, nota da semana, conquistas e desafio:** premiam seguir o plano, nunca km extra nem dias seguidos. O Hoje mostra, no título de Esta semana, o placar do desafio da fase, que abre uma página com o motivo da escolha e as marcas da semana. A tela Semana tem a nota da semana (execução 40%, volume 25%, força 20%, sono 15%) no oval de pista, com as últimas 5 semanas e ↗ quando acima do esperado, e a nota vai no e-mail da semana. Evolução › Conquistas mostra os selos do bloco, com data e o treino que gerou cada um, e o próximo selo com o progresso. Abaixo deles, a seção Desafios mostra o desafio da semana e o placar (feitos, não feitos e seguidos) e abre a página Desafios, com as semanas anteriores e os três tipos de desafio. No dia em que um selo é ganho, o rodapé do mostrador comemora com SELO NOVO, o nome do selo e a sequência, e volta ao normal no dia seguinte. Histórico de semanas, selos ganhos, desafios cumpridos, o registro do desafio de cada semana, a análise de cada corrida do plano e o teto da Z2 de cada semana ficam na conta e seguem entre os aparelhos pelo sync de preferências, para uma semana fechada não mudar depois que a corrida sai da janela de análise de 28 dias. Regras em `docs/regras/analise.md`.
- **Semáforos e cruzamentos:** para não contar parada de semáforo como pausa do longão, o app baixa do OpenStreetMap (API Overpass) os semáforos e as faixas de pedestre de cada bloco de 0,05° (uns 5 km) onde houve parada nos últimos 28 dias. A consulta leva só o retângulo do bloco, não o trajeto nem o horário, e vai do aparelho direto para o Overpass, sem passar pelo servidor. O resultado fica no cache do aparelho (`crossing-map.json`) por 90 dias, só para os blocos com parada nos últimos 28 dias; bloco que falhou é tentado de novo no dia seguinte. Antes de fechar a semana, o app espera essa busca por até 20 s.
- **Previsões e recordes:** distâncias fixas (1 km, 3 km, 5 km, 10 km, meia e maratona), recorde casado pela distância em metros e cada previsão comparada ao recorde da mesma distância. Em 5 km, 10 km, meia e maratona, o card e o detalhe comparam com a previsão da Garmin (Race Predictor), que o app busca em `/metrics-service/metrics/racepredictions/daily` a cada sync e guarda dia a dia.
- **Texto e conversa:** Foundation Models da Apple, no aparelho, a partir de números já calculados. Sem o modelo, o app usa templates com os mesmos números.

As fórmulas e os limites estão em `docs/regras/`. Mudança de regra atualiza esses arquivos no mesmo commit.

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

### Primeiro uso

1. **Conta.** O app abre no login. O cadastro é só por convite e tem dois passos (nome e e-mail, depois a senha): o link do e-mail abre `loop://convite?c=…` no aparelho com o app instalado. Os e-mails em `ADMIN_EMAILS` do servidor criam conta sem convite e veem Você › Conta › Convites.
2. **Relógio.** Escolha Garmin ou Apple Watch. Dá para trocar depois em Você › Relógio.
   - Garmin: e-mail e senha da Garmin e, se pedir, o código que chega por e-mail.
   - Apple Watch: autorize a leitura do Apple Saúde e a escrita de treinos agendados.
3. **Primeira carga.** O app baixa o histórico disponível e já fica usável com o que chegou. A carga completa leva alguns minutos.

### Integrações opcionais

| Onde | O que faz |
| --- | --- |
| Você › Strava | Escreve o resumo do treino na descrição da atividade e importa, com aprovação, as corridas do Strava sem par no Garmin dos últimos 12 meses (Corridas sem o relógio); avisa quando aparece uma nova |
| Você › MFIT | Lê o programa de força que o professor montou no MFIT Personal. Com "Enviar os treinos do MFIT" ligado, manda ao Garmin os treinos da semana publicada. "Usar os treinos do MFIT" pausa esses treinos sem desconectar a conta, com data de volta opcional |
| Você › Claude | Gera um token para o Claude Desktop ou o Claude Code montarem treinos de força pelo MCP em `https://loop.aglv.dev/mcp`. O app mostra o comando pronto; os treinos só entram depois que você revisa e aplica. Para administradores, o MCP também expõe `avaliacoes_imagens` e `resolver_avaliacao`, que listam e resolvem as avaliações de imagem dos exercícios |
| Você › Relógio › Token do mostrador | Token do mostrador Garmin; a agenda no relógio fica na própria página Relógio |
| Plano › ⋯ › Percursos | Lista curta de percursos frequentes, vindos dos cursos do Garmin Connect ou de um treino feito, com vínculo por tipo de treino ou dia da semana e troca pontual no Dia. O treino vinculado vai ao relógio com o pace de cada trecho ajustado à altimetria (subida, plano, descida) e a FC da zona como segundo alvo, e o Feito compara cada trecho com o alvo ajustado. "Salvar como percurso", no Feito, detecta as voltas e cria o curso no Garmin (`POST /course-service/course`); se o Garmin recusar, o percurso fica só no app e a tela exporta o GPX para importar no Garmin Connect. Prova fica de fora: lá vale o Pace Pro |
| Você › Semana | Primeiro dia da semana, segunda (padrão) ou domingo. Vale para o plano, o placar, os gráficos, a publicação no Garmin, o e-mail da semana e o km da semana no mostrador, e segue para os outros aparelhos da conta. O plano do treinador não muda: as semanas dele continuam de segunda a domingo e cada treino fica no mesmo dia. Ao trocar, o app grava o mesmo dia na conta Garmin (`/userprofile-service/userprofile/settings`); fora disso só lê. Se a conta começa em outro dia ou a gravação falhou, a página e Você › Avisos mostram o aviso com o botão para usar o dia escolhido e o caminho manual no Garmin Connect |
| Você › Relógio | Escolhe Garmin ou Apple Watch e manda os treinos do treinador e, se ligado, os do MFIT para o relógio: só força, só corrida ou os dois. Os blocos de corrida levam o alvo de pace e a faixa de FC da zona; os strides do VO2 vão sem FC, com volta andando de 100 m. O app só mexe nos treinos que ele mesmo criou. A seção Mostrador escolhe a coluna do meio (VO2 máx, Prova ou Treino), o rodapé (Agenda, Treino ou Prova) e liga ou desliga a próxima semana no fim de semana, os segundos e o clima com a bateria |
| Plano › ⋯ | Plano de corrida, os dias do plano (corrida, longão e folga) com "Mudar dias", que vale da próxima semana em diante, e "Publicação no Garmin", o horário a partir do qual a semana é publicada (padrão 20:00) |

### Conta gratuita: reinstalar a cada 7 dias

Com a conta gratuita, o perfil de instalação vence 7 dias depois de **criado** e o app para de abrir. O Xcode reaproveita o perfil guardado em `~/Library/Developer/Xcode/UserData/Provisioning Profiles` enquanto ele vale, então compilar de novo não renova a validade. Para renovar, a Apple ID precisa estar em Xcode › Settings › Accounts: tire os perfis do app dessa pasta e compile com `-allowProvisioningUpdates`. Os dados ficam, porque o bundle id é o mesmo.

O app lê a validade do próprio perfil (`embedded.mobileprovision`). No dia anterior ao vencimento e no último dia, o Hoje mostra um aviso vermelho e o app notifica às 8h.

#### Reinstalação automática no Mac

`scripts/auto_install.py` compila a `main` num worktree próprio, gera um perfil novo e instala nos aparelhos que estão no 5º dia da validade. `scripts/setup-auto-install.sh` agenda o script no launchd às 12h e às 21h. A configuração fica fora do repositório, em `~/.config/loop/auto-install.json`:

```json
{
  "repo": "/caminho/do/loop",
  "worktree": "/caminho/do/loop-autoinstall",
  "team": "SEU_TEAM_ID",
  "imessage": "+55...",
  "devices": [{"id": "UDID", "name": "iPhone"}]
}
```

```bash
scripts/setup-auto-install.sh                                  # agenda no launchd
python3 scripts/auto_install.py --dry-run                      # mostra o que faria agora
python3 scripts/auto_install.py --force                        # reinstala em todos os aparelhos agora
python3 scripts/auto_install.py --init-expiry 2026-11-26T16:21:07Z   # grava a validade atual dos aparelhos
python3 scripts/auto_install.py --test-notify                  # notificação e iMessage de teste
```

Os aparelhos precisam estar desbloqueados na mesma rede do Mac, ou ligados por cabo. Se a instalação ainda falhar às 12h do 6º dia, o Mac mostra uma notificação e manda um iMessage para o número da configuração. O log fica em `~/.config/loop/auto-install.log`.

Depois de cada instalação, o script abre o app em segundo plano (`xcrun devicectl device process launch --no-activate --device <UDID> dev.aglv.loop`), sem trazer para a tela. Faça o mesmo ao instalar à mão: é isso que faz o aparelho avisar na hora.

### Instalar em iPhone de outra pessoa (sideload)

Sem conta paga de desenvolvedor, a outra pessoa instala o `.ipa` pelo Sideloadly, assinando com a Apple ID dela. O download é só por convite: o e-mail do convite traz um código de instalação, e a página pede esse código antes de liberar o arquivo. A validade é a mesma: 7 dias, e o aviso de vencimento do app funciona igual. O passo a passo para quem instala está em [loop.aglv.dev/instalar](https://loop.aglv.dev/instalar).

```bash
scripts/gerar-ipa.sh                 # compila Release sem assinatura e grava ~/.config/loop/ipa/loop.ipa
npm --prefix server run deploy       # envia o .ipa ao Vercel Blob privado (ipa/loop-X.Y.Z.ipa) e publica
```

O `.ipa` não entra no git nem na pasta pública. O deploy lê o token do Blob de `~/.config/loop/blob-token` e pula o envio se a versão já estiver lá. Gere de novo a cada release, antes do deploy.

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

### Aviso do catálogo da Garmin

Um Vercel Cron chama `/api/cron/garmin-catalog` no dia 1 de cada mês, às 9h de Brasília. Ele compara a lista de exercícios da Garmin com o retrato em `server/src/garminCatalogSnapshot.ts` e, se algo mudou, manda e-mail para `ADMIN_EMAILS` com os exercícios novos, removidos e renomeados. Para atualizar:

```bash
python3 scripts/garmin-catalog.py   # baixa a lista, regenera o catálogo do app e o retrato, e mostra o que mudou
cd Packages/LoopKit && WRITE_FIXTURES=1 swift test --filter StrengthCatalogFixtureTests
```

Revise a classificação dos novos (correções em `scripts/garmin-catalog-overrides.json`), faça o commit e o deploy. Depois do deploy, o aviso para.

O build da Vercel roda as migrations e copia `server/landing/` para `public/`. A landing é HTML e CSS estáticos; `link.html` atende os links de e-mail (`/convite`, `/confirmar`, `/redefinir-senha`) com o botão "Abrir no app".

O hero, a seção do relógio e "Em todo lugar" usam fotos de produto do Forerunner 970 com a tela do app aplicada, a cinza no tema escuro e a marfim no claro: `970-cinza.webp` e `970-marfim.webp` com o mostrador, `treino-cinza.webp` e `treino-marfim.webp` com o treino de força agendado. Como são imagens da Garmin, ficam fora do repositório, em `~/.config/loop/landing/`. `npm run deploy` roda `scripts/landing-fotos.sh`, que copia as fotos para `server/landing/relogio/` (ignorada pelo git) antes do `vercel deploy --prod`. Sem a pasta, o hero e a seção do relógio mostram o desenho do relógio, e "Em todo lugar" fica sem o relógio. A foto da seção "Quem fez" segue o mesmo caminho: `autor.webp` na mesma pasta vai para `server/landing/autor.webp`, também ignorada pelo git. Sem ela, a seção mostra as iniciais.

## Mostrador do relógio

Connect IQ para o Forerunner 965: prontidão, VO2max, km da semana e o próximo compromisso da agenda. A coluna do meio e o rodapé seguem Você › Relógio › Mostrador, enviados no campo `layout` da face; sem o campo, fica VO2max e agenda. O km planejado da semana vem do app (`weekPlannedKm`). O km feito vem da complication da Garmin; só quando a conta Garmin começa a semana em outro dia que o de Você › Semana (ou o app não sabe), o app manda `weekDoneKm`, contado a partir do dia escolhido, e o mostrador usa esse valor. Quando há corrida hoje no calendário do Garmin, o mostrador também leva o `run`, o plano do dia que o campo Etapas lê. No dia em que a gamificação dá um selo, a face leva o `badge` (título, dia e sequência) e o rodapé mostra a comemoração no lugar da escolha de Você › Relógio › Mostrador. Compilar, instalar e trocar a foto de fundo: [`Watchface/README.md`](Watchface/README.md).

## App de força no relógio

Connect IQ para o Forerunner 965 e o Venu 3: o treino de força do dia série a série, com descanso, ajuste, fila e pausa, mandando cada série ao iPhone. Compilar, instalar e parear com o iPhone: [`ForcaApp/README.md`](ForcaApp/README.md).

## Campo de dados no relógio

Campo Connect IQ para a corrida nativa do Forerunner 965. Mostra o treino inteiro por bloco, até quatro por vez: o anterior com o pace médio, o atual em destaque com uma barra (na série, um segmento por tiro, verde no ritmo e âmbar fora) e os dois seguintes com distância e alvo. O cabeçalho traz o tipo e "x de y km", e o rodapé "Faltam z km". O treino, o curso, o GPS, os alertas e a gravação continuam nativos; o campo só lê.

O plano vem pela face do mostrador: o app manda o `run` do dia junto com a prontidão. Ao abrir a corrida, o campo baixa `GET /api/v1/watch/readiness` com o token do relógio, o mesmo do mostrador, e guarda o `run` no relógio. Sem rede, usa o que já está guardado. Compilar, instalar e rodar os testes: [`EtapasField/README.md`](EtapasField/README.md).

## Versão

O app segue semver, a partir da `v1.0.0`. A versão sobe pelos commits desde a última tag `v*`: `feat` sobe o minor, `fix` e `perf` sobem o patch, `!` no tipo ou `BREAKING CHANGE` no corpo sobem o major. `chore`, `docs`, `refactor` e `test` não geram versão.

```bash
scripts/release.sh --dry-run   # mostra a próxima versão e os commits
scripts/release.sh             # grava a versão no project.yml, no README e em server/landing/versao.json
```

Depois: commit `chore(release): vX.Y.Z`, tag `vX.Y.Z`, push com `--tags` e `npm --prefix server run deploy` (o deploy publica o `versao.json`). O badge de versão lê a última tag do GitHub.

A capa (`docs/assets/cover.png`, 2560 × 1640) é o topo da landing em tema escuro, com 1440 px de largura. Quando o desenho do topo mudar, gere a capa de novo.

### Aviso de versão nova

O app lê `versao.json` do servidor ao abrir (no máximo a cada 6 horas) e no refresh em background. O arquivo guarda a última versão, a última versão que mudou o app (`versao_app`), até 3 notas tiradas dos commits `feat` e `fix` que mexeram em `App/`, `Packages/`, `Widgets/` ou `Shared/`, as mesmas entradas como `novidades` e o `historico` com notas, novidades e data das últimas 10 versões que mudaram o app. Cada novidade tem `titulo`, `detalhe` e `onde`, lidos das linhas `Novidade:`, `Detalhe:` e `Onde:` no corpo do commit; sem elas, o título é o assunto do commit. `onde` é o caminho do deep link sem o `loop://` (`treinos`, `treinador/forca`) e vira o botão que abre a tela. O app antigo continua lendo `notas`. Quem pulou versões vê as notas de todas elas, da mais nova para a mais antiga, até 3. Quando a versão instalada é anterior a `versao_app`, o sino mostra o item "Versão X" em "Pede uma decisão", com os títulos das novidades, a seção Versão de Você › Sobre mostra a versão disponível e o app agenda uma notificação diária às 8h, que abre Você › Sobre e é cancelada quando a versão nova é instalada. Release só de servidor, landing ou docs não gera aviso. O release corrige os nomes próprios das notas (MFIT, Garmin Connect…) e põe a primeira letra maiúscula. Você › Sobre mostra a versão e o build na seção Versão, as novidades das últimas 3 versões até a instalada (ou a disponível) com o link de cada tela e, no rodapé, o commit e o horário do build.

### Aviso de troca para o loop

O app antigo (`dev.aglv.training`) avisa quem ainda usa ele que o app passou a se chamar loop. O aviso só liga quando o `versao.json` traz o campo `loop` com `disponivel: true` e o link de instalação:

```json
"loop": {"disponivel": true, "instalar": "https://loop.aglv.dev/instalar"}
```

Sem o campo, com `disponivel: false` ou sem `instalar`, nada muda. O `scripts/release.sh` mantém o campo como estiver ao reescrever o arquivo; para ligar, edite o `versao.json` e faça o deploy. Com o campo ligado:

- o Hoje mostra no topo um card com os passos da troca, "Baixar o loop", que abre o link, e "Agora não", que esconde o card por 3 dias;
- Você ganha uma linha fixa "Baixar o loop" no topo, sem opção de dispensar;
- sai uma notificação só, às 8h do dia seguinte ao primeiro dia em que o app viu o campo ligado, e tocar nela abre o Hoje. Ela segue o tipo "App novo" em Você › Avisos, ligado por padrão;
- o aviso de versão nova some (card, notificação diária e versão disponível em Você › Sobre), porque o app antigo não recebe mais versões.

### Aviso de versão instalada

Ao abrir, inclusive em segundo plano logo depois da instalação, o app compara a versão com a última que rodou no aparelho. Versão nova gera a notificação "loop X: <título>" com o detalhe, quando a versão tem uma novidade só, ou "loop X instalado" com os títulos; tocar abre a tela da primeira novidade ou, sem tela, Você › Sobre. As notas vêm do `versao.json` embutido no build, então aparecem mesmo que o app ainda não tenha baixado o arquivo do servidor. Mesma versão com perfil de validade mais longa gera "Instalação renovada". Na mesma passada, o app cancela o aviso de versão disponível e recalcula os avisos de validade, que antes continuavam chegando depois da instalação. Se o app só perceber a troca quando for aberto na tela, o sino mostra o item "Novo na X" em "Para saber", até o fim do dia ou até ser tocado.

### Notificações

Toda notificação abre a tela da ação relacionada:

| Notificação | Abre |
| --- | --- |
| Prontidão da manhã | Hoje › Prontidão |
| Treino terminado | o treino |
| Ajuste do treinador por sinais | Plano › Mudanças do plano |
| Véspera e manhã de prova | Provas |
| Versão disponível, validade da instalação, instalação renovada | Hoje |
| Versão instalada | Você › Sobre |
| Garmin ou Strava desconectado | Você (o avatar da aba ganha um ponto amarelo) |
| Treinos de força do Claude | Plano › Força |
| Treino de força começou no relógio | Plano › Força |
| Corrida no Strava sem o relógio | Plano |
| Plano de força terminou | Plano › Força |
| Treino de hoje ou amanhã mudou | Plano › Mudanças do plano |
| Relógio sem o treino de amanhã | Você › Relógio; a ação "Enviar ao Garmin" abre o app e envia |
| A noite não chegou | Hoje › Prontidão |
| Treino novo no MFIT | Plano › Força |
| Semana no relógio | Plano |
| Selo novo do bloco | Evolução |

E-mails da conta (confirmação, troca de senha e convites) sempre saem.

Cada notificação da tabela tem um toggle em Você › Avisos, em três grupos (Treino do dia, Plano, Conta e app), todos ligados por padrão. Desligar cancela o que já estava agendado, e o notifier confere a preferência antes de agendar (`NotificationPreferences`). As preferências ficam na conta e seguem entre os aparelhos pelo sync de preferências.

Você › Avisos também guarda os horários: "Prontidão, não antes de" (o mínimo do aviso da manhã) e "Avisos da véspera" (padrão 20:00), que vale para o treino que não chegou ao relógio. "Silêncio noturno" vem ligado, das 22:00 às 06:00: aviso agendado ou imediato que cair na faixa sai no fim dela (`NotificationPreferences.delivery`, aplicado no `UserNotificationScheduler`). Treino finalizado, força ao vivo, prova e avisos da véspera não esperam. Os avisos que já esperavam até 7h (Garmin e Strava desconectados, treinos do Claude, MFIT, mudança no plano) continuam com essa regra própria.

### E-mail a cada mudança no plano

Com "E-mail a cada mudança no plano" ligado (Você › Avisos, padrão ligado), cada evento que muda treinos do plano gera um e-mail com o antes e depois de cada dia alterado e o motivo (`POST /api/v1/plan-change-email`): sinais do corpo, troca na véspera da perna pesada, longão adiado, Ajustar plano, edição manual e plano novo. Só o iPhone manda, como o envio ao Garmin; mudança feita no iPad chega pelo sync e o iPhone manda ao recebê-la. O e-mail sai só quando algum treino de hoje em diante muda de tipo, distância, blocos ou pace: reconstrução interna (nomes, regras novas de prescrição, semanas preenchidas) e o fechamento normal da semana, que já vai no e-mail da semana, não mandam nada. Os eventos ficam numa fila no aparelho com id próprio e são reenviados com o mesmo id em falha de rede, 429 ou 5xx e enquanto o e-mail da conta não está confirmado; o servidor responde `already_sent` para o mesmo id. A fila guarda até 20 eventos dos últimos 7 dias.

O sino na linha da logo, em todas as abas, mostra o número de avisos não lidos e abre a lista de avisos. A lista é por aparelho e guarda os últimos 30 dias, em dois grupos: "Pede uma decisão" (versão nova, conta desconectada, treinos do Claude e sugestão do treinador não lidos) e "Para saber" (o resto), com "Marcar como lidos". Tocar num item abre a mesma tela da notificação. Enquanto não lidos, os avisos que abrem Mudanças do plano (ajuste por sinais, treino que mudou e "Plano atualizado" para mudança depois de amanhã, que entra só na lista, sem push) aparecem como card, com o status do envio ao Garmin e o botão Enviar quando há treino esperando. Entram todas as notificações acima, menos instalação renovada. Versão disponível e versão instalada entram como itens do próprio app, que somem ao tocar ou ao marcar como lidos. Garmin ou Strava desconectado sai da lista quando a conta reconecta, os treinos do Claude saem quando o lote é aplicado ou descartado, e a corrida do Strava sai ao importar ou ignorar. Aviso agendado só aparece na lista depois da hora marcada.

A prontidão da manhã sai quando o app encontra HRV e sono da noite numa sincronização em segundo plano. Há dois gatilhos: o sono novo no Apple Health, que o Garmin Connect grava ao sincronizar o relógio e acorda o app na hora, e o refresh em background a partir das 4h, que tenta a cada 15 minutos até as 11h e fica a critério do iOS. Nos dois casos, entre 4h e 11h, o app primeiro busca só os dados diários de ontem e de hoje (`SyncEngine.runMorning`) e manda o aviso, e só depois faz o sync completo, para caber no tempo que o iOS dá em segundo plano. Com o app aberto na tela, o sono do Health não dispara sync.

O aviso de treino terminado sai no iPhone em duas etapas. Quando o Apple Health acorda o app com uma corrida nova, antes de qualquer sync, sai "Corrida registrada" com distância, tempo e pace do treino no Saúde (só o tempo, se o Saúde não tiver distância), uma vez por corrida, abrindo a lista de treinos. Quando a corrida aparece no sync com o Garmin e a nota fica pronta, o aviso com a nota usa o mesmo identificador e substitui o primeiro na Central de Notificações e na caixa de avisos do app, abrindo a corrida; sem a primeira etapa, ele usa o id da atividade. Se a nota não sair, a primeira etapa fica. O Apple Health só acorda o app: treino, FC, distância ou caloria nova que o Garmin Connect grava no Health dispara um sync leve em segundo plano, e o refresh em background faz o mesmo como reserva. O sync leve busca só as 10 atividades mais recentes e o FIT das corridas novas; o aviso sai assim que a nota fica pronta (a nota espera o clima da corrida), e só depois o app atualiza previsões da Garmin, resumo do dia, servidor, mostrador, zonas e Strava. Com o app aberto, o aviso usa o sync normal da abertura e do pull, e um sync completo pedido durante o sync leve roda logo depois dele. Sem corrida pendente, o app consulta o Garmin no máximo uma vez a cada 10 min; dado que chega antes disso agenda a próxima consulta para o fim dos 10 min. Corrida nova no Health nunca espera, qualquer que seja o dado que acordou o app, e uma corrida que entrou no Health e ainda não apareceu no Garmin conta como pendente por até 30 min. Entra no aviso a corrida que terminou nas últimas 6 horas, depois de o aviso ser ligado, e cada atividade avisa uma vez só. Se a nota ainda não saiu, a corrida fica pendente: o app sincroniza de novo a cada 5 s enquanto o iOS dá tempo em segundo plano, até 6 vezes, e o refresh em background pedido para 2 min depois fica como reserva. Enquanto houver corrida pendente ou esperada, qualquer reagendamento do refresh mantém essa reserva. A corrida sai da fila sem aviso quando o FIT falhou demais ou foi processado sem nota, ou 6 horas depois do fim.

Garmin desconectado sai só quando a sincronização em segundo plano recebe chave recusada, uma vez até a conexão voltar. Strava desconectado sai quando a sessão expira. Treinos do Claude saem uma vez por lote recebido. As três esperam até 7h quando chegam entre 22h e 7h.

O refresh em background também roda o envio automático ao Garmin, depois do ajuste do plano, e busca o programa do MFIT. Com o envio automático ligado, o treino que o plano mudou chega ao relógio sem abrir o app. O envio ao Garmin só roda no iPhone, automático ou pedido na tela, para o iPad não mandar a mesma semana em paralelo. O relógio recebe sempre o treino prescrito: prontidão e vento só entram na análise do treino feito, e a temperatura não entra em nada.

Só a semana publicada fica no relógio. Com a semana começando no domingo (Você › Semana), ela vai de domingo a sábado e a publicação acontece no sábado, o último dia; a recuperação de uma publicação perdida passa a ser no domingo. Com segunda, no sábado, depois que o longão aparece no sync ou às 20h, o que vier primeiro (no domingo, quando o longão da semana foi adiado), o app publica a semana seguinte na primeira vez que roda (em segundo plano ou aberto; se não rodar no sábado, publica no domingo ou na segunda). Na primeira execução depois da instalação, publica na hora a semana atual. O treinador fecha a semana, o envio automático manda a semana nova, e sai o aviso "Semana N no relógio" com quantos treinos foram e quantos km a semana anterior fechou. Com "E-mail com a semana" ligado (Você › Avisos), o servidor manda por e-mail a semana fechada dia a dia (planejado × feito com nota, e a força com origem e feito ou não), uma análise em quatro partes (o que foi bem, o que não fechou, carga e recuperação, o que muda) e a semana nova com a estrutura de cada corrida, com o tempo estimado de cada etapa, e os exercícios de cada sessão de força (`POST /api/v1/weekly-email`). Esse aviso substituiu o relatório de domingo às 20h; o card do relatório no Hoje continua. Os treinos que o app mandou ficam no Garmin até a semana ser publicada; depois disso, todo envio automático apaga os de semanas anteriores e os de depois da semana publicada. Se o último envio ao Garmin falhou, a Semana mostra o aviso no topo e leva a Você › Relógio.

Treino de hoje ou amanhã mudou sai quando um ajuste do treinador muda o tipo, o nome, a distância, os blocos ou o pace de um desses dias, desde que o dia ainda não tenha corrida feita. O texto traz o treino novo (no limiar e no VO2, os blocos e o descanso) e, com relógio Garmin e corrida do treinador, diz se o relógio já tem a versão nova ou se falta enviar. Entre 22h e 7h não sai push: o aviso da manhã troca a linha da corrida por "Treino de hoje mudou: …". Com o aviso da manhã desligado, ou quando ele já saiu, o push espera até 7h. Mudança no treino de hoje depois das 22h não avisa.

Relógio sem o treino de amanhã sai às 20h quando algum treino de amanhã (corrida do treinador, força do treinador ou MFIT com envio ligado) está "novo" ou "mudou" em Enviar ao Garmin. Só com relógio Garmin e conta Garmin conectada. O app agenda o aviso quando roda antes das 20h, aberto ou no refresh em background, e cancela quando o treino é enviado. O texto diz qual treino falta ou que o relógio ainda tem a versão anterior.

A noite não chegou sai às 10h quando a prontidão de hoje ainda não tem HRV nem sono, só com o aviso da manhã ligado. O app deixa o aviso das 10h do dia seguinte agendado e cancela quando os dados da noite chegam, então ele sai mesmo que o iOS não rode o app de manhã.

Treino novo no MFIT sai quando o programa do professor muda: treino novo, removido ou com exercícios alterados. Sai uma vez por versão do programa, e a primeira leitura do MFIT não avisa. Com "Enviar os treinos do MFIT" ligado, diz se o treino já está no relógio ou se falta enviar. Entre 22h e 7h espera até 7h.

## Privacidade

- Dados de saúde e treinos da Garmin vão do Garmin Connect direto para o aparelho. Dados do Apple Saúde não saem do aparelho.
- O mapa de semáforos pede ao OpenStreetMap só o retângulo de uns 5 km onde houve parada, nunca o trajeto.
- O servidor guarda só o que sincroniza entre aparelhos, os tokens das integrações e a nota que o mostrador lê (prontidão, veredito, treino do dia, prova e agenda), tudo cifrado com `DATA_KEY`. Da nota do relógio, só o dia fica em claro. Quem administra o servidor tem essa chave.
- A senha da Garmin não é guardada, só a sessão, cifrada. Em Você dá para desconectar o Garmin, o MFIT e o Strava (o app pede confirmação antes), revogar o token do Claude e apagar a conta com tudo o que ela tinha no servidor.
- Sem telemetria e sem analytics. O log de requisições guarda método, rota, status e o começo do id da conta por 7 dias, sem payload nem IP.
- Nenhum dado pessoal, chave, `.FIT`, foto ou resposta de API faz parte deste repositório. A foto do mostrador fica fora do git.

## Aviso

Projeto pessoal, fora da App Store, sem vínculo com Garmin, Apple, Strava ou MFIT. Os nomes aparecem só como referência à origem dos dados.
