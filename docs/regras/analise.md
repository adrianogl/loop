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
| A noite não chegou | com o aviso da manhã e o toggle "A noite não chegou" (Mais › Avisos) ligados, notificação "A noite não chegou" às 10h quando a prontidão de hoje ainda não tem HRV nem sono, pedindo para abrir o app ou o Garmin Connect. Fica agendada desde o dia anterior e é cancelada quando os dados da noite chegam num sync; desligar qualquer um dos dois cancela. Abre Hoje › Prontidão | `MissingNightNotifier` |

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
| Paradas no percurso | a seção Percurso do detalhe lista as pausas da corrida. Pausas a menos de 50 m uma da outra viram uma parada só, com as durações somadas, e só aparece a parada de 20 s ou mais. O motivo é o primeiro que servir, nesta ordem: descanso do treino (a pausa começa numa volta de descanso ou recuperação da estrutura do relógio), cruzamento (a até 25 m de um semáforo ou faixa de pedestre do mapa), lugar onde você costuma parar (a até 30 m de pausas de 2 ou mais outras corridas dos últimos 28 dias) e sem motivo identificado. O mapa junta num marcador só as paradas no mesmo lugar ("1 · 3"). É só leitura: não muda a nota nem a contagem do treinador | `WorkoutStops.list`, `WorkoutStops.pins`, `WorkoutStopsLoader` |
| Bloco dividido por km | bloco de pelo menos 3 km ou 15 min. Com volta automática de 1 km (até 10 m de diferença, a última pode ser menor), tempo, distância e FC de cada km são os da volta do relógio; sem ela, saem das amostras. Na tela, esse bloco não abre a lista de voltas, que repetiria os km; o alvo aparece embaixo do nome, uma vez por sequência de blocos com o mesmo alvo | `splitBlockMinimumDistance`, `splitBlockMinimumSeconds` |
| Volta cheia | pelo menos 500 m | `fullLapMinimumDistance` |
| Regras de volta | só em bloco ativo com pelo menos 3 voltas cheias | `minimumFullLaps` |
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

Montados por regra, sem o modelo do iPhone. Arquivos: `App/Workouts/Detail/WorkoutFeedback*.swift`, `BlockSeriesBuilder.swift` e `BlockNaming.swift`. Testes: `AppTests/WorkoutFeedbackRulesTests.swift`, `WorkoutFeedbackTests.swift`.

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

O aviso de fim de treino usa o título e a primeira frase. O chat do treino recebe o texto inteiro.

## Acima do esperado

Arquivo: `WorkoutAnalysis/AboveExpected.swift`. Constantes: `WorkoutAnalysis/AnalysisConstants.swift`. Testes: `WorkoutAnalysisTests/AboveExpectedTests.swift`.

Compara o treino com a média dos treinos iguais usados na nota (até 4), só os de formato parecido (ver "Treino em blocos"). Precisa de pelo menos 2 (`aboveExpectedMinimumComparisons`). Ritmo acima do alvo nunca conta aqui: continua em "corrigir".

| Sinal | Quando aparece | Constante |
| --- | --- | --- |
| FC no mesmo ritmo | FC média dos blocos ativos pelo menos 3 bpm menor que a média dos treinos iguais, com velocidade igual ou até 2% menor | `aboveExpectedHeartRateMargin`, `sameSpeedTolerance` |
| Queda de FC na recuperação | queda média do pico do bloco até a recuperação de pelo menos 25 bpm e 5 bpm maior que a média dos treinos iguais | `goodRecoveryDrop`, `aboveExpectedRecoveryMargin` |

No detalhe do treino, o grupo tem a seta ↗ em `ready` no título e uma raia por sinal, com as barras dos últimos treinos iguais e de hoje em cinza (hoje é a mais clara).

Quando um sinal aparece, o item equivalente sai do grupo "bom": "FC menor que antes" no primeiro, "Boa recuperação" no segundo.

## Esforço

Arquivos: `WorkoutAnalysis/SessionEffort*.swift`; na tela, `App/Workouts/Detail/SessionEffort*.swift`. Testes: `WorkoutAnalysisTests/SessionEffortTests.swift` e, no app, `SessionEffortTextTests.swift`, `SessionEffortSnapshotTests.swift`.

A seção "Esforço" do detalhe da corrida (atalho "Esforço") mostra uma frase, a comparação, o gráfico "Ao longo do treino" (Ritmo ou FC, um por vez) e o tempo na FC alvo. Ela só compara o começo com o fim quando a distância e o alvo são os mesmos. Aquecimento, recuperação, volta leve e strides ficam fora; passo ativo de até 100 m solto conta como stride quando há bloco maior.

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

