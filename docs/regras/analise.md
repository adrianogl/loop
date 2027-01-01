# Regras de análise

Como o app lê um treino feito, a prontidão do dia e o texto que mostra sobre eles. As regras de prescrição estão em [prescricao.md](prescricao.md).

Toda mudança em uma regra daqui atualiza este arquivo no mesmo commit.

A análise roda só no app, no pacote `Packages/LoopKit` (módulos `WorkoutAnalysis`, `Insights`, `Narrative`, `Metrics`).

## Prontidão do dia

| Regra | Valor | Onde |
| --- | --- | --- |
| Pesos da nota | HRV 35%, sono 25%, Body Battery 20%, carga 20% | `Metrics/ReadinessConstants.swift` |
| Componente que falta | sai da média e os pesos dos outros são redistribuídos | `Metrics/Readiness.swift` |
| Mínimo para ter nota | HRV ou sono | `Metrics/Readiness.swift` |
| HRV | 0 abaixo da faixa baixa, 0 a 60 até a faixa equilibrada, 60 a 100 dentro dela | `hrvComponent` |
| Carga (aguda/crônica) | 100 entre 0,8 e 1,3; cai até 0 em 0,5 e em 1,8 | `loadComponent` |
| Body Battery ao acordar | maior valor entre 30 min antes do fim do sono e 3 h depois. O Garmin manda poucos pontos por dia, e o pico costuma cair minutos antes de acordar. Sem fim do sono, o dia fica sem valor. Na primeira sincronização depois de mudar a regra, os últimos 180 dias são lidos de novo e toda a prontidão é recalculada | `bodyBatteryMorningMax`, `SyncConstants.readinessVersion` |
| Veredito | ≥ 70 forte, ≥ 40 moderado, abaixo disso descanso | `readinessVerdict` |
| Média pessoal | 30 dias, com pelo menos 14 dias de dado | `ReadinessConstants` |

| Esperando a noite | sem HRV nem sono de hoje e antes das 10h (ou sem dado do dia): o Hoje mostra "Esperando a noite" com o anel tracejado e "–", HRV e sono "aguardando", Body Battery e carga com o valor que já chegou, o botão "Abrir o Garmin Connect" e a nota de ontem numa linha ("Ontem: 72, forte"). A nota da Garmin, quando existe, aparece só como linha ("Garmin: 58 · conta o sono que falta como zero"). O relógio recebe "Aguardando" sem nota e mostra "AGUARDANDO"; o treinador e o aviso da manhã não usam a nota | `readinessStage`, `ReadinessStage.waiting` |
| Prévia | antes das 10h, com HRV ou sono de hoje e faltando o outro, só quando ele veio na noite anterior (um fator que o relógio nunca manda não segura a nota): a nota aparece em cinza com "prévia", título "Falta o HRV" ou "Falta o sono", sem veredito, e o fator que falta diz "aguardando". O relógio recebe "Aguardando" e o aviso da manhã espera. Às 10h a prévia vira a nota do dia com o que tiver | `ReadinessStage.preview`, `InsightsConstants.nightComponents` |
| Nota depois da prévia | se a nota final é diferente da prévia que o Hoje mostrou no mesmo dia, o card mostra "Era 86 na prévia; o HRV que chegou depois baixou a nota." | `ReadinessPreviewStore` |
| Noite sem dados | já tem dado do dia (Body Battery ou estresse), passou das 10h e não veio HRV nem sono: o Hoje mostra "Sem dados desta noite" no mesmo layout da espera, com HRV e sono "não registrado", o relógio mostra "SEM DADOS", e o treinador e o aviso da manhã não usam a prontidão. A nota do Garmin, que conta o sono como zero, também não entra | `InsightsConstants.missingNightHour` |
| A noite não chegou | com o aviso da manhã e o toggle "A noite não chegou" (Você › Avisos) ligados, notificação "A noite não chegou" às 10h quando a prontidão de hoje ainda não tem HRV nem sono, pedindo para abrir o app ou o Garmin Connect. Fica agendada desde o dia anterior e é cancelada quando os dados da noite chegam num sync; desligar qualquer um dos dois cancela. Abre Hoje › Prontidão | `MissingNightNotifier` |

Testes: `MetricsTests/ReadinessTests.swift`, `ReadinessBreakdownTests.swift`, `InsightsTests/MissingNightTests.swift`.

### Treino de hoje

O card "Treino de hoje" mostra o treino prescrito, sem mexer no pace nem na distância. Clima e prontidão não mudam o treino que vai para o relógio.

- Embaixo do treino, uma caixa mostra "Prontidão" com a nota de hoje (`TodayWorkoutContextBuilder`). Sem nota, a caixa some.
- Prontidão abaixo de 50 não troca o treino nem mostra botão: a caixa só mostra a nota.
- O aviso da manhã não traz linha de pace. Quando o treinador mudou o treino de hoje entre 22h e 7h, ele traz "Treino de hoje mudou:" com o treino novo (`TrainerChangeNotifier.morningLine`, regra em `prescricao.md`).

## Limiar e FC máxima

O app calcula o limiar de FC e a FC máxima só pelas amostras das corridas (FC, distância e tempo do `.FIT`), sem estimativa do Garmin.

| Regra | Valor | Onde |
| --- | --- | --- |
| Treino que entra | limiar com blocos medidos: tipo `tempo` e pace de trabalho (`WorkPace`), a mesma detecção do pace de limiar do treinador | `estimateThresholdHeartRate` |
| Contínuo | bloco mais longo com 15 min ou mais: FC média da segunda metade. Vale primeiro, também quando há outros blocos no treino | `continuousMinimumSeconds` |
| Fracionado | sem bloco contínuo válido, FC média dos 3 últimos blocos. Cada pausa vai até a maior que o treinador prescreve para o bloco anterior: 60 s por km, no mínimo 60 s, mais o minuto extra de quando o último limiar saiu do alvo, com teto de 240 s (e 5 s de tolerância). Bloco de 1 km aceita até 120 s, de 2 km até 180 s, de 3 km ou mais até 240 s | `thresholdRestSeconds`, a mesma função que o treinador usa (`ThresholdRest.swift`), `fractionedLastBlocks` |
| Começo do bloco | fora da média o primeiro minuto quando todas as pausas são de até 60 s, e 90 s quando alguma é maior. Depois de uma pausa longa a FC leva cerca de 30 s a mais para chegar à mesma distância do patamar | `blockWarmupSeconds`, `longRestBlockWarmupSeconds` |
| VO2 | nome com VO2, tiro ou intervalado nunca vira estimativa, qualquer que seja a pausa | `isVO2ByName` |
| Descarte | pausa de mais de 30 s (abaixo de 0,5 m/s) dentro do bloco contínuo ou de um dos 3 blocos usados, bloco único com menos de 15 min, alguma pausa maior que o limite do fracionado | `continuousMaximumPauseSeconds` |
| Limiar vigente | mediana das estimativas dos 4 últimos treinos válidos até a data. Antes da primeira estimativa, vale a primeira | `thresholdEstimateRuns`, `ThresholdTimeline` |
| Sem estimativa | limiar gravado no `.FIT` da corrida mais recente até a data; sem `.FIT`, o do perfil de zonas do Garmin. Só até existir a primeira estimativa do app | `fitThresholdSport`, `HeartRateZonesRecord` |
| FC máxima | maior FC sustentada por 5 s ou mais (amostras com no máximo 10 s de intervalo) nas corridas dos últimos 12 meses | `sustainedSeconds`, `maxHeartRateWindowDays` |
| FC presa na cadência | trecho ignorado na FC máxima e na estimativa do limiar quando os três sinais aparecem juntos: FC pelo menos 10 bpm acima do pico dos blocos vizinhos parecidos (distância até 20% e ritmo até 5% diferentes), FC a até 3 da cadência em passos por minuto por 20 s seguidos e em pelo menos 70% do trecho, e salto de 10 bpm ou mais em 10 s na entrada ou na saída do trecho. FC perto da cadência é comum em esforço real, por isso um sinal só não basta. Sem bloco parecido para comparar, nada é descartado. A FC gravada e o gráfico não mudam | `withoutCadenceLock`, `CadenceLockConstants` |

Cada dia com corrida grava a estimativa (`ThresholdHistoryRecord` com sport `estimate`) e a maior FC sustentada do dia (sport `max`, 0 quando não há). Assim cada corrida passada é analisada com o limiar vigente na data dela. O cálculo roda no fim do sync, antes do tempo em zona (`refreshThresholdEstimates`). As estimativas de todos os dias pendentes saem na mesma passada, também em segundo plano, para o limiar e a FC máxima nunca irem à Garmin com parte do histórico. O limite de 50 corridas por passada em segundo plano (`backgroundThresholdRefreshLimit`) vale só para o tempo em zona. Só refaz o dia que tem corrida nova; dia sem corrida perde os registros. Subir `SyncConstants.thresholdZonesVersion` apaga as estimativas e refaz tudo. Mudança em `classifyRun`, `workPace` ou nas regras desta seção precisa subir a versão; sem isso, os dias já avaliados ficam com a regra antiga e cada aparelho pode ter um limiar diferente. A FC máxima é o topo da Z5 na análise, no detalhe do treino, no envio ao relógio e na carga das corridas do Strava. Arquivos: `WorkoutAnalysis/ThresholdEstimate.swift`, `WorkoutAnalysis/ThresholdRest.swift`, `WorkoutAnalysis/CadenceLock.swift`, `Sync/ThresholdEstimates.swift`, `Sync/ThresholdTimeline.swift`. Testes: `WorkoutAnalysisTests/ThresholdEstimateTests.swift`, `WorkoutAnalysisTests/CadenceLockTests.swift`, `SyncTests/ThresholdEstimatesTests.swift`.

## Zonas de FC no Garmin

As zonas de corrida do app partem do limiar vigente (ver "Limiar e FC máxima"): Z2 a partir de 85%, Z3 90%, Z4 95% e Z5 102%. O tempo em zona da análise usa as mesmas faixas. O aviso de zonas do relógio diferentes no detalhe do treino compara o início da Z5 do relógio com os 102% do limiar. Depois de cada sincronização, se o limiar ou a FC máxima mudaram, ou se as zonas de corrida do Garmin estão diferentes, o app grava essas faixas, o limiar e a FC máxima no Garmin, com o interruptor "Manter iguais às do app" em Ajustes › Garmin. Sem mudança, não grava. O limiar gravado volta nos `.FIT` seguintes, mas o `.FIT` só vale antes da primeira estimativa do app, então a gravação não realimenta o cálculo. Só mexe no perfil de corrida, e o início da Z1 continua o do Garmin. A FC máxima só vai quando fica no início da Z5 (102% do limiar) ou acima; abaixo disso, o Garmin fica com a que já tinha. Depois de gravar, o app lê de volta e avisa se não bater. Arquivos: `GarminAPI/HeartRateZoneProfiles.swift`, `App/Garmin/GarminZonesModel.swift`. Testes: `GarminAPITests/HeartRateZoneProfilesTests.swift`.

## Divisão do treino em blocos e voltas

| Regra | Valor | Onde |
| --- | --- | --- |
| Pausa | intervalo de mais de 10 s andando a menos de 0,5 m/s | `AnalysisConstants.pauseGapSeconds`, `pauseMaximumSpeed` |
| Pausa fora do planejado (treinador) | pausa que não começa numa volta de descanso ou recuperação da estrutura do relógio (15 s de folga) e passa de 60 s, ou de 2 min quando é parada de cruzamento. Corrida sem estrutura do relógio conta todas as pausas. É a contagem que o treinador usa para o longão com pausas | `PlannedStops.unplanned`, `crossingToleratedSeconds` |
| Parada de cruzamento | o ponto em que a pausa começou fica a até 30 m de pausas de 2 ou mais outras corridas dos últimos 28 dias (ponto fixo do percurso), ou a até 25 m de um semáforo ou faixa de pedestre do OpenStreetMap (`highway=traffic_signals` ou `crossing`, baixados por bloco de 0,05°, cache de 90 dias). Pausa sem coordenada nunca é de cruzamento. O card da corrida no dia do treinador mostra "Pausas" com as que contam para o treinador e, quando houve alguma, "Paradas em cruzamento" com as paradas de cruzamento fora dos descansos (só em corrida com estrutura do relógio). O mapa é buscado depois do aviso de fim de treino, fora da atualização das notas e antes do fechamento da semana, que espera a busca por até 20 s (`closeWaitLimit`); é uma busca por vez, até 4 blocos, e o cache guarda só os blocos com parada nos últimos 28 dias; resposta do Overpass com erro (`remark`) conta como falha e é tentada de novo no dia seguinte. Parada a menos de 25 m da borda também busca o bloco vizinho | `StopCrossings`, `repeatRadiusMeters`, `repeatMinimumRuns`, `mapRadiusMeters`, `CrossingMapStore` |
| Paradas no percurso | a seção Percurso do detalhe lista as pausas da corrida. Pausas a menos de 50 m uma da outra viram uma parada só, com as durações somadas, e só aparece a parada de 20 s ou mais. O motivo é o primeiro que servir, nesta ordem: descanso do treino (a pausa começa numa volta de descanso ou recuperação da estrutura do relógio), cruzamento (a até 25 m de um semáforo ou faixa de pedestre do mapa), lugar onde você costuma parar (a até 30 m de pausas de 2 ou mais outras corridas dos últimos 28 dias) e sem motivo identificado. O mapa junta num marcador só as paradas no mesmo lugar ("1 · 3"). Os descansos do treino aparecem numa linha só, com a quantidade e o tempo somado, que abre a lista; a parada fora do plano aparece uma a uma. É só leitura: não muda a nota nem a contagem do treinador | `WorkoutStops.list`, `WorkoutStops.pins`, `WorkoutStopsLoader` |
| Bloco dividido por km | bloco de pelo menos 3 km ou 15 min. Com volta automática de 1 km (até 10 m de diferença, a última pode ser menor), tempo, distância e FC de cada km são os da volta do relógio; sem ela, saem das amostras. Na tela, esse bloco não abre a lista de voltas, que repetiria os km; o alvo aparece embaixo do nome do bloco | `splitBlockMinimumDistance`, `splitBlockMinimumSeconds` |
| Volta cheia | pelo menos 500 m | `fullLapMinimumDistance` |
| Regras de volta | só em bloco ativo com pelo menos 3 voltas cheias | `minimumFullLaps` |
| Alvo de FC em bpm | o perfil FIT soma 100 ao bpm, mas a Garmin grava o valor puro nos treinos do Connect. O leitor só desconta os 100 acima de 220. Estrutura salva com alvo de até 100 bpm ganha os 100 de volta ao ser lida | `FITReaderConstants.maximumPlainHeartRate`, `restoringHeartRateOffset` |
| Bloco completo | 95% do prescrito | `completionRatio` |
| Recuperação final | a recuperação depois do último bloco ativo, sem desaquecimento prescrito depois, não conta como incompleta nem como não feita: o treino já acabou | `isTrailingRecovery` |
| Alvo de ritmo | compara o pace em s/km arredondado para o segundo inteiro, igual à tela. Um bloco que aparece "4:00" com alvo de 4:00 a 4:06 fica no alvo | `speedStatus` |

Testes: `WorkoutAnalysisTests/BlocksTests.swift`, `KilometersTests.swift`, `ContinuityTests.swift`, `WorkoutStopsTests.swift`.

## Itens da análise do treino

Arquivo: `WorkoutAnalysis/Assessment.swift`. Constantes: `WorkoutAnalysis/AnalysisConstants.swift`. Testes: `WorkoutAnalysisTests/AssessmentTests.swift`.

| Item | Grupo | Quando aparece |
| --- | --- | --- |
| Blocos no alvo | bom | pelo menos um bloco com alvo ficou no alvo |
| Ritmo constante | bom | volta mais lenta e mais rápida do bloco a no máximo 6 s/km, no equivalente no plano |
| FC menor que antes | bom | mesmo bloco do treino anterior, FC 3 bpm menor com velocidade dentro de 2%, só contra treino de formato parecido (ver "Treino em blocos") |
| Boa recuperação | bom | FC cai pelo menos 25 bpm do pico do bloco até a média da recuperação |
| Fora do alvo | corrigir | bloco mais rápido, mais lento, acima ou abaixo do alvo |
| Incompleto | corrigir | bloco abaixo de 95% do prescrito, ou não feito. A recuperação final fica de fora (ver Blocos) |
| Perda de ritmo | corrigir | última volta pelo menos 8 s/km mais lenta que a mediana das voltas do bloco, no equivalente no plano; se houve desnível, cita a subida da última volta |
| Ritmo mais lento nas subidas | esperado | km seguidos em que a subida deixou o ritmo pelo menos 3 s/km mais lento que o equivalente no plano |
| Ritmo mais rápido na descida | esperado | km seguidos em que a descida deixou o ritmo pelo menos 3 s/km mais rápido que o equivalente no plano |
| Deriva cardíaca | atenção | FC do último terço 5% acima do primeiro terço, com velocidade variando até 2%. A temperatura não muda o grupo |
| Zona acima | atenção | aquecimento ou desaquecimento com zona dominante 3 ou mais. Recuperação entre blocos não entra: a FC depois de um tiro não depende só do atleta, mesmo parado |
| Forte com prontidão baixa | atenção | treino forte com prontidão abaixo de 50 |
| Carga alta | atenção | carga aguda/crônica acima de 1,5 |

Quando um bloco fica incompleto, a análise procura a causa e cita só o que encontrou:

- **Queda de ritmo:** o primeiro km pelo menos 8 s/km mais lento que a média dos 3 primeiros km, e que continua lento até o fim, no equivalente no plano.
- **FC subindo:** a FC média dos 3 últimos km pelo menos 3 bpm acima da dos 3 primeiros.
- **Pausas:** quantas houve, em que km começou a primeira e o tempo parado. A dica "beba água ou tome gel" só aparece em treino planejado de pelo menos 15 km.
- **Prontidão:** abaixo de 50.
- **Carga:** aguda/crônica acima de 1,5.

