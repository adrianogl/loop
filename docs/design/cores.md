# Cores

Vale para o app, os widgets, a landing, o e-mail semanal e os apps do relógio. As cores ficam em `App/Brand/BrandColors.swift`; landing, e-mail e Monkey C repetem os mesmos hex.

## Um papel por família

Cada família de cor tem um papel só, e uma cor não troca de papel entre telas.

- **Acento** (`accent`, `accentFill`): só ação e "agora". Botão principal, aba ativa, link de ação e o dia de hoje nos gráficos.
- **Estado** (bom, atenção, ruim: `ready`, `attention`, `danger`): sempre acompanhado de marca. A cor sozinha não carrega o estado, para quem não distingue cor e para o tema claro.
- **Zona de FC** (`BrandColors.zones`, Z1 a Z5): uma cor por zona em todo gráfico e barra que separa zonas (ver "Zonas" abaixo).
- **Intensidade** (leve, moderado, forte): luminosidade de um tom neutro, fora das cores de estado (ver abaixo).
- **Tipo de atividade** (corrida em `fitness`, força em `strength`): em ponto de tipo, ícone de tipo (calendário do Mês, lista de treinos e totais do ano no Você; planejado e não feito a 60%), barra da semana (no Hoje, a corrida planejada é o contorno tracejado em `fitness` a 60%) e mapa de atividades. Prova e Claude (`race`) continuam só em ícone pequeno. Tipo nunca pinta um número, uma frase ou um selo como se fosse estado. A exceção é o nome do treino de força ao lado da corrida ("+ Superiores"), em `strength` no quadro da semana. Na linha de força da semana, cada exercício é um pedaço em `strength`, e os do bi-set ou do circuito ficam em `strengthSoft` (`#D3AEFF` no escuro, `#BC9BE8` no claro), porque o mesmo roxo mais transparente parecia exercício não feito. O previsto fica mais claro e o feito, em cor cheia; a legenda escreve quantos bi-sets ou circuitos há.

O chip de filtro selecionado (`DSFilterChip`) usa `chipSelectedFill` com texto `chipSelectedText`: no claro, o fundo cheio do accent com tinta escura (9:1); no escuro, o accent a 10% com texto no accent. O anel de nota sendo calculada (`ScoreSpinner`) é `accent` sobre `spinnerTrack`.

`DSChip` só tem os tons `neutral`, `accent`, `attention`, `danger` e `record`. Força, prova e Claude aparecem como chip neutro com o nome escrito.

### Marcas

| Marca | Quando | Cor |
| --- | --- | --- |
| ✓ | feito, conectado, selecionado, deu certo, no alvo | `accent` ou `ready` |
| ↗ ↘ | só comparação: melhor ou pior que o plano, que antes ou que os parecidos | `accent`/`ready` e `attentionText`. Em texto, o caractere leva o seletor `\u{FE0E}`, senão o iOS desenha o emoji |
| ✓ ↗ ! dos tópicos da análise | deu certo, se destacou, atenção (`SummaryTopicsView`) | `accent`, `accent`, `attentionText` |
| = | só comparação estável: igual ao plano, a antes ou aos parecidos | `dim` |
| ! | atenção: fora do alvo, pendente, falta chegar | `attentionText` |
| ✕ | erro ou perdido | `danger` |

Estado neutro que não é comparação (desconectado, sem token, sem alvo, pulado, aviso informativo) vai sem marca, só o texto em `dim`: o tom `neutral` do `DSStateTone` não tem marca.

`DSStateBadge`, `DSStatusLine`, `DSDelta` e as listas de escolha (`DSLaneCheck`, `DSLaneConstants.checkMark`) usam esta tabela. Os blocos do detalhe do treino trocam o ponto colorido por ✓ ou !, e o bloco sem alvo fica sem marca. O acumulado da prova concluída usa ↗ à frente do plano e ! atrás.

### Controles segmentados

`DSSegmentBar` em `accent` troca de tela ou de modo (Semana, Plano, Força; Ritmo e FC). Escolha de valor (tipo de meta, distância, prioridade, aparência, trecho do percurso) usa `neutral: true`, com o selecionado em tinta.

### Avisos, desafios e semana