Treino ajustado ao percurso (o envio ao Garmin registrou um percurso, ver "Percursos" em `prescricao.md`) não recebe esse desconto: os alvos dos passos já vieram ajustados à altimetria, e cada passo do relógio vira um bloco comparado com o próprio alvo. Os blocos casam com os trechos enviados pela distância prescrita acumulada (`courseTargets`, em `WorkoutAnalysis/CourseReview.swift`). Descida mais rápida que o alvo ajustado vira ponto de atenção ("Descida mais rápida que o alvo ajustado", `courseDescentFaster`), sai dos negativos e cita a mesma descida da volta seguinte quando ela ficou no alvo. Descida mais lenta e subida fora do alvo seguem como bloco fora do alvo. No Feito, a seção "Alvo ajustado ao percurso" mostra quantos trechos ficaram no alvo, a subida com maior ajuste comparada com o alvo plano e a tabela da volta 1 (as outras abrem em "Ver volta N"). Testes: `WorkoutAnalysisTests/CourseReviewTests.swift`.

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
- **Limiar e VO2 de cada data:** cada um entra como um esforço só, com a mediana dos últimos 4 treinos do tipo em 90 dias, datado do mais recente. No gráfico e na comparação com o começo do período, cada dia usa os treinos que já existiam naquela data (`trainingEffortHistory`). A previsão muda a cada limiar, VO2 (até 5 km) ou prova; rodagem leve não mexe nela, a não ser por um melhor 1 km ou 5 km que a deixe mais rápida.
- **Trecho de corrida só melhora a previsão:** o melhor 1 km e o melhor 5 km podem vir de um treino leve, então só entram quando preveem um tempo mais rápido que a média de prova, limiar e VO2. Sem nenhum desses três, valem sozinhos (`supportingKinds`).
- **Fórmula de Riegel:** expoente 1,06 até a meia. De um esforço de até a meia para uma prova maior, sobe aos poucos até 1,08 na maratona, porque o 1,06 é otimista nessa distância (`raceEquivalent`, `marathonExponent`).
- A Evolução mostra a previsão de 1 km, 3 km, 5 km, 10 km, meia maratona e maratona (`MetricKind.predictionKinds`), todas pela mesma fórmula. A de 1 km é a menos confiável, porque a fórmula extrapola mal para provas curtas.
- Cada card de previsão compara com o RP da mesma distância (`EvolutionText.recordComparison`): mais rápido que o RP sai "★ 7 s abaixo do RP 3:38" em dourado, com a borda do card dourada; mais lento, "1 s acima do RP" em cinza; empate, "igual ao RP"; sem RP, "sem RP ainda".
- Comparação com a Garmin (`GarminComparisonText`, `Insights/GarminPredictionComparison.swift`): só 5 km, 10 km, meia e maratona. A fonte é o Race Predictor da Garmin (`/metrics-service/metrics/racepredictions/daily`), um valor por dia, buscado a cada sync (dois anos na primeira vez, depois desde o último dia salvo menos 3). Diferença = Garmin − loop, em palavras: "17 s mais rápida que o loop", "mais lenta", "igual ao loop". No detalhe, a faixa do período usa a diferença dia a dia contra a média de 7 dias do loop, e o gráfico dessas quatro distâncias não mostra pontos diários. A legenda desse gráfico são botões que ligam e desligam cada linha (loop, Garmin, loop há 1 ano, Garmin há 1 ano e provas). Ao abrir, só loop, Garmin e provas aparecem; a escolha fica salva e vale para as quatro distâncias, e a última linha ligada não pode ser desligada. Com a Garmin desligada, o card de cima esconde "Hoje: loop × Garmin" e a faixa do período, e a linha "Há 12 meses" só aparece com alguma linha de há 1 ano ligada, mostrando só as ligadas. O balão do toque também mostra só as linhas ligadas.
- Prova com horário de largada e local (primeiro ponto do GPX ou a cidade, convertida em coordenada no aparelho) mostra o clima do dia nas horas da largada até a chegada prevista: graus, orvalho, horas e fonte, em cor neutra. O clima não muda a previsão nem o tempo-alvo.
- Até 16 dias antes vale a previsão do tempo, guardada por 3 h. Antes disso, a média das mesmas horas e data nos últimos 5 anos, guardada por 24 h (`RaceWeatherConstants`).
- A estratégia de ritmo por km usa sempre o tempo-alvo da prova.
- O app não projeta a previsão até o dia da prova. Prova, meta, checklist, relógio e relatório da semana usam a previsão de hoje, e ela congela na véspera como tempo-alvo (`strategyTarget`, `freezeEveTargets`).
- "Estou pronto?" (`RaceChecklistExtras`): longão, ritmo de prova e ensaio dependem do bloco. Antes de ele começar, ficam como "começam com o bloco, em <data>" e não contam como falta nem atenção (`waitingForBlock`).
- A média de km das últimas 4 semanas usa as semanas corridas antes de hoje, dentro ou fora do bloco (`recentAverage`).
- Na Evolução, a distância da prova-alvo vem primeiro e as outras em ordem crescente (`EvolutionDistances`). A linha vai do começo do período até hoje.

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

- **Aviso de treino:** com um recorde ou uma meta, o título nomeia a distância ou a meta. Com vários, conta ("3 recordes e 2 metas") e o corpo lista todos, do mais longo ao mais curto.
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
| Custo (eficiência contra os treinos iguais) | 25 | idem |

Cada bloco pesa pelo papel que tem no treino (`WorkoutAnalysis/BlockRole.swift`):

| Regra | Valor | Onde |
| --- | --- | --- |
| Bloco curto | ativo de até 200 m (strides, acelerações, fechamento de 200 m) ou com menos de 25% da distância do maior bloco ativo e alvo de pace não mais rápido que o dele. Bloco mais rápido que o maior é o estímulo do treino e conta como principal: os 2 km finais do longão com final forte, os passos de 1 km do progressivo. O 1 km de um limiar 3 + 2 + 1 km passa de 25% e também é principal. Se todos os blocos são curtos, todos contam como principais | `minorBlockIndices`, `shortRepMaxMeters`, `minorShareOfLongest` |
| Execução | só os blocos principais, pesados pelo tempo. Bloco curto feito fica de fora; bloco curto não feito conta, para o treino interrompido não sair com nota cheia | `executionItem` |
| Mais rápido que o alvo | até 3% mais rápido que o limite rápido conta como no alvo. Acima disso, o crédito cai em linha reta até 0 com 10% mais rápido | `fasterCredit`, `fasterTolerance`, `fasterZeroCredit` |
| Intenção | aquecimento e desaquecimento pesam metade do tempo deles. Bloco ativo com menos de 90 s sai, porque a FC não sobe a tempo; ele é julgado só pelo pace | `easyPartsWeight`, `heartRateMinimumSeconds` |