### Textos do card Análise

Montados por regra, sem o modelo do iPhone. São a base e a reserva dos tópicos escritos pelo Gemini ou pela Apple Intelligence (ver "Texto do Gemini"). Arquivos: `App/Workouts/Detail/WorkoutFeedback*.swift`, `BlockSeriesBuilder.swift` e `BlockNaming.swift`. Testes: `AppTests/WorkoutFeedbackRulesTests.swift`, `WorkoutFeedbackTests.swift`.

| Regra | Como funciona |
| --- | --- |
| Título | diz o resultado dos blocos principais, os mesmos que contam na nota (`minorBlockIndices`). Com tudo no alvo e nota a partir de 80, "Treino cumprido" ("Rodagem no ponto" quando o treino é um bloco só). Com nota abaixo de 80, cita o que pesou: "Ritmo cumprido, com mais esforço", "com FC alta" ou "com FC baixa". Até 1/4 dos blocos fora e nota a partir de 80: "Bom treino: 5 dos 6 tiros no alvo". Fora disso, diz o problema: "Você começou forte demais", "Faltou ritmo nos 3 últimos", "Você parou no km 16,2 de 20". Num treino de um bloco só com deriva cardíaca, o título é a subida da FC |
| Série | blocos com o mesmo tamanho e o mesmo alvo. Cada série tem o próprio item na lista e só é comparada com o alvo dela |
| Passar do limite rápido | até a tolerância da nota (3%, `isFasterWithinTolerance`) conta como no ritmo, e o item diz quais passaram e por quanto. Acima disso, vira ponto de atenção |
| Número das repetições | "1º, 9º e 11º", contado dentro da série. Mais de quatro viram contagem: "6 dos 12 tiros". Séries de mesmo tamanho e alvo diferente usam o número do treino |
| Parágrafo | no máximo três frases. A causa (sono, HRV, Body Battery, prontidão) só entra quando o dado existe; o calor só é citado na deriva, a partir de 25 °C |
| FC menor que antes | entra no parágrafo quando vale para pelo menos metade dos blocos; em menos blocos, fica só na lista |
| Para o próximo | na última corrida feita, fala do próximo treino do plano, com "Para hoje", "Para amanhã" ou "Para o próximo", e a dica do treino vai para o item da lista. Sem plano ou em treino antigo, mostra a dica |
| Volta de stride | não entra na lista |
| Ordem da lista | treino cumprido: o que foi bem, as séries, os pontos de atenção e o resto. Fora do alvo: os pontos de atenção primeiro |

O aviso de fim de treino usa o título e a primeira frase. O chat do treino recebe o texto inteiro. O card mostra os tópicos abaixo, montados desses itens e dos blocos.

### Tópicos do card Análise

Arquivos: `App/Workouts/Detail/Topics/`. Testes: `AppTests/SummaryTopicBuilderTests.swift`.

| Regra | Como funciona |
| --- | --- |
| Quantidade | de 3 a 5 tópicos, com até 3 pontos de atenção quando há outros para mostrar. O resto fica em "Mostrar mais N", com subida, descida e vento por último. Com menos de 3, completa com distância, aquecimento, strides, ritmo médio, FC média e o km mais rápido (só na corrida sem alvo), nessa ordem |
| Marca | ✓ deu certo, ↗ se destacou, ! atenção. Os de atenção ficam no fim |
| Série no alvo | ritmo médio e, quando o mais lento passa da média em 2 s ou mais, qual foi. Até 3 repetições, lista o ritmo de cada uma |
| Série fora do alvo | quantas ficaram no alvo, quais saíram mais lentas ou mais rápidas, o maior desvio em s/km e a explicação do item correspondente da análise |
| Final forte | série de 6 repetições ou mais, com as 3 últimas pelo menos 2 s/km mais rápidas que a média das anteriores e nenhuma mais lenta que o alvo |
| Bloco contínuo | "Começou rápido demais" quando o km 1 sai mais rápido que o alvo. "O ritmo caiu no fim" com 2 km ou mais seguidos mais lentos que o alvo até o último. Os outros km fora contam em "N de M km no alvo", que só é atenção quando passam de 1/4 dos km |
| Distância completa | o feito alcança o planejado, arredondado a 100 m. A temperatura entra a partir de 25 °C |

### Previsto e realizado

Tabela da página do treino feito. O previsto sai da mesma conta da tela do treino previsto. Código: `PlannedForecastBuilder`, `PlannedBriefingLoader.forecast` e `App/Workouts/Detail/PlanDone/`. Testes: `AppTests/PlanDoneTableTests.swift`.

| Regra | Valor |
| --- | --- |
| Quando aparece | treino com estrutura, com treino previsto e pelo menos um valor previsto. Corrida livre, ou sem previsto, mostra "Efeito do treino" e a carga no topo |
| De onde vem o previsto | do plano do loop, sem rede, quando o nome do treino feito é do mesmo tipo do planejado. Senão, do treino do dia na Garmin; sem ele, do plano do loop |
| Treinos parecidos | os 3 mais recentes anteriores ao dia em que o treino foi feito. Os do mesmo dia e os posteriores não entram, mesmo com a página aberta semanas depois |
| Treino com nome próprio | Subidas, Tiros curtos, Pace-alvo, Tempo, Limiar progressivo, Ritmo específico, Ritmo de prova, Média-longa, Fartlek e Rodagem com subidas só se comparam com corridas do mesmo nome prescrito (`ActivityRecord.comparisonName`), na análise detalhada, no card da última corrida e no texto do Strava. Sem outra do mesmo nome, não há comparação. Subidas não têm alvo de pace: não entram em "mais rápido que" nem em "melhor das últimas 6 semanas" |
| Tempo | faixa da estimativa do plano, em minutos cheios. Se o plano tem pausa por tempo, o realizado é o tempo do cronômetro, e a linha vira "Tempo com os descansos" quando difere do tempo em movimento do topo |
| FC média | menor e maior FC dos parecidos de formato parecido (com um só valor, 3 bpm para cada lado). Em blocos, é a FC dos blocos |
| Do primeiro ao último tiro | tiros concluídos da série principal, com mesmo tamanho e alvo. A palavra compara o último tiro com o último previsto; "igual no fim" quando só o primeiro saiu diferente |
| Ritmo no fim | no contínuo, ou sem série de tiros iguais. "Dentro" até 6 s/km de queda, "caiu no fim" a partir daí |
| Efeito aeróbico e carga do relógio | faixa do efeito e média da carga dos parecidos |
| Diferença para a meta | só limiar e tiros, com meta de tempo de 5 ou 10 km. Usa a meta cadastrada hoje, não a que valia no dia do treino. Valor com "−" é ritmo mais rápido que o da meta |
| Efeito anaeróbico e tempo em Z4–Z5 | sem previsão, com "–" no previsto |
| Palavra | "dentro" na faixa, "igual" no valor único, senão a distância até a borda mais próxima. Sempre na cor secundária: ficar fora do previsto não é erro |
| Linhas | sem realizado, a linha não aparece; sem previsto, mostra "–" |
| Prontidão no dia | entra no topo só com a tabela na tela e quando o dia tem nota |

### Ritmo e FC

Arquivos: `App/Workouts/Detail/Bars/`. Testes: `AppTests/WorkoutSectionBuilderTests.swift`, `WorkoutChartTextTests.swift` e `TargetFitBuilderTests.swift`.

O gráfico mostra o treino inteiro na ordem em que foi feito: aquecimento, bloco contínuo e corrida livre por km, strides e tiros por repetição, pausa e trote como barras baixas. Os quadradinhos de "Blocos" usam os mesmos trechos e a mesma classificação.

| Estado | Quando |
| --- | --- |
| No alvo | dentro da faixa, até 3% mais rápido (`isFasterWithinTolerance`) ou até 1 s/km mais lento, por arredondamento (`roundingSeconds`) |
| Mais rápido, mais lento | fora dessas folgas. Com alvo de FC, vale o status do bloco |
| Sem alvo | a barra é igual à do alvo, e a legenda e o texto não falam em alvo |

A folga de 1 s vale para o gráfico, os quadradinhos, o título e os tópicos. A nota e o texto do aviso de fim de treino seguem o status do bloco, sem ela.

| Parte do gráfico | Regra |
| --- | --- |
| Alvo e média | cada parte principal tem a sua faixa e a sua média, emendadas de ponta a ponta. Com uma parte só, o rótulo fica no topo; com mais de uma, o alvo vai em cima de cada parte e a média embaixo, ao lado do nome. Alvo de FC em bpm vira faixa na linha da FC |
| Escala do ritmo | segue a parte principal. Aquecimento e desaquecimento bem mais lentos ficam abaixo de uma quebra no eixo (`cutThreshold`), sem proporção exata; stride mais rápido que a escala encosta no topo |
| Frase | soma todas as partes principais e conta só km inteiros. Em partes de tipos diferentes, diz em qual parte ficou o que saiu do alvo. Até 2 trechos fora do alvo aparecem com os segundos; acima disso, só a contagem |
| FC (botão Ritmo \| FC) | strides e pausas ficam fora da linha. A faixa da Z2 aparece em rodagem, longão e regenerativo (`easyNouns`) |

### Detalhe do trecho

Arquivos: `WorkoutAnalysis/StretchDetail.swift` e, no app, `App/Workouts/Detail/Bars/StretchDetail*.swift`. Testes: `WorkoutAnalysisTests/StretchDetailTests.swift` e `AppTests/StretchDetailTextTests.swift`.

| Número | Regra | Constante |
| --- | --- | --- |
| Cadência e contato com o solo | média dos blocos de 5 s do trecho, sem os parados. Só nas corridas com esses dados (ver "Dinâmica de corrida") | `pauseMaximumSpeed` |
| Passada | velocidade média do trecho dividida pela cadência; o relógio não manda esse número | `strideMeters` |
| Queda da FC na pausa | primeira FC da pausa menos a última. Sem amostra, mostra só a duração da pausa | `PauseHeartRate` |
| Curvas de ritmo e FC | até 12 pontos, em trecho de pelo menos 60 s. Depois de uma pausa, o ritmo ignora os 10 s iniciais, em que o relógio ainda está subindo para o ritmo do tiro | `curvePoints`, `minimumCurveSeconds`, `startSeconds` |
| Subida e descida na frase | aparece quando o trecho tem o desnível mínimo e a diferença vai no mesmo sentido (mais lento com subida, mais rápido com descida) | `elevationMinimum` |
| Comparação | contra a média da série, pesada pelo tempo. Em série de 3 ou mais, diz se foi o mais rápido ou o mais lento | `minimumRanked` |

## Acima do esperado

Arquivo: `WorkoutAnalysis/AboveExpected.swift`. Constantes: `WorkoutAnalysis/AnalysisConstants.swift`. Testes: `WorkoutAnalysisTests/AboveExpectedTests.swift`.

Compara o treino com a média dos treinos iguais usados na nota (até 4), só os de formato parecido (ver "Treino em blocos"). Precisa de pelo menos 2 (`aboveExpectedMinimumComparisons`). Ritmo acima do alvo nunca conta aqui: continua em "corrigir".

| Sinal | Quando aparece | Constante |
| --- | --- | --- |
| FC no mesmo ritmo | FC média dos blocos ativos pelo menos 3 bpm menor que a média dos treinos iguais, com velocidade igual ou até 2% menor | `aboveExpectedHeartRateMargin`, `sameSpeedTolerance` |
| Queda de FC na recuperação | queda média do pico do bloco até a recuperação de pelo menos 25 bpm e 5 bpm maior que a média dos treinos iguais | `goodRecoveryDrop`, `aboveExpectedRecoveryMargin` |

No detalhe do treino, cada sinal vira um tópico ↗ do card Análise, com o valor de hoje e a média dos treinos iguais.

Quando um sinal aparece, o item equivalente sai da lista: "FC menor que antes" no primeiro, "Boa recuperação" no segundo.

## Esforço

Arquivos: `WorkoutAnalysis/SessionEffort*.swift`; na tela, `App/Workouts/Detail/SessionEffort*.swift`. Testes: `WorkoutAnalysisTests/SessionEffortTests.swift` e, no app, `SessionEffortTextTests.swift`, `SessionEffortSnapshotTests.swift`.

A seção "Esforço" do detalhe da corrida mostra uma frase, a comparação, o gráfico "Ao longo do treino" (Ritmo ou FC, um por vez) e o tempo na FC alvo. Ela só compara o começo com o fim quando a distância e o alvo são os mesmos. Aquecimento, recuperação, volta leve e strides ficam fora; passo ativo de até 100 m solto conta como stride quando há bloco maior.

| Caso | Quando | O que mostra |
| --- | --- | --- |
| Contínua | um bloco ativo, ou blocos seguidos com o mesmo alvo, distâncias diferentes e sem descanso entre eles; também a corrida sem plano | 1ª × 2ª metade em distância, a partir de 3 km. Ritmo sem as pausas; o 1º km fica fora da FC da 1ª metade. Bloco contínuo parado antes do fim compara as metades do que foi feito |
| Blocos iguais | 2 ou mais blocos com a mesma distância e o mesmo alvo | primeiro × último bloco completo. Com menos de dois completos, diz isso e não compara |
| Tiros curtos | todos os blocos de até 2 min e iguais (400 m, subidas de 200 m) | ritmo e FC máxima do primeiro × último tiro. Sem faixa de FC e sem tempo na FC alvo; abre no gráfico de ritmo |
| Blocos diferentes | distância ou alvo muda | só a frase com quantos trechos ficaram no alvo; o resultado de cada bloco está na seção Blocos. Bloco de até 2 min fica sem FC e fora do tempo na FC alvo; quando todos são curtos, mostra a FC máxima |

| Regra | Valor | Constante |
| --- | --- | --- |
| Ritmo parecido | diferença menor que 3 s/km, o mesmo limite do efeito de subida. De 3 a menos de 6 s/km, "um pouco" mais lento ou mais rápido | `paceNoticeable`, `paceClear` |
| FC estável | diferença menor que 3 bpm, o mesmo limite de "FC subindo" | `heartRateNoticeable` |
| "Do primeiro ao último" | só quando todos os blocos completos ficam dentro de 6 s/km; senão a frase fala só do primeiro e do último | `paceClear` |
| FC alvo do bloco | alvo de FC do passo ou, com alvo de pace, a zona do ritmo mais próximo (`TrainerZones.zone(forPace:)`, com os ritmos atuais do treinador) nas zonas pelo limiar do dia. Sem zona conhecida, não há faixa nem tempo na FC alvo | `updateEffort` |
| VO2 | alvo de pace na Z5 é julgado só pelo ritmo: a FC demora a chegar à Z5 mesmo em tiros de 1,5 km. Sem faixa de FC e sem tempo na FC alvo, e a seção abre no gráfico de ritmo. Passo com alvo de FC explícito mantém a faixa | `paceOnlyZone` |
| Tempo na FC alvo | abaixo, no alvo e acima, só dos blocos completos (na contínua, do que foi feito) e sem as pausas | `targetTime` |
| Gráfico | eixo pelo tempo de corrida, com cada parada de mais de 10 s entre amostras contada como 10 s. Ritmo: média móvel de 500 m, um ponto a cada 100 m; com um ponto do treino guardado a cada 5 s, janela menor mostra ruído. Bloco com menos de 3 km fica com um traço no ritmo médio. Tocar no gráfico mostra o ritmo e a FC médios do km (ou do bloco) tocado, pelas voltas de 1 km do relógio quando existem; sem elas, a amostra que cai na virada do trecho é dividida entre os dois lados. Para cima é mais rápido | `sessionEffortSlices`, `paceTrace`, `kilometerMarks`, `paceWindowMeters`, `paceStepMeters` |

Quando os blocos têm alvo, o resultado deles ("Os três blocos no alvo.") vai no título do treino e a frase da comparação fica na seção. Sem blocos com alvo, a frase é o título e não se repete na seção.

A frase nunca atribui causa. "Ver zonas em detalhe" abre o tempo em zona pelo relógio e pelo limiar; quando as zonas do relógio divergem, o aviso diz de quantos bpm e em que zona do relógio o treino teria ficado mais tempo.

## Subida e descida

Arquivos: `WorkoutAnalysis/Elevation*.swift`. Testes: `WorkoutAnalysisTests/ElevationPaceTests.swift`.

| Regra | Valor | Constante |
| --- | --- | --- |
| Fonte | altitude que o relógio grava, somada por km | `ElevationCounter` |
| Ruído do altímetro | só conta mudança de pelo menos 2 m | `elevationNoise` |
| Desnível que conta | pelo menos 5 m de subida ou de descida no km | `elevationMinimum` |
| Custo da subida | cada 1% de subida deixa o ritmo 3,3% mais lento | `climbCost` |
| Ajuda da descida | cada 1% de descida deixa o ritmo 1,8% mais rápido | `descentGain` |
| Citar o km | efeito de pelo menos 3 s/km | `elevationEffectSeconds` |

Equivalente no plano = ritmo ÷ (1 + 3,3 × subida/distância − 1,8 × descida/distância). Ritmo constante, perda de ritmo, causa de bloco incompleto e, na análise detalhada, queda a partir do km X e saída rápida usam o equivalente no plano. O texto do treinador da análise detalhada recebe a subida e a descida de cada km com desnível. As voltas curtas de tiros não têm o desnível calculado e seguem pelo ritmo real.