A caixa de avisos lista raias com linha em cima, sem card em volta; o título da seção leva a contagem. O aviso de recorde fica dourado (`record`) e o de erro em `danger`; prova e plano usam ícone neutro. No desafio, cada dia é uma raia com ✓ em `ready`, ✕ em `danger` ou "pendente" em `dim`, e o placar fica em tinta. Na semana do Hoje, a barra do km feito é `fitness`, o dia de hoje tem contorno em `accent` e o planejado é o contorno tracejado. No cartão da semana do menu lateral, a barra do feito é `accentFill`. Na análise detalhada, o ponto e a barra deste treino usam `accentFill`, os parecidos ficam em cinza, e o km a km usa a escala de `zones`, com a subida em `neutralBar`. No bloco da carga da semana, a barra fica em tinta e o traço da média em `accentFill`, para se destacar da tinta no tema claro. A nota nas listas (Mês e a semana do Plano) usa a cor da faixa do `ScoreBadge`: `accent` de 80 para cima, `attentionText` de 60 a 79 e `rest` abaixo.

### Intensidade

A intensidade do treino usa `BrandColors.intensityLight`, `intensityModerate` e `intensityHard`. No escuro, leve é escuro (`#4A525C`), moderado é médio (`#9AA3AD`) e forte é claro (`#E8ECEF`). No claro a escala inverte (`#C3C8CE`, `#8A929B`, `#2B3036`): forte é sempre o de maior contraste com o fundo. Os três níveis são lisos.

A mesma escala marca as faixas de prontidão (descanso 0–39, moderado 40–69, forte 70+): a régua do detalhe da prontidão e as barras dos últimos 30 dias usam leve, moderado e forte, com a faixa escrita ao lado. A barra de hoje no histórico é `accentFill`, porque é o "agora". O número da nota no oval segue com a cor de estado do veredito.

### Zonas

Zona de FC usa `BrandColors.zones`, uma cor por zona, nos dois temas. Toda zona é lisa em qualquer gráfico, sem listra nem tracejado por cima da cor, e o rótulo Zn vai escrito em cada trecho em `zoneLabel(n)`.

| Zona | Escuro | Claro | Contraste com o fundo (escuro / claro) |
| --- | --- | --- | --- |
| Z1 | `#5C9DF0` | `#2069C5` | 6,8:1 / 4,9:1 |
| Z2 | `#4CCFB0` | `#0E8C7E` | 9,9:1 / 3,8:1 |
| Z3 | `#E8C547` | `#A27F00` | 11,4:1 / 3,4:1 |
| Z4 | `#FF8A4C` | `#D45A1E` | 8,2:1 / 3,6:1 |
| Z5 | `#F05C72` | `#C52039` | 5,9:1 / 5,2:1 |

Todas passam de 3:1 com o fundo (`#0D1014` e `#F3F4F0`), o mínimo para gráfico. O rótulo Zn dentro da barra é `#0D1014` no escuro; no claro, branco sobre Z1 e Z5 e `#0D1014` sobre Z2 a Z4, sempre acima de 4,5:1.

A escala vale no tempo em zona do detalhe e do último treino (barra de zonas, faixas do gráfico de FC, régua de zonas), nas zonas do Garmin, na pilha de tempo em zona por semana da página Corrida (`ZoneWeeksCard`, com a legenda), nas barras de Tempo por zona da Evolução (`EvolutionZonesView`), na faixa-alvo do gráfico de Zonas e ritmos, no quadrado de cada etapa e no desenho do treino. O desenho do treino no Plano pinta cada etapa pela zona-alvo (`TrainerZones.zone`); sem zona, aquecimento, recuperação e desaquecimento usam Z1, contínuo usa Z2 e tiro usa Z4. O desenho de treino do Garmin no Hoje usa o nível da etapa como zona. No gráfico de Zonas e ritmos, a faixa do alvo é a cor da zona a 30%, a sua linha fica em tinta (mais forte na zona em foco) e o limiar da meta tracejado em `dim`. Chips de zona são neutros: texto `dim` com contorno `line`, e o chip ativo fica em tinta (`text`). Fora do alvo aparece com ↘ e a nota em `attentionText`, nunca só pela cor.

`zoneShades` (cinco degraus de cinza, um por zona, com a Z5 no maior contraste) fica só para a opção Cinza do compartilhar e para as barras de comparação, que não são zona: as categorias da análise detalhada.

### Trecho contra o alvo

O gráfico "Ritmo e FC" e os quadradinhos de "Blocos" não usam cor para dizer se o trecho acertou. A forma diz, e o rótulo de acessibilidade repete em palavras.

| Trecho | Barra | Quadradinho |
| --- | --- | --- |
| No alvo ou sem alvo | cheia, `text` a 62% | `track` |
| Mais rápido | só a borda contínua, `accent` | só a borda contínua, `accent` |
| Mais lento | só a borda tracejada, `accent` | só a borda tracejada, `accent` |
| Pausa ou trote | baixa e cheia, `text` a 22% | não tem |