Em treino ajustado ao percurso, o bloco de descida mais rápido que o alvo conta como no alvo na execução: a descida rápida é só ponto de atenção e não tira nota. O desnível não é descontado de novo (ver "Subida e descida").

Comparação com até 4 treinos iguais (`maxComparisons`). Treino planejado é igual a outro quando o nome bate sem o dia da semana e a data: "Corrida fácil seg 16/11" compara com "Corrida fácil qua 11/11". Um dia da semana cortado no fim do nome pelo limite do Garmin também sai (`WorkoutTitle.comparisonKey`).

Corrida sem treino planejado compara só com corridas também sem treino planejado e que não são prova, com distância até 20% diferente, nos últimos 90 dias.

### Corrida livre

Corrida livre é a corrida sem treino prescrito (sem nome de treino e sem passos na prescrição do FIT) que não é prova (`RaceIndex.category(of:)`, em `Insights/RunCategory.swift`). Ela não tem nota de 0 a 100: o app não calcula a nota e, onde a nota apareceria (lista de treinos do Mês, Hoje › último treino), mostra o chip neutro "livre". Nota guardada antes dessa regra continua no banco, mas não aparece nem entra em conta nenhuma.

| Regra | Valor | Onde |
| --- | --- | --- |
| Comparação | as mesmas corridas parecidas da nota: corridas livres com distância até 20% diferente, nos últimos 90 dias, até 4 | `WorkoutAnalysisContext.comparisonCandidates` |
| Eficiência | velocidade (com o ajuste do vento) ÷ FC média, contra a mediana das corridas parecidas, a mesma conta do custo da nota | `freeRunEfficiency`, `WorkoutAnalysis/FreeRunEfficiency.swift` |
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
| Custo | 25 | Eficiência contra até 4 provas anteriores de distância até 20% diferente, de qualquer data. Sem prova anterior, fica de fora. |

A chave guardada de uma prova inclui distância, alvo e pace de referência por km, então a nota é refeita quando a meta ou a estratégia mudam.

A nota só aparece quando o treino tem tudo o que pode ter (`ScoreReadiness`): o FIT processado, ou desistido depois de 5 falhas, e o clima do horário quando é corrida ao ar livre com GPS dos últimos 120 dias. Enquanto falta, a lista, o Hoje e o detalhe mostram "Calculando a nota" com o motivo, e o aviso de corrida nova com a nota e o resumo no Strava esperam. A primeira etapa do aviso ("Corrida registrada", com distância, tempo e pace do Apple Saúde) não depende da nota e sai antes. A comparação com treinos iguais não entra na espera: quando não existe treino igual, ela não chega nunca.

Quando falta alguma parte (sem prescrição, sem FC, sem zonas ou sem treino igual para comparar), a nota é calculada com as partes que existem e vai no máximo a 95 (`incompleteScoreCap`). Só treino com as três partes chega a 100.

A versão da nota está em `AnalysisConstants.scoreVersion` (8, desde que a temperatura saiu da análise). A chave guardada inclui o vento de cada treino, então a nota é refeita quando o clima chega. Testes: `WorkoutScoreTests.swift`, `RaceScoreTests.swift`, `ComparisonTests.swift`, `RaceDetectionTests.swift` (`RaceIndexTests`) e, no app, `ComparisonSelectionTests.swift`.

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

Corrida sem FC (Strava sem relógio, sensor que falhou) fica só com a prevista: o Feito mostra "sem FC" e a barra prevista. Força não entra.

**Semana.** Prevista = soma das cargas previstas dos treinos de corrida da semana, sem a rodagem opcional, como no km planejado. Feita = soma da carga dos dias com corrida (a prevista daquele dia quando a corrida não tem FC) e da prevista dos dias que ainda vêm, hoje incluído enquanto não foi feito; dia que passou sem corrida conta zero. Treino movido de dia (adiar, reorganizar semana) conta no dia planejado com a corrida casada, e o dia que recebeu a corrida não conta de novo. A frase agrupa os dias por intensidade, com o longão à parte, e compara a carga com a média das semanas fechadas com FC entre as últimas 8 (`averageWeeks`); com menos de 4 dessas semanas, a frase não cita a média (`minimumAverageWeeks`).

**Onde aparece.**