Treino ajustado ao percurso (o envio ao Garmin registrou um percurso, ver "Percursos" em `prescricao.md`) não recebe esse desconto: os alvos dos passos já vieram ajustados à altimetria, e cada passo do relógio vira um bloco comparado com o próprio alvo. Os blocos casam com os trechos enviados pela distância prescrita acumulada (`courseTargets`, em `WorkoutAnalysis/CourseReview.swift`). Descida mais rápida que o alvo ajustado vira ponto de atenção ("Descida mais rápida que o alvo ajustado", `courseDescentFaster`), sai dos negativos e cita a mesma descida da volta seguinte quando ela ficou no alvo ("Na volta 2 você segurou em 4:51/km."); se a parte seguinte é a ida da sobra, e não uma volta completa, o texto diz "Na passagem seguinte". É a mesma descida quando, na parte seguinte do trajeto, ela começa no mesmo ponto (até 50 m de diferença, `sameDescentMeters`), tem a mesma inclinação (até 0,5 ponto percentual, `sameDescentGrade`) e nenhuma das duas está no retorno. Descida na ida ou no retorno de um trajeto com virada é citada como "da ida" ou "da volta para a largada", sem número de volta e sem comparação. Descida mais lenta e subida fora do alvo seguem como bloco fora do alvo. No Feito, a seção "Alvo ajustado ao percurso" mostra quantos trechos ficaram no alvo, a subida com maior ajuste comparada com o alvo plano e a tabela da volta 1 (as outras partes abrem em "Ver volta N", "Ver ida" ou "Ver retorno"). Testes: `WorkoutAnalysisTests/CourseReviewTests.swift`.

## Clima

Arquivos: `LoopCore/RunWeather*.swift`, `App/Workouts/Weather/RunWeatherText.swift`. Testes: `LoopCoreTests/RunWeatherTests.swift`, `WorkoutAnalysisTests/WeatherAnalysisTests.swift`, `AppTests/RunWeatherTests.swift`.

Temperatura, ponto de orvalho e sol são só informação. Não mudam o alvo do bloco, o grupo dos itens, a nota, o limiar, a previsão das provas nem o treino que vai para o relógio. Só o vento entra na análise (seção "Vento").

| Regra | Valor | Constante |
| --- | --- | --- |
| Fonte | Open-Meteo, na coordenada da largada arredondada a 0,1°, média das horas que o treino cobre. Até 85 dias, endpoint de previsão; antes disso, arquivo | `ActivityWeatherConstants`, `WEATHER` |
| Treinos preenchidos | corridas ao ar livre dos últimos 120 dias, até 40 consultas por sincronização. A busca roda depois das notas em toda sincronização em primeiro plano, na aba Plano, no aviso de fim de treino, depois do FIT adiado e, na sincronização em segundo plano, só para os treinos cujo FIT acabou de ser processado (com a nota desses treinos refeita em seguida). Abrir o app ou o detalhe de um treino busca de novo quando alguma corrida ainda espera o clima, mesmo sem sincronização nova; sem corrida esperando, não consulta. Resposta sem dados tenta de novo depois de 6 h; sem rede ou com erro 5xx, tenta de novo na próxima atualização. Esteira e treino sem GPS ficam sem clima | `backfillDays`, `requestsPerRefresh`, `retryInterval`, `AppModel.refreshWeather`, `AppModel.refreshAwaitedWeather` |
| Espera pela nota | a nota de uma corrida ao ar livre espera o clima até 1 h depois do fim do treino (início + duração). Depois disso, sai sem o ajuste de vento e o cabeçalho do detalhe mostra "Nota sem o ajuste de vento. Ela é refeita quando o clima chegar." Quando o clima chega, a chave da nota muda pelo vento e ela é recalculada | `scoreWaitAfterEnd`, `ScoreReadiness`, `ScoreStore.weatherToken` |
| Abafado | ponto de orvalho de 18 °C ou mais | `RunWeatherBandConstants.muggyDewPoint` |
| Sol forte | radiação solar média das horas do treino de 400 W/m² ou mais | `RunWeatherConstants.sunnyRadiation`, `RunWeather.isSunny` |

O detalhe da corrida mostra os graus e uma frase com orvalho, "abafado", "sol forte" e vento ("Dia abafado (orvalho 21 °C) e sol forte."), em cor neutra. O clima de cada treino tem versão (`weatherVersion`); a versão 2 trouxe vento e sol, e os treinos dos últimos 120 dias são consultados de novo.

## Vento

Arquivos: `WorkoutAnalysis/Wind.swift`, `WorkoutAnalysis/AssessmentConditions.swift`. Testes: `WorkoutAnalysisTests/ConditionsAnalysisTests.swift`.

| Regra | Valor | Constante |
| --- | --- | --- |
| Fonte | vento a 10 m do Open-Meteo, média das horas do treino (direção pela média dos vetores) | `ActivityWeatherConstants.fields` |
| Altura de quem corre | vento a 10 m × 0,75 | `windHeightFactor` |
| Direção do trecho | pelas posições do FIT, a cada 5 m percorridos | `minimumHeadingMeters` |
| Custo | 0,25% × (m/s contra)²; a favor devolve metade | `headwindCost`, `tailwindShare` |
| Bloco com alvo de ritmo | mais lento que o alvo e dentro dele sem o vento conta como no alvo. Mais rápido continua fora do alvo | `rescueWindSlowed`, `WorkoutBlock.conditionsFactor` |
| Item "Vento contra do km X ao Y" | km seguidos com efeito de pelo menos 3 s/km, no grupo esperado | `windEffectSeconds` |
| Km a km | seta, velocidade na altura de quem corre e ritmo sem vento quando o efeito passa de 3 s/km, contra ou a favor | `KilometerWindBuilder` |

## Largada e véspera

Arquivos: `App/Workouts/Detail/DayConditionBuilder.swift`, `WorkoutAnalysis/AssessmentConditions.swift`, `Narrative/NarrativeConditions.swift`.

Entram como "Causa provável" em fora do alvo (mais lento ou FC acima), incompleto, perda de ritmo e deriva. Não mudam a nota nem o grupo do item.

| Sinal | Quando conta | Constante |
| --- | --- | --- |
| Sono | menos de 6 h, ou nota abaixo de 60 | `shortSleepSeconds`, `lowSleepScore` |
| HRV | última noite abaixo da faixa equilibrada | — |
| Body Battery | máximo da manhã abaixo de 40 | `lowBodyBattery` |
| Véspera | tiros, limiar ou longão no dia anterior; também dia de pernas no MFIT (pelo menos 50% das séries em pernas) | `PreviousDayLoad` |

## Dinâmica de corrida

Arquivos: `WorkoutAnalysis/AssessmentConditions.swift`.

| Regra | Valor | Constante |
| --- | --- | --- |
| Fonte | cadência e tempo de contato com o solo do FIT, em blocos de 5 s | `FITSample.cadence`, `stanceTime` |
| Onde | bloco ativo de pelo menos 15 min; em corrida livre, o treino inteiro | `formMinimumSeconds` |
| Comparação | último terço contra o primeiro, com o ritmo igual ou até 2% mais lento | `formSpeedTolerance` |
| Item "Forma caindo no fim" (atenção) | cadência caindo pelo menos 3 passos/min ou contato com o solo subindo pelo menos 4% | `cadenceDrop`, `stanceRise` |

A versão 4 do processamento do FIT passou a guardar a cadência, o contato com o solo e a posição de cada bloco de 5 s. Só as corridas dos últimos 120 dias são processadas de novo (`SyncConstants.reprocessWindowDays`).

### Tempo por zona no período

Arquivos: `Insights/ZoneShift.swift`, `App/Evolution/Summary/EvolutionZonesView.swift`. Testes: `ZoneShiftTests`.

- Mostra a parte do tempo de corrida em cada zona no período e no período anterior de mesmo tamanho. No Plano, a comparação é com os dias antes do plano.
- As zonas são as calculadas pelo limiar (`thresholdZoneSeconds`), as mesmas do detalhe do treino. As do relógio mudam quando a FC de cada zona é alterada nele, e a comparação entre períodos mostraria essa troca. Sem FC de limiar calculada, todas as corridas usam as zonas do relógio (`runZoneSeconds`), sem misturar as duas fontes.
- Sem histórico que cubra o período anterior inteiro, aparece só o período atual.
- Mais tempo em Z1 e Z2 conta como melhora; mais tempo em Z3, Z4 e Z5, como piora. Diferença menor que 3 pontos percentuais entre os valores inteiros fica sem cor (`ZoneShiftConstants.minimumChange`).

### Previsão das provas

Arquivos: `App/Races/Weather/`, `Reports/ReportBuilder.swift`. Testes: `AppTests/RunWeatherTests.swift`.

- Os esforços que alimentam a previsão (melhor 1 km, melhor 5 km, sessões de limiar e VO2, provas) entram pelo tempo real, sem ajuste de clima.
- **Média ponderada:** limiar 1,0, prova 1,0, melhor 5 km 0,7, VO2 0,4 (só até 5 km), melhor 1 km 0,3; na maratona o limiar cai para 0,5. O peso diminui com a idade até zerar em 150 dias (prova, 365). De cada tipo entra só o melhor esforço (`RaceConstants.kindWeight`, `blendedPrediction`).
- **Limiar e VO2 de cada data:** cada um entra como um esforço só, com a mediana dos últimos 8 treinos do tipo em 150 dias, datado do mais recente. Com 4 treinos, um limiar só mudava a previsão de 10 km em mais de 30 s. O limiar em blocos de até 2,5 km (`WorkPace.fractioned`) conta 5 s/km mais lento, a mesma correção do treinador, porque o descanso deixa o pace mais rápido que no bloco longo. O limiar vira tempo de 10 km com 8 s/km a menos e o VO2 vira tempo de 5 km com 4 s/km a mais. No gráfico e na comparação com o começo do período, cada dia usa os treinos que já existiam naquela data (`trainingEffortHistory`). Como VO2 só entra o treino de tiros com "VO2", "tiro" ou "intervalado" no nome (`isVO2SessionByName`): tiros curtos, subidas, pace-alvo, ritmo de prova, ritmo específico, fartlek e longão com blocos ficam fora, porque não são feitos no ritmo de VO2 e deixariam as previsões de 1, 3 e 5 km mais lentas ou mais rápidas sem mudança de forma. O fartlek fica fora porque o treinador o prescreve por esforço, sem alvo de pace, "sem virar outro treino de qualidade". A previsão muda a cada limiar, VO2 (até 5 km) ou prova; rodagem leve não mexe nela, a não ser por um melhor 1 km ou 5 km que a deixe mais rápida.
- **Trecho de corrida só melhora a previsão:** o melhor 1 km e o melhor 5 km podem vir de um treino leve, então só entram quando preveem um tempo mais rápido que a média de prova, limiar e VO2. Sem nenhum desses três, valem sozinhos (`supportingKinds`).
- **Fórmula de Riegel:** expoente 1,06 até a meia. De um esforço de até a meia para uma prova maior, sobe aos poucos até 1,08 na maratona, porque o 1,06 é otimista nessa distância (`raceEquivalent`, `marathonExponent`).
- A Evolução mostra a previsão de 1 km, 3 km, 5 km, 10 km, meia maratona e maratona (`MetricKind.predictionKinds`), todas pela mesma fórmula. A de 1 km é a menos confiável, porque a fórmula extrapola mal para provas curtas.
- Cada previsão compara com o RP da mesma distância (`EvolutionText.recordComparison`): mais rápido que o RP sai "★ 7 s abaixo do RP 3:38" em dourado; mais lento, "1 s acima do RP" em cinza; empate, "igual ao RP"; sem RP, "sem RP ainda".
- Comparação com a Garmin (`GarminComparisonText`, `Insights/GarminPredictionComparison.swift`): só 5 km, 10 km, meia e maratona. A fonte é o Race Predictor da Garmin (`/metrics-service/metrics/racepredictions/daily`), um valor por dia, buscado a cada sync (dois anos na primeira vez, depois desde o último dia salvo menos 3). Diferença = Garmin − loop, em palavras: "17 s mais rápida que o loop", "mais lenta", "igual ao loop". No detalhe, a faixa do período usa a diferença dia a dia contra a média de 7 dias do loop, e o gráfico dessas quatro distâncias não mostra pontos diários. A legenda do gráfico são botões que ligam e desligam cada linha (loop, Garmin, loop há 1 ano, Garmin há 1 ano e provas); em 1 km e 3 km, só as do loop e as provas. Ao abrir, só loop, Garmin e provas aparecem; a escolha fica salva e vale para as seis distâncias, e a última linha ligada não pode ser desligada. Com a Garmin desligada, a página esconde "Hoje: loop × Garmin" e a faixa do período, e a linha "Há 12 meses" só aparece com alguma linha de há 1 ano ligada, mostrando só as ligadas. O balão do toque também mostra só as linhas ligadas.
- Prova com horário de largada e local (primeiro ponto do GPX ou a cidade, convertida em coordenada no aparelho) mostra o clima do dia nas horas da largada até a chegada prevista: graus, orvalho, horas e fonte, em cor neutra. O clima não muda a previsão nem o tempo-alvo.
- Até 16 dias antes vale a previsão do tempo, guardada por 3 h. Antes disso, a média das mesmas horas e data nos últimos 5 anos, guardada por 24 h (`RaceWeatherConstants`).
- A estratégia de ritmo por km usa sempre o tempo-alvo da prova.
- O app não projeta a previsão até o dia da prova. Prova, meta, checklist, relógio e relatório da semana usam a previsão de hoje, e ela congela na véspera como tempo-alvo (`strategyTarget`, `freezeEveTargets`).
- "Forma no dia" (`fitnessOutlook`): fitness e fadiga saem da carga desde o primeiro dia buscado (730 dias no Hoje, 455 na prova), a mesma conta da Evolução e do relatório; só a série mostrada fica nos últimos 120 dias. A projeção até a prova repete a média dos últimos 28 dias, reduzida no polimento.
- "Estou pronto?" (`RaceChecklistExtras`): longão, ritmo de prova e ensaio dependem do bloco. Antes de ele começar, ficam como "começam com o bloco, em <data>" e não contam como falta nem atenção (`waitingForBlock`).
- A média de km das últimas 4 semanas usa as semanas corridas antes de hoje, dentro ou fora do bloco (`recentAverage`).
- Na Evolução, a distância da prova-alvo vem primeiro e as outras em ordem crescente (`EvolutionDistances`). A linha vai do começo do período até hoje.
- **Mudança no período, na Evolução e na página da distância:** até 0,5% do tempo do começo do período, "estável" (a mesma margem do indicador de previsão, `InsightsConstants.margins`). Acima disso, "10 s mais rápida" ou "1min36 mais lenta".
- **Linha do gráfico:** um dia entra na linha quando a previsão muda mais de 0,06% e mais de 0,5 s de um dia para o outro (`predictionHistory`). A linha é contínua e passa pelo começo do período, por esses dias, pelos dias de prova e por hoje (`EvolutionForecastSeries.line`), sem degraus. O gráfico marca as provas (com "prova" embaixo) e hoje. Tocar ou arrastar para o lado mostra um balão com a data e a previsão daquele dia, sem o treino. O balão para nos dias que a linha marca, porque entre eles a linha é uma curva e pode se afastar da previsão real do dia.
- **Página da distância:** a prova-alvo abre a página da distância padrão (`MetricKind`) quando a diferença é de até 0,1%; senão, abre a própria página (`EvolutionDistances.route`, `RaceForecastModel`). O gráfico inclui o alvo e o recorde na escala (`ForecastChartData.scale`).
- **Escala do gráfico:** a faixa de tempo tem no mínimo 1,6% da previsão de hoje, para uma mudança de poucos segundos não parecer grande (`EvolutionForecastSeries.scale`).

### Gráficos dos indicadores

Arquivos: `Insights/MetricSeries.swift`, `App/Evolution/Detail/`, `App/Explanations/`. Testes: `MetricSeriesTests`, `ExplanationTests`.

| Indicador | Pontos | Linha |
| --- | --- | --- |
| Pace na Z2, VO2 máx, cadência, contato com o solo, oscilação, força em subida e desacoplamento | cada corrida | mediana das corridas dos últimos 28 dias (`runTrendDays`). A média de 7 dias pegava de 1 a 4 corridas, e um treino só mexia na linha |
| Pace de limiar | cada treino de limiar, com os 5 s/km dos blocos curtos | mediana dos últimos 8 limiares, a mesma da previsão. Sem treino de limiar, usa o pace das corridas na FC de limiar, com a regra das corridas |
| FC de repouso, HRV, sono e Body Battery | cada dia | média de 7 dias. Começa quando há 7 dias de histórico |
| Fitness, volume mensal, carga leve, tempo em Z1 e Z2 e previsões | sem pontos, porque já somam vários dias | média de 7 dias |