No gráfico "Ritmo e FC", a faixa do alvo é `accentFill` a 30%, atrás das barras, com as bordas em `accentFill` na frente; a média é uma linha em `text` com contorno do fundo, e a da FC é `dim`. A faixa da Z2 na FC é `text` a 12%, porque é referência e não alvo.

O botão "Ver análise detalhada" usa `accentFill` a 24%. O verde cheio na página fica só em "Perguntar sobre o treino" e no seletor.

No quadro da semana, a carga de cada treino é uma barra de 10 segmentos na cor da zona do trecho principal (`TrainerZones.mainZone`), com a prevista a 45% de opacidade em cima da feita. A zona vai escrita embaixo ("Z5 · carga 6/10"). Treino não feito não é estado de atenção: a barra fica vazia e o km e o "não feito" ficam em `dim`, sem !. Na lista de treinos da semana, "fora do alvo" e "de 12 km" (treino pela metade) usam `attentionText` sem !, e "editado", no dia planejado, também. A carga da semana, no topo, fica em tinta porque soma zonas diferentes. No detalhe do treino, a barra da carga é `accentFill`, com a prevista a 50% de opacidade.

Nos blocos do treino feito, a faixa do alvo é `accentFill` com opacidade, centrada em cada linha, e o ritmo feito é uma marca em `text`. O estado vem do ✓ ou do !, não da cor da barra.

Na página do treino de força, o mapa corporal usa o verde em três níveis: `accentFill` a 45%, a 75% e `#5F8200` no claro ou `#C8F05A` no escuro (`StrengthConstants.bodyPalette`), e as barras de séries por músculo são `accentFill`. O quadradinho de cada série é `track` quando saiu como previsto, contorno contínuo em `accent` acima e tracejado em `accent` abaixo, com a legenda escrita e o estado no texto de acessibilidade.

Na Força, a tabela de volume por grupo usa a escala neutra (`StrengthConstants.heat` = `intensityLight`, `intensityModerate`, `intensityHard`), com o número de séries escrito na célula. O gráfico de carga de um exercício fica em tinta: os treinos A, B... se distinguem pela forma do ponto (círculo, quadrado, triângulo, losango), e o recorde é uma linha tracejada em `dim` com rótulo. Subida de carga é ↗ em `accent`, queda é ↘ em `attentionText` e parado é = em `dim`. O recorde novo da Força é "↗ RP" em `accent`, sem o dourado.

Na página Corrida, o tempo em zona por semana (`ZoneWeeksCard`) empilha as zonas com `ZoneColorBar`, na escala de `zones`, no gráfico e na legenda. Em Tempo por zona, a barra na cor da zona é o período atual e o traço vertical em `text` é o período anterior; o valor anterior fica em `dim` e o atual em verde quando melhora, `attentionText` quando piora e `text` quando muda menos de 3 pontos. O calendário de Atividades (`HeatmapCard`) pinta o dia com corrida em `fitness`, com opacidade pelo km do dia (de 25% a 100% no escuro e de 50% a 100% no claro), o dia só de força em `strength` cheio e o dia com os dois dividido na diagonal. A legenda escreve "corrida", "força" e "os dois". O dia da prova é contornado em `accent`, e os dias que ainda não chegaram ficam em `track`. Dia sem atividade é `track` com contorno `heatmapEmptyBorder` no claro. Os selos de Conquistas (`BadgeIcon`) são o oval de pista com o ícone da categoria: ganho cheio em `accentFill` com ícone `onAccent`; em aberto com a pista em `iconTile` e o progresso em `accentFill`; o que não dá mais, sem progresso e a 55%. Nenhum selo usa a cor da categoria. No desafio da semana, o dia feito tem fundo `accentFill` a 24% e texto `ready`, o não feito fundo `danger` a 14% e texto `danger`, e o pendente fica em `iconTile`. Recorde recente nas raias de recordes leva ★ e `record`.

Na lista de Provas e metas, a próxima prova tem o ponto da linha do tempo em `accentFill` e as outras só o contorno; prova sem meta mostra a barra vazia tracejada. Na página da prova, a barra "Estou pronto?" usa `accentFill` para o item em dia, `attention` para atenção e contorno tracejado para o que espera o bloco, sempre com a contagem e a palavra ao lado. O gráfico Até a prova (`RaceBlockCard`) usa barras `neutralBar` para o feito, contorno tracejado para a projeção, `text` para a semana atual e `accentFill` para a semana da prova. A régua véspera × resultado × meta (`GoalBulletChart`) fica em cinza: trilho `neutralBar`, resultado em ponto `text`, véspera e meta em `dim`. O cartão de compartilhar prova não usa o laranja de prova: a linha da prova é `dim` e a comparação fica em `text`, ou em `record` quando é RP.