- Dia Planejado: logo abaixo do título, a carga em número grande ("5/10") com "carga, forte" e a barra de 10 segmentos em verde.
- Dia Feito: ao lado do anel da nota, a carga feita em número grande com a intensidade, as barras feita e prevista (50% de opacidade) e, quando a intensidade prevista era outra, "previsto leve". O motivo da diferença vem embaixo. Aparece quando a corrida está casada com um treino do plano.
- Quadro da semana: barra de 10 segmentos embaixo do nome do treino. Treino a fazer mostra a carga prevista; treino feito mostra as duas barras e "feita M · prevista N". Corrida sem FC mostra só a prevista; dia perdido, folga e corrida fora do plano ficam sem barra. A barra usa a cor da zona do treino, e a zona vai escrita embaixo com o valor ("Z3 · carga 7/10"). A zona do treino (`TrainerZones.mainZone`) é a mais alta entre os trechos contínuos e os blocos principais; aquecimento, desaquecimento, tiros de repetição e strides não contam. Sem etapa principal, vale o tipo: VO2 é Z5, limiar Z4 e o resto Z2. A prova usa a zona do ritmo de prova: Z3 a partir de 30 km e Z4 abaixo disso. O treino feito usa a zona do planejado. Acima do quadro, o bloco "Carga da semana" traz a carga N/10, os km feitos e planejados, a barra da semana, "prevista M" e um traço verde na média das últimas 8 semanas. A média só aparece com 4 semanas ou mais de dado e não aparece em semana passada.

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
| Ordem da página | título e números, texto do treinador, "Bloco a bloco" ou "Km a km", treinos anteriores, histórico e recomendações. No iPad, o texto fica no topo da coluna da esquerda |
| Bloco a bloco | só em treino com blocos, no lugar do "Km a km". Aquecimento (com os strides), cada série e desaquecimento, com pace ou FC média, alvo e texto próprio. Série é a sequência de tiros de mesma distância e mesmo alvo. Uma barra por tiro na cor lisa da zona do alvo, com a faixa do alvo tracejada no Ritmo. Em FC, sem faixa |
| Km a km | só em corrida sem blocos (rodagem, longão, prova; longão com blocos de ritmo conta como longão). Barra mais alta é mais rápida (ou FC maior), na cor da zona do pace do treino. Km com mais subida que descida e efeito de 10 s ou mais fica cinza, com o equivalente no plano. |
| Achado com dois números | vira duas barras e uma frase curta; os outros ficam só na frase. Achado de treino completo só aparece abaixo de 95%, porque o número da distância já mostra |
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
| Texto do treinador | escrito pelo Gemini quando a opção está ligada; nos outros casos, montado pelo app com os mesmos números (ver "Texto do Gemini") |
| Recomendação de gel | só em treino de pelo menos 15 km, feitos ou planejados, quando houve queda; o gel vai 1 km antes da queda |

### Treino em blocos

Treino de qualidade com blocos é julgado pelos blocos. Da corrida inteira, só a distância total e a carga entram. Corrida contínua (rodagem, longão, prova) continua por km.