- A linha usa as corridas e os dias anteriores ao período. Assim o primeiro ponto não é um treino solto.
- Valor atual, média e mudança no período saem da linha: último ponto menos o primeiro. Mínimo e máximo saem dos pontos. Nos indicadores sem pontos, os quatro saem do valor diário.
- O VO2 máx do mostrador, da checklist da prova e do indicador da Evolução é o da linha.
- Contato com o solo não aparece como melhora nem piora (`EvolutionConstants.lowerIsBetter`), porque [os estudos](https://pmc.ncbi.nlm.nih.gov/articles/PMC11127892/) não acharam ligação dele com o gasto de energia.
- Cada detalhe explica o que o indicador é e o que ele melhora na corrida (`MetricExplanationConstants`). As outras telas abrem a explicação no "i" ao lado do título, no próprio lugar, sem modal (`DSExplainedTitle`, `ExplanationConstants`).

### Ritmo na mesma FC

Arquivos: `Insights/SameEffort.swift`, `Insights/ChangeChance.swift`, `App/Evolution/SameEffort/`. Testes: `SameEffortTests`, `SameEffortTextTests`.

Responde "estou melhorando?" no topo da Evolução. Não muda zonas, nota nem prescrição.

| Regra | Como funciona |
| --- | --- |
| Treinos | rodagem e limiar pelo nome do treino (`effortGroup`). Prova, ritmo de maratona, tiros e corrida sem nome ficam fora. Uma rodagem com a distância de uma prova cadastrada conta como rodagem |
| Dados do treino | ritmo e FC média dos blocos ativos de 800 m ou mais, sem strides, com o vento descontado do ritmo. O primeiro minuto de cada bloco fica fora da FC, que ainda está subindo: sem isso, a FC média de um bloco de 1 km sai 3 a 5 bpm mais baixa, e a de um bloco de 5 km, só 1 |
| Relação entre ritmo e FC | uma reta com os treinos de rodagem e limiar do período juntos: quantos bpm a FC sobe por m/s a mais (`beatsPerSpeed`). Não supõe que a FC é proporcional à velocidade. Se o erro da inclinação passa de 25% dela, a tela não compara |
| Ritmo na mesma FC | a velocidade do treino é levada por essa reta até a FC média dos últimos treinos do grupo |
| Comparação | média das 8 primeiras rodagens do período contra as 8 últimas; no limiar, 6 contra 6. Um treino nunca entra nos dois grupos |
| Quando mudou | compara a FC que cada treino teria no mesmo ritmo. Só muda com 90% de chance ou mais de a diferença passar de 1% da FC (t de Student). Senão, "sem mudança clara" |

- **Com fonte:** a FC no mesmo esforço varia perto de 3% entre dias, a menor mudança que importa é perto de 1%, e a média de vários testes reduz o acaso ([Buchheit, 2014](https://pmc.ncbi.nlm.nih.gov/articles/PMC3936188/)). A velocidade numa FC fixa acompanha o condicionamento, melhor em FC alta que em FC baixa ([revisão de 2022](https://pmc.ncbi.nlm.nih.gov/articles/PMC9940993/)).
- **Sem fonte direta:** os 90%, o tamanho dos grupos (8 e 6), o limite de 25% e o primeiro minuto (o mesmo corte de `ThresholdEstimate`). As duas fontes tratam de teste padronizado; nenhuma valida a comparação em treino livre.
- **Simulação:** com a variação de 3,3 bpm entre treinos e nenhuma mudança de forma, a rodagem dá "mais rápido" em 1% a 2% das vezes, mesmo quando o ritmo dos treinos muda até 20 s/km. Uma queda real de 5 bpm aparece em 78% das vezes.
- **Limite:** o calor não é descontado. Uma volta de pausa no começo do período aumenta a diferença, porque a FC sobe nas primeiras semanas.

**Fôlego no longão:** quanto a FC sobe, no mesmo ritmo, do km 3–8 para o km 10–15, em longões de 15 km ou mais. A FC do segundo trecho é levada ao ritmo do primeiro pela reta acima, para um final mais forte não esconder a perda; sem a reta, vale a relação entre velocidade e FC. O valor é a mediana dos 4 últimos do período; até 5%, "você segura bem". É um estado: a tela não diz que melhorou nem piorou, porque o valor varia muito de um longão para outro. Os 3 km do começo ficam fora porque a FC ainda está subindo. A medida vem de um [estudo com 82.303 maratonistas](https://link.springer.com/article/10.1007/s40279-022-01680-5); os 5% são [referência de treinador](https://www.trainingpeaks.com/blog/aerobic-endurance-and-decoupling/), e os trechos e o número de longões não têm fonte direta. Vento, calor e subida não são descontados.

## Provas do Garmin

Arquivos: `GarminAPI/GarminRaceEvents*.swift`, `App/Races/Garmin/`. Testes: `GarminAPITests/GarminRaceEventsTests.swift`, `AppTests/GarminRaceSuggestionTests.swift`.

- Fonte: eventos de prova de corrida (`itemType` "event", `isRace`) do calendário do Garmin nos próximos 12 meses, lidos ao abrir a tela Provas, com cache de 1 h. Eventos repetidos entre meses são juntados pelo id.
- Vêm nome, data, horário de largada, distância e percurso, quando o Garmin tem. A prioridade entra como C; meta e cidade ficam com o atleta.
- Sugestão: só aparece se não houver prova no app no mesmo dia com distância até 10% diferente, e se o evento não foi importado nem ignorado.
- Adicionar abre o cadastro preenchido; prova com percurso baixa o GPX e tira a cidade do ponto de partida.
- Mudança de data, largada ou distância no Garmin depois de importar aparece como aviso, com "Atualizar" e "Manter". Nada muda sozinho.
- O vínculo com o evento e as provas ignoradas ficam no aparelho (`GarminRaceLinkStore`). O app só lê o calendário do Garmin.

## Recorde pessoal e meta cumprida

| Regra | Valor | Onde |
| --- | --- | --- |
| Distâncias | 1 km, 3 km, 5 km, 10 km, meia maratona e maratona, as mesmas das previsões da Evolução | `PersonalRecordsConstants.distances` |
| Corrida inteira | distância entre 99% e 103% da distância do recorde; o tempo em movimento é ajustado para a distância exata | `wholeRunLow`, `wholeRunHigh` |
| Melhor trecho | 1, 3, 5 e 10 km e meia maratona pelas amostras do FIT, interpolando o início do trecho; buraco maior que 30 s entre amostras não vale. Sem amostras, 1 e 5 km usam o melhor trecho da Garmin | `bestSegment`, `segmentMaximumGap` |
| Recorde | mais rápido que o melhor tempo dos treinos anteriores na mesma distância. Empate não conta | `PersonalRecords.timeline` |
| Primeira vez | sem tempo anterior na distância: "Primeira meia maratona", não "Recorde" | `RecordHit.isFirst` |
| Quase recorde | até 2% acima do recorde, sem recorde no treino: "a 8 s do recorde" | `nearShare` |
| Treinos antigos | o histórico não gera aviso; os selos da lista e do detalhe valem para todo o histórico, comparando cada treino com os anteriores | `PersonalRecordsStore` |

- **Aviso de treino:** com um recorde ou uma meta, o título nomeia a distância ou a meta. A meta de tempo conta como cumprida em qualquer corrida na distância dela que bata o tempo, prova ou não, como na tela de Metas. Com vários, conta ("3 recordes e 2 metas") e o corpo lista todos, do mais longo ao mais curto.
- **Lista:** pílula dourada "★ RP 5 km" ou "★ 3 RP" e borda dourada no card; meta cumprida em lime ("✓ Meta", "✓ 2 metas"). Se as pílulas não cabem, sai o chip "estruturado"/"do plano".
- **Detalhe:** card de recordes com o tempo, a diferença e os recordes anteriores na distância em barras; com vários, uma linha por recorde.
- **Compartilhar:** item "Recorde e meta" em Mostrar, ligado quando há recorde. O tempo do recorde fica dourado com "RP". O formato "Recorde" só aparece com recorde.
- **Evolução:** recorde dos últimos 7 dias fica dourado com "novo", e tocar na linha abre o treino.
- **Cor:** o dourado do recorde (`BrandColors.record`) tem matiz 50° e luminosidade 1/φ (61,8%) no tema escuro, mais amarelo que o âmbar de atenção (40°), para os dois não se confundirem.

Arquivos: `WorkoutAnalysis/PersonalRecords*.swift`, `App/Workouts/Records/*`, `App/Background/WorkoutNotice*.swift`. Testes: `WorkoutAnalysisTests/PersonalRecordsTests.swift`, `AppTests/WorkoutNoticeRecordsTests.swift`, `AppTests/RecordSnapshotTests.swift`.

## Nota do treino

| Parte | Peso | Onde |
| --- | --- | --- |
| Execução (feito contra o prescrito) | 50 | `WorkoutAnalysis/WorkoutScore*.swift` |
| Intenção (zona e ritmo de cada bloco) | 25 | idem |
| Eficiência (`cost` no código, contra os treinos iguais) | 25 | idem |

Cada bloco pesa pelo papel que tem no treino (`WorkoutAnalysis/BlockRole.swift`):

| Regra | Valor | Onde |
| --- | --- | --- |
| Bloco curto | ativo de até 200 m (strides, acelerações, fechamento de 200 m) ou com menos de 25% da distância do maior bloco ativo e alvo de pace não mais rápido que o dele. Bloco mais rápido que o maior é o estímulo do treino e conta como principal: os 2 km finais do longão com final forte, os passos de 1 km do progressivo. O 1 km de um limiar 3 + 2 + 1 km passa de 25% e também é principal. Se todos os blocos são curtos, todos contam como principais | `minorBlockIndices`, `shortRepMaxMeters`, `minorShareOfLongest` |
| Execução | só os blocos principais, pesados pelo tempo. Bloco curto feito fica de fora; bloco curto não feito conta, para o treino interrompido não sair com nota cheia | `executionItem` |
| Repetição curta por esforço | passo ativo repetido, sem pace e com menos de 90 s (subidas de 200 m; no passo por distância, o tempo da repetição inteira no ritmo feito) é julgado pelo que foi feito: inteira vale o crédito todo, incompleta vale a fração feita e não feita vale 0. Alvo de FC nesse passo é ignorado, porque a FC não sobe a tempo. Strides ficam de fora. Na tela, o pedido é "por esforço" e o feito é o tempo médio | `openingShortHeartRateSteps`, `isShortRep`, `effortRepIndices`, `heartRateMinimumSeconds` |
| Mais rápido que o alvo | até 3% mais rápido que o limite rápido conta como no alvo. Acima disso, o crédito cai em linha reta até 0 com 10% mais rápido | `fasterCredit`, `fasterTolerance`, `fasterZeroCredit` |
| Intenção | aquecimento e desaquecimento pesam metade do tempo deles. Bloco ativo com menos de 90 s sai, porque a FC não sobe a tempo; ele é julgado só pelo pace | `easyPartsWeight`, `heartRateMinimumSeconds` |

Em treino ajustado ao percurso, o bloco de descida mais rápido que o alvo conta como no alvo na execução: a descida rápida é só ponto de atenção e não tira nota. O desnível não é descontado de novo (ver "Subida e descida").

Comparação com até 4 treinos iguais (`maxComparisons`). Treino planejado é igual a outro quando o nome bate sem o dia da semana e a data: "Corrida fácil seg 16/11" compara com "Corrida fácil qua 11/11". Um dia da semana cortado no fim do nome pelo limite do Garmin também sai (`WorkoutTitle.comparisonKey`).

A eficiência igual à mediana dos treinos comparados vale 12,5 dos 25 pontos; 5% melhor vale 25 e 5% pior vale 0 (`costMedianShare`, `costSaturation`). Treino feito como pedido, com a eficiência de sempre, fica em 87 ou 88.

**Como a nota foi calculada:** a tela mostra os mesmos dados que formam os pontos (`ScoreDetail`, em `WorkoutAnalysis/ScoreDetail*.swift`, guardado com a análise). Execução lista cada bloco com o alvo e o feito; com mais de 6 blocos, os que ficaram no alvo e são iguais viram uma linha e os outros aparecem com o número. Intenção lista cada parte com o limite de FC: máximo no fim da Z2 para aquecimento, desaquecimento e treino leve por FC, mínimo no começo da Z2 para bloco com alvo de pace, e a faixa do alvo para bloco com alvo de FC. Eficiência converte cada treino comparado para a FC que ele teria no ritmo deste (velocidade deste ÷ eficiência daquele); o "seu normal" é a mediana e os extremos da escala são as FCs que valem 0 e 25 pontos. Com vento descontado em algum deles, a tela avisa. Textos em `App/Workouts/Detail/ScoreDetail/`. Testes: `ScoreDetailTests.swift` e, no app, `ScoreDetailTextTests.swift`.

Corrida sem treino planejado compara só com corridas também sem treino planejado e que não são prova, com distância até 20% diferente, nos últimos 90 dias.

### Corrida livre

Corrida livre é a corrida sem treino prescrito (sem nome de treino e sem passos na prescrição do FIT) que não é prova (`RaceIndex.category(of:)`, em `Insights/RunCategory.swift`). Ela não tem nota de 0 a 100: o app não calcula a nota e, onde a nota apareceria (lista de treinos do Mês, Hoje › último treino), mostra o chip neutro "livre". Nota guardada antes dessa regra continua no banco, mas não aparece nem entra em conta nenhuma.

| Regra | Valor | Onde |
| --- | --- | --- |
| Comparação | as mesmas corridas parecidas da nota: corridas livres com distância até 20% diferente, nos últimos 90 dias, até 4 | `WorkoutAnalysisContext.comparisonCandidates` |
| Eficiência | velocidade (com o ajuste do vento) ÷ FC média, contra a mediana das corridas parecidas, a mesma conta da eficiência da nota | `freeRunEfficiency`, `WorkoutAnalysis/FreeRunEfficiency.swift` |
| Resultado | ↗ mais eficiente, ↘ menos eficiente ou = estável quando a diferença fica dentro de 2% | `FreeRunEfficiencyConstants.stableShare` |
| FC no mesmo ritmo | a FC média da corrida contra a FC que as corridas parecidas teriam no mesmo ritmo (velocidade ÷ eficiência mediana) | `expectedHeartRate` |

- **Detalhe:** a data leva "· corrida livre" e a frase-resposta é distância e pace ("8,0 km a 5:31/km."), mais a diferença de FC contra as corridas parecidas ("FC 6 bpm acima das corridas parecidas."). Embaixo, a raia "Eficiência" diz contra quantas corridas a comparação foi feita ("contra 4 corridas livres de 7 a 9 km nos últimos 90 dias") e a raia "FC no mesmo ritmo" mostra as duas FCs. Sem corrida parecida ou sem FC, sai a comparação e a frase fica com distância, pace e a FC média, quando houver.
- **Aviso de corrida nova e resumo no Strava:** a linha de eficiência ("↘ 5% menos eficiente") entra no lugar de "nota X". Sem comparação, sai só a nota.

### Nota de prova

Uma corrida é prova quando é o resultado de uma prova cadastrada ou, se a prova ainda não tem resultado e não foi desvinculada à mão, quando cai no dia dela, inclusive hoje, com distância até 10% diferente da prova (`RaceIndex.race(for:)`). Essa margem vale só para a nota; o vínculo automático (`autoLinkRaces`) continua com 4% e só liga depois do dia. Prova tem regra própria (`scoreRace`, em `WorkoutScoreRace.swift`), mesmo quando tem nome de treino:

| Parte | Peso | Regra |
| --- | --- | --- |
| Execução | 50 | Pace feito (duração ÷ distância medida) contra o pace do alvo (alvo ÷ distância da prova). Alvo é `frozenTargetSeconds` e, sem ele, `goalSeconds`. No alvo ou mais rápido vale 50; cai em linha reta até 0 com 10% mais lento (`raceSlowMargin`). Sem alvo, fica de fora. |
| Intenção | 25 | Fração dos km completos (a partir de 950 m) com pace a até 5 s/km da referência (`racePaceTolerance`). Referência é a mesma estratégia da tela da prova: o Pace Pro escolhido e, sem ele, a estratégia do app pelo alvo congelado. Sem estratégia, vale o pace do alvo. Sem km completos, fica de fora. |
| Eficiência | 25 | Eficiência contra até 4 provas anteriores de distância até 20% diferente, de qualquer data. Sem prova anterior, fica de fora. |

A chave guardada de uma prova inclui distância, alvo e pace de referência por km, então a nota é refeita quando a meta ou a estratégia mudam.

A nota só aparece quando o treino tem tudo o que pode ter (`ScoreReadiness`): o FIT processado, ou desistido depois de 5 falhas, e o clima do horário quando é corrida ao ar livre com GPS dos últimos 120 dias. Enquanto falta, a lista, o Hoje e o detalhe mostram "Calculando a nota" com o motivo, e o aviso de corrida nova com a nota e o resumo no Strava esperam. A primeira etapa do aviso ("Corrida registrada", com distância, tempo e pace do Apple Saúde) não depende da nota e sai antes. A comparação com treinos iguais não entra na espera: quando não existe treino igual, ela não chega nunca.

Quando falta alguma parte (sem prescrição, sem FC, sem zonas ou sem treino igual para comparar), a nota é calculada com as partes que existem e vai no máximo a 95 (`incompleteScoreCap`). Só treino com as três partes chega a 100.

A versão da nota está em `AnalysisConstants.scoreVersion` (9, desde que a repetição curta por esforço conta pelo que foi feito). A chave guardada inclui o vento de cada treino, então a nota é refeita quando o clima chega. Testes: `WorkoutScoreTests.swift`, `RaceScoreTests.swift`, `ComparisonTests.swift`, `RaceDetectionTests.swift` (`RaceIndexTests`) e, no app, `ComparisonSelectionTests.swift`.

## Motivo do treino da Garmin

Arquivos: `Insights/PlannedRunReader.swift`, `PlannedRunReason.swift` e `PlannedRunReasonText.swift`. Testes: `InsightsTests/PlannedRunTests.swift`.

| Regra | Valor |
| --- | --- |
| Tipo do treino | pelo nome (prova, longão, limiar, VO2, rodagem) e, sem nome conhecido, pela zona do alvo. Longão também a partir de 15 km ou 75 min |
| Tipo não reconhecido | o motivo diz que o treino enviado não informa o objetivo |
| Ritmo | "Do seu treinador, no treino enviado pela Garmin". Compara o meio da faixa com a faixa de limiar vigente: dentro, mais rápido ou mais lento. Sem plano do loop ou com limiar estimado, sem comparação |
| Sem alvo de ritmo | "O treino não traz ritmo." Com alvo de FC, "O treino não traz ritmo, só a faixa de FC." |
| Treino enviado pelo treinador do loop | usa o motivo do próprio treinador |

## Nota de dificuldade

Arquivos: `Insights/TrainerDifficulty*.swift`, `App/Trainer/Difficulty/`. Testes: `InsightsTests/TrainerDifficultyTests.swift` e, no app, `TrainerDifficultyTextTests.swift`.

A nota do treino diz como o treino foi executado; a dificuldade diz o que ele pede, em duas leituras separadas: a intensidade (quão forte) e a carga (quanto pesa, com o volume). Aparecem antes (prevista) e depois (feita). É só leitura: o treinador não muda o plano por elas.

| Regra | Valor | Constante |
| --- | --- | --- |
| Tempo por zona previsto | zona de cada passo por `TrainerZones.zone(_:in:)`; passo sem zona (trote, recuperação em movimento) e descanso parado contam como Z1. Tempo do passo pelo pace do meio da faixa, a mesma estimativa do tempo por etapa (`RunTimeEstimate`). Trecho do treino fora dos passos conta como Z2 | `untargetedZone` |
| Tempo por zona feito | `thresholdZoneSeconds` da corrida, as zonas pelo limiar vigente, as mesmas da prescrição. Várias corridas no mesmo dia somam | `TrainerRun.zoneSeconds` |
| Intensidade | só a distribuição do tempo, sem a duração. Forte: Z4 + Z5 ≥ 10% do tempo. Moderado: Z3 + Z4 + Z5 ≥ 10% (e não forte). Leve: o resto | `hardFromZone`, `moderateFromZone`, `intensityShare` |
| Carga | TRIMP por zona (Edwards): minutos em cada zona × peso da zona, Z1 = 1 até Z5 = 5 | `zoneWeights` |
| Carga do treino | carga ÷ 35, arredondada, entre 1 e 10. Escala fixa, sem histórico: uma rodagem de 10 km dá 3, um longão de 20 km em Z2 dá 6 | `workoutScale` |
| Carga da semana | carga da semana ÷ 125, arredondada, entre 1 e 10 | `weekScale` |
| Motivo da diferença | quando a intensidade feita muda ou a carga difere 2 pontos ou mais: a zona que mais mudou em minutos (só Z3 a Z5 quando a intensidade mudou), com "Mais forte que o previsto", "Mais leve que o previsto", "Custou mais que o previsto" ou "Custou menos que o previsto". Com o dia abafado (orvalho de 18 °C ou mais), entra "Calor de 29 °C, dia abafado." | `reasonGap` |

O treino previsto que vem da Garmin usa a mesma conta (`TrainerDifficulty.planned`). Pausa conta como Z1, aquecimento e desaquecimento sem alvo como Z2 e acelerações sem alvo como Z5. A carga não aparece quando um passo de trabalho não tem alvo, um passo termina no botão ou o alvo não cai numa zona conhecida.

Corrida sem FC (Strava sem relógio, sensor que falhou) fica só com a prevista: o Feito mostra "sem FC" e a barra prevista. Força não entra.

**Semana.** Prevista = soma das cargas previstas dos treinos de corrida da semana, sem a rodagem opcional, como no km planejado. Feita = soma da carga dos dias com corrida (a prevista daquele dia quando a corrida não tem FC) e da prevista dos dias que ainda vêm, hoje incluído enquanto não foi feito; dia que passou sem corrida conta zero. Treino movido de dia (adiar, reorganizar semana) conta no dia planejado com a corrida casada, e o dia que recebeu a corrida não conta de novo. A frase agrupa os dias por intensidade, com o longão à parte, e compara a carga com a média das semanas fechadas com FC entre as últimas 8 (`averageWeeks`); com menos de 4 dessas semanas, a frase não cita a média (`minimumAverageWeeks`).

**Onde aparece.**

- Dia Planejado: logo abaixo do título, a carga em número grande ("5/10") com "carga, forte" e a barra de 10 segmentos em verde. Uma frase explica a carga quando ela parece contradizer a intensidade: treino forte com carga até 3 (`lowLoad`) diz os minutos em Z4 e Z5 e a duração; treino leve com carga 6 ou mais (`highLoad`) diz a zona e a duração. Treino em subida diz também que a carga conta só tempo e zona, sem o esforço das pernas na subida e na descida. A frase não muda a conta.
- Dia Feito: ao lado do anel da nota, a carga feita em número grande e as barras feita e prevista (50% de opacidade), cada uma com o número e a intensidade escritos ("4 · moderado", "3 · leve"), mesmo quando a intensidade é igual. Sem FC, só a linha prevista e "sem FC" embaixo. O motivo da diferença vem embaixo. Aparece quando a corrida está casada com um treino do plano.
- Quadro da semana: barra de 10 segmentos embaixo do nome do treino. Treino a fazer mostra a carga prevista; treino feito mostra as duas barras e "feita M · prevista N". Corrida sem FC mostra só a prevista; dia perdido, folga e corrida fora do plano ficam sem barra. A barra usa a cor da zona do treino, e a intensidade e a zona vão escritas embaixo com o valor ("Moderado · Z3 · carga 7/10"); no treino feito, a intensidade é a da corrida. A zona do treino (`TrainerZones.mainZone`) é a mais alta entre os trechos contínuos e os blocos principais; aquecimento, desaquecimento, tiros de repetição e strides não contam. Sem etapa principal, vale o tipo: VO2 é Z5, limiar Z4 e o resto Z2. A prova usa a zona do ritmo de prova: Z3 a partir de 30 km e Z4 abaixo disso. O treino feito usa a zona do planejado. Acima do quadro, o bloco "Carga da semana" traz a carga N/10, os km feitos e planejados, a barra da semana, "prevista M" e um traço verde na média das últimas 8 semanas. A média só aparece com 4 semanas ou mais de dado e não aparece em semana passada.

Cores: leve usa a Z2; moderado e forte são exceções da sequência áurea (ver `docs/design/cores.md`).

## Análise detalhada

Arquivos: `Insights/DetailedAnalysis*.swift`, `DetailedComparison*.swift`, `DetailedKilometers*.swift`. Tela: `App/Workouts/Detail/Detailed*.swift`. Texto e blocos da tela: `App/Workouts/Narrative/`. Testes: `InsightsTests/DetailedAnalysisTests.swift`, `DetailedComparisonTests.swift`, `DetailedBlocksTests.swift`, `AppTests/DetailedNarrative*Tests.swift`.

| Regra | Valor |
| --- | --- |
| Treinos parecidos | até 8, nos últimos 90 dias |
| Fora do padrão | treino parecido com pace a 10% ou mais da mediana dos parecidos, com pelo menos 3 deles. Aparece no gráfico com losango vazado e a data na legenda, e não entra na média nem na contagem do cabeçalho |
| Título | o resultado contra a média dos parecidos. A métrica que mais mudou, em passos de 5 s/km e 3 bpm, vai primeiro; dentro dos dois passos é "No seu padrão". "Mais rápido" e "mais baixa" como recorde pedem pelo menos 3 parecidos. Menos de 80% do planejado vira "Ficou abaixo do plano." |
| Melhor ou pior | decidido depois de arredondar: pace no segundo, FC no bpm. Diferença zero é "igual à média". Pace mais lento em rodagem é neutro |
| Distância | com treino prescrito, compara com o planejado; sem prescrição, com a média dos parecidos. O planejado é a distância do treino no plano do loop; sem ela, a soma das etapas gravadas pelo relógio |
| Ordem da página | título e números, "Em resumo", "Como o treino evoluiu", "O que a FC mostra", "O que este treino trabalhou", "Bloco a bloco" ou "Km a km", "Comparado com os anteriores", "No contexto dos seus treinos", "Na sua meta", "O que saiu bem" e "Para o próximo treino assim". No iPad, blocos ou km e "Comparado" ficam na coluna da direita e o resto, na esquerda, na mesma ordem (`DSInterleavedColumns`). Seção sem dado não aparece. A legenda de quem escreveu e as fontes aparecem uma vez, no fim |
| Comparado com os anteriores | tabela montada pelo app, nunca pelo Gemini: este treino em destaque e até 3 anteriores, com data, formato da série principal (ou distância), pace e FC. Primeiro os parecidos, do mais novo para o mais antigo; sobrando lugar, os do mesmo tipo marcados como "outro formato", que não entram em média nem em conclusão. Com parecidos, o gráfico Pace, FC e Distância vem antes da tabela, e o texto depois dela: um ponto por treino com o valor e a data, haste até a média tracejada e este treino em destaque. "hoje" só aparece quando o treino é de hoje. Pace e FC melhores ao mesmo tempo "pode indicar" gasto menor, nunca certeza |
| O que este treino trabalhou | o objetivo do tipo de treino nas palavras do plano (`DetailedPurpose`, com os textos de `TrainerEngineReasonText`), o tempo somado nos tiros ou no trecho forte (sem blocos, o tempo correndo), o tempo em Z4–Z5 e o efeito aeróbico com a palavra da tela do treino feito. Prova e treino de ritmo sem nome conhecido ficam sem objetivo |
| Na sua meta | só com meta de tempo cadastrada. Compara o ritmo do treino, ou dos blocos, com o da meta. Em rodagem e longão, diz que mais lento é o esperado. Não promete resultado de prova. Qualquer corrida na distância da meta (de 99% a 105% dela, com o tempo ajustado para a distância exata, a mesma conta da tela de Metas: `timeAtGoalDistance`) que bate o tempo diz "meta batida", também no aviso do treino e na pílula "✓ Meta" da lista. O "ainda não", com quanto faltou, só aparece em prova (vinculada, no dia da prova cadastrada ou com "prova" no nome): uma rodagem de 10 km mais lenta que a meta não diz nada sobre ela |
| Bloco a bloco | só em treino com blocos, no lugar do "Km a km". Aquecimento (com os strides), cada série e desaquecimento, com pace ou FC média, alvo e texto próprio. Série é a sequência de tiros de mesma distância e mesmo alvo. Uma barra por tiro na cor lisa da zona do alvo, com a faixa do alvo tracejada no Ritmo. Em FC, sem faixa |
| Strides no fim | em corrida sem blocos, pace, FC e distância da comparação contam só o trecho antes dos strides, em tempo em movimento, neste treino e nos anteriores. Vale para título, cartões, tabela, gráfico, texto e pedido do Gemini, que recebe também a distância total. O treino aparece como "10,4 km + strides". A distância contra o planejado continua com a corrida inteira |
| Km a km | só em corrida sem blocos (rodagem, longão, prova; longão com blocos de ritmo conta como longão). Uma linha por km, com a barra na cor da zona do pace do treino e o valor escrito. Barra mais longa é mais rápida (ou FC maior), a mais curta tem 50% da largura e a escala cobre pelo menos 20 s ou 15 bpm. O tracejado é a média do treino. Km com mais subida que descida e efeito de 10 s ou mais traz a subida e o equivalente no plano embaixo; a pausa aparece no km em que aconteceu, com a duração. O trecho final incompleto entra a partir de 100 m, só na tela: queda, deriva e saída rápida usam apenas km completos. Os strides do fim ficam numa linha própria, com o pace médio ou a FC máxima, e o descanso entre eles não conta como pausa. |
| Item com dois números | os dois entram numa frase do texto, como "O pace foi de 4:31/km (km 1–9) para 4:51/km (km 10–12)". Não há barras. Os textos explicam em frase inteira, sem "(desvio padrão)" nem "(mediana)". Item de treino completo só aparece abaixo de 95%, porque o número da distância já mostra |
| Semana antes do treino | "um pouco" entre 5% e 10%; acima de 20% pede ajuste |
| Prontidão nos parecidos | só há diferença a partir de 5 pontos percentuais |
| Queda a partir do km X | km pelo menos 8 s/km mais lento que a mediana dos km anteriores, confirmado por 4 s/km no resto; só depois do km 3. O pace de cada km conta só o tempo em movimento (amostras a mais de 0,5 m/s): pausa planejada entre blocos e parada curta com o relógio gravando não entram no km (`detailedSplits`) |
| Tipos com regra de queda e de deriva | longão, rodagem, tempo e prova, só sem blocos (ver "Treino em blocos") |
| Deriva normal | até 5%, medida a partir do km 4, ignorando o km 1 |
| Saída rápida | primeiros 5 km, com margem de 4 s/km contra os parecidos que não quebraram |
| Queda cedo | antes do km 10 |
| Prontidão baixa | abaixo de 60 |
| Semana pesada | 20% acima da média das 4 semanas anteriores |
| Completo / aceitável | 95% / 80% do planejado |
| FC no mesmo ritmo | longão e rodagem, com pelo menos 3 treinos |
| Limites da tela | até 6 itens e 3 recomendações |
| Texto do treinador | escrito pelo Gemini com a chave da pessoa, pela Apple Intelligence ou montado pelo app, nessa ordem, com os mesmos números (ver "Texto do Gemini") |
| Recomendação de gel | só quando houve queda e a distância, feita ou planejada, passa de 1h15 no ritmo do treino, o mesmo mínimo da sugestão de gel (ver `prescricao.md`); o gel vai 1 km antes da queda, e nunca antes de 30 min de corrida |

### Treino em blocos

Treino de qualidade com blocos é julgado pelos blocos. Da corrida inteira, só a distância total e a carga entram. Corrida contínua (rodagem, longão, prova) continua por km.

| Regra | Valor | Onde |
| --- | --- | --- |
| Treino em blocos | prescrição com passo ativo, classificada como tempo ou tiros, e nome sem longão, rodagem, regenerativo ou leve. Longão com blocos de ritmo de prova e rodagem com strides continuam por km | `WorkoutAnalysis/BlockWork.swift` (`blockWork`, `isBlockWorkout`) |
| Rodagem com strides | repetição em que todo passo ativo repetido tem até 100 m, o tamanho dos strides do plano, e a soma desses passos é de até 1.000 m (6 × 100 m) não conta como tiros: a corrida segue pelo nome (rodagem, longão) e, sem nome, nem as voltas ativas repetidas viram tiros. Subidas de 6 × 200 m e 8 × 200 m continuam tiros. Na análise por km (queda, pace e FC por km, deriva), a corrida termina onde começam os strides do fim, porque as voltas andando entre eles contam como tempo em movimento. A página do treino planejado usa a mesma regra: em rodagem com strides, a linha embaixo das etapas não dá ritmo de primeiro e último tiro | `classifyRun`, `stridesMaxRepMeters`, `stridesMaxTotalMeters`; no planejado, `PlannedStep.isAccelerations` |
| Strides dentro do treino | o repeat que segue a regra acima ganha numeração própria ("Stride 1", "Volta do stride 1"). Os tiros começam do 1 depois dele, e os strides ficam fora do aviso de bloco fora do alvo, da contagem de tiros no alvo, da consistência dos tiros e das barras da série no compartilhamento | `buildBlocks`, `WorkoutBlock.strides` |
| Strides na tela | em "Blocos", os strides são um bloco só, na ordem em que foram feitos: "Strides 6 × 100 m", alvo, pausa, pace médio e um quadradinho por stride. Tocar abre a FC e a pausa de cada um e a nota com o descanso prescrito ("Descanso de 1 min parado entre eles"). Na "Rodagem com subidas", a linha diz "6 × 100 m em subida" e a nota avisa que o pace dela não conta como erro. O bloco só ganha "!" quando sai mais lento que a faixa; mais rápido fica ✓. É só a tela: nota e status da análise não mudam | `WorkoutSectionBuilder`, `StridesSummaryBuilder` |
| Distância do bloco | a partir de 1.000 m em km com até uma casa ("10,4 km", "2 km"); abaixo disso em metros. Vale para a tabela de blocos, o texto da análise, o chat do treino e o resumo do Strava. O último pedaço parcial de um bloco dividido por km aparece como "Últimos 400 m" (arredondado a 10 m) | `WorkoutFormat.blockDistance`, `BlockNaming.kilometerLabel` |
| Bloco único | treino com um só bloco ativo (fora os strides) e nome com rodagem, longão, regenerativo ou prova usa esse nome no lugar de "1º bloco" na tabela e na seção, e no texto: "a rodagem de 10,4 km saiu no alvo", "deriva cardíaca na rodagem" | `BlockNaming.workoutNoun` |
| Limiar fracionado | prescrição com repetição é tempo quando o nome cita limiar, tempo ou progressivo ("ritmo" fica de fora para o ritmo de prova continuar tiros e não entrar no pace de limiar), ou o passo ativo tem alvo na Z4, e o nome não cita tiro, intervalado, ritmo de prova, ritmo específico nem pace-alvo. O resto com repetição continua tiros | `classifyRun` |
| Tipo da corrida feita | nesta ordem: prova, quando a corrida está vinculada a uma prova cadastrada ou foi feita no dia dela com até 10% de diferença na distância (`RaceIndex.race(for:)`); prescrição com repetição (longão quando o nome cita longão, senão limiar fracionado ou tiros, pela regra acima); "ritmo de prova", "ritmo específico" e "pace-alvo" no nome são treino no ritmo da meta e contam como tiros, com ou sem repetição e mesmo com alvo de FC na Z4, para não entrarem no pace de limiar do treinador, na FC de limiar nem no esforço de limiar da previsão; "prova" ou "teste" no nome é prova, mesmo sem prova cadastrada; depois tiro, longão, ritmo/tempo/limiar e rodagem (rodagem, regenerativo, leve, fácil, opcional e média-longa). Sem nome conhecido, alvo em Z4 ou Z5 é tempo, voltas ativas repetidas são tiros e corrida de 14 km ou mais é longão. A distância de uma prova ou de uma meta não faz da corrida uma prova: "Opcional 10 km" com prova de 10 km cadastrada é rodagem. A média-longa é rodagem em qualquer distância | `classifyRun`, `RaceIndex.kind(of:)`, `WorkoutKindConstants` |
| Pace dos blocos | pace de trabalho (`WorkPace`): voltas dos blocos ativos de 200 m ou mais | `workPace(blocks:)` |
| FC dos blocos | média dos blocos ativos ponderada pelo tempo de cada bloco | `BlockWork.heartRate` |
| Texto de cada bloco | pace médio, alvo, tiros no alvo (até 3% mais rápido conta), pace e FC de cada tiro e a recuperação depois dele; aquecimento e desaquecimento separados | `DetailedNarrativeFacts`, `DetailedNarrativeFallback` |
| Texto montado pelo app | conta a evolução. Série regular: menos de 5 s/km entre a mais rápida e a mais lenta. Caiu e voltou, caiu ou ganhou ritmo: diferença de 4 s/km ou mais. FC do primeiro para o último só com 5 bpm ou mais e pace que não explique a mudança. "Um pouco acima do alvo" é até 3% mais rápido que a faixa. O ajuste fica em "Para o próximo treino assim" (`DetailedStepsText`), só em série de 4 repetições ou mais: segurar o 1º (abriu acima do alvo e o ritmo caiu), começar mais contido (caiu sem abrir acima) ou repetir a distribuição (série regular no alvo). Só repetição concluída entra na leitura de ritmo, na FC e no conselho; com a última abandonada, o texto diz que ela não foi completada e não fala em terminar mais forte nem em sobrar ritmo | `DetailedPaceReading`, `DetailedNarrativeSeries` |
| Texto do bloco contínuo | lê só voltas cheias (90% da maior volta ou mais) e diz "última volta cheia" quando a do fim foi descartada. Voltas todas dentro do alvo não viram perda de ritmo. Começar mais contido só com 4 voltas cheias ou mais, bloco completo, alguma volta mais lenta que o alvo e sem peso da subida. A subida pesa quando explica 4 s/km ou mais da perda, ou mais da metade dela. O texto diz "A subida pesou" quando o trecho começa em subida e "O relevo pesou" quando começa em descida | `DetailedNarrativeLaps` |
| Texto da corrida sem blocos | compara as duas metades por km, com 4 s/km de diferença mínima. "A subida explica a maior parte" pede mais da metade da diferença. "Manteve o ritmo" e o conselho de repetir só com menos de 15 s/km entre os km, descontada a subida e fora o km 1; acima disso, diz que as metades saíram quase iguais e que o ritmo variou. Treino de tiros sem blocos não compara metades | `DetailedNarrativeRunning` |
| Pace da linha da meta | o mesmo pace dos blocos da tela, com voltas de 200 m ou mais (strides de 100 m ficam fora) | `WorkoutGoalCheck` |
| Perda de ritmo e deriva | dentro de cada bloco, com os critérios de "Perda de ritmo" e "Deriva cardíaca" da análise do treino (3 voltas cheias ou mais) | `blockLapFindings` |
| Fora do texto | pace médio de todos os km, faixa por km, FC do primeiro ao último km, queda e deriva da corrida inteira. `fadeKm` e a deriva ficam vazios, e o card do treinador não mostra queda | `PreparedRun` |
| Treinos parecidos | compara pace e FC dos blocos, só com parecidos que também têm blocos e formato parecido. No Hoje vale o mesmo, e corrida sem blocos só se compara com corrida sem blocos. No resumo do Strava, o formato só vale para a linha da FC; "Melhor limiar das últimas 6 semanas" continua olhando todos | `DetailedRunPoint`, `isHeartRateComparable`, `LastRunBuilder.sameBase` |
| Formato parecido | a FC de dois treinos só é comparada quando o tamanho típico do bloco (média ponderada pela distância, sem strides) difere até 30% e a pausa média entre blocos até 30 s. 12 × 400 m não se compara com 3 × 1,5 km; 3 + 2 + 1 km se compara com 3 × 2 km. Rodagem, longão e blocos típicos de 5 km ou mais seguem sem esse limite. Vale para "FC menor que antes", "Acima do esperado", evolução do treino, card de evolução do compartilhamento, chat, análise detalhada, Hoje e Strava. A tabela e o gráfico continuam mostrando a FC de cada treino. No treino planejado, a faixa de FC esperada e a FC por tiro usam só os treinos com o formato do plano; sem nenhum, a FC não aparece | `WorkoutAnalysis/BlockFormat.swift`, `App/Workouts/Planned/PlannedBlocks.swift` |
| Fim do treino | no Planejado × feito do treino planejado e, no treino feito, em "Previsto e realizado" quando não há série de tiros iguais, fim contra começo do último bloco ativo (terço final contra o primeiro terço das amostras do bloco). Sem blocos, os últimos 20% contra o meio da corrida | `lastBlockFade` |
| Pace e FC na tela | card Feito do treinador ("Pace nos blocos", "FC nos blocos"), comparação do Treinador × beta, contexto do chat, Planejado × feito, último treino do Hoje e comparação com os parecidos, clima do texto do treino, e-mail e card da semana, "FC menor" do resumo no Strava. O cabeçalho do treino, a lista e o aviso pós-treino continuam com o total | `TrainerRun.blocksPaceSeconds`, `LastRunBuilder.paceSeconds`, `LastRunBuilder.heartRate` |
| No alvo na semana | limiar e VO2 contam no alvo no card e no e-mail da semana com 90% do km e o dia no alvo pela mesma conta do status do treinador. Dia de qualidade fora do alvo não entra em "O que foi bem" | `WeeklyReportBuilder.blocksOffTarget`, `WeeklyReviewDay.offTarget` |
| Dia no alvo | limiar e VO2 ficam no alvo com pelo menos 90% dos metros prescritos dos blocos principais no alvo ou mais rápidos. Blocos curtos (ver "Nota do treino") não entram na conta nem nos "X de Y trechos" dos textos. Corrida analisada antes, sem os metros guardados, segue a conta antiga: todos os blocos ativos no alvo. Bloco feito sem alvo medido (subida) fica fora da conta; quando um deles não foi feito ou ficou incompleto, os feitos entram como no alvo e ele como fora: 6 de 8 subidas dá "6 de 8" | `blockTarget`, `blocksOffTarget`, `TrainerRun.blocksOffTarget`, `mainOnTargetShare` |

Testes: `WorkoutAnalysisTests/BlockWorkTests.swift`, `BlockFormatTests.swift`, `WorkoutKindClassifierTests.swift`, `InsightsTests/DetailedBlocksTests.swift`, `WeeklyReviewTests.swift`, `AppTests/BlocksAnalysisTests.swift`, `TrainerChatTests.swift`, `PlannedBriefingTests.swift`.

## Texto do Gemini

O Gemini escreve as análises e responde às conversas com a chave de cada pessoa. Sem chave, com a opção desligada, sem rede, no limite ou quando a resposta é recusada, quem escreve é a Apple Intelligence, no aparelho, nos parágrafos e nas conversas. Tópicos, passos e partes de bloco, e tudo em aparelho sem Apple Intelligence, ficam com o texto montado pelo app. A conversa não tem texto do app: sem Gemini e sem Apple Intelligence, ela fica indisponível.

Arquivos: `App/Workouts/Narrative/` (`Gemini/` faz a chamada, o custo e os limites; `Apple/` escreve no aparelho; `Pages/` monta semana, Evolução, prova, véspera e ciclo), `App/Workouts/Chat/` e `App/Settings/Narrative/`. Testes: `AppTests/GeminiModelTests.swift`, `GeminiSettingsTests.swift`, `DetailedNarrative*Tests.swift`, `PageTextTests.swift`, `ReadinessWindowTests.swift`, `DetailedAnalysisLossTests.swift`, `InsightsTests/CalculationHistoryTests.swift`, `ChatResponderTests.swift` e `TrainerAskedChangeTests.swift`.

| Regra | Valor |
| --- | --- |
| Chave | uma por conta do app. O sync leva a chave, cifrada no servidor, para os outros aparelhos (`CredentialSyncStore`), e cada um guarda uma cópia no Keychain, sem iCloud (`GeminiConstants.keychainAccount`). Não vai para o log. Vale a última chave salva. Remover tira de todos os aparelhos. Trocar ou remover em um aparelho encerra a pausa nos outros. Sair da conta apaga só a cópia local, que volta no próximo login, e impede que um "Testar e salvar" em andamento grave a chave. "Testar e salvar" consulta o modelo, sem gastar tokens; isso confirma que a chave existe, não que a conta do Google tem faturamento |
| Chamada | do aparelho direto para o Google (`v1beta/interactions`, `gemini-helium`, `store: false`), com a chave no header. Análise: raciocínio médio e até 16.384 tokens de saída. Conversa e Pedir mudança: raciocínio baixo e até 4.096 |
| Custo | US$ 1,50 por milhão de tokens de entrada e US$ 7,50 de saída, com o raciocínio na saída. O app reserva o pior caso antes de chamar e acerta com o uso da resposta. Resposta sem uso, ou perdida no meio, conta o pior caso. Recusa do Google e chamada que não saiu do aparelho não contam |
| Limites | por conta do app: US$ 3,20 por mês; conversa até US$ 1,00, dentro desse total; 40 textos por mês e 3 novos por dia. O dia e o mês viram à meia-noite do Pacífico. Texto de corrida ou prova antiga não conta no limite do dia, mas só sai quando sobra cota do mês para as corridas novas |
| Dois aparelhos | cada um grava o próprio gasto e o app soma os dois pelo sync, cifrado. Antes de um texto, o app sincroniza, reserva e sincroniza de novo: se os dois reservaram o mesmo, vale quem reservou primeiro. Cada texto é gerado no máximo duas vezes. A primeira chamada depois de abrir o app espera um sync e confere de novo opção, chave e limites, também na conversa. As outras mensagens da conversa não esperam; com os dois aparelhos em uso ao mesmo tempo, o limite pode passar no máximo o pior caso de uma chamada |
| Pausa | chave recusada para o Gemini até a pessoa trocar a chave. Conta sem crédito para por 1 hora; excesso de pedidos ou erro do Google, por 10 minutos |
| Texto da Apple não é definitivo | o que a Apple ou o app escreveu continua na fila do Gemini, que escreve quando a rede ou o limite volta |
| Texto da Apple | ela só junta ou reordena as frases do app, um parágrafo por vez. Cada frase precisa aparecer inteira, com as mesmas palavras e na mesma ordem. Duas frases podem virar uma, ligadas por "e" ou "enquanto" (`AppleTextWriter`). Palavra trocada, frase que faltou, três frases emendadas ou texto igual ao do app: vale o do app, sem a legenda da Apple. Na prática, a maior parte dos parágrafos fica com o texto do app |
| Tipos de uso | conversa; treino (resumo e análise detalhada); plano (semana fechada e Evolução); fechamento (prova concluída, véspera e fim de ciclo) |
| Legenda | "✦ escrito pelo Gemini", "✦ escrito em parte pelo Gemini" quando algum trecho foi trocado, "✦ escrito pela Apple Intelligence", "✦ escrito em parte pela Apple Intelligence" ou nada, quando o texto é do app. Na conversa, "Gemini" ou "Apple Intelligence · no aparelho" em cada resposta |
| Conferência | todo número precisa estar nos fatos enviados (`DetailedNarrativeCheck`, `CoachFeedback.accepts`). Horas, minutos e segundos por extenso, lesão, dor, doença e sono só passam se estiverem nos fatos. O tópico ou trecho reprovado é trocado pelo da Apple ou pelo do app, sem derrubar o resto. Na conversa, número fora dos fatos aparece com aviso, como já acontecia no texto da Apple |
| O que nunca vai | nome, local, data, id, nome de prova, sono e HRV de um dia, e corrida do Apple Saúde ou importada do Strava. Número calculado com um treino que não pode sair fica inteiro de fora. O texto que usa um desses números é escrito pela Apple ou pelo app |
| Janela de cada número | o app confere a mesma janela que o cálculo usa (`CalculationHistory`, lida das constantes do cálculo) e tira só o fato afetado (`SharedHistory`). Previsão: 365 dias antes do ponto mais antigo comparado. Ritmo de limiar: 150 dias. Ritmo na Z2, cadência, contato, oscilação, subida e desacoplamento: 28. Volume mensal: 30. Zonas: desde o começo do período anterior; se só ele tiver corrida que não sai, vai a parte de agora. Prontidão: os 28 dias de carga antes do primeiro dia usado (`LoadConstants.chronicDays`). Forma, VO2 máx, recorde e frase geral da Evolução: todo o histórico. Estratégia da prova: a janela da previsão, ou nenhuma quando ela vem só da meta. Sem nenhum indicador que possa sair, a Evolução não pede texto |
| Treino prescrito | distância e ritmo do treino marcado vão como prescrição. Os ritmos atuais do plano e o motivo de cada treino saem das corridas, então seguem a janela da previsão |
| Médias | sono e HRV da semana vão quando todos os dias usados vieram da Garmin. Prontidão da semana, do ciclo e das conversas precisa disso e de nenhuma corrida do Apple Saúde ou do Strava na janela de carga dela, porque a carga pesa 20% da nota. Dia sem registro não vale como permissão |
| Prontidão do dia | só vai com relógio Garmin, com estresse ou Body Battery no dia e sem corrida do Apple Saúde ou do Strava nos 28 dias antes. Sem isso, o contexto do treino planejado é montado sem prontidão, e o motivo de treino que cita prontidão fica de fora |
| Nota na semana | a nota de cada dia e a melhor nota seguem a regra da análise do treino: relógio Garmin e nenhuma corrida do Apple Saúde nem do Strava no histórico, porque a nota compara com treinos anteriores sem limite de data |
| Fora do Gemini | prontidão, motivo e ritmo do treino, notificações e força |
| Desligar ou remover a chave | interrompe os envios. Os textos já escritos continuam |
| Versões anteriores | a rota `POST /api/v1/narratives/generate` do servidor continua atendendo a v1.143.1 e anteriores. O app não a usa mais. Textos salvos no formato antigo continuam abrindo |

### Análise do treino

| Regra | Valor |
| --- | --- |
| Conteúdo | 3 a 5 tópicos para o card; as nove seções da análise detalhada (ver "Ordem da página"); e partes por bloco. "Em resumo" tem de 2 a 4 frases; evolução e FC, até 2 parágrafos; cada parte de bloco, de 1 a 3 frases; cada passo diz o motivo e como fazer. Não muda o plano nem prescreve ritmo, distância ou treino |
| Quando pede | com o app aberto: depois do sync, ao ligar a opção e ao abrir a análise detalhada. Corrida que chega em segundo plano é pedida na próxima vez que o app abrir |
| Texto já aberto | os tópicos do card Análise ficam como estavam quando a pessoa abriu o treino. O texto que chega nesse meio tempo aparece ao voltar da análise detalhada ou na próxima abertura. Na análise detalhada, um aviso diz que o texto está a caminho, e ele entra quando chega |
| Complemento do texto do Gemini | item ou orientação do app que o Gemini não citou aparece embaixo do parágrafo da mesma seção, ou como mais um passo em "Para o próximo treino assim". Frase que só explica ("Até 5% é normal." ou "Nesses dias também teve treino de tiros.") acompanha a frase do número e some junto com ela. O que a tabela ou o gráfico de "Comparado com os anteriores" já mostram não se repete. Uma frase só some quando todos os números dela, com a unidade, já estão em frases sobre o mesmo assunto; na dúvida, aparece. A legenda vira "escrito em parte pelo Gemini". Isso acontece no aparelho e não muda o que vai para o Google (`NarrativeNote`) |
| Elogio à saída | "a saída foi na medida" e "Repita essa saída" só saem com o ritmo constante, todos os tiros no alvo (ou treino sem alvo) e o treino completo. Na corrida sem blocos, também com deriva da FC abaixo de 5%. "Guardou força para o fim" pede treino completo e ritmo equivalente no plano pelo menos 4 s/km mais rápido; sem isso, o texto diz que a descida ajudou |
| Queda escondida pela descida | se o ritmo só cai descontado o desnível, o texto diz que o fim foi mais rápido com a ajuda da descida e dá a queda "descontado o desnível". Se um km antes da queda já tinha sido mais lento que o fim, o texto não culpa o começo |
| Ritmo pedido no bloco | "Você segurou o ritmo pedido" só com alvo de ritmo, um bloco só, média no alvo e voltas constantes ou todas no alvo. Em alvo de FC, o texto fala da FC média |
| FC e ritmo na mesma série | a seção da FC usa a mesma leitura de ritmo da evolução (`DetailedPaceReading`) |
| Tempo em Z4–Z5 | é do treino inteiro, inclusive aquecimento e pausas. Em treino com blocos, sai em frase própria: "No treino inteiro, foram 14:00 em Z4–Z5." |
| Comparação com volume diferente | com ritmo e FC parecidos, mais ou menos tiros, ou 1 km ou mais de diferença, viram "Você fez mais (ou menos) com ritmo e FC parecidos". A diferença para a média dos parecidos aparece só em "Em resumo" |
| Queda nos parecidos | uma nota só: o grupo de quem começou mais rápido ou mais devagar, quando alguém perdeu ritmo; senão, quantos caíram antes do fim |
| Diferença de ritmo | em s/km até 59; a partir de 60, em min/km ("1:30/km mais lento") |
| Seções da análise detalhada | o que o histórico mostra e as orientações entram nas seções. A seção sem dado não aparece, e "Comparado com os anteriores" e "Na sua meta" somem mesmo que o Gemini escreva algo. Começo e queda dos parecidos vão para "Comparado"; semana e prontidão, para "No contexto". Texto salvo antes das nove seções continua valendo: as que faltam saem com o texto do app, sem nova chamada. "Em resumo" e "Como o treino evoluiu" só ficam de fora quando o texto antigo tem resumo |
| Quais corridas | vindas da Garmin, com o `.FIT` processado e a nota pronta. As da semana em que a pessoa ligou a opção em diante são escritas sozinhas. As mais antigas, só ao abrir a análise detalhada |
| Começo da semana | o primeiro dia da semana em que a opção foi ligada, pelo início de semana escolhido em Ajustes. Desligar e ligar de novo mantém a data mais antiga, também entre dois aparelhos (`DeviceSyncConstants.earliestKeys`) |
| Ordem | uma por vez: corrida dos últimos 2 dias, depois a aberta na análise detalhada, depois as outras da semana, da mais nova para a mais antiga |
| O que vai | tipo do treino, distância, ritmo, FC, subida e descida por km, paradas, alvo, recuperações, deriva, temperatura, nota, prontidão do dia e a diferença para o treino parecido anterior (com quantos dias antes). Também vão o objetivo do tipo de treino, o tempo somado nos tiros, o tempo em Z4–Z5, o efeito aeróbico, a diferença para a média dos parecidos e a diferença para o ritmo da meta. Em série: média de pace e FC de cada terço (6 repetições ou mais) ou de cada metade (4 ou 5), quais ficaram dentro, acima ou abaixo do alvo e a queda média da FC nas recuperações. Também vão até 3 treinos anteriores do mesmo tipo nos 90 dias, com o formato e quantos dias antes (a data fica só na tela), os km dos 7 dias antes com a média das 4 semanas e até 2 metas de tempo, sem nome de prova. Bloco sem nenhum fato não vai |
| Apple Saúde e Strava | com relógio que não é Garmin, ou com corrida do Apple Saúde no histórico, a nota e a prontidão ficam de fora (`DetailedNarrativePrivacy`). Corrida do Strava no histórico tira a nota; nos 28 dias antes do treino, tira também a prontidão. O treino do dia seguinte só vai se a semana dele já estiver visível no plano. A prontidão também fica de fora no dia sem estresse nem Body Battery, que só a Garmin preenche. O banco não guarda a origem de cada medida, então um dia com dados dos dois não é reconhecido |
| Par de tiro ou km com ritmo | só é conferido quando a ligação é direta, como em "4º tiro a 3:59/km" (`DetailedNarrativePairs`). Em intervalo ou frase indireta, vale a conferência de que o número existe |
| Custo de um texto | estimativa por tokens, sem medição: perto de US$ 0,05 (3 mil tokens de entrada, 2 mil de texto e 4 mil de raciocínio). A reserva do pior caso fica perto de US$ 0,14 |
| Falha | resposta inválida não é tentada de novo no mesmo aparelho. Conexão perdida no meio tem mais uma tentativa. Sem internet, a tentativa não conta |

### Semana, Evolução, prova, véspera e ciclo

| Texto | Quando o Gemini escreve | Regra |
| --- | --- | --- |
| Semana fechada | uma vez, depois da publicação da semana ou ao abrir a semana fechada. Na tela Semana, o texto fica entre os números e a lista de dias | só a última semana fechada. A anterior mostra o texto salvo. O e-mail da semana usa o texto salvo ou pede o texto antes de sair (ver "Análise da semana no e-mail") |
| Evolução, "O que explica" | na primeira abertura depois que a semana fecha | três tópicos, só no período em que a tela abre. Trocar de período mostra só os tópicos do app, sem consulta e sem o texto salvo; voltar mostra o texto de novo. O texto anterior continua na tela, com a semana dele, enquanto o novo é escrito |
| Prova concluída | ao abrir a prova | leitura e um texto para largada, meio e final, com os mesmos trechos da estratégia (`racePhase`). Prova antiga conta como texto antigo |
| Véspera, "Para amanhã" e "Para hoje" | ao abrir a prova, da véspera até a hora da largada; sem hora cadastrada, até o resultado entrar. O título acompanha a virada do dia com a tela aberta | os ritmos são os da estratégia do app. Se meta, estratégia ou percurso mudar, o texto antigo some e o Gemini escreve no máximo mais uma vez. Subida só aparece com percurso cadastrado e trecho de 2% ou mais |
| Fim de ciclo | ao abrir a análise do ciclo encerrado | o texto explica. O volume do próximo ciclo sai das regras do plano |

### Conversa e Pedir mudança

- A pergunta, as últimas mensagens respondidas pelo Gemini e os dados da tela vão numa chamada. O dado que não pode sair fica de fora e o resto vai. Quando nenhum número das corridas pode sair, a conversa inteira fica com a Apple Intelligence, e a tela avisa.
- "Perguntar", em Ajustar a semana, envia a pergunta ao abrir a conversa. O aviso de que ela vai ao Google fica na tela de ajuste, embaixo dos dois botões.
- Em Pedir mudança, o Gemini só escolhe uma ação da lista que o app já sabe fazer (trocar dias, mudar de dia, encurtar, semana leve, dor, viagem, cansaço, mais tempo, meta) e os dias. O app valida, calcula o ajuste pelas regras de `prescricao.md` e mostra a proposta. Sem entender, o Gemini devolve uma pergunta. Sem Gemini, o app lê o pedido por palavras, como antes.

"Crédito restante" aparece quando a pessoa informa o valor e a data da compra. O saldo é a compra menos o que o app gastou desde o dia dela, com validade de um ano. O aviso é "Crédito acabando." com saldo menor que o limite do mês, "Crédito esgotado." e "Crédito vencido.". O saldo só informa: não bloqueia pedido.

## Texto gerado no aparelho

No card Análise do detalhe do treino, a Apple Intelligence reescreve os tópicos montados por regra quando o Gemini não escreveu (ver "Texto do Gemini"). O modelo do aparelho (Apple Intelligence) escreve o estado geral da Evolução e as leituras dos treinos parecidos. Arquivos: `Narrative/FoundationModelsInsightNarrator.swift`, `Narrative/NarrativeCheck.swift`. Testes: `NarrativeTests/NarratorTests.swift`.

- O texto só usa números que estão nos fatos e no mesmo formato. Um ritmo como `4:53` conta como um número só.
- "Hora", "minuto" e "segundo" só passam se estiverem nos fatos.
- Exclamação reprova o texto, e as instruções pedem para falar com uma pessoa só: "você".
- Se o texto não passa na checagem, o app mostra o texto padrão montado dos fatos.
- O texto aprovado vai pelo sync, cifrado, e os outros aparelhos usam o mesmo. Se dois aparelhos gerarem para os mesmos fatos, vale o mais recente (`GeneratedTextStore`, registro `narrative` no servidor).

O estado geral na Evolução compara hoje com o começo do período escolhido no topo: o início do plano, 6 meses, 1 ano ou 2 anos atrás. Em Tudo, compara com 30 dias depois da primeira corrida, quando o volume mensal já tem um mês completo (`MetricPeriod.comparisonDay`). O título diz a resposta e a referência ("Melhor que no início do plano", "Estável em 6 meses"); sem nenhum indicador comparável, "Sem histórico para comparar".

A frase embaixo do título segue as mesmas regras de pessoa e número. O template (`TemplateInsightNarrator.overallSentence`) fala com "você": "Você melhorou em 4 de 6 indicadores." ou "Você piorou em…". No estado estável não há frase de abertura, porque o título já responde, e o app usa sempre o template. Quando algum indicador piorou, a frase cita até dois, com o número: "O pace na Z2 ficou 4 s/km mais lento." (`OverallFacts.worsenedNote`, montado em `EvolutionText.worsenedNote`). O texto do modelo que trouxer "atleta" ou "vocês" reprova e o app mostra o template.

## Força

Arquivos: `Insights/Strength*.swift`. Testes: `InsightsTests/StrengthTests.swift`.

- Os treinos de força vêm do MFIT. A Garmin só completa a FC e a duração.
- Nomes e textos do MFIT chegam sem tags HTML e com as entidades (`&amp;`, `&lt;`) convertidas. Na carga por exercício, o `<br/>` que separa os exercícios de um biset vira " + " ("Prancha Copenhagen + Oblíquo Alternando com Wall Ball"). Parse em `MFIT/MFITParser.swift`, testes em `MFITTests/MFITTests.swift`.
- Séries por grupo muscular: o músculo principal conta 1 série e o secundário conta 0,5.
- Nível da sessão: 5 e 10 séries por grupo. Nível da semana: 7 e 15.
- Dia de pernas: pelo menos 50% das séries em pernas.
- O dia de pernas do plano do loop usa a regra de perna pesada de [`prescricao.md`](prescricao.md#força). O aviso de limiar, VO2 ou longão no dia seguinte aparece só ao escolher os dias do plano e na sugestão de troca, não no Hoje.
- Minutos de força por dia (Esta semana, no Hoje e no menu lateral): soma das atividades de força de pelo menos 10 min; sem atividade, o tempo previsto dos treinos do dia. Se algum treino previsto não tem tempo, o dia mostra só o ícone.

### Página do treino de força

Arquivos: `Insights/StrengthOverview*.swift`, `App/Strength/Page/` e `App/Strength/Sets/`. Testes: `InsightsTests/StrengthOverviewTests.swift` e `AppTests/StrengthPageTests.swift`.

- **Tempo previsto:** no MFIT, soma de séries × (tempo do exercício ou 4 s por repetição + descanso), arredondada para cima em minutos, a mesma conta da meta de tempo do Apple Watch. A diferença é o bi-set, em que o descanso entra uma vez por volta. Exercício sem repetições nem tempo esconde o número. No plano, é a duração estimada pelo gerador.
- **Volume:** séries × repetições × carga, com os dois lados no unilateral. Só aparece quando todo exercício por repetição tem carga conhecida ou é de peso corporal (equipamento do catálogo ou marcado por quem treina). Exercício por tempo não entra. No treino feito, também some quando sobra série sem exercício correspondente.
- **Origem das séries feitas:** a sessão ao vivo do app de força e, sem ela, as séries que a Garmin tem na atividade. O app guarda o previsto e as séries por atividade, na pasta da conta. A sessão ao vivo tem prioridade.
- **Série da Garmin × exercício:** na ordem do treino, primeiro pelo mesmo exercício e depois pela mesma categoria. Série a mais fica no exercício correspondente. A que não casa com nenhum é contada num aviso e não entra em nenhuma conta.
- **Quadradinho da série:** a carga decide antes das repetições, como no chip do resumo ao vivo. Carga maior que a prevista é acima, mesmo com menos repetições; carga menor é abaixo, mesmo com mais repetições. Com a mesma carga, decidem as repetições (ou os segundos). Sem alvo para comparar, o quadradinho fica neutro.
- **Resumo:** de 1 a 4 tópicos por regra, sem modelo de linguagem: treino completo ou séries que faltaram, recorde (maior carga do dia acima de todos os registros anteriores do exercício), repetições ou segundos que faltaram, carga abaixo e carga acima do previsto. Com só o primeiro e tudo igual ao previsto, entra "Tudo como previsto".
- **Próximo treino:** `LiveStrengthReport.nextLoads`. Some quando já existe uma sessão mais nova do mesmo treino.
- **Músculos:** no previsto, contam as séries previstas; no feito, as séries feitas. Exercício sem músculo definido fica fora do mapa, com aviso.
- **Sem séries registradas:** a página mostra só o previsto, sem volume e sem séries feitas. Sem MFIT nem sessão ao vivo para comparar, mostra só os números da sessão.

## Km planejado da semana

Arquivos: `App/Today/TodayModel.swift` (`plannedWeeks`, card Semana do Hoje, gráfico de volume e e-mail da semana) e `App/Watch/WatchFaceBuilder.swift` (`weekPlannedKm`, km da semana no mostrador, que reaproveita `plannedWeeks`). Testes: `AppTests/WeeklyPublishTests.swift` e `AppTests/WatchFaceBuilderTests.swift`.

O "X de Y km" da semana usa, nesta ordem: o total do plano do treinador para a semana (`sentPlanKilometers`, plano ativo com envio da corrida pelo treinador); o planejado guardado quando a semana fechou ou entrou no histórico (`plannedWeeklyKmFromSteps`); e, sem os dois, a soma dos treinos de corrida da semana no calendário do Garmin. O calendário só cobre a semana que ainda não tem valor guardado, porque o Garmin apaga treino já feito e a soma do que sobrou deixaria o planejado menor que o da semana.

## Análise da semana no e-mail

Arquivos: `Insights/WeeklyReview*.swift`, montado em `App/Trainer/Publish/WeeklyEmailClosedBuilder.swift`. Testes: `InsightsTests/WeeklyReviewTests.swift` e `AppTests/WeeklyEmailTests.swift`.

O e-mail da semana leva a análise da semana fechada em até quatro seções, montadas por regra. Seção sem nenhuma frase sai do e-mail. O texto do Gemini entra primeiro, em "Texto do treinador", e termina com "✦ escrito pelo Gemini"; como o servidor aceita quatro seções, as duas últimas viram uma só. Seção acima de 1.200 caracteres termina na última frase completa que cabe. Isso vale também quando a semana traz "Como está o ciclo".

- **Texto do Gemini:** sem texto salvo da versão atual, o app pede o da semana fechada com a mesma `PageSource`, a mesma privacidade e o mesmo limite da tela, e a tela depois mostra esse texto sem nova consulta. A espera é de até 30 s com o app aberto e 12 s em segundo plano, ou menos quando o iOS já deu quase todo o tempo (`WeeklyTextWaits`). Sem chave, no limite, com falha ou fora do prazo, o e-mail sai com o texto do app. O texto só é pedido de novo quando o próprio e-mail não saiu e vai ser tentado outra vez, no máximo duas vezes. Testes: `AppTests/WeeklyEmailTextTests.swift`.
- **Status do dia:** o mesmo do card Semana do Hoje (`WeeklyReportBuilder`). Feito (≥ 90% do km planejado do dia), parcial (abaixo disso), faltou (planejado sem corrida antes do dia da publicação), a fazer (`upcoming`: planejado sem corrida no dia da publicação ou depois, como a força de domingo quando a semana fecha no sábado), folga e extra (corrida em dia sem planejado). Na semana encerrada à mão, a corrida que não foi feita entra como faltou, mesmo no dia da publicação ou depois. Dia a fazer não aparece em "O que não fechou" e o km dele sai do planejado na conta do volume (90% e "Faltaram X km").
- **Força da semana fechada:** cada atividade de força casa com no máximo uma sessão planejada. Primeiro com uma sessão do mesmo dia; a que sobra casa com a sessão pendente mais próxima da semana, e o feito mostra o dia em que foi ("qui · 40 min · FC 98"). Sessão sem atividade no dia da publicação ou depois fica a fazer (`upcoming`) e não conta como não feita. O resumo, a análise e o `closed.strength` usam essa mesma contagem.
- **O que foi bem:** volume com ≥ 90% do planejado ("Corrida quase completa: 66,6 de 68 km", ou "Volume completo" a partir de 100%), com "e as N corridas feitas" quando o número de corridas alcança o planejado; sem plano, o total e o número de corridas. Limiar e VO2 com status feito ficam "no alvo". Longão feito. Melhor nota da semana com o tipo e o dia, entre os treinos prescritos e as provas. Força completa quando todas as sessões planejadas tiveram atividade de força no dia.
- **O que não fechou:** "Nenhuma corrida na semana" sem corrida. Dias que faltaram, pelo tipo e dia. Longão parcial ("parou no km X") e outro dia parcial com feito e planejado. Volume abaixo de 90% do planejado só aparece quando nenhum dia faltou. Força: quantas sessões planejadas ficaram sem atividade.
- **Carga e recuperação:** prontidão média dos dias da semana, HRV média da semana contra a faixa equilibrada do Garmin (`hrvBalancedLow`–`hrvBalancedUpper` do último dia que tem a faixa), sono médio das noites com sono registrado. Carga aguda: soma da carga de treino (`activityTrainingLoad`) da semana contra a da semana anterior; variação abaixo de 3% é "estável". O ACWR no domingo (`acuteChronicRatio`) fica "dentro do limite" até 1,3, o mesmo limite de `signalLoadRatio` da semana leve por sinais. Dado que falta tira só a frase dele.
- **O que muda na semana N de T:** (T = semanas do plano) o resumo da versão do plano criada no fechamento, quando ela mudou treinos; o volume da semana nova contra o planejado da fechada ("sobe para", "desce para", ou "se mantém em" com diferença abaixo de 0,5 km); e o longão quando o título muda.

## Gamificação: sequência, nota da semana, conquistas e desafio

Premia seguir o plano. Km além do planejado, dias seguidos correndo e ritmo absoluto não contam na sequência, na nota da semana, no desafio nem nos selos do plano. A exceção são os selos do histórico, que somam o que já foi corrido. Tudo é calculado no pacote; o app só monta as telas.

Arquivos: `Insights/PlanStreak*.swift`, `Insights/PlanBadges*.swift`, `Insights/HistoryBadges*.swift`, `Insights/PhaseChallenge*.swift` e `Insights/PhaseChallenges.swift`. Telas em `App/Gamification/`. Testes: `InsightsTests/PlanStreakTests.swift`, `InsightsTests/PlanBadgesTests.swift`, `InsightsTests/PhaseChallengesTests.swift`, `InsightsTests/PhaseChallengeHistoryTests.swift`.

A semana aqui é a do plano (segunda a domingo, `TrainerWeek.start`), a mesma do motor. Na tela da semana, que segue a opção de primeiro dia em Ajustes, a nota mostrada é a da semana do plano que contém a semana exibida (`week(displayedFrom:)`).

### Semana no plano e sequência

| Regra | Valor | Constante |
| --- | --- | --- |
| Volume | corrida da semana ≥ 80% do planejado (soma dos treinos da semana, inclusive o perdido que saiu ao reorganizar, sem a rodagem opcional, que pode ser pulada; ou `plannedMeters` sem treinos) | `PlanStreakConstants.volumeShare` |
| Treinos fortes | todos no alvo: limiar e VO2 (inclui pace-alvo e ritmo de prova, que são desses tipos) com status feito, como no placar de "fortes no alvo"; longão fechado (`longClosed`: ≥ 90% sem pausa além das planejadas e, em blocos, sem queda, o mesmo critério do motor). A corrida de cada treino é a do motor: atividades do dia somadas e, sem corrida no dia, a do mesmo tipo feita em dia de folga ou rodagem da mesma semana (ver "Corrida do treino" em `prescricao.md`) | `TrainerEngine.status`, `TrainerEngine.longClosed` |
| Força | atividades de força de pelo menos 10 min na semana ≥ metade das sessões planejadas (arredondado para cima). Sessão do MFIT conta sempre, menos nos dias de pausa do MFIT (`MFITPauses`, desde a segunda-feira da semana em que a pausa começa); sessão do treinador só nos dias em que o plano de força está ativo (`StrengthPlan.isActive(on:)`), sem os 3 dias antes da prova e o dia dela. Num dia com duas sessões, contam até duas atividades; nos outros, uma. Vale também para a parte de força da nota, o selo de força e o "falta força" | `PlanStreakConstants.strengthShare`, `PlanStrengthSchedule` |
| Semana leve e folga | contam igual, cada uma contra o próprio planejado | — |
| Sem plano ativo | a semana não entra no histórico: pausa a sequência, não zera nem soma | — |
| Plano encerrado no meio da semana | a semana avalia só os dias até o encerramento (`endedOn`, ou a data da prova), como `activeWorkouts`, e fecha no dia seguinte. Sem treino nesses dias, a semana não entra no histórico | `PlanStreak.lastActiveDay` |

Só semanas fechadas entram na sequência. Sequência atual: semanas no plano seguidas a partir da última fechada; uma semana do plano que não conta zera. Recorde: a maior sequência do histórico. No último dia da semana, o card Semana do Hoje mostra a semana como fechada só quando a corrida planejada do dia já foi feita ou o dia é de folga; enquanto ela está a fazer, a semana segue em andamento. A semana em andamento aparece como volta aberta no card do Hoje, com o que falta para fechar: longão (o de sábado sem corrida continua pendente no domingo, porque pode ser feito no domingo), treinos fortes pendentes, sessões de força até a metade e km que os treinos restantes não cobrem.

O histórico de semanas fica salvo por conta (`gamification.weeks`, sincronizado entre aparelhos pela união das preferências). Quando a mesma semana tem dois resultados, vale o melhor: conta se algum contou, e a nota maior.

O app só analisa a fundo (pausas, queda de pace, blocos no alvo) as corridas dos últimos 28 dias. Para a semana não mudar sozinha depois disso, a gamificação guarda a análise de cada corrida do plano enquanto ela está nessa janela (`gamification.analyses`, por atividade, `PlanRunAnalyses.frozen`) e usa a guardada depois. Corrida que chega atrasada entra na próxima abertura, ainda dentro da janela. Cada análise guarda quando foi feita (`analyzedAt`); a análise nova só substitui a guardada quando o resultado muda e não tem menos campos preenchidos, para um aparelho sem a análise completa não apagar a do outro. A exceção é a versão do cálculo (`version`, `PlanRunAnalysisConstants.analysisVersion`): quando o cálculo muda, a análise de versão maior substitui a guardada mesmo com menos campos (a queda de pace que deixou de existir, por exemplo), e na união entre aparelhos a versão maior ganha antes da data. Análise guardada sem versão conta como versão 0. O teto da Z2 do desafio também fica guardado por semana (`gamification.ceilings`, com a hora em que foi visto): a semana atual usa o teto de hoje, e a semana que fechou fica com o último teto que viu. Semana sem teto guardado usa o atual. As duas listas sincronizam pela união, como o resto da gamificação, e descartam o que é de antes do plano. Com duas versões da mesma corrida ou da mesma semana vindas de aparelhos diferentes, vale a mais recente, e os dois aparelhos gravam a mesma lista.

### Nota da semana

| Parte | Peso | Como |
| --- | --- | --- |
| Execução | 40% | média das notas dos treinos prescritos e das provas da semana. Corrida livre não entra (`TrainerRun.isFree`) |
| Volume | 25% | feito ÷ planejado, limitado a 100% |
| Força | 20% | sessões feitas ÷ planejadas, limitado a 100% |
| Sono | 15% | média das noites da semana (mínimo 3) contra a média dos 60 dias anteriores (mínimo 14), a mesma referência do sinal de sono da semana leve. Sem déficit, 100; cada 45 min abaixo tira 50 pontos |

De 0 a 100. Parte sem dado sai e os pesos das outras são redistribuídos. O título da nota é "Ótima semana" (≥ 85), "Boa semana" (≥ 70), "Semana regular" (≥ 50) ou "Semana abaixo do plano", seguido do primeiro problema: longão encurtado, treino forte fora do alvo, força atrasada ou volume abaixo do plano.

Histórico das últimas 5 semanas em barras. **Acima do esperado** (↗ em `ready`, a mesma cor da seta do grupo "Acima do esperado" do treino): nota pelo menos 10 pontos acima da média das até 4 semanas anteriores, com pelo menos 2 para comparar (`aboveExpectedMargin`, `aboveExpectedMinimumWeeks`), a mesma lógica de comparação do treino. A nota fica no topo da tela Semana e vai no e-mail da semana (`closed.weekScore`).

### Conquistas

Página Conquistas, aberta pela Evolução, com duas abas: **Plano**, com os selos do bloco (plano ativo ou o último plano), e **Histórico**, com os selos de tudo o que já foi corrido. O número do topo soma as duas. Sem plano, a página abre no Histórico. O bloco é identificado pela segunda-feira da primeira semana do plano: Ajustar plano, edição e semana leve refazem só as semanas de hoje em diante e mantêm as anteriores, então a chave só muda com plano novo. Cada selo ganho tem data e abre o treino que o gerou. A aba Plano separa os selos em três grupos (`PlanBadgeBoard`): **Ganhos**, pela data; **Em aberto**, com a próxima primeiro e as outras pelo progresso; e **Não dá mais neste plano**, para o selo que fechou sem ser ganho (limiar ou VO2 fora do alvo na fase, longão sem outro planejado dessa distância, semanas de força que não cabem mais, semana leve fora do plano ou prova passada). Selo em aberto mostra o feito e o total; semana leve e meta da prova, que não têm progresso, mostram a semana e o dia da prova (`dueDay`).

| Selo | Ganha quando | Constante |
| --- | --- | --- |
| Longão X km | primeira corrida do bloco em dia de longão (ou classificada como longão) com ≥ 98% de X. X são os múltiplos de 5 km a partir de 10 entre o menor e o maior longão planejado | `longFirstKm`, `longStepKm`, `longReachShare` |
| Limiares/VO2 no alvo na fase | todos os limiares (ou VO2) da fase com status feito. Um fora do alvo fecha o selo daquela fase | — |
| N semanas de força | N semanas fechadas com todas as sessões de força feitas (4, 8, 12, até o tamanho do plano) | `strengthMilestones` |
| Semana leve | semana leve fechada que contou como semana no plano sem passar de 110% do planejado | `lightCeilingShare` |
| Meta da prova | um esforço do bloco na distância da meta (±1%) no tempo da meta ou abaixo | `goalDistanceTolerance` |
| Recorde | recorde pessoal (não a primeira vez) no bloco em 1, 5, 10 e 15 km, meia ou maratona | `recordDistances` |
| N semanas seguidas no plano | N semanas fechadas seguidas que contaram como semana no plano (4, 8, 12, até o tamanho do plano). Usa o histórico de semanas salvo, como a sequência | `streakMilestones` |
| Semana com nota 90 | semana fechada do plano com nota da semana ≥ 90. Em aberto, mostra a melhor nota | `greatScore` |
| 4 semanas com nota 85 | 4 semanas fechadas seguidas com nota ≥ 85 | `steadyScore`, `steadyWeeks` |
| Plano concluído | o último dia do plano (a prova ou o fim da última semana) passou, o plano não foi encerrado antes e a corrida feita soma ≥ 80% do planejado. No ciclo contínuo, há um selo por ciclo ("Ciclo N concluído"). Quando outro plano começa logo em seguida, o selo é gravado na troca (`PlanBadges.finished`) | `finishShare` |

Selos do histórico (`HistoryBadges`), calculados com todas as corridas e treinos de força do app, sem depender do plano:

| Tema | Selos | Conta |
| --- | --- | --- |
| Distância total | 1.000, 2.500, 5.000, 7.500 e 10.000 km | soma das corridas |
| Corridas | 100, 250, 500, 750 e 1.000 | número de corridas |
| Corridas longas | primeira de 15 km, meia, 30 km e maratona; 10 e 50 corridas de 20 km | corrida com ≥ 98% da distância (`longReachShare`) |
| Subida acumulada | 10.000, 25.000 e 50.000 m | soma do ganho de elevação das corridas |
| Força | 50, 100, 200 e 300 treinos | treinos de pelo menos 10 min |
| Constância | 12, 26, 52 e 100 semanas correndo | semanas seguidas (segunda a domingo) com pelo menos uma corrida. Uma semana sem corrida zera a contagem; a semana atual sem corrida ainda não zera |

A data é a do treino que completou a marca. Enquanto a primeira importação não termina, os selos do histórico aparecem mas não são gravados nem avisados. Não há selo de km por semana ou mês nem de dias seguidos, porque incentivariam correr além do plano. Os cortes foram escolhidos para o app, sem fonte externa.

"Próxima" é o selo aberto do plano (sem plano, o do histórico) com mais progresso (empate: o que tem o próximo treino mais cedo). Selos ganhos ficam salvos por conta (`gamification.badges`, sincronizado por união) e continuam ganhos mesmo se o histórico mudar. Selo novo dispara aviso local ("Selos do bloco", grupo Plano em Você › Avisos) só quando é dos últimos 3 dias, para não avisar selos antigos na primeira abertura.

#### Comemoração no relógio

No dia em que um selo é ganho, o rodapé do mostrador comemora no lugar do rodapé escolhido (Agenda, Treino ou Prova) e volta ao normal no dia seguinte.

| Regra | Valor | Constante |
| --- | --- | --- |
| Selo enviado | ganho hoje (`day` do selo igual ao dia do app), entre os selos salvos da conta; com vários no dia, o de maior `activityId`, e no empate o último salvo | `WatchFaceBuilder.badge` |
| Título | o nome do selo, até 32 caracteres | `watchFaceBadgeTitleMaxLength`, `FACE_MAX_BADGE_TITLE_LENGTH` |
| Sequência | semanas no plano seguidas (`PlanStreak.summary`); 0 não vai | `watchFaceBadgeStreakLimit` |
| Republicação | a face é republicada quando a gamificação registra um selo de hoje | `GamificationModel.onBadgeToday` |
| Relógio | mostra só quando o `day` do selo é hoje no relógio: SELO NOVO em lima, a sequência e o nome do selo, cortado se não couber | `FaceData.readBadge` |

### Desafio da fase

Um por vez, só com plano ativo, e sempre sobre treinos que já estão no plano: nunca pede treino extra.

| Desafio | Erro contado nas 4 semanas antes da fase | Marca da semana |
| --- | --- | --- |
| Rodagens em Z2 | rodagens com FC média acima do teto da Z2 (precisa das zonas por limiar) | cada rodagem planejada com FC média até o teto |
| Tiros no alvo | treinos com blocos ativos fora da faixa de pace | cada limiar e VO2 com status feito |
| Longão inteiro | longões do plano que não fecharam (abaixo de 90%, com pausa ou, em blocos, com queda) | o longão da semana fechado |

Escolha: o erro com mais ocorrências (empate: maior proporção) entre os tipos que têm treino planejado na fase. Sem erro, sem desafio. A semana fecha no domingo e não acumula. Quando uma semana fechada tem todas as marcas, o desafio está cumprido e o próximo é escolhido com as 4 semanas antes da semana seguinte, sem repetir os cumpridos na fase. Ao mudar de fase, recomeça. Os cumpridos ficam salvos por conta (`gamification.challenges`). O desafio da fase atual sai sempre do histórico, refazendo as semanas fechadas da fase a cada abertura; a lista salva não entra nessa conta, então todos os aparelhos chegam ao mesmo desafio.

Cada semana com desafio vira um registro por conta (`gamification.challengeWeeks`, `PhaseChallengeHistory`): início da semana do plano, número da semana no plano, fase, tipo, teto da Z2 quando houver, o motivo da escolha e as marcas. Enquanto a semana corre, o registro acompanha o desafio atual e só é regravado quando algo muda. Quando a semana do plano termina (segunda a domingo, a mesma semana do desafio, independente do primeiro dia da semana escolhido em Mais › Semana), as marcas são refeitas com o domingo como último dia: marca sem corrida vira não feita. Uma corrida que chega atrasada ainda conta por 7 dias depois do domingo; depois disso o registro não muda mais. Marca feita nunca volta a não feita, nem quando o aparelho ainda não baixou a corrida. Semana aberta que sai do plano (plano novo ou apagado) é descartada: não fecha e não conta. Semana sem marcas (nenhum treino do tipo planejado) não é gravada nem contada.

| Contagem | Regra |
| --- | --- |
| Feitos | semanas fechadas com todas as marcas |
| Não feitos | semanas fechadas com alguma marca não feita, mostradas com "feitas de total" |
| Seguidos | semanas fechadas com desafio feito, contadas a partir da mais recente até a primeira não feita; semana sem desafio não interrompe |

A semana atual não entra na contagem. O histórico começa na primeira semana registrada: semanas antes disso não são refeitas a partir do plano, porque o desafio de cada uma dependia do histórico da época. A lista sincroniza pela união, como o resto da gamificação. Com duas cópias da mesma semana, vale a fechada e, marca a marca, o melhor resultado (feita, depois não feita, depois pendente), independente de qual aparelho gravou por último; assim os aparelhos chegam à mesma lista. Sem plano, o app só compacta a lista recebida.

Telas: Evolução › Conquistas tem a seção Desafios, com o desafio da semana e o placar; a página Desafios mostra o placar, a semana atual, as semanas anteriores (cada uma abre o detalhe daquela semana) e os três tipos de desafio; o detalhe do desafio aberto pelo Hoje termina com o atalho para a página.

## Apple Watch e métricas por relógio

Arquivos: `HealthImport/*`, `App/Health/HealthKitReader.swift`, `App/Device/*`. Testes: `HealthImportTests/*`.

A conta escolhe o relógio (Garmin ou Apple Watch) no primeiro acesso ou em Ajustes › Relógio. Com Apple Watch, o sync lê do Apple Saúde neste iPhone, pelo mesmo caminho do Garmin; nada do Apple Saúde vai ao servidor.

| Regra | Valor | Constante |
| --- | --- | --- |
| Treinos lidos | corrida, caminhada e força (outros ficam de fora) | `HealthWorkoutKind` |
| Amostras do treino | a cada 5 s: FC, distância, velocidade, cadência, contato com o solo, rota e altitude | `sampleStep` |
| Voltas | segmentos do treino; sem segmentos, as voltas | `HealthKitReader.laps` |
| HRV da noite | média do SDNN entre 18h e 11h | `nightStartHour`, `nightEndHour` |
| Faixa de HRV própria | 60 noites anteriores, a partir de 14 noites; baixa abaixo de média − 1,5 DP; equilibrada de média − 0,5 DP a média + 1 DP | `hrvBaselineDays`, `hrvMinimumNights` |
| Nota de sono | até 70 pela duração (8 h = 70) + até 30 pela parte profunda + REM (40% = 30) | `sleepDurationPoints`, `sleepStagePoints` |
| Carga do treino | TRIMP: minutos × reserva de FC × 0,64 × e^(1,92 × reserva) | `trimpFactor`, `trimpExponent` |
| FC máxima e de repouso | maior FC dos treinos do último ano; mediana da FC de repouso de 30 dias | `restingWindowDays` |
| Zonas | 50, 60, 70, 80 e 90% da FC máxima | `zoneFloors` |
| Body Battery | não existe; a prontidão redistribui o peso entre HRV, sono e carga | `readiness` |

Nas primeiras 14 noites, a prontidão usa sono e carga, e Hoje avisa "Primeiras semanas".

## Corridas do Strava sem o relógio

Arquivos: `server/src/strava.ts`, `RemoteSync/StravaRunMatching*.swift`, `HealthImport/StravaRunMapping*.swift`, `Sync/ExternalRunImport.swift`, `App/Strava/StravaModel+Import.swift`. Testes: `server/test/strava.test.ts`, `RemoteSyncTests/StravaRunsTests.swift`, `HealthImportTests/StravaRunImportTests.swift`, `AppTests/StravaImportTests.swift`.

Corrida gravada só no Strava entra no app depois de aprovada e vale como uma corrida do Garmin: volume, carga, treinador, análise e nota. Nada entra sozinho.

| Regra | Valor | Constante |
| --- | --- | --- |
| Candidatas | Run, TrailRun e VirtualRun que não vieram de dispositivo Garmin (`device_name` ou `external_id` com "garmin") | `STRAVA_RUN_SPORTS`, `STRAVA_GARMIN_MARK` |
| Sem par no app | nenhuma corrida a ±15 min do início com distância a ±10% | `window`, `distanceTolerance` |
| Busca | Ajustes › Strava › Corridas sem o relógio olha 12 meses; o aviso olha 4 semanas, no máximo 3 por vez | `backfillDays`, `recentDays`, `recentNotifyLimit` |
| Aprovação | Importar ou Ignorar, na lista ou na notificação; ignorada não volta. O registro é por aparelho | `StravaImportConstants` |
| Id | id do Strava com o bit `0x2000_0000_0000_0000` | `StravaActivityIdConstants` |
| Tipo | sem GPS ou VirtualRun vira esteira (sem clima); TrailRun vira trilha | `StravaRunMappingConstants` |
| Amostras | a cada 5 s, pelo último ponto das séries do Strava; cadência × 2 (passos por minuto) | `sampleStep`, `stepsPerStride` |
| Carga | TRIMP pela FC média e tempo em movimento, com a FC máxima estimada pelo app (ver "Limiar e FC máxima") e a FC de repouso das zonas do Garmin (190 e 60 sem elas); sem FC, sem carga e sem nota | `fallbackMaxHeartRate`, `fallbackRestingHeartRate` |
| Garmin prevalece | se a mesma corrida chegar pelo Garmin (±15 min, ±10%), a do Strava é apagada no sync | `externalMatchWindow`, `externalDistanceTolerance` |

Depois do import, prontidão dos dias seguintes, nota, clima e texto são recalculados como depois de um sync. A lista de Treinos marca a corrida com o selo "Strava".

**Métricas por relógio:** o app só mostra o que chegou. Tile ou grupo de Evolução sem valor no período some; número solto sem valor (`DSStat`) some em vez de mostrar "—"; Ajustes esconde Garmin e Mostrador para quem usa Apple Watch.