Na Evolução e nas Provas, os gráficos ficam em tinta. As barras de volume são `neutralBar`, com a semana ou o mês atual em `text` e o planejado em contorno tracejado; a fase atual do plano é sublinhada em `accent`. As barras de força por semana são `strength`. A linha da previsão e as dos indicadores são `fitness`, com o ponto de hoje em `accentFill`; na página da distância, o alvo é tracejado em `accent`, o recorde em `record` e a linha da Garmin é pontilhada e mais fina em `dim`; no gráfico em destaque da Corrida, o eixo de valor fica à esquerda e os meses embaixo, em `dim`, a meta de limiar (quando há plano) é tracejada em `dim` e o ponto de hoje é `accentFill` com contorno em `text`; no gráfico da métrica a média é `text` e só o dia de hoje é `accent`. O ritmo da prova em três trechos usa `fitness` no Aquece, `neutralBar` no Plano e `accentFill` no Final, cada um com o nome e o pace escritos; na tabela por km, o pace fixado à mão é sublinhado, não verde. As parciais da prova concluída usam `text` para os km abaixo da média e `neutralBar` para os acima. Variação de indicador e checklist de prova seguem o estado com ícone: ↗ em `accent`, ! ou ↘ em `attentionText` e = em `dim`. Nos treinos contra os parecidos da análise detalhada, as categorias viram `zoneShades` 1 a 3 e só hoje fica em `accentFill`. Na Evolução, enquanto o app recalcula o período, o conteúdo fica mais apagado; indicador sem nenhum dado não aparece.

Gráfico de intensidade não tem legenda colorida: cada barra leva embaixo a letra L, M ou F junto do dia. Onde a intensidade aparece como selo, o selo traz a palavra (leve, moderado, forte) ao lado de uma amostra neutra.

### Ajustes e percursos

Nas páginas de configuração, estado vai num selo de texto com marca (`DSStateBadge`, `DSStatusLine`): ✓ em `accent` para conectado, ativo ou em dia; ! em `attentionText` para entrar de novo, pedido pendente ou versão nova; ✕ em `danger` para falha; desconectado, sem token ou expirado ficam sem marca, em `dim`, porque não são erro. Estado ligado ou escolhido fica verde: o toggle ligado em `accentFill` e, onde a cor vira texto, `accent` (o ✓ das listas de escolha, o dia e a hora selecionados nos seletores de data e hora). O lima do `accentFill` não tem contraste como texto no claro, por isso o texto usa `accent`. Valor de menu, segmentado de escolha de valor e chips de zona continuam em tinta. O accent também marca o link de ação e o ✓ de estado bom. Ação destrutiva (sair, apagar conta, excluir) é texto em `danger`, sem fundo. No perfil (Você), o avatar sem foto mostra as iniciais em `text` sobre `avatar` (`#2A3038` no escuro, `#DCDFE3` no claro), o botão de câmera sobre a foto é `accentFill` com ícone `onAccent` e o ponto de conexão com problema no avatar é `attention`.

O mapa e a altimetria dos percursos usam luminosidade, sem matiz: subida em `intensityHard` e com linha mais grossa, plano em `intensityModerate` e descida em `intensityLight`, com a legenda escrita embaixo. A mesma escala vale no percurso do Dia. No mapa, o traçado leva contorno em `text`, para a descida não sumir no fundo; no Dia, a parte fora do treino fica pontilhada em `intensityModerate`, sem contorno. A água marcada no percurso é uma gota branca sobre círculo em `fitness`, nos dois temas, com linha em `fitness` na altimetria; o cruzamento é um losango em `background` com contorno em `text`, com traço curto em `dim`. A ferramenta de marcar escolhida fica cheia em `text`.

As paradas do treino feito usam três marcadores numerados no mapa, na lista e na altimetria, e a lista sempre escreve o motivo:

| Motivo | Marcador | Altimetria |
| --- | --- | --- |
| Descanso do treino | cheio em `fitness` (azul) | linha azul |
| Cruzamento ou lugar onde costuma parar | cheio em `text` (branco no escuro, preto no claro) | linha em `text` |
| Sem motivo identificado | fundo da tela com contorno em `text` | linha tracejada em `text` |