| Regra | Valor | Onde |
| --- | --- | --- |
| Treino em blocos | prescrição com passo ativo, classificada como tempo ou tiros, e nome sem longão, rodagem, regenerativo ou leve. Longão com blocos de ritmo de prova e rodagem com strides continuam por km | `WorkoutAnalysis/BlockWork.swift` (`blockWork`, `isBlockWorkout`) |
| Rodagem com strides | repetição em que todo passo ativo repetido tem até 100 m, o tamanho dos strides do plano, e a soma desses passos é de até 1.000 m (6 × 100 m) não conta como tiros: a corrida segue pelo nome (rodagem, longão) e, sem nome, nem as voltas ativas repetidas viram tiros. Subidas de 6 × 200 m e 8 × 200 m continuam tiros. Na análise por km (queda, pace e FC por km, deriva), a corrida termina onde começam os strides do fim, porque as voltas andando entre eles contam como tempo em movimento. A página do treino planejado usa a mesma regra: rodagem com strides não ganha "Alvo de cada tiro", e o resumo diz que as repetições são acelerações | `classifyRun`, `stridesMaxRepMeters`, `stridesMaxTotalMeters`; no planejado, `PlannedStep.isAccelerations` |
| Strides dentro do treino | o repeat que segue a regra acima ganha numeração própria ("Stride 1", "Volta do stride 1"). Os tiros começam do 1 depois dele, e os strides ficam fora do aviso de bloco fora do alvo, da contagem de tiros no alvo, da consistência dos tiros e das barras da série no compartilhamento | `buildBlocks`, `WorkoutBlock.strides` |
| Strides na tela | em "Blocos × prescrito", strides antes do último bloco ativo (VO2) ficam no aquecimento, um por linha. Strides depois dele (rodagem com strides no fim) vão para a seção "Strides no fim", depois da parte principal, numa linha só: "6 × 100 m", alvo, pace médio dos strides, uma fileira com o pace de cada um e a nota com a volta prescrita ("Voltas de 1 min andando entre eles"). Na "Rodagem com subidas", a linha diz "6 × 100 m em subida" e a nota avisa que o pace dela não conta como erro. Stride não mostra FC nem zona e só ganha "!" quando sai mais lento que a faixa; mais rápido fica ✓. É só a tela: nota e status da análise não mudam | `BlockNaming.sections`, `StridesSummaryBuilder` |
| Distância do bloco | a partir de 1.000 m em km com até uma casa ("10,4 km", "2 km"); abaixo disso em metros. Vale para a tabela de blocos, o texto da análise, o chat do treino e o resumo do Strava. O último pedaço parcial de um bloco dividido por km aparece como "Últimos 400 m" (arredondado a 10 m) | `WorkoutFormat.blockDistance`, `BlockNaming.kilometerLabel` |
| Bloco único | treino com um só bloco ativo (fora os strides) e nome com rodagem, longão, regenerativo ou prova usa esse nome no lugar de "1º bloco" na tabela e na seção, e no texto: "a rodagem de 10,4 km saiu no alvo", "deriva cardíaca na rodagem" | `BlockNaming.workoutNoun` |
| Limiar fracionado | prescrição com repetição é tempo quando o nome cita limiar, tempo ou progressivo ("ritmo" fica de fora para o ritmo de prova continuar tiros e não entrar no pace de limiar), ou o passo ativo tem alvo na Z4, e o nome não cita tiro nem intervalado. O resto com repetição continua tiros | `classifyRun` |
| Pace dos blocos | pace de trabalho (`WorkPace`): voltas dos blocos ativos de 200 m ou mais | `workPace(blocks:)` |
| FC dos blocos | média dos blocos ativos ponderada pelo tempo de cada bloco | `BlockWork.heartRate` |
| Texto de cada bloco | pace médio, alvo, tiros no alvo (até 3% mais rápido conta), pace e FC de cada tiro e a recuperação depois dele; aquecimento e desaquecimento separados | `DetailedNarrativeFacts`, `DetailedNarrativeFallback` |
| Texto montado pelo app | conta a evolução. Série regular: menos de 5 s/km entre a mais rápida e a mais lenta. Caiu e voltou, caiu ou ganhou ritmo: diferença de 4 s/km ou mais. FC do primeiro para o último só com 5 bpm ou mais e pace que não explique a mudança. "Um pouco acima do alvo" é até 3% mais rápido que a faixa. Ajuste só em série de 4 repetições ou mais: segurar o 1º (abriu acima do alvo e o ritmo caiu), começar mais contido (caiu sem abrir acima) ou repetir a distribuição (série regular no alvo). Só repetição concluída entra na leitura de ritmo, na FC e no conselho; com a última abandonada, o texto diz que ela não foi completada e não fala em terminar mais forte nem em sobrar ritmo | `DetailedPaceReading`, `DetailedNarrativeSeries` |
| Texto do bloco contínuo | lê só voltas cheias (90% da maior volta ou mais) e diz "última volta cheia" quando a do fim foi descartada. Voltas todas dentro do alvo não viram perda de ritmo. Começar mais contido só com 4 voltas cheias ou mais, bloco completo, alguma volta mais lenta que o alvo e sem peso da subida. A subida pesa quando explica 4 s/km ou mais da perda, ou mais da metade dela | `DetailedNarrativeLaps` |
| Texto da corrida sem blocos | compara as duas metades por km, com 4 s/km de diferença mínima. "A subida explica a maior parte" pede mais da metade da diferença. "Manteve o ritmo" e o conselho de repetir só com menos de 15 s/km entre os km, descontada a subida e fora o km 1; acima disso, diz que as metades saíram quase iguais e que o ritmo variou. Treino de tiros sem blocos não compara metades | `DetailedNarrativeRunning` |
| Pace da linha da meta | o mesmo pace dos blocos da tela, com voltas de 200 m ou mais (strides de 100 m ficam fora) | `WorkoutGoalCheck` |
| Perda de ritmo e deriva | dentro de cada bloco, com os critérios de "Perda de ritmo" e "Deriva cardíaca" da análise do treino (3 voltas cheias ou mais) | `blockLapFindings` |
| Fora do texto | pace médio de todos os km, faixa por km, FC do primeiro ao último km, queda e deriva da corrida inteira. `fadeKm` e a deriva ficam vazios, e o card do treinador não mostra queda | `PreparedRun` |
| Treinos parecidos | compara pace e FC dos blocos, só com parecidos que também têm blocos e formato parecido. No Hoje vale o mesmo, e corrida sem blocos só se compara com corrida sem blocos. No resumo do Strava, o formato só vale para a linha da FC; "Melhor limiar das últimas 6 semanas" continua olhando todos | `DetailedRunPoint`, `isHeartRateComparable`, `LastRunBuilder.sameBase` |
| Formato parecido | a FC de dois treinos só é comparada quando o tamanho típico do bloco (média ponderada pela distância, sem strides) difere até 30% e a pausa média entre blocos até 30 s. 12 × 400 m não se compara com 3 × 1,5 km; 3 + 2 + 1 km se compara com 3 × 2 km. Rodagem, longão e blocos típicos de 5 km ou mais seguem sem esse limite. Vale para "FC menor que antes", "Acima do esperado", evolução do treino, card de evolução do compartilhamento, chat, análise detalhada, Hoje e Strava. A tabela e o gráfico continuam mostrando a FC de cada treino. No treino planejado, a faixa de FC esperada e a FC por tiro usam só os treinos com o formato do plano; sem nenhum, a FC não aparece | `WorkoutAnalysis/BlockFormat.swift`, `App/Workouts/Planned/PlannedBlocks.swift` |
| Fim do treino | no Planejado × feito, fim contra começo do último bloco ativo (terço final contra o primeiro terço das amostras do bloco). Sem blocos, os últimos 20% contra o meio da corrida | `lastBlockFade` |
| Pace e FC na tela | card Feito do treinador ("Pace nos blocos", "FC nos blocos"), comparação do Treinador × beta, contexto do chat, Planejado × feito, último treino do Hoje e comparação com os parecidos, clima do texto do treino, e-mail e card da semana, "FC menor" do resumo no Strava. O cabeçalho do treino, a lista e o aviso pós-treino continuam com o total | `TrainerRun.blocksPaceSeconds`, `LastRunBuilder.paceSeconds`, `LastRunBuilder.heartRate` |
| No alvo na semana | limiar e VO2 contam no alvo no card e no e-mail da semana com 90% do km e o dia no alvo pela mesma conta do status do treinador. Dia de qualidade fora do alvo não entra em "O que foi bem" | `WeeklyReportBuilder.blocksOffTarget`, `WeeklyReviewDay.offTarget` |
| Dia no alvo | limiar e VO2 ficam no alvo com pelo menos 90% dos metros prescritos dos blocos principais no alvo ou mais rápidos. Blocos curtos (ver "Nota do treino") não entram na conta nem nos "X de Y trechos" dos textos. Corrida analisada antes, sem os metros guardados, segue a conta antiga: todos os blocos ativos no alvo | `blockTarget`, `blocksOffTarget`, `TrainerRun.blocksOffTarget`, `mainOnTargetShare` |

Testes: `WorkoutAnalysisTests/BlockWorkTests.swift`, `BlockFormatTests.swift`, `WorkoutKindClassifierTests.swift`, `InsightsTests/DetailedBlocksTests.swift`, `WeeklyReviewTests.swift`, `AppTests/BlocksAnalysisTests.swift`, `TrainerChatTests.swift`, `PlannedBriefingTests.swift`.

## Texto do Gemini

O texto do treinador e o de cada bloco da análise detalhada são escritos pelo Gemini, pela rota `POST /api/v1/narratives/generate`, só quando a pessoa liga Você › Ajustes › "Análise com IA". A opção vem desligada e vale para todos os aparelhos da conta. Arquivos: `App/Workouts/Narrative/DetailedNarrative*.swift`. Testes: `AppTests/DetailedNarrative*Tests.swift`.

| Regra | Valor |
| --- | --- |
| Quando pede | com o app aberto: depois do sync, ao ligar a opção e ao abrir a análise detalhada. Corrida que chega em segundo plano é pedida na próxima vez que o app abrir, porque a resposta pode levar 100 s |
| Quais corridas | vindas da Garmin, com o `.FIT` processado e a nota pronta. As da semana em que a pessoa ligou a opção em diante são escritas sozinhas. As mais antigas só quando a pessoa abre a análise detalhada; abrir o detalhe do treino não pede. O pedido segue se ela sair da tela com o app aberto |
| Começo da semana | o primeiro dia da semana em que a opção foi ligada, pelo início de semana escolhido em Ajustes. A data é guardada ao ligar e não anda: desligar e ligar de novo mantém a mais antiga, e entre dois aparelhos também vale a mais antiga (`DeviceSyncConstants.earliestKeys`) |
| Ordem | uma por vez: corrida dos últimos 2 dias, depois a aberta na análise detalhada, depois as outras da semana, da mais nova para a mais antiga |
| Corrida com mais de 2 dias | vai com `backfill: true`. O servidor recusa com `narrative_backfill_limit` quando a cota do mês precisa ficar para as corridas novas. A recusa segura só essas até o dia seguinte. O limite por dia não vale para elas |
| Quantas vezes | uma por treino. O app sincroniza antes de cada pedido da fila e antes de gravar. Se outro aparelho já tiver o texto, vale o que já existe. A opção é conferida de novo logo antes do envio |
| Dois aparelhos | o pedido leva uma chave da corrida, igual em todos os aparelhos da conta (`DetailedNarrativeKey`), que fica no servidor do loop e não vai ao Google. Se outro aparelho pediu há menos de 10 minutos, o servidor recusa com `narrative_in_progress`: o app sincroniza, segue a fila e tenta na próxima abertura, sem contar a tentativa. Depois de 2 gerações da corrida, recusa com `narrative_already_generated`: o app sincroniza e, sem texto, desiste neste aparelho |
| O que vai | tipo do treino, distância, ritmo, FC, subida e descida por km, paradas, alvo, recuperações, deriva, temperatura, nota, prontidão do dia e a diferença para o treino parecido anterior (com quantos dias antes). Em série: média de cada metade (4 repetições ou mais), quais ficaram dentro, acima ou abaixo do alvo e a queda média da FC nas recuperações. Também vão até 3 outros treinos do mesmo tipo nos 90 dias (dias antes, formato ou distância e pace, sem FC; formato diferente vai avisado), os km dos 7 dias antes com a média das 4 semanas, iguais aos da tela, e até 2 metas de tempo (distância, pace e diferença para o pace do treino), sem nome de prova. A distância planejada é a mesma da tela. "Maior distância" olha todos os treinos do tipo na janela de 90 dias e pede ao menos 0,1 km a mais. Bloco sem nenhum fato não vai |
| O que não vai | nome da pessoa e do treino, local, data, id, sono, HRV |
| Apple Saúde e Strava | corrida importada de um dos dois não é enviada. Com relógio que não é Garmin, ou com corrida do Apple Saúde no histórico, a nota e a prontidão ficam de fora; a comparação, os outros treinos do mesmo tipo e a carga só entram se todos os treinos usados em cada um vieram da Garmin (`DetailedNarrativePrivacy`); basta um que não possa sair para o fato inteiro ficar de fora. A prontidão também fica de fora no dia sem estresse nem Body Battery, que só a Garmin preenche. O banco não guarda a origem de cada medida, então um dia com dados dos dois não é reconhecido |
| Tamanho e conteúdo | resumo de até 100 palavras e bloco de até 70; sem blocos, resumo de até 130. O texto faz a leitura do treino (destaque, começo, meio e fim) e pode trazer um ajuste de execução para um treino assim. Não muda o plano nem prescreve ritmo, distância ou treino |
| Conferência | todo número do texto precisa estar nos fatos (`CoachFeedback.accepts`). O resumo é conferido contra todos os fatos, e cada bloco contra os fatos gerais e os dele. Horas, minutos e segundos por extenso, lesão, dor, doença e sono só passam se estiverem nos fatos (`CoachFeedbackConstants.backedClaims`). Contagem ou medida por extenso ("cinco dos oito tiros") reprova. "Segundo tiro" e "cada um dos 8 tiros" passam. O par de tiro ou km com ritmo só é conferido quando a ligação é direta, como em "4º tiro a 3:59/km" ou "3:59/km no 4º tiro" (`DetailedNarrativePairs`). Em "de X para Y", intervalo ou frase indireta, vale só a conferência de que o número existe. O que não passa é trocado pelo texto do app, sem derrubar o resto |
| Falha | resposta inválida ou erro do modelo não é tentado de novo no mesmo aparelho. A falha não sincroniza, para não apagar o texto que outro aparelho recebeu. Conexão perdida no meio tem mais uma tentativa. Sem internet, a tentativa não conta |
| Limite | limite do dia ou da conta segura as corridas novas até o dia seguinte; limite do mês espera o mês virar. As duas viradas são à meia-noite do Pacífico |
| Legenda | "✦ escrito pelo Gemini · números conferidos", "◌ o texto completo chega em cerca de 1 minuto", "texto montado pelo app" ou "texto montado pelo app · limite de textos do Gemini atingido". O bloco só mostra a própria legenda quando a origem é diferente da do resumo |
| Desligar | interrompe os envios. Os textos já escritos continuam |