Um marcador com paradas de motivos diferentes é dividido entre as cores.
 A miniatura do card do percurso é em tinta (`text`), e os chips de vínculo e de origem são neutros.

## Regra

As cores de estado partem do verde do accent (matiz 76°) e giram pelo ângulo áureo (137,5°). Assim, cada cor nova cai no maior vão de matiz que sobrou e não fica parecida com as anteriores.

| Passo | Matiz | Cor | Escuro | Claro |
| --- | --- | --- | --- | --- |
| 0 | 76° | accent | `#C8F05A` | `#6F9400` |
| 1 | 213° | fitness (corrida), Z1 | `#5C9DF0` | `#2069C5` |
| 2 | 351° | perigo, descanso, Z5 | `#F05C72` | `#C52039` |
| 4 | 266° | força | `#B586F4` | `#6820C5` |

No tema escuro, a saturação é 83% e a luminosidade 65%, menos na força, que sobe para 74% porque o texto dela fica sobre o próprio fundo tingido (`strengthGlow`) e precisa manter 4,5:1. No tema claro, as cores usadas em texto descem a luminosidade até o contraste de 4,5:1 com o fundo branco. O accent é a exceção: fica em `#6F9400`, com 3,2:1 sobre o fundo, para ficar perto do lima de preenchimento (`#9CC421`). Com esse contraste, o accent serve para link, ícone e destaque curto; texto corrido fica em tinta ou `dim`.

Zona escrita (Z1 a Z5 ao lado da FC dos blocos) fica em `dim`. A escala de zonas fica fora da sequência (ver Exceções); chips de zona não usam matiz.

O cartão exportado no Compartilhar pinta as zonas (percurso por Zona e barras da série) com cor ou luminosidade, escolhida na hora na raia "Cor das zonas": Cores usa `BrandColors.zones`, Cinza usa `zoneShades`.

Atenção, prova e forma (`attention`, `race`, `form`) usadas como texto ou número usam `BrandColors.attentionText`, `raceText` e `formText`. No claro, as cores base (`#B87A00`, `#D45A1E`, `#A27F00`) não passam 4,5:1 em texto pequeno, e as variantes descem a luminosidade para `#976400`, `#B94F1A` e `#886B00`. No escuro, as variantes têm a mesma cor da base. Anéis, barras, gráficos, fundos, bordas e ícones seguem as cores base.

Os fundos do tema escuro sobem em degraus de × 1,618 de luminância: fundo (`#0D1014`), sidebar (`#151A20`), card (`#181E26`) e tile de ícone (`#222A34`). No iPad, a barra lateral é o vidro do sistema (`.sidebarAdaptable`); as colunas do Você usam o mesmo `background`, sem o brilho do accent no topo, separadas por `line`. Os cartões do menu lateral usam `sidebarCard`: no claro, `#ECEDE8`, entre o vidro quase branco e a aba selecionada (`iconTile`), porque o branco de `card` sumia; no escuro, `card` translúcido.

## Exceções

- **Atenção** continua âmbar (`#FFC24C`, 40°) e não segue o passo 5. O passo 5 (43°) ficaria colado no dourado do recorde.
- **Recorde** é dourado com matiz 50° e luminosidade 1/φ (61,8%), mais amarelo que a atenção (ver `docs/regras/analise.md`).
- **Intensidade** não usa matiz e fica fora da sequência: é cinza por luminosidade (ver "Intensidade" acima). Vale também para as faixas de prontidão.
- **Zonas** ficam fora da sequência áurea. Z1 repete o azul de `fitness`, Z3 o amarelo de `form`, Z4 o laranja de `race` e Z5 o vermelho de `danger`; a Z2 (`#4CCFB0` no escuro, `#0E8C7E` no claro) é a única nova, e o passo 3 da sequência (128°, o verde da Z2 antiga) ficou livre. Z1 e corrida dividem o azul: na mesma tela, a legenda separa.
- **Garmin** (`BrandColors.garmin`, `#007CC3` no claro e `#3FA9F5` no escuro) é cor de marca, fora da sequência áurea, e só marca dado que vem da Garmin.

Cor nova de estado usa o próximo passo livre da sequência. Para mudar uma cor existente, troque o hex em todos os lugares: `BrandColors`, `server/landing`, `server/src/weeklyEmailConstants.ts` e `Constants.mc` do Watchface, ForcaApp e EtapasField. Os apps do relógio não desenham zona por cor. O e-mail semanal pinta o chip de zona com um fundo claro do mesmo matiz e o texto escuro (`WEEKLY_EMAIL_ZONE_COLORS`, acima de 4,5:1).