Conta administradora vê o gasto do mês na mesma página, por `GET /api/v1/narratives/spending` (`App/Settings/Narrative/NarrativeSpending*.swift`). O aviso de limite aparece quando os textos chegam ao teto ou quando o saldo não cobre o pior caso de mais um texto, US$ 0,116736, que é a mesma conta do servidor.

"Crédito restante" aparece quando o servidor devolve `credit`. O aviso é "Crédito acabando." com saldo menor que o limite do mês, "Crédito esgotado." com saldo zero e "Crédito vencido." depois do dia de validade, com o valor em zero. O saldo só informa: não bloqueia pedido.

## Texto gerado no aparelho

O card Análise do detalhe do treino não usa o modelo: o texto dele é montado por regra (ver "Textos do card Análise"). O modelo do aparelho (Apple Intelligence) escreve o estado geral da Evolução e as leituras dos treinos parecidos. Arquivos: `Narrative/FoundationModelsInsightNarrator.swift`, `Narrative/NarrativeCheck.swift`. Testes: `NarrativeTests/NarratorTests.swift`.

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
- Aviso quando limiar, VO2 ou longão cai no dia seguinte a um dia de pernas.

## Km planejado da semana

Arquivos: `App/Today/TodayModel.swift` (`plannedWeeks`, card Semana do Hoje, gráfico de volume e e-mail da semana) e `App/Watch/WatchFaceBuilder.swift` (`weekPlannedKm`, km da semana no mostrador, que reaproveita `plannedWeeks`). Testes: `AppTests/WeeklyPublishTests.swift` e `AppTests/WatchFaceBuilderTests.swift`.

O "X de Y km" da semana usa, nesta ordem: o total do plano do treinador para a semana (`sentPlanKilometers`, plano ativo com envio da corrida pelo treinador); o planejado guardado quando a semana fechou ou entrou no histórico (`plannedWeeklyKmFromSteps`); e, sem os dois, a soma dos treinos de corrida da semana no calendário do Garmin. O calendário só cobre a semana que ainda não tem valor guardado, porque o Garmin apaga treino já feito e a soma do que sobrou deixaria o planejado menor que o da semana.

## Análise da semana no e-mail

Arquivos: `Insights/WeeklyReview*.swift`, montado em `App/Trainer/Publish/WeeklyEmailClosedBuilder.swift`. Testes: `InsightsTests/WeeklyReviewTests.swift` e `AppTests/WeeklyEmailTests.swift`.

O e-mail da semana leva a análise da semana fechada em até quatro seções, montadas por regra, sem Foundation Models. Seção sem nenhuma frase sai do e-mail.

- **Status do dia:** o mesmo do card Semana do Hoje (`WeeklyReportBuilder`). Feito (≥ 90% do km planejado do dia), parcial (abaixo disso), faltou (planejado sem corrida antes do dia da publicação), a fazer (`upcoming`: planejado sem corrida no dia da publicação ou depois, como a força de domingo quando a semana fecha no sábado), folga e extra (corrida em dia sem planejado). Dia a fazer não aparece em "O que não fechou" e o km dele sai do planejado na conta do volume (90% e "Faltaram X km").
- **Força da semana fechada:** cada atividade de força casa com no máximo uma sessão planejada. Primeiro com uma sessão do mesmo dia; a que sobra casa com a sessão pendente mais próxima da semana, e o feito mostra o dia em que foi ("qui · 40 min · FC 98"). Sessão sem atividade no dia da publicação ou depois fica a fazer (`upcoming`) e não conta como não feita. O resumo, a análise e o `closed.strength` usam essa mesma contagem.
- **O que foi bem:** volume com ≥ 90% do planejado ("Corrida quase completa: 66,6 de 68 km", ou "Volume completo" a partir de 100%), com "e as N corridas feitas" quando o número de corridas alcança o planejado; sem plano, o total e o número de corridas. Limiar e VO2 com status feito ficam "no alvo". Longão feito. Melhor nota da semana com o tipo e o dia, entre os treinos prescritos e as provas. Força completa quando todas as sessões planejadas tiveram atividade de força no dia.
- **O que não fechou:** "Nenhuma corrida na semana" sem corrida. Dias que faltaram, pelo tipo e dia. Longão parcial ("parou no km X") e outro dia parcial com feito e planejado. Volume abaixo de 90% do planejado só aparece quando nenhum dia faltou. Força: quantas sessões planejadas ficaram sem atividade.
- **Carga e recuperação:** prontidão média dos dias da semana, HRV média da semana contra a faixa equilibrada do Garmin (`hrvBalancedLow`–`hrvBalancedUpper` do último dia que tem a faixa), sono médio das noites com sono registrado. Carga aguda: soma da carga de treino (`activityTrainingLoad`) da semana contra a da semana anterior; variação abaixo de 3% é "estável". O ACWR no domingo (`acuteChronicRatio`) fica "dentro do limite" até 1,3, o mesmo limite de `signalLoadRatio` da semana leve por sinais. Dado que falta tira só a frase dele.
- **O que muda na semana N de T:** (T = semanas do plano) o resumo da versão do plano criada no fechamento, quando ela mudou treinos; o volume da semana nova contra o planejado da fechada ("sobe para", "desce para", ou "se mantém em" com diferença abaixo de 0,5 km); e o longão quando o título muda.

## Gamificação: sequência, nota da semana, conquistas e desafio

Premia seguir o plano. Km além do planejado, dias seguidos correndo e ritmo absoluto não contam em nada. Tudo é calculado no pacote; o app só monta as telas.

Arquivos: `Insights/PlanStreak*.swift`, `Insights/PlanBadges*.swift`, `Insights/PhaseChallenge*.swift` e `Insights/PhaseChallenges.swift`. Telas em `App/Gamification/`. Testes: `InsightsTests/PlanStreakTests.swift`, `InsightsTests/PlanBadgesTests.swift`, `InsightsTests/PhaseChallengesTests.swift`, `InsightsTests/PhaseChallengeHistoryTests.swift`.

A semana aqui é a do plano (segunda a domingo, `TrainerWeek.start`), a mesma do motor. Na tela da semana, que segue a opção de primeiro dia em Ajustes, a nota mostrada é a da semana do plano que contém a semana exibida (`week(displayedFrom:)`).

### Semana no plano e sequência

| Regra | Valor | Constante |
| --- | --- | --- |
| Volume | corrida da semana ≥ 80% do planejado (soma dos treinos da semana, inclusive o perdido que saiu ao reorganizar, sem a rodagem opcional, que pode ser pulada; ou `plannedMeters` sem treinos) | `PlanStreakConstants.volumeShare` |
| Treinos fortes | todos no alvo: limiar e VO2 (inclui pace-alvo e ritmo de prova, que são desses tipos) com status feito, como no placar de "fortes no alvo"; longão fechado (`longClosed`: ≥ 90% sem pausa além das planejadas e, em blocos, sem queda, o mesmo critério do motor). A corrida de cada treino é a do motor: atividades do dia somadas e, sem corrida no dia, a do mesmo tipo feita em dia de folga ou rodagem da mesma semana (ver "Corrida do treino" em `prescricao.md`) | `TrainerEngine.status`, `TrainerEngine.longClosed` |
| Força | atividades de força de pelo menos 10 min em dias distintos da semana ≥ metade das sessões planejadas (arredondado para cima). Sessão do MFIT conta sempre, menos nos dias de pausa do MFIT (`MFITPauses`, desde a segunda-feira da semana em que a pausa começa); sessão do treinador só nos dias em que o plano de força está ativo (`StrengthPlan.isActive(on:)`). Vale também para a parte de força da nota, o selo de força e o "falta força" | `PlanStreakConstants.strengthShare`, `PlanStrengthSchedule` |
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

Página Conquistas, aberta pela Evolução, com os selos do bloco (plano ativo ou o último plano). O bloco é identificado pela segunda-feira da primeira semana do plano: Ajustar plano, edição e semana leve refazem só as semanas de hoje em diante e mantêm as anteriores, então a chave só muda com plano novo. Cada selo ganho tem data e abre o treino que o gerou; os não ganhos ficam cinza.

| Selo | Ganha quando | Constante |
| --- | --- | --- |
| Longão X km | primeira corrida do bloco em dia de longão (ou classificada como longão) com ≥ 98% de X. X são os múltiplos de 5 km a partir de 10 entre o menor e o maior longão planejado | `longFirstKm`, `longStepKm`, `longReachShare` |
| Limiares/VO2 no alvo na fase | todos os limiares (ou VO2) da fase com status feito. Um fora do alvo fecha o selo daquela fase | — |
| N semanas de força | N semanas fechadas com todas as sessões de força feitas (4, 8, 12, até o tamanho do plano) | `strengthMilestones` |
| Semana leve | semana leve fechada que contou como semana no plano sem passar de 110% do planejado | `lightCeilingShare` |
| Meta da prova | um esforço do bloco na distância da meta (±1%) no tempo da meta ou abaixo | `goalDistanceTolerance` |
| Recorde | recorde pessoal (não a primeira vez) no bloco em 1, 5, 10 e 15 km, meia ou maratona | `recordDistances` |

"Próxima" é o selo aberto com mais progresso (empate: o que tem o próximo treino mais cedo). Selos ganhos ficam salvos por conta (`gamification.badges`, sincronizado por união) e continuam ganhos mesmo se o histórico mudar. Selo novo dispara aviso local ("Selos do bloco", grupo Plano em Mais › Avisos) só quando é dos últimos 3 dias, para não avisar selos antigos na primeira abertura.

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

