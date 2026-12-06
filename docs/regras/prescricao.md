# Regras de prescrição

O que o treinador beta monta e como ajusta o plano. As regras de leitura dos treinos e da prontidão estão em [analise.md](analise.md).

Toda mudança em uma regra daqui atualiza este arquivo no mesmo commit.

Constantes: `Packages/TrainingKit/Sources/Insights/TrainerEngine*Constants.swift`. Testes: `Packages/TrainingKit/Tests/InsightsTests/Trainer*Tests.swift`.

## Princípios

- **Distância:** tudo é prescrito por distância. Aquecimento em km, blocos em km ou metros, recuperação em metros. Nunca "10 min".
- **Descanso entre blocos:** é a única exceção, em tempo, porque é parado e sem trote.
- **Aquecimento e desaquecimento:** aquecimento de 3 km, também depois de força de pernas, e sem desaquecimento. A exceção é o plano com "Ida e volta": o aquecimento pode ir a 5 km e entra uma volta leve de até 2 km (ver [Ida e volta](#ida-e-volta)).
- **Limites de tamanho:** são definidos por tempo, como na literatura (Daniels, método norueguês), e convertidos em km inteiro no ritmo atual, nunca fracionado.
- **Metas de prova:** continuam em tempo, porque são resultado, não prescrição.
- **Treino no relógio:** o relógio recebe sempre o treino prescrito; clima e prontidão só entram na análise. O único ajuste na hora de montar o treino do dia é o do percurso.
- **Referências:** o padrão de qualidade segue o histórico real do atleta: 41 treinos de março a novembro de 2026 no Garmin.

## Ritmos

| Regra | Valor | Constante |
| --- | --- | --- |
| Janela do histórico | 90 dias | `paceWindowDays` |
| Limiar contínuo (referência de todos os ritmos) | mediana dos blocos dos últimos 4 limiares. Treino fracionado (mais de um bloco, todos de até 2,5 km medidos) entra com 5 s/km a mais | `workPaceRuns`, `thresholdFractionedOffset`, `fractionedMaximumBlockMeters` |
| Sem histórico de limiar | previsão de 10 km do app + 8 s/km (Riegel sobre os melhores trechos, sessões de limiar e VO2 e provas das corridas, ver "Previsão das provas" em `analise.md`; nada vem da previsão do Garmin); sem previsão, mediana dos limiares; sem limiar, rodagem − 60 s/km | `thresholdAbovePrediction`, `thresholdBelowEasy` |
| Equivalências | Riegel (expoente 1,06), com o limiar contínuo como ritmo de 15 km | `riegelExponent`, `recentRaceThresholdMeters` |
| Ritmo de VO2 | ritmo de 5 km equivalente − 5 s/km. Os treinos de VO2 não entram | `recentRaceVo2BelowFiveK` |
| Ritmo de maratona | ritmo de 42,195 km equivalente | `marathonMeters` |
| Faixa de qualidade | ± 3 s/km | `qualityBand` |
| Faixa da rodagem | ± 7 s/km | `easyBand` |
| Ritmo da rodagem | mediana das rodagens, mas nunca mais rápido que maratona × 1,10 | `easyOverMarathon` |
| Ritmo do longão | mediana dos longões (sem histórico, rodagem − 5 s/km), mas nunca mais rápido que maratona × 1,10 | `longBelowEasy`, `easyOverMarathon` |
| Rodagem sem histórico | 6:00/km | `fallbackEasyPace` |

Exemplo: limiar contínuo 4:13/km dá 5 km em 19:44, VO2 3:52/km, meia 4:18/km, maratona 4:29/km e rodagem e longão a partir de 4:56/km. Ajustar o limiar à mão recalcula VO2 e maratona; ajustar o VO2 à mão vale só para ele.
| Mudança mínima para atualizar ritmo | 2 s/km | `paceChangeSeconds` |

### Sem corridas no histórico

Quando a pessoa não tem nenhuma rodagem nos 90 dias, o plano novo pede um tempo recente (5 km, 10 km ou 21 km) e calcula os ritmos pela fórmula de Riegel (expoente 1,06). Os ritmos entram como ajuste manual do plano; depois o treinador recalcula pelas corridas.

| Ritmo | Regra | Constante |
| --- | --- | --- |
| VO2 | pace previsto para 5 km − 5 s/km | `recentRaceVo2BelowFiveK` |
| Limiar | pace previsto para 15 km | `recentRaceThresholdMeters` |
| Rodagem | pace previsto para 5 km × 1,27, nunca mais rápido que maratona × 1,10 | `recentRaceEasyFactor`, `easyOverMarathon` |
| Longão | rodagem − 5 s/km, nunca mais rápido que maratona × 1,10 | `longBelowEasy`, `easyOverMarathon` |

Arquivos: `Insights/TrainerEngineRecentRace.swift`, `App/Trainer/TrainerRecentRaceCard.swift`. Testes: `InsightsTests/TrainerRecentRaceTests.swift`.

## Zonas dos blocos

A zona de cada bloco é de FC, nas faixas do app (a partir do limiar vigente, ver `analise.md`: Z2 de 85%, Z3 de 90%, Z4 de 95% a 101% e Z5 de 102%). O pace continua o alvo principal do bloco; a zona mostra a FC esperada para ele. A meta da prova não define faixa de zona: as zonas saem só do limiar contínuo, e o pace fica mais lento a cada zona abaixo. Arquivos: `Insights/TrainerZones*.swift`, `App/Workouts/ZoneChip.swift`, `App/Trainer/TrainerZoneGuideCard.swift`. Testes: `InsightsTests/TrainerZonesTests.swift`.

| Bloco | Zona | Pace da zona |
| --- | --- | --- |
| Descanso e trote | sem zona | trote |
| Aquecimento, rodagem, longão, volta leve | Z2 | rodagem ± 7 s/km |
| Ritmo de maratona, final forte e progressivo do longão, pace-alvo e ritmo de prova de 30 km ou mais | Z3 | maratona ± 3 s/km |
| Limiar fracionado (blocos de até 2 km com pausa) | Z4 | limiar contínuo − 5 s/km ± 3 s/km |
| Tempo, limiar contínuo e blocos de 3 km ou mais, pace-alvo e ritmo de prova abaixo de 30 km | Z4 | limiar contínuo ± 3 s/km |
| VO2 e tiros curtos | Z5 | VO2 ± 3 s/km |

O card "Zonas e ritmos" mostra a Z4 com as duas faixas juntas (do menor pace do fracionado ao maior do contínuo, ex.: 4:05–4:16).

- **Treino planejado do Garmin:** a zona sai do alvo do passo: zona → ela mesma; FC → zona da média; pace com FC como segundo alvo (os treinos que o treinador envia) → zona da média da FC, que é a zona do bloco; pace sem segundo alvo → zona do ritmo mais próximo entre rodagem (Z2), maratona (Z3), limiar contínuo (Z4) e VO2 (Z5). Sem alvo, aquecimento e volta leve são Z2. A cor da barra e dos quadradinhos segue essa zona.
- **Onde aparece:** Hoje (lista de passos), Treinador › dia, detalhe do planejado ("Como fazer") e detalhe do treino feito (zona dominante ao lado da FC média). A semana do treinador, as listas e o mostrador ficam só com a cor.
- **Zonas e ritmos:** card na aba Treinador com a evolução das últimas 12 semanas (`Insights/TrainerZoneTrend*.swift`, `App/Trainer/TrainerZoneGuide*.swift`, testes em `InsightsTests/TrainerZoneTrendTests.swift`).
  - **Resumo:** limiar contínuo da semana escolhida, a variação contra 6 semanas antes e quanto falta para o limiar da meta. O limiar da meta é o ritmo de 15 km equivalente à meta pela fórmula de Riegel (expoente 1,06); sem meta de prova, a parte da meta some.
  - **Gráfico:** Ritmo ou FC, com botões Z1 a Z5 (Z4 ligada de início, pelo menos uma sempre ligada). A área é o alvo de cada semana: os ritmos recalculados com `TrainerEngine.paces` na data da semana (com os ajustes manuais do plano) e as faixas de FC pelo limiar do relógio vigente na semana. A linha é a média semanal dos blocos daquela zona; semana sem treino na zona fica sem ponto. No modo Ritmo com a Z4 ligada, uma linha tracejada marca o limiar da meta.
  - **Blocos por zona:** Z1 = trote e volta leve contínuos de 2 min ou mais (trote mais lento que 9:00/km entra só na FC); Z2 = rodagens e longões; Z3, Z4 e Z5 = blocos com alvo de pace na faixa da zona, ou blocos com alvo em treinos de limiar (Z4) e de VO2 (Z5). Tiros de até 200 m (fechamento e strides) e o aquecimento ficam fora. A FC ignora o primeiro minuto de cada bloco.
  - **Tabela:** alvo de pace e de FC da semana escolhida e a média das 12 semanas. Verde dentro do alvo; amarelo fora, com quantos segundos ou batimentos.

## Tempo estimado

Treino de corrida prescrito e ainda não feito mostra o tempo mínimo e o máximo: na semana e no dia do treinador, no card do Hoje, na lista de Treinos e no detalhe do treino do Garmin. Treino feito mostra o tempo real.

- Cada trecho é somado à parte: distância vezes o ritmo mais rápido da faixa dá o mínimo; vezes o mais lento, o máximo.
- Trecho por tempo e descanso entram iguais nos dois lados.
- Trote de recuperação sem ritmo usa a faixa do aquecimento. A distância do treino que não está em nenhum trecho (desaquecimento) também.
- Trecho por distância sem ritmo (alvo por FC ou zona, subida) usa a faixa de rodagem: a do plano ou, sem plano, a da mediana das rodagens dos últimos 90 dias. O tempo aparece com "≈". Sem plano e sem corrida nesse período, o treino fica sem tempo.
- Trecho sem fim definido (até apertar volta) não soma e marca o tempo com "≈".
- O mínimo arredonda para baixo e o máximo para cima, no minuto. No detalhe do Garmin, cada tiro com distância e ritmo mostra o próprio tempo ("1:40–1:44 cada").

## Semana padrão

Segunda rodagem, terça limiar, quarta rodagem, quinta VO2, sexta opcional, sábado longão, domingo folga (`defaultStructure`). As trocas de dia evitam dois treinos fortes seguidos e qualidade a menos de 4 dias da prova (`raceQualityGapDays`). Na troca manual de dia (editar treino › Trocar de dia), quando a troca deixa limiar, VO2 ou ritmo de prova na véspera do longão, aparece o aviso "<Tipo> na véspera do longão", com o dia livre mais próximo que não cria o conflito e, quando o dia seguinte ao longão está na mesma semana, a sugestão de passar o longão para ele. O aviso não bloqueia a troca (`TrainerEngine.swapWarning`, testes em `InsightsTests/TrainerSwapWarningTests.swift`).

## Primeiro dia da semana

**Mudar dias pelo Mais › Corrida:** com plano ativo, a seção "Dias do plano" mostra a semana com corrida, longão em destaque e folga tracejada. "Mudar dias" abre os mesmos cartões de dias do plano (corridas por semana, folgas e dia do longão) e salva pelo mesmo caminho da edição do plano (`applyEdit`), mas o resto da semana atual fica como estava: a mudança vale da próxima semana do plano em diante (`TrainerEngine.changeDays`, testes em `InsightsTests/TrainerDaysChangeTests.swift`). A publicação e o adiar longão olham o longão que está de fato em cada semana do plano: a semana atual segue com o dia antigo e a próxima já usa o novo.

Mais › Semana escolhe segunda (padrão) ou domingo. A opção é por conta, sincroniza entre aparelhos (`weekStartsOn`) e vale para tudo que agrupa por semana na tela: lista de semanas do treinador, placar de km, Hoje, Treinos, gráficos de semanas, calendário do mês, publicação semanal, e-mail da semana e km da semana no mostrador. Listas de dias (dias de corrida, dias de força, MFIT) começam no dia escolhido.

O plano não muda com a opção. As semanas do plano (S1, S2…, volume, fase, semana leve, longão adiado, adiar treino) continuam de segunda a domingo, e cada treino fica no mesmo dia. Com domingo, a semana mostrada vai de domingo a sábado e usa a semana do plano que tem seis desses sete dias (`TrainerPlan.week(displayedFrom:)`); o km planejado dela é a soma dos treinos dos sete dias. Dado gravado continua com 1 = segunda (dias de força, MFIT, `TrainerStrengthSession.weekday`), então a força de quarta segue na quarta.

Com domingo e longão no sábado, a publicação fecha a semana no sábado, que é o último dia: longão de sábado no sync ou sábado no horário de publicação. Se o sábado passa sem rodar, publica no domingo. Com o longão adiado para domingo, o gatilho vai para o domingo (longão no sync ou no horário) e a recuperação passa para a segunda. Com domingo e longão no domingo, o longão cai no primeiro dia da semana mostrada; aí a publicação não espera longão e sai no sábado, no horário de publicação. A janela do relógio vai de domingo a sábado inteira. Com segunda, nada muda. O e-mail da semana manda `weekStart` no primeiro dia escolhido, e o servidor aceita segunda ou domingo.

O app só grava na conta Garmin (`firstDayOfWeek` em `/userprofile-service/userprofile/settings`) quando a pessoa troca a opção no seletor ou toca no botão do aviso âmbar; depois grava e confere de novo. Ao abrir Mais › Semana e Mais › Avisos e depois de cada sync, só lê. Se a conta começa em outro dia, o aviso âmbar mostra "A conta Garmin começa no <dia>" com "Usar <dia escolhido> na Garmin". Se a gravação falhou, o aviso mostra o caminho manual (Garmin Connect: Mais › Configurações › Configurações do usuário › Primeiro dia da semana) e "Tentar de novo", e o sync não tenta de novo sozinho.

Trocar a opção depois da publicação não publica de novo: a semana do plano que já foi publicada (pela segunda dela, `mainISOWeekStart`) conta como publicada nos dois modos, e o servidor grava o e-mail da semana pela segunda da semana do plano (domingo vira a segunda seguinte), então a mesma semana nunca gera dois e-mails.

O mostrador recebe `weekDoneKm` só quando o primeiro dia da conta Garmin é diferente da opção ou desconhecido (Garmin não conectado ou leitura falhou). Com a conta alinhada, o app não manda o campo e o mostrador usa o km semanal da Garmin, que atualiza na hora. Arquivos: `App/Settings/Week/`, `GarminWeekStart.swift`.

## Volume e fases

| Regra | Valor | Constante |
| --- | --- | --- |
| Volume de partida | média das semanas normais das últimas 6: ficam de fora as que o plano marcou como recuperação, semana leve (fixa ou por sinais), polimento ou semana da prova, e as abaixo de 75% da mediana das outras (ou sem corrida). Com menos de 2 semanas normais, média simples das últimas 4 | `normalWindowWeeks`, `normalLowShare`, `volumeWindowDays` |
| Sugestão de volume | com avaliação do ciclo anterior, o volume dela. Sem avaliação: começa no volume de partida; o pico é o menor entre 1,25 × o começo, o fim da faixa confortável do número de corridas e o que dá para subir até a prova (5% por semana, recuperação a cada 4, sem contar a fase geral e o polimento). O card "Volume semanal" mostra a sugestão, o motivo e "Usar", e o formulário já abre com ela | `volumeSuggestion`, `defaultPeakShare` |
| Sem histórico | 15 km por semana | `fallbackWeeklyMeters` |
| Crescimento | 5% por semana | `weeklyGrowth` |
| Pico | 125% do volume atual | `defaultPeakShare` |
| Semana leve fixa | a cada 4 semanas, 80% do volume e longão a 75% | `recoveryEvery`, `recoveryVolumeShare`, `recoveryLongShare` |
| Polimento | 70% e 50% nas 2 últimas semanas; 1 semana para prova de até 10 km | `taperShares`, `taperWeeks`, `shortRaceTaperWeeks` |
| Fases | base 30%, construção 35%, o resto específico | `baseShare`, `buildShare` |
| Tamanho do bloco | 18 semanas para prova de 30 km ou mais, 14 para 15 km ou mais, 12 nas outras | `blockWeeksLimits`, `defaultBlockWeeks` |

## Tamanho de cada corrida

| Corrida | Regra | Constante |
| --- | --- | --- |
| Rodagem | 40 a 75 min, entre 6 e 14 km, pelo tamanho das rodagens das últimas 6 semanas | `easyMinimumSeconds`, `easyMaximumSeconds`, `minimumEasyMeters`, `maximumEasyMeters`, `easyWindowDays` |
| Opcional | 70% da rodagem, só com prontidão de pelo menos 60 e até 50 min | `optionalEasyShare`, `optionalReadiness`, `optionalMaximumSeconds` |
| Longão | até 150 min e até 30% da semana, mínimo de 10 km, sobe de 2 em 2 km; fica pelo menos 2 km acima de qualquer rodagem da semana | `longMaximumSeconds`, `longWeekShare`, `minimumLongMeters`, `longStep`, `easyLongGapMeters` |
| Teto do longão | o maior entre o teto da prova e 25% da semana. O teto pela semana para em 120 min de longão para prova até 15 km, 135 min até 30 km e 150 min acima ou sem distância | `longCaps`, `longVolumeShare`, `longTimeCaps` |
| Teto da prova | prova até 7,5 km: 14 km; até 15 km: 16 km; até 30 km: 22 km; acima: 32 km | `longCaps` |
| Maior longão do bloco | a cada 3 semanas de progressão, a segunda tem o maior longão: até 1,2 × o longão, 1,1 × o teto, 35% da semana e 150 min. As outras ficam em 85% dele | `longestGrowth`, `longestOverRaceCap`, `longestWeekShare`, `stimulusShare` |
| Média-longa | com 65 km ou mais na semana de progressão, a rodagem entre limiar e VO2 vira média-longa: 20% da semana, entre 14 e 16 km, no máximo 75% do longão | `mediumLongWeekMeters`, `mediumLongShare`, `mediumLongMinimumMeters`, `mediumLongMaximumMeters`, `mediumLongLongShare` |
| Semana da prova | trotes de 5 km | `raceWeekEasyMeters` |

## Nome do treino

Todo treino de corrida tem o nome no formato "tipo + distância total", igual no app e no Garmin: Rodagem, Opcional, Fartlek, Média-longa, Longão, Limiar, Tempo, Limiar progressivo, Ritmo de prova, VO2, Pace-alvo, Subidas e Prova, seguidos dos km do treino inteiro (aquecimento e volta leve incluídos). Ex.: "Limiar 11 km", "Longão 18 km". A estrutura (4 × 2 km, blocos, progressivo, tiros curtos) fica nos passos e no detalhe do treino. Ao carregar o plano, os treinos de hoje em diante recebem o nome nesse formato (`TrainerEngine.retitled`), e o envio troca os que já estão no Garmin. A força usa o foco (Superiores, Pernas, Corpo inteiro, Mobilidade e core, Mobilidade); o MFIT usa o nome do professor. `TrainerEngineText.title`.

## Ida e volta

Saiu do app: a opção não aparece mais em Dias da semana, e um plano que estava com ela é refeito sem as duas metades na primeira abertura do app depois da atualização (`TrainerModel.dropOutAndBack`), com os treinos reenviados ao Garmin como alterados. O motor ainda lê planos antigos com a opção; as regras abaixo descrevem esse comportamento antigo.

- **Corrida contínua:** rodagem, opcional, média-longa e longão em km par. O treino vai em duas metades iguais, e o relógio avisa na troca de passo. O longão arredonda para cima, ou para baixo se passar de 150 min ou de 35% da semana.
- **Treino com blocos:** limiar, VO2 e ritmo de prova terminam um tiro exatamente na metade. Para isso, o aquecimento cresce até 2 km ou entra uma volta leve de até 2 km no fim; escolhe o que precisar de menos, e no empate, a volta leve. Os blocos não mudam. Se nenhum tiro fecha a conta (tempo contínuo, por exemplo), a meia-volta fica no meio do bloco.
- **Exceções:** o trote da semana da prova fica em 4 km. A rodagem encurtada por pedido (dor, cansaço) pode ficar em km ímpar, mas a meia-volta continua na metade. Longão limitado depois de um longão falho arredonda para baixo.
- **No relógio e na tela Hoje:** as duas metades seguidas, com o mesmo alvo, contam como um bloco só. O treino continua contínuo, e o pedido de cansaço ou dor encurta as duas metades por igual.
- **Volume:** o km a mais da qualidade sai das rodagens. Com as rodagens já no mínimo de 40 min, a semana pode passar até 2 km do planejado.
- **Longão em estágios, progressivo e com final forte:** a meia-volta cai no km da metade, dentro do bloco se for preciso.
- **Na tela:** a lista de passos mostra "Meia-volta: vire aqui" com o km, e o gráfico do treino tem um traço no ponto.
- **Edição do treino:** ao mudar a distância ou os tiros, a meia-volta é recalculada.

`TrainerEngineOutAndBack`, `outAndBackUnitMeters`, `outAndBackTailMaximumMeters`.

## Limiar

- **Blocos:** o bloco cresce em escada, 1 → 2 → 3 → 4 km e depois contínuo, com o volume quase fixo (`thresholdBlocks`).
- **Volume do bloco:**
  - base: 8 km;
  - construção: 9 a 10 km;
  - específica: 10 a 12 km;
  - semana leve: 6 km.
- **Variações:** pirâmide 3-2-1 km, e 6 + 3 km a partir de 9 km de volume.
- **Descanso parado:** 60 s por km de bloco, entre 60 e 240 s, em degraus de 30 s (`thresholdRestSecondsPerKm`).
- **Pace:** blocos de até 2 km com pausa vão no limiar contínuo − 5 s/km; tempo, contínuo e blocos de 3 km ou mais, no limiar contínuo (`thresholdFractionedOffset`, `thresholdFractionedMeters`).

## VO2

- **Formatos em rotação:** 12 × 400 m, 5 × 1 km, 3 ou 4 × 1,5 km e pirâmide.
- **Volume:** até 10 km de trabalho e 8% da semana.
- **Descanso parado:** 0,7 do tempo do tiro, com no mínimo 150 s. Em tiros de até 600 m, o mínimo é 60 s.
- **Fechamento:** 3 × 200 m forte com 200 m de trote.
- **Strides:** entre o aquecimento e o primeiro tiro, 4 × 100 m no pace dos 200 m de fechamento (pace R), sem alvo de FC, com volta andando de 100 m. Entram nos km do treino (800 m) e no nome ("VO2 X km"); no tempo estimado a volta andando conta a 10:00–12:00/km. Subidas e pace-alvo não têm strides. No relógio vão como uma série "repetir 4 × (100 m + recuperação de 100 m por distância, sem alvo)": o envio não tem passo "até apertar volta", e a recuperação por distância fecha sozinha no ponto de partida. Constantes `vo2StridesRepeats`, `vo2StridesMeters`, `stridesWalkPaceLow`, `stridesWalkPaceHigh`.

## Ritmo de prova

- **Para quem:** provas de 21 km ou mais.
- **Blocos:** de 4 km, começando com 8 km no total e subindo 4 km por vez. O teto é 70% da prova e 20 km.
- **Descanso:** entre 90 e 150 s.
- **Frequência:** a cada 2 semanas.
- **Ritmo-alvo:** segue a escada `goalPaceLadder`, de 4 × 2 km até 1 × 15 km.
- **Pace do ritmo de prova e do pace-alvo:** prova de 30 km ou mais usa o pace da meta (sem meta, o de maratona equivalente), nunca mais rápido que o limiar contínuo, em Z3. Prova abaixo de 30 km começa no ritmo equivalente à distância da prova e anda em linha reta até o mais lento entre a meta e o limiar contínuo, da primeira à última semana da fase específica; antes dela fica no equivalente, no polimento fica no fim. Nunca mais rápido que o limiar contínuo, em Z4 (`marathonZoneRaceMeters`, `TrainerEngine.targetPace`). O mesmo vale para os blocos de ritmo de prova dentro do longão.

## Pace-alvo

- **Para quem:** objetivo do tipo pace + distância, com pace de meta.
- **Onde entra:** no lugar do VO2 de quinta, em semanas normais alternadas (uma sim, uma não). Semana leve e polimento ficam fora da contagem (`goalPaceEvery`, `TrainerEngine.goalPaceOrdinal`).
- **Só perto da meta:** enquanto o limiar contínuo estiver mais de 5 s/km acima do pace da meta, não há pace-alvo e a quinta fica no VO2 toda semana. Quando o limiar chega a meta + 5 s/km, a alternância volta. Com meta de 4:00, o pace-alvo entra com limiar de 4:05 ou mais rápido (`goalPaceThresholdGap`, `TrainerEngine.goalPaceOpen`). O card da meta mostra o limiar em que o pace-alvo entra.
- **Blocos:** escada `goalPaceLadder`, de 4 × 2 km até 1 × 15 km, limitada a 20% da semana. O bloco só cresce quando o anterior fechou no alvo.

## Longão em estágios

O longão de quem quebra no fim é montado em estágios, até ficar contínuo:

1. 4 blocos de 20%;
2. 3 blocos de 25%;
3. 2 blocos de 35%;
4. 1 bloco de 50%;
5. 1 bloco de 70%;
6. contínuo.

O descanso é de 60 s, e de 30 s no último estágio. O longão avança de estágio depois de 2 longões bons e volta um estágio depois de 2 falhas (`longStageShares`, `longStageAdvanceStreak`, `longStageBackMisses`).

## Ajustes do plano

| Situação | Ajuste | Constante |
| --- | --- | --- |
| Prontidão baixa no dia | não troca o treino nem reduz o volume. Entra na análise da corrida (ver `analise.md`) e, pela média da semana abaixo de 55, nos sinais da semana leve | `readinessWeek` |
| Pedido de cansaço | volume da próxima semana × 0,9 | `fatigueScale` |
| Dor | volume × 0,7 por 7 dias, mínimo 3 km e qualidade de até 6 km | `painScale`, `painPeriodDays` |
| Viagem | corrida de 6 km por 1 dia | `travelRunMeters` |
| Calor no longão | na hora habitual do longão (mesma regra do card "Treino de hoje", ver `analise.md`): ritmo + fator de calor (temperatura + sol, ponto de orvalho e adaptação às corridas quentes) × pace do longão; com fator de 0,045 ou mais, já com a adaptação, 1 km a menos de bloco. O card "Calor no longão" mostra as horas das 5h às 21h e deixa escolher outra para ver a condição e o pace na tela; o plano e o envio ao Garmin não mudam. Sugere uma hora entre 5h e 10h quando o ajuste cai pelo menos 3 s/km. Abaixo de 3 s/km, o calor é ignorado. Sem ponto de orvalho, sem ajuste. Na véspera, com ajuste de 3 s/km ou mais na hora habitual, sai no horário dos avisos da véspera (Mais › Avisos, padrão 20:00) a notificação "Calor no longão de amanhã" com temperatura, orvalho, o quanto o pace sobe e a hora sugerida quando existe; abre o dia do longão no Treinador. Sem previsão ou abaixo do limite, o aviso é cancelado (`LongHeatNotifier`) | `TrainerHeat`, `TrainerHeatDayBuilder`, `heatBlockFactor`, `heatBlockReduction`, `RunWeatherConstants.minimumHeatSeconds` |
| Treino feito | pelo menos 90% do prescrito | `doneShare` |
| Longão falho | abaixo de 85% do prescrito; abaixo de 70%, o próximo longão fica 2 km menor | `longFailShare`, `longReduceShare`, `longReduceMeters` |
| Gel no longão | só em longão de pelo menos 15 km, 2 km antes do km em que o último longão quebrou | `gelMinimumMeters`, `gelBeforeFadeKm` |

**Ajustar plano:** pedido (viagem, dor, cansaço, mais tempo, meta), semana leve e troca de dias passam pela tela "Ajustar plano". O app calcula o ajuste com as mesmas regras desta tabela, mostra o antes × depois de cada dia que muda e só grava em Aplicar. O texto livre vira troca quando cita um verbo de troca e dois dias da semana; senão, a categoria sai das palavras do pedido junto com o atalho escolhido: "Estou com dor" vale como dor, e quando o texto não tem categoria o atalho decide ("Semana mais leve" vira cansaço, "Mudar prova ou meta" vira meta). "Pouco tempo" nunca vira "mais tempo". Pergunta sem categoria vai para a conversa com o treinador. O pedido vale a partir do dia escolhido (nunca antes de hoje), com data de fim opcional. Edição de um dia e mudança de paces ou meta continuam no formulário de cada um e aplicam ao salvar.

**Adiar o longão:** no dia do longão que está na semana do plano (sábado no padrão), enquanto ele não foi feito e o dia é hoje ou futuro, a aba Planejado mostra "Não dá no <dia>?" com "Fazer no <dia seguinte>". Só vale para o dia seguinte quando ele ainda está na mesma semana do plano (segunda a domingo); longão no domingo não tem a opção. Depois de mudar o dia do longão em "Mudar dias", o longão da semana atual, que ficou no dia antigo, continua com a opção. O dia seguinte não pode ser prova nem ter corrida feita. Os exemplos abaixo usam o padrão, sábado para domingo. O botão abre "Ajustar plano" no atalho "Adiar longão", com o antes × depois: o longão troca de dia com o dia seguinte (`swapWorkouts`), o dia do longão fica de folga quando o seguinte era folga, e a força fica no dia em que estava. A proposta diz que a semana seguinte sai depois do longão de domingo ou às 20h de domingo, exceto quando ela já foi publicada. Com treino forte (limiar ou VO2) no dia depois do longão adiado, a proposta avisa; a regra de véspera do longão da troca de dias também vale. O plano guarda o dia original em `postponedLongs`, junto com o JSON do plano que sincroniza entre aparelhos. A marca só vale enquanto o longão está de fato no domingo: se o dia volta à sugestão do treinador ou é trocado à mão, a semana deixa de contar como adiada (publicação, rótulos e o botão de adiar). A marca vale só para aquela semana: a estrutura e o dia do longão do plano não mudam, as semanas seguintes continuam com longão no dia original, e a readequação mantém os dois dias trocados porque eles ficam como editados. Na Semana, o dia original mostra "Folga" com "Longão adiado para domingo", e o domingo mostra o longão com a etiqueta "adiado" e "Voltar para sábado", que abre a mesma proposta ao contrário e tira a marca. Voltar só aparece enquanto o longão não foi feito e o sábado não passou. Arquivo: `TrainerEngineLongPostpone.swift`.

**Adiar um treino:** rodagem, rodagem opcional, limiar e VO2 da semana atual podem ir para outro dia da mesma semana, tanto um treino que passou sem corrida quanto um que ainda vem. Longão tem o fluxo próprio acima, e prova não muda de dia. O dia do treino não pode ter corrida feita, nem ser domingo (não há dia depois na semana), nem já fazer parte de um adiamento. O destino vai do dia seguinte ao treino (ou de hoje, para um treino que passou) até domingo, e só aceita dia de folga ou de rodagem opcional, sem corrida feita e que não esteja em outro adiamento. O sábado que ficou de folga por um longão adiado também serve; enquanto ele tiver um treino adiado, o longão não mostra "Voltar para sábado". Os outros dias aparecem desabilitados; sem nenhum livre, a tela manda para "Trocar dia". No dia, a aba Planejado mostra "Não deu para correr?" (dia que passou) ou "Não vai dar na <dia>?" com "Fazer em outro dia", que abre "Ajustar plano" no atalho "Adiar treino" com o primeiro destino livre já escolhido e o antes × depois, incluindo o dia de origem mesmo quando ele já passou. Sem dia vindo do card, o atalho escolhe o primeiro treino adiável da semana. O treino troca de dia com o destino (`swapWorkouts`): o dia de origem fica de folga, ou com a rodagem opcional que estava no destino, e a força fica onde estava. Por ficar de folga, o dia de origem deixa de contar como treino perdido; se o treino também não for feito no novo dia, ele conta como não feito lá. Limiar ou VO2 no dia seguinte ao longão gera aviso, e a regra de véspera do longão da troca de dias também vale. O plano guarda o adiamento em `movedWorkouts` (origem, destino e tipo), que sincroniza com o JSON do plano; a marca só vale enquanto o treino do tipo guardado está no destino e a origem está de folga ou opcional. Na Semana, a origem mostra "Folga" com "Adiado para <dia>", e o destino mostra o treino com a etiqueta "adiado" e "Desfazer", que abre a proposta ao contrário e tira a marca enquanto nenhum dos dois dias tem corrida feita. Com o domingo ocupado por um treino adiado, o longão de sábado deixa de oferecer "Fazer no domingo". O treino adiado para domingo vai ao relógio, porque a janela de envio já inclui o domingo, e a publicação de sábado não apaga o domingo da semana que fechou; no e-mail da semana ele entra como "a fazer". O evento vai no e-mail de mudança no plano como Ajustar plano. Arquivo: `TrainerEngineMove.swift`.

**Regras novas de prescrição:** o plano guarda a versão das regras com que foi gerado (`rulesVersion`). Mudança de regra de prescrição (zonas, ritmos, formato dos treinos) sobe `prescriptionRulesVersion`. Na abertura e depois do sync, com o histórico já carregado, plano ativo em versão diferente tem o detalhe dos treinos de hoje em diante gerado de novo, com os ritmos atuais e os pedidos ativos (dor, viagem, mais tempo). O esqueleto não muda: volume de cada semana, fase, estágio e tamanho do longão, foco de limiar e VO2, semanas leves e calmas. Ficam também os treinos passados, os feitos, os editados à mão e a troca por prontidão do dia salva em planos antigos. A versão do plano entra no histórico com o resumo "Treinos refeitos com as regras novas de zonas e ritmos." e o envio automático atualiza o relógio. Plano salvo antes do campo conta como desatualizado; plano novo já nasce na versão atual. Arquivo: `TrainerEngineRules.swift`.

**Treino de hoje ou amanhã mudou:** quando uma versão nova do plano (ajuste automático ou pedido feito no treinador) muda o treino de hoje ou de amanhã, sai a notificação "Treino de hoje mudou" ou "Treino de amanhã mudou" com o treino novo. Conta como mudança o tipo, o nome, a distância total, os blocos ou a faixa de pace; dia com corrida feita não conta. No limiar e no VO2 o texto lista os blocos e o descanso ("3 × 2 km com descanso parado de …"); nos outros, a linha do dia. Com relógio Garmin e corrida do treinador, acrescenta "O relógio já tem a versão nova." ou "Falta enviar ao relógio." (esta só sem envio automático de corrida). Entre 22h e 7h não sai push: a mudança do dia que vai amanhecer vira a linha "Treino de hoje mudou: …" no aviso da manhã, no lugar da linha da corrida. Se o aviso da manhã está desligado ou já saiu, o push sai às 7h, e o refresh em background atualiza o status do relógio antes disso. Mudança no treino de hoje depois das 22h não avisa. Enquanto o push ou a linha da manhã não saiu, qualquer mudança salva no plano, troca de relógio ou conexão do Garmin reescreve o texto com o treino atual do dia e o estado atual do relógio. Se o treino voltou a ser o de antes da mudança, ou o dia sumiu (plano apagado ou encerrado, ou ajuste que tira o dia), o aviso e a linha da manhã são cancelados. Versão que muda treinos depois de amanhã não gera push: entra só na lista de avisos como "Plano atualizado", com o resumo da versão, uma vez por versão; versão com ajuste por sinais já entra na lista pelo próprio aviso e não duplica. Arquivos: `App/Background/TrainerChangeNotifier*.swift`. Testes: `AppTests/TrainerChangeNotifierTests.swift`.

## Avaliação do ciclo

Depois de pelo menos 4 semanas (`TrainerEngineCycleConstants.swift`):

- **Aumenta:** o volume sobe 8% se pelo menos 90% dos treinos foram feitos e a prontidão ficou estável, com tolerância de 3 pontos.
- **Reduz:** o volume cai 10% se menos de 75% dos treinos foram feitos ou se a prontidão caiu 8 pontos.

## Dias e volume

Constantes: `TrainerEngineDaysConstants.swift`. Testes: `TrainerDaysTests.swift`.

- **Faixa por número de corridas:** para cada número de corridas, a tela de dias mostra a faixa de volume semanal. O início é a semana com rodagens de 40 min (`easyMinimumSeconds`); o confortável vai até rodagens de 60 min (`easyComfortSeconds`); o limite usa rodagens de 75 min e longão de 150 min, o mesmo do pico possível.
- **Sugestão na escolha:** se o pico ficar fora do confortável, o texto indica o número de corridas mais próximo em que ele fica no confortável.
- **Um dia a mais:** na análise do ciclo, com o pico sugerido, se a rodagem média passar de 60 min, houver dia livre e a corrida a mais encurtar a rodagem ou fizer a semana caber mais do volume planejado, aparece "Um dia a mais de corrida?" com a semana atual e a semana com uma corrida a mais. "Ver com N" abre a edição dos dias já com a corrida a mais; nada muda sem salvar. "Manter" esconde a sugestão até o próximo ciclo.

## Semana leve por sinais

Constantes: `TrainerEngineSignalsConstants.swift`. Testes: `TrainerSignalsTests.swift`, `TrainerSignalWeekTests.swift`.

- **Base:** a base continua 3:1, com a semana leve fixa da tabela de volume, que nunca é adiada.
- **Seis sinais:** cada um é medido contra a média pessoal de 60 dias:
  - HRV das 7 noites abaixo da média − 0,5 desvio padrão;
  - FC de repouso dos 7 dias 3 bpm acima;
  - sono dos 7 dias 45 min abaixo;
  - carga dos 7 dias acima de 1,3 × a média semanal de 28 dias;
  - desempenho: 2 qualidades seguidas fora do alvo, ou FC 5 bpm acima no mesmo ritmo de rodagem;
  - prontidão média dos 7 dias abaixo de 55.
- **Fechamento da semana:**
  - 0 ou 1 sinal: segue;
  - 2 sinais: a próxima semana tem 10% a menos e nada de acelerações;
  - 3 ou mais sinais, ou HRV e FC juntos: antecipa a semana leve, se a última foi há pelo menos 3 semanas, e o 3:1 recomeça.
- **Tipo da leve:**
  - sinais do corpo: 75% do volume, com 1 qualidade curta;
  - sinais do treino: 85% do volume, com a qualidade trocada por rodagem com acelerações.
- **Perto da prova:** a 21 dias da prova ou menos, a semana leve não é antecipada.

## Força

- **Volume de corrida:** a força (segunda superiores, quarta pernas, sexta corpo inteiro) não reduz o volume de corrida. O plano só mostra a força.
- **Dias:** o treinador avisa quando limiar, VO2 ou longão cai no dia seguinte a um dia de pernas, e sugere trocar o dia.
- **Fonte por dia:** cada dia de força vem do MFIT (professor, só leitura) ou do treinador. Quando o MFIT muda, só os dias do MFIT são trocados; os do treinador ficam, exceto num dia que o MFIT passou a ocupar, em que o MFIT vence (`StrengthSessions.merge`). Na edição, os dias do MFIT não aparecem para escolha.
- **Foco do dia do treinador:** superiores, pernas, corpo inteiro, mobilidade e core ou só mobilidade, com intensidade (leve, moderada, pesada), duração e local (academia, casa, só peso do corpo). Pernas moderada ou pesada e corpo inteiro pesado contam como dia de perna pesada.

- **Sem plano do treinador:** a força funciona do mesmo jeito no app (mas não vai para o relógio), guardada à parte (`TrainerStrengthStandaloneStore`) e levada para o plano quando ele é criado. O dia de corrida forte vem do nome do treino da assessoria no Garmin (`ExternalDayKind`): limiar, ritmo e tempo contam como limiar; VO2, intervalado, tiro e fartlek como VO2; longo, longão ou 18 km ou mais como longão; "prova" sem "ritmo" como prova. Semana de recuperação e semana da prova só se aplicam com plano.

### Plano de força

- **Plano:** objetivo (Performance na corrida, Força, Prevenção, Mobilidade para corrida ou Manutenção), dias com foco, minutos e local, validade, data de início e quem monta (Treinador ou Claude). Só um plano ativo por vez.
- **Validade:** até a prova, de 1 a 24 semanas ou até uma data. Os treinos do plano aparecem só entre o início e o fim; fora disso, nenhum dia do plano aparece.
- **MFIT em paralelo:** o MFIT nunca é substituído pelo plano. Num dia com os dois, a semana e o Hoje mostram dois cards, "MFIT" e "Plano".
- **Mobilidade:** foco próprio, só exercícios de mobilidade, sem carga.
- **Objetivo no gerador** (`StrengthContext.objective`, só nos dias do plano ativo):

| Objetivo | Dia novo | Efeito na escolha |
| --- | --- | --- |
| Performance na corrida | pernas, moderada, 40 min, academia | unilateral, pliometria, panturrilha e estabilidade de quadril antes de agachamento e terra (`performanceOrder`) |
| Força | corpo inteiro, moderada, 45 min, academia | ordem padrão do foco |
| Prevenção | corpo inteiro, leve, 30 min, academia | ordem padrão do foco |
| Mobilidade para corrida | mobilidade, leve, 20 min, casa | tornozelo, quadril e torácica só com exercícios dinâmicos: fica de fora alongamento (`STRETCH_`) e isometria |
| Manutenção | corpo inteiro, leve, 25 min, academia | ordem padrão sem pliometria |
- **Fim do plano:** a notificação "Plano de <objetivo> terminou" com "Foram X de Y treinos" sai às 21h do último dia de treino ou logo depois do último treino concluído, o que vier primeiro, uma vez por plano e só no iPhone. A tela Força oferece "Montar próximo plano" e "Repetir o mesmo plano" (mesmas sessões, a partir do próximo dia de treino).
- **Claude:** quando o plano é do Claude, o pedido usa o período e os dias do plano, e o resultado fora do plano é rejeitado.
- **Migração:** na primeira abertura, as sessões do treinador existentes viram um plano que termina junto com o plano de corrida (ou em 12 semanas, sem plano de corrida), com um aviso único para ajustar.

### Sugestão de dias e foco

Arquivo: `Insights/StrengthSessions.swift`. Testes: `InsightsTests/StrengthDayTests.swift`.

| Situação | Foco sugerido |
| --- | --- |
| Semana com dias do MFIT | mobilidade e core, leve, 25 min, para complementar o professor |
| Dia de qualidade (limiar, VO2, longão, prova) ou véspera | mobilidade e core, leve, 25 min |
| Qualidade em 2 dias, ou perna pesada já na semana | superiores, moderada |
| Sem qualidade nas 48 h seguintes | pernas, pesada |

### Treino gerado

Arquivos: `Insights/StrengthGenerator.swift`, `Insights/StrengthCatalog*.swift`, `Insights/GarminStrengthCatalogData.swift` (gerado), `Insights/StrengthProgression.swift`, `scripts/garmin-catalog.py`. Constantes: `StrengthGeneratorConstants`, `StrengthCatalogConstants`. Testes: `InsightsTests/StrengthGeneratorTests.swift`, `StrengthCatalogTests.swift`, `scripts/test_garmin_catalog.py`.

- **Catálogo:** o catálogo oficial de exercícios da Garmin (`Exercises.json`), com o nome em pt-BR da própria Garmin. O id é `CATEGORIA/EXERCICIO` (por exemplo `SQUAT/GOBLET_SQUAT`) e todo exercício vai ao relógio com categoria e `exerciseName`. Os treinos do MFIT não passam pelo catálogo: seguem com os exercícios do professor.
- **Fora do catálogo:** as categorias de cardio e equipamento especial (bike, elíptico, corrida, escada, escada de agilidade, cardio, sled, pneu, marreta, battle rope, sandbag e levantamento olímpico), as entradas genéricas `CORE`, `HIP_STABILITY` e `SHOULDER_STABILITY`, ruck, snatch, kipping, handstand, muscle-up, rosca de punho e alongamentos de pescoço e antebraço.
- **Metadados:** a Garmin só informa os músculos. O script `scripts/garmin-catalog.py` deriva padrão de movimento, equipamento, focos, regiões que carregam, unilateral e isometria pelo nome e pela categoria; `scripts/garmin-catalog-overrides.json` corrige casos pontuais e nomes sem tradução. O catálogo não é editado à mão: muda pelo script.
- **Sincronização:** `python3 scripts/garmin-catalog.py` baixa a lista atual da Garmin, regenera o catálogo e imprime o que mudou (novos com a classificação derivada, removidos e alterados; `--report <arquivo>` grava o texto). Removido que aparece em `StrengthCatalogConstants` é marcado como atenção e precisa de um novo destino no mapa de ids antigos. O script também grava `server/src/garminCatalogSnapshot.ts`, o retrato da lista bruta da Garmin (id e nome pt-BR) com os ids usados no mapa de ids antigos.
- **Aviso mensal:** o servidor de sync roda `/api/cron/garmin-catalog` pelo Vercel Cron no dia 1 às 12h UTC (9h de Brasília), protegido por `CRON_SECRET`. Ele baixa a lista da Garmin e compara com o retrato. Sem diferença, não faz nada; com diferença, manda e-mail para `ADMIN_EMAILS` com novos, removidos (destacando os que estão no mapa de ids antigos) e renomeados. O aviso para de chegar depois que o script roda e o servidor recebe o deploy com o retrato novo. A classificação continua só no script.
- **Equipamento por local:** academia aceita tudo; casa, o que o atleta marcou em "Em casa você tem" (halteres, elástico, kettlebell, bola de pilates, medicine ball, fita de suspensão, barra e anilhas) mais peso do corpo, começando com halteres e elástico; só peso do corpo, só peso do corpo. O pedido ao Claude leva a lista em `equipamento_casa`, e o validador do app e o do MCP usam a mesma lista.
- **Ids antigos:** os 61 ids do catálogo anterior (`agachamento-livre` etc.) continuam aceitos e viram o id novo (`StrengthCatalogConstants.legacyIds`), inclusive em trocas salvas e treinos do Claude já aplicados. As últimas cargas do MFIT casam pelo nome pt-BR da Garmin e pelo nome antigo do exercício.
- **Escolha:** dentro de cada padrão, nesta ordem: exercício composto antes de isolado; equipamento preferido do local (barra, máquina, cabo, halter, kettlebell, elástico, peso do corpo, medicine ball, bola suíça, suspensão; puxada vertical começa pelo cabo; pliometria, anti-extensão e mobilidade começam pelo peso do corpo); exercício simples (até 4 palavras, sem combinação como "_TO_" ou "_AND_" e sem variação avançada) antes de variação com `WEIGHTED_` e antes de combinação; e por fim uma ordem embaralhada que muda a cada bloco de 4 semanas (blocos contados a partir de 05/01/2026). Dentro do bloco o exercício se repete e a carga progride.
- **Tamanho:** até 8 exercícios por treino, 12 em mobilidade e core; o resto do tempo vira série extra.
- **Duração:** o treino fecha na duração escolhida com 5 min de tolerância. Quando o limite de exercícios chega antes, sobe até 4 séries a mais por exercício.
- **Foco mobilidade:** escolhe só exercícios de mobilidade de quadril, tornozelo e torácica, leve, sem carga nem sugestão de carga; perna leve. O gerador usa o mesmo caminho da semana da prova.
- **Dia de qualidade:** pernas ou corpo inteiro viram mobilidade e core, leve. Superiores e mobilidade ficam como estão. "Manter original" desfaz.
- **Semana de recuperação:** duração e séries a 70%.
- **Semana da prova:** nos 3 dias antes da prova, sem força; de 4 a 7 dias antes, só mobilidade, 15 min.
- **Prontidão abaixo de 50:** só mobilidade, 20 min. "Manter original" desfaz.
- **Dor marcada:** sai todo exercício que carrega a região (joelho, panturrilha e aquiles, lombar, quadril, ombro). Sem nada que sobre, cai para mobilidade.
- **Complemento ao MFIT:** padrões de movimento que o MFIT já trabalhou na semana vão para o fim da fila.
- **Progressão de carga:** com a última carga registrada e todas as séries fechadas, sobe 2,5% arredondado, no mínimo 1 kg. Sem fechar as séries, repete a carga. Sem histórico, sem carga sugerida.
- **Carga sugerida:** exercício com carga (barra, máquina, polia, halter, kettlebell, medicine ball) sem registro próprio recebe 80% da carga de outro exercício do mesmo padrão de movimento ou da mesma categoria da Garmin, com o rótulo "sugerida". Base preferida: mesmo equipamento; só depois o par barra e halter/kettlebell (barra para halter ou kettlebell conta 50%, por mão). Base bilateral para alvo unilateral conta 50%; base unilateral nunca serve a alvo bilateral. Entre as bases, vale a de registro mais recente (empate: id em ordem alfabética). O resultado arredonda para baixo ao incremento (barra, máquina e polia 2,5 kg; halter e medicine ball 1 kg; kettlebell 2 kg) e, abaixo de um incremento, não sugere. Vale no treino gerado e nos treinos do Claude sem `kg`; o MFIT não muda.
- **Séries e repetições:** principal com barra ou máquina pesada 4 × 6 (150 s), moderada 3 × 10 (90 s), leve 2 × 12 (60 s); acessório pesado 3 × 8, moderado 3 × 10, leve 2 × 12; panturrilha 2–3 × 10–12; pliometria 3 × 6 (90 s); core 2–3 × 10–12 ou 30–45 s; mobilidade 2 × 8 por lado.

## Envio ao Garmin

Arquivos: `GarminAPI/GarminPlannedPayload.swift`, `App/Trainer/Send/*`. Testes: `GarminAPITests/GarminPlannedUploadTests.swift`, `AppTests/TrainerSendTests.swift`.

- **O que vai:** só a semana publicada, de hoje até o domingo dela, por tipo (corrida, força ou os dois), com dias desmarcáveis. Na tela a semana aparece de segunda a sábado; o domingo entra quando tem treino. Com a semana começando no domingo, a janela vai de domingo a sábado (ver "Primeiro dia da semana"). Força dos dias do treinador e, com "Enviar os treinos do MFIT" ligado, os do MFIT. Antes da publicação, a semana publicada é a atual; depois, a seguinte (`TrainerSendWindow`). Todo envio automático apaga do Garmin o que o app enviou para semanas anteriores à publicada e para depois do domingo dela, de qualquer tipo e mesmo com o envio automático desligado (inclusive força do treinador e MFIT mandados antes para o plano inteiro). Os dias que já passaram dentro da semana publicada ficam no calendário da Garmin até a próxima publicação; depois dela, saem os dias anteriores a hoje. Se a limpeza falhar ou perder a vez para outro envio, o próximo envio refaz. O envio automático só roda no iPhone; o iPad mostra o que o iPhone enviou e só manda ao Garmin quando o envio é pedido na tela. Nesse envio manual, nada depois do domingo da semana atual é apagado, para não brigar com o iPhone enquanto a semana publicada não chega pelo sync.
- **Publicação semanal:** a semana fecha no dia do longão que está naquela semana do plano ativo (o treino `.long` da semana; com o longão adiado, o dia para onde ele foi; sem longão na semana, `dayPreference.longDay`; sem plano, sábado) quando o longão do dia aparece no sync (corrida do dia que o plano marca como longão; sem plano de corrida, qualquer corrida do sábado) ou a partir do horário de publicação, o que vier primeiro. O horário fica em Mais › Corrida › "Publicar a semana a partir de" (padrão 20:00, `weeklyPublishMinutes`, por conta e sincronizado entre aparelhos). Os exemplos abaixo usam o padrão: semana começando na segunda, longão no sábado, 20h. O app publica no primeiro momento em que roda depois disso (sync em segundo plano, abertura, pull); se o dia do longão passar sem rodar, publica no dia seguinte ou na segunda, e na segunda a semana publicada é a atual. Longão na sexta publica na sexta, e sábado e domingo publicam a qualquer hora. Longão no domingo publica no domingo. O longão só fecha a semana quando cai num dos três últimos dias da semana mostrada (sexta, sábado ou domingo com semana começando na segunda). Longão antes disso, inclusive no primeiro dia da semana mostrada (domingo com semana começando no domingo), não fecha a semana: ela é publicada no último dia, a partir do horário, e o longão feito não antecipa nada. Mudar o dia do longão no meio da semana não antecipa a publicação: a semana atual continua esperando o longão que ficou nela. Com o longão da semana adiado para o dia seguinte, o gatilho passa para esse dia: o longão no sync ou o horário de publicação desse dia, e no dia original não publica. O card Relógio mostra o dia e o horário reais ("após o longão de sáb ou às 20h", "após o longão de domingo ou às 20h de domingo" com o adiamento) e Mais › Avisos diz "No <dia>: a semana fechada e a próxima" no e-mail da semana. O domingo já entra na janela de envio quando tem treino, então o longão adiado vai ao Garmin, e a publicação de domingo só apaga os dias anteriores a hoje. Terça a sexta não publica, exceto na primeira execução depois da instalação: sem semana publicada guardada, o app publica na hora a semana atual e fecha a anterior. Publicar é: o treinador fecha a semana (`TrainerTrigger.weekEnded`, a mesma readequação de segunda, que não roda de novo), a semana publicada passa a ser a seguinte, o planejado da semana fechada vai para o cache de km planejados, o envio automático manda a semana nova e faz a limpeza acima, e sai o aviso "Semana N no relógio" ("X treinos de seg a sáb." ou "de dom a sáb.", conforme a janela; A semana N-1 fechou com A de B km. Resumo no seu e-mail."). A semana publicada fica guardada (`weeklyPublishedWeek`, sincronizada entre aparelhos) e não publica duas vezes. Só no iPhone. Esse aviso substitui o relatório de domingo às 20h, que o app cancela ao abrir em qualquer aparelho; o card do relatório no Hoje continua. Como os treinos de dias passados saem da Garmin, o km planejado de cada semana vem do plano do treinador (com "Corrida do treinador" ligado) ou do cache, e só sem os dois da soma do que está no Garmin.
- **E-mail da semana:** com "E-mail com a semana" ligado (Mais › Avisos, padrão ligado, preferência `weeklyEmail` que vai ao servidor como texto `true`/`false`), o app manda `POST /api/v1/weekly-email` com o payload versão 2. Semana fechada: os números do `WeeklyReport` (km feitos e planejados, corridas, treinos fortes no alvo, longão, melhor nota, atividades de força), cada dia de seg a dom com o planejado (título do treino do treinador e pace ou bloco principal) e o feito (km, pace médio e FC média, nota), com o status do card Semana, e cada sessão de força planejada (MFIT pela agenda do `StrengthSchedule`, treinador pelas sessões do plano de força) com a duração e a FC da atividade de força que casou com ela (uma atividade por sessão, de outro dia da semana quando não há no dia) ou "não feito"; dias e sessões da data da publicação em diante vão como "a fazer". O rótulo da semana leva o total do plano ("Semana 2 de 14 · 23 a 29/11"). Análise em até quatro seções por regra (ver "Análise da semana no e-mail" em `analise.md`). Semana nova: o volume, a fase e o motivo quando o fechamento mudou treinos; cada corrida com os passos que vão ao relógio (`TrainerSendBuilder.runSteps`: aquecimento, blocos com distância e pace, descanso parado ou trote entre tiros e blocos, desaquecimento) e a zona com a faixa de FC quando o passo tem FC; os dias sem treino como folga; e cada sessão de força com os exercícios (MFIT pelo programa, "séries × reps" ou tempo; treinador pelo treino gerado da sessão). Por fim, quantos treinos ficaram no relógio, separados em corrida e força. Os textos respeitam os limites do contrato e são cortados com reticências. O e-mail devido fica guardado junto com a semana publicada, antes do envio ao Garmin, e o corpo é montado na hora de mandar se ainda não existir. Sem rede ou com erro do servidor, tenta de novo a cada execução até dar certo ou a semana mudar. Com 401, para de tentar até o token da sessão mudar. Resposta "unverified" (e-mail da conta sem confirmação) ou "disabled" (envio desligado no servidor), e a chave desligada no app, não descartam o e-mail: ele continua guardado e sai na primeira execução depois de confirmar o e-mail ou ligar a chave, até a semana mudar. Com "unverified", Mais › Avisos mostra "Confirme seu e-mail para receber" com o botão de reenviar a confirmação. Só "enviado" ou "já enviado" encerram as tentativas e marcam a semana como enviada; se o e-mail devido some antes disso (versão anterior), ele volta a ser montado para a semana publicada.
- **E-mail de mudança no plano:** com "E-mail a cada mudança no plano" ligado (Mais › Avisos, padrão ligado, preferência `planChangeEmail`), o iPhone manda `POST /api/v1/plan-change-email` uma vez por evento que muda treinos: sinais do corpo (ajuste depois de um treino, semana alterada pelos sinais), troca na véspera (perna pesada), longão adiado ou de volta, Ajustar plano (pedido, semana leve, troca de dias), edição manual (treino, plano, força, modo do longão, desfazer edição) e plano novo. Cada dia de hoje em diante que mudou de tipo, distância, blocos ou pace entra com o antes e o depois (título, resumo dos blocos, km, faixa de pace), até 30 dias; treino criado vai sem antes e treino removido sem depois. Não sai e-mail quando nenhum dia muda, nem nas reconstruções internas: nomes refeitos, regras novas de prescrição, semanas preenchidas, migração da força detectada, fechamento normal da semana (já vai no e-mail da semana) e escolha de percurso. Mudança vinda do iPad pelo sync conta como evento quando traz versão nova do plano. O evento fica numa fila (até 20, por 7 dias) com um UUID próprio; falha de rede, 429, 5xx e "unverified" mantêm na fila, "already_sent", "disabled" e 400 tiram. Com 401, para como o e-mail da semana (`PlanChangeEmailBuilder`, `AppModel+PlanChangeEmail`, testes em `AppTests/PlanChangeEmailTests.swift`).
- **Corrida:** só entra com "Corrida do treinador" ligado. Enquanto a corrida vier da assessoria, fica desligado. Aquecimento e blocos por distância, alvo de pace e descanso parado por tempo. Todo passo em distância vai com pace como alvo principal: aquecimento, volta leve e desaquecimento com o pace da rodagem, blocos com o pace do bloco. Com limiar no relógio, todos levam a faixa de FC da zona como segundo alvo, inclusive VO2 e tiros curtos. A faixa da Z4 vai de 95% a 101% do limiar e a da Z5 de 102% até a FC máxima estimada pelo app (ver `analise.md`, "Limiar e FC máxima"); sem FC máxima, a Z5 vai só com pace. Trote de recuperação e descanso parado seguem sem alvo. Cada bloco vai como uma série só, "repetir N vezes (tiro + descanso)", com o descanso também depois do último tiro, para o bloco não se partir em dois no relógio. Se depois do bloco vier um descanso parado igual ou menor que o da série, ele não vai, porque a série já termina descansando. O treino de hoje vai como prescrito, sem correção de prontidão, calor ou perna pesada; só o percurso muda o pace por trecho. Com "Corrida do treinador" ligado, o app ignora os treinos que o Garmin marca como vindos da Treinus (`workoutProvider`): eles saem do Hoje, de Treinos, da nota, do mostrador e dos dias de corrida forte da força. No calendário do Garmin eles continuam.
- **Força:** cada exercício vira um grupo repetido pelo número de séries, com repetições ou tempo, descanso e carga em kg quando houver. A descrição vai sem acento.
- **Status:** novo (nunca enviado), mudou (o treino gerado ficou diferente do enviado) ou no Garmin.
- **Apagar o plano:** apaga do relógio as corridas e a força do treinador que o app enviou, de hoje em diante. Os treinos do MFIT ficam. Sem plano de corrida, a força do treinador não é enviada ao relógio.
- **Só o que o app criou:** o app guarda o id de cada treino que enviou e só substitui ou apaga esses. Treino que saiu do plano dentro desse período é apagado do Garmin. Ao abrir "Enviar ao Garmin" e antes do envio automático, o app confere o calendário do Garmin: treino enviado que não está mais lá (apagado no Garmin Connect ou no relógio) volta a "novo" e é enviado de novo.
- **Falhas:** para trocar um treino que mudou, o app cria e agenda o novo antes de apagar o antigo. Se criar ou agendar falhar, o antigo fica no calendário e o registro não muda; se o agendamento falhar, o treino recém-criado é apagado. Se apagar o antigo falhar (exceto "não encontrado"), o id dele vai para a lista de órfãos e sai na próxima limpeza, antes do próximo envio. Só um envio roda por vez, e ele não é cancelado ao sair da tela.
- **Só o iPhone envia:** envio automático, "Enviar ao relógio" da notificação e dos avisos, e o botão de "Enviar ao Garmin" só rodam no iPhone. No iPad, a tela mostra "O envio ao Garmin sai do iPhone." e o aviso "não está no Garmin" não sai.
- **Envio automático:** desligado, só corrida, só força ou os dois. Quando ligado, roda ao abrir o treinador, quando o plano muda e no refresh em background, depois do ajuste do plano e da busca do MFIT. O resultado do último envio fica guardado: com falha, a Semana mostra no topo "O último envio ao relógio falhou", com o motivo, e leva ao Plano. Um envio sem falha apaga o aviso.
- **Relógio sem o treino de amanhã:** no horário dos avisos da véspera (Mais › Avisos, padrão 20:00), quando algum treino de amanhã que entra no envio (corrida do treinador, força do treinador ou MFIT com envio ligado) está "novo" ou "mudou", sai a notificação "<treino> de amanhã não está no Garmin" (ou "N treinos de amanhã não estão no Garmin"). Com um treino só em "mudou", o texto diz que o relógio ainda tem a versão anterior. A ação "Enviar ao Garmin" abre o app e envia tudo o que está pendente; tocar na notificação abre Enviar ao Garmin. O app agenda quando roda antes desse horário e cancela quando nada de amanhã está pendente. Só com relógio Garmin e conta Garmin conectada. O app recalcula este aviso, o de calor no longão e o de treino que mudou a cada mudança salva no plano, ao apagar o plano, ao trocar de relógio e ao conectar ou desconectar o Garmin. Arquivos: `App/Background/WatchPendingNotifier*.swift`. Testes: `AppTests/WatchPendingNotifierTests.swift`.
- **MFIT:** com "Enviar os treinos do MFIT" ligado (só no Garmin), entram os treinos do professor da semana publicada, até o fim da prescrição quando ele cai antes. No Garmin, todos os treinos vão só com o título (o do MFIT é o nome do treino do professor), sem prefixo. Cada exercício usa o exercício do catálogo da Garmin quando o nome do MFIT tem par no mapa `mfit` do `exercise-media.json`; sem par, vai com o nome do professor e a categoria que o parser do MFIT adivinha (`TOTAL_BODY` se nenhuma). Dia em que o Claude substituiu o MFIT fica de fora. Desligar a opção apaga do Garmin os treinos do MFIT que o app enviou. Testes: `AppTests/MFITSendTests.swift`.
- **Categoria da Garmin:** exercício sem par no catálogo vai com a categoria tirada do nome, traduzida para uma que a Garmin aceita (adução → `HIP_STABILITY`, cadeira extensora → `SQUAT`, crucifixo inverso → `FLYE`). Categoria fora do catálogo vira `TOTAL_BODY`; a Garmin recusa o treino inteiro (código 400) com uma categoria que não conhece. O mapa de músculos da força continua usando a categoria original.
- **Erro no envio:** o resultado mostra o motivo do primeiro erro: sessão do Garmin vencida, limite de envios ou o código que a Garmin devolveu.

## Percursos

Arquivos: `Metrics/CourseSegments*.swift`, `Metrics/RouteMatch*.swift`, `Insights/TrainerEngineCourse*.swift`, `GarminAPI/GarminCourses*.swift`, `App/Trainer/Courses/*`. Testes: `MetricsTests/CourseSegmentsTests.swift`, `MetricsTests/RouteMatchTests.swift`, `InsightsTests/TrainerEngineCourseTests.swift`, `AppTests/CourseLibraryTests.swift`, `AppTests/CourseSaveTests.swift`, `AppTests/TrainerSendTests.swift`.

O plano prescreve o ritmo como se o treino fosse no plano. Um percurso vinculado troca o ritmo de cada trecho pelo ritmo ajustado à altimetria, sem mudar distância, nome, volume da semana nem o plano salvo: o ajuste é feito na hora de montar o treino do dia (Dia, Hoje e envio).

- **Lista:** Plano › Corrida › Percursos. Cada percurso vem de um curso do Garmin Connect (com apelido) ou de um treino feito ("Salvar como percurso"). Guarda até 500 pontos com altitude (`CourseLibraryConstants.maximumPoints`), o tipo (volta ou ida) e a origem. A lista e os vínculos ficam fora do plano, por conta, e sincronizam entre iPhone e iPad.
- **Vínculos e ordem de resolução:** troca do dia (só aquele treino, guardada no plano em `courseOverrides`, inclusive "nenhum") > vínculo do dia da semana com o tipo de treino > vínculo do tipo (longão, média-longa, rodagem, opcional, limiar, VO2). Prova e folga nunca recebem percurso: na prova vale o Pace Pro.
- **Trechos:** o perfil é amostrado a cada 50 m (`sampleMeters`). Inclinação média acima de +1,5% é subida, abaixo de −1,5% é descida e o resto é plano (`climbGrade`). Trechos vizinhos do mesmo tipo se juntam, e o trecho menor que 400 m (`minimumSegmentMeters`) junta ao vizinho de inclinação mais parecida. As voltas não se fundem entre si: cada volta repete os trechos da primeira. Resto final menor que 400 m junta ao trecho anterior.
- **Ajuste do ritmo:** custo de Minetti (`minettiCost`) na inclinação do trecho, sobre o centro da faixa do passo, amortecido pela metade (`minettiDamping` 0,5), com a inclinação limitada a ±45%. Trecho plano fica sem ajuste. Subida no máximo +25 s/km (`maximumSlowdown`), descida no máximo −10 s/km (`maximumSpeedup`). A faixa mantém a largura: os dois limites andam o mesmo tanto.
- **Voltas e ida:** percurso de volta menor que o treino repete as voltas e a última pode ser parcial (`CourseLibraryConstants.lapTolerance` de 2% antes de contar mais uma volta). Percurso de ida vai até o fim e volta pelo mesmo trajeto com o perfil espelhado, repetindo se preciso. Treino menor que uma volta usa o começo do percurso, cortado na distância do treino.
- **Passos:** passo contínuo com pace e pelo menos 400 m (`uncutStepMeters`) é cortado nos limites dos trechos; um pedaço menor que 400 m junta ao vizinho. Repetições são expandidas, então cada tiro cai num ponto diferente do percurso. Strides e passos curtos não são cortados e recebem o ajuste médio dos trechos em que caem. A FC da zona continua como segundo alvo de cada passo.
- **Limite de passos:** o Garmin aceita até 50 passos (`maximumGarminSteps`). Se o treino passar disso, o trecho mínimo sobe de 200 em 200 m (`minimumSegmentGrowth`) até caber.
- **Reenvio:** a assinatura do envio inclui o percurso. Trocar o percurso, o vínculo ou os pontos muda o treino e ele volta a "mudou" para ser enviado de novo. O registro do envio guarda o percurso e os trechos para a análise do treino feito (ver `analise.md`).
- **Na tela:** o Dia mostra o mapa colorido por trecho, a altimetria, o aviso de largada, "Pace no plano" e o tempo previsto no percurso, e a Estrutura com a volta 1 aberta e as voltas com os mesmos alvos resumidas. O Hoje mostra o tempo no percurso e o nome do percurso com as voltas.
- **Salvar como percurso:** no Feito de uma corrida com rota, se a rota não corresponde a um percurso da lista (largada a menos de 150 m e 90% dos pontos a menos de 50 m do traçado, `RouteMatchConstants`). O app procura voltas repetidas (passagem a menos de 50 m da largada, volta de pelo menos 1 km, voltas com até 3% de diferença) e oferece a volta completa, sem o trajeto até ela, ou a atividade inteira. O tipo padrão é volta quando largada e chegada ficam a menos de 150 m. Salvar cria o curso no Garmin; se o Garmin recusar ou não houver conta, o percurso fica "só no app" e a tela oferece exportar o GPX. Quando a lista de cursos do Garmin é carregada, um percurso "só no app" com o mesmo trajeto de um curso do Garmin (tamanho até 10% diferente e `RouteMatch.matches`) ganha o id do curso e deixa de ser "só no app".

Mudar estas regras não sobe `prescriptionRulesVersion`: o ajuste não fica no plano salvo, então o treino do dia já sai com a regra nova sem refazer o plano.

## Envio ao Apple Watch

Arquivos: `App/Trainer/Send/AppleWorkoutBuilder.swift`. Testes: `AppTests/AppleWorkoutBuilderTests.swift`.

- **Quando:** a conta usa Apple Watch (Ajustes › Relógio). Os treinos vão pelo WorkoutKit e aparecem no app Exercício, em Treinos personalizados, às 6h do dia.
- **Corrida:** sempre do treinador (não há assessoria no Apple Watch). Aquecimento e desaquecimento por distância; cada bloco vira um intervalo com alerta de faixa de velocidade (o pace mais lento e o mais rápido do bloco); repetições viram um bloco com o número de voltas; descanso parado por tempo.
- **Força:** treino de força com meta de tempo. Tempo = soma de séries × (tempo do exercício ou 4 s por repetição + descanso), arredondado para cima em minutos. Os exercícios ficam no app do iPhone.
- **Status, substituição e remoção:** os mesmos do Garmin, usando o id do plano agendado. Sem envio automático.

## Plano no relógio (campo Treino)

Arquivos: `Insights/WatchRun*.swift`, `App/Watch/WatchFaceBuilder.swift`, `RemoteSync/RemoteSyncTypes.swift` (`WatchFaceRun`), `server/src/validate.ts`. Testes: `InsightsTests/WatchRunTests.swift`, `AppTests/WatchFaceBuilderTests.swift`, `RemoteSyncTests/WatchFaceTests.swift`, `server/test/watch.test.ts`. Formato completo em `tasks/campo-treino-contrato.md`.

Quando há corrida de hoje no calendário do Garmin, o mostrador leva o campo `run` (versão 1, só inteiros) para o campo de dados Treino. Sem corrida hoje, o `run` não vai.

- **Passos:** saem do treino como está no Garmin, com as repetições expandidas, um por passo que o relógio executa, na mesma ordem. Cada passo leva o tipo (aquecimento, contínuo, tiro, descanso/trote, desaquecimento, stride), metros ou segundos, a faixa de pace do passo (a mesma que foi ao relógio, com o percurso), o segmento do anel, o terreno do percurso, o tiro e o total da série, a marca de calor (sempre 0) e a zona de FC.
- **Zona:** vem do passo do treinador (`TrainerZones.zone`) quando o registro do envio é desse treino do Garmin. Cada passo do Garmin pega a zona do passo do treinador que cobre o meio dele na distância, com o mesmo tipo (aquecimento, ativo, trote, desaquecimento), então os trechos do percurso e as repetições ficam com a zona do bloco de origem. Descanso parado, trote sem zona e treino que não veio do app vão com 0 (desconhecida).
- **Label:** o tipo do treino em maiúsculas, até 14 caracteres. Com o treino do treinador: longão é LONGÃO (PROGRESSIVO no longão progressivo), rodagem é RODAGEM, opcional é REGENERATIVO, limiar é LIMIAR (RITMO com ritmo de prova, PROGRESSIVO no limiar progressivo), VO2 é VO2 (RITMO com pace-alvo), prova e folga são TREINO. Sem ele, o título do treino no Garmin decide pela mesma regra (progressivo, longão, regenerativo ou opcional, rodagem ou média-longa, ritmo ou pace-alvo, limiar, VO2 ou subidas), e o padrão é TREINO.
- **Terreno:** vem dos trechos guardados no registro do envio (`courseTargets`), casando pela posição e pelos metros do passo. Treino que não foi enviado pelo app vai sem terreno.
- **Anel em tiros:** VO2 (ou treino com bloco `intervals`) tem um segmento por tiro, inclusive o fechamento. Aquecimento, descansos, strides e desaquecimento ficam fora. Treino que não veio do app conta como tiros quando tem uma série com descanso ou trote.
- **Anel por etapas:** nos outros treinos, um segmento por etapa: aquecimento, cada bloco, cada trote por distância e o desaquecimento. Passos contínuos seguidos com a mesma faixa antes do ajuste do percurso são a mesma etapa, então os trechos do percurso ficam num segmento só. Descanso parado e strides ficam fora.
- **Passo por tempo:** conta no anel e no total com os metros estimados pelo pace médio da faixa (sem faixa, um pace padrão por tipo). Descanso parado não conta metros.
- **Calor:** sem correção de calor; o alvo é o prescrito. A tabela `heat` vai vazia e a marca de calor de cada passo vai 0, sem mudar a versão do contrato.
- **Limites:** até 80 passos, 40 segmentos e 12 horas; passo até 50 km ou 2 h; pace entre 2:00 e 15:00/km (fora disso, sem faixa). Treino que passa disso vai sem `run`. No servidor, um `run` inválido é descartado sozinho e o resto do mostrador é gravado.

## Força nos avisos

- **Aviso da manhã:** depois da prontidão, cita a força do dia de qualquer fonte: "Força: MMII." para o MFIT e "Força: mobilidade e core, 25 min." para o treinador. Quando uma regra mudou o treino do treinador (dia de qualidade, recuperação, prova ou prontidão), vira "Força ajustada:". Dia sem força ou nos 3 dias antes da prova não cita nada (`MorningStrengthText`).
- **Treino novo no MFIT:** o programa do professor é buscado nas telas e no refresh em background. Treino novo, removido ou com título ou exercícios alterados gera a notificação "Treino novo no MFIT": "<professor> mudou o treino de <dia>: <treino>." com uma mudança, ou "<professor> mudou N treinos.". Sai uma vez por versão do programa, e a primeira leitura não avisa. Com "Enviar os treinos do MFIT" ligado no Garmin, acrescenta "Já está no relógio." ou "Falta enviar ao relógio."; no refresh em background, o aviso é agendado antes do envio automático e, se ainda não saiu, a frase do relógio é atualizada depois do envio. Entre 22h e 7h espera até 7h. Abre Treinos › Força (`MFITChangeNotifier`, `StrengthProgramStore.changes`). Testes: `AppTests/MFITChangeNotifierTests.swift`.
- **Relatório de domingo:** o bloco de força mostra as sessões feitas contra as planejadas por fonte, como "MFIT 3 de 3 · Treinador 1 de 2", quando a semana tem dias do treinador (`StrengthTally`).

## Treinos de força do Claude

Arquivos: `Insights/ClaudeStrength*.swift`, `App/Trainer/Claude/*`. Testes: `InsightsTests/ClaudeStrengthTests.swift`, `AppTests/ClaudeAppTests.swift`, `AppTests/StrengthPlanScheduleTests.swift`.

- **Pedido:** a tela Força copia um pacote com instruções, contexto (dias do treinador e do MFIT, corrida do período, prontidão de 7 dias, dor, últimas cargas, catálogo, regras e prova) e o formato da resposta. O catálogo vai filtrado pelos locais dos dias do treinador e sem os exercícios que carregam região com dor, uma linha por exercício no formato `id|padrao|equipamento|regioes|focos|marcas` (`u` unilateral, `i` isometria). Período: próxima semana (segunda a domingo) ou até a véspera da prova-alvo; sem prova, 12 semanas.
- **Formato:** JSON `versao` 1, com `treinos` por `dia`, `foco`, `minutos`, `local`, `porque` e `exercicios` (`id` do catálogo, `series`, `reps` ou `segundos`, `descanso`, `kg`).
- **Erros que bloqueiam o dia:** data inválida, dia passado ou fora do período, dia do MFIT, dia sem força do treinador, exercício fora do catálogo ou do local, exercício em região com dor, séries fora de 1–6, reps fora de 1–30, segundos fora de 10–120, descanso fora de 0–240, mais de 12 exercícios, perna pesada (2 ou mais exercícios de agachamento, terra, unilateral ou pliometria com barra, máquina, halter ou kettlebell) nas 48 h antes de limiar, VO2 ou longão, e força nos 3 dias antes da prova.
- **Avisos:** duração estimada a mais de 10 min dos minutos do dia; carga mais de 5% acima da última.
- **Substituir o MFIT:** um dia do MFIT só é aceito com `"substitui_mfit": true` (aviso, não erro). Ao aplicar, aquela data fica só com o treino do Claude: o treino do professor some da semana, do card do Hoje e do aviso da manhã, e o app tira do calendário do Garmin o treino de força agendado naquele dia que não foi criado por ele (o treino continua na biblioteca). As outras datas do mesmo dia da semana seguem com o MFIT.
- **Uso:** os dias aplicados substituem o gerador naquela data. Prontidão abaixo de 50 e semana da prova trocam pelo treino do gerador com o aviso; dor marcada depois tira os exercícios afetados. Os treinos do Claude de um plano saem quando o dia da semana deixa o plano ou o plano termina. Mudar só o foco de um dia que continua no plano mantém o treino do Claude, e o card do dia avisa "Montado para <foco do treino>. O plano agora pede <foco do plano>." (`StrengthPlanText.claudeFocusChanged`). "Voltar ao gerador" apaga o daquele dia. Treinos de dias passados são descartados.

## MCP de força

Arquivos: `server/src/mcp/*`, `server/src/mcpTokens.ts`, `App/Trainer/Claude/ClaudeSync*.swift`, `App/Trainer/Claude/ClaudeSettingsSection.swift`. Testes: `server/test/mcpRoute.test.ts`, `server/test/mcpStrengthValidator.test.ts`, `server/test/mcpTokens.test.ts`, `AppTests/ClaudeSyncTests.swift`.

- **Conexão:** Ajustes › Claude gera um token só do MCP (32 bytes, o servidor guarda só o hash). Gerar outro invalida o anterior; revogar apaga. Endpoint `https://training.aglv.dev/mcp`, JSON-RPC por HTTP, `Authorization: Bearer <token>`.
- **Ferramentas:** `contexto_forca` (pacote do app), `validar_treinos` (mesmas regras do app, com o catálogo do próprio contexto) e `salvar_treinos` (grava para o app revisar).
- **Sincronização:** o app sobe o contexto como preferência `strengthContext` ao abrir a Força e quando os dias de força mudam, só se o conteúdo mudou. O servidor grava a resposta como preferência `strengthClaude`. O app mostra "O Claude enviou treinos", valida de novo em Swift e só aplica quando o atleta confirma.
- **Limite:** 60 chamadas por minuto por token; corpo até 256 KB.
- **Paridade:** `server/test/fixtures/strength-catalog.json` é gerado do catálogo Swift, nas mesmas linhas compactas do pacote (`WRITE_FIXTURES=1 swift test --filter StrengthCatalogFixtureTests`); o teste em Swift falha se o catálogo mudar sem atualizar a fixture. O validador do servidor aceita o catálogo em linhas e também em objetos, formato que as versões anteriores do app mandam.

## Força ao vivo

Arquivos: `Insights/LiveStrengthPlans*.swift`, `MFIT/MFITParser.swift` (`target(in:)`), `Insights/LiveStrengthSessionTypes.swift`, `Insights/LiveStrengthQueue*.swift`, `Insights/LiveStrengthReport*.swift`, `Insights/LiveStrengthWatch*.swift`, `Insights/LiveStrengthLive*.swift`, `Insights/LiveStrengthUpload*.swift`, `Widgets/StrengthLive*.swift`, `App/Strength/WatchLink/`, `GarminAPI/ExerciseSetsUpload*.swift`, `ForcaApp/`. Testes: `InsightsTests/LiveStrengthPlansTests.swift`, `LiveStrengthQueueTests.swift`, `LiveStrengthReportTests.swift`, `LiveStrengthWatchTests.swift`, `LiveStrengthLiveTests.swift`, `LiveStrengthUploadTests.swift`, `MFITTests/MFITTargetTests.swift`, `GarminAPITests/ExerciseSetsUploadTests.swift`. No relógio: `ForcaApp/source/SessionQueue.mc`, testes em `ForcaApp/test/` (`ForcaApp/test-local.sh`).

- **Treino do relógio:** o treino do dia, do MFIT ou do treinador, vira uma lista de blocos. No MFIT, cada bloco do professor é um bloco, e bloco com mais de um exercício é bi-set (A1 → A2 sem descanso, descanso no fim da rodada). No treinador, cada exercício é um bloco. Ids estáveis: `b1`, `b1e1`, `b1e2`.
- **Tipo da série:** com segundos e sem repetições, é por tempo. "cada lado", "cada perna", "cada braço", "por lado" ou "unilateral" na instrução do MFIT marcam unilateral, e os dois lados contam como uma série. No bi-set do MFIT, o alvo e o unilateral saem da instrução do bloco, porque o professor escreve uma só para a dupla. Exercício sem número de repetições no plano (por exemplo, "até a falha") herda, nas séries seguintes, as repetições da última série ajustada do mesmo exercício, no relógio, na tela ao vivo e no envio ao Garmin Connect (`LiveStrengthQueue.inheritedReps`). Peso corporal ("PC"): no treinador, vem do equipamento do catálogo, e a carga planejada é a do treino ou a sugerida; no MFIT, a carga planejada é a do professor e, sem ela (o bi-set do MFIT não traz carga), a da última série com carga da última vez; sem nenhuma das duas, é peso corporal.
- **Última vez:** quando a última vez só tem a carga, aparece "23 kg". A chave de carga é o id do catálogo (`CATEGORIA/EXERCICIO`) no treinador e a mesma chave do histórico do MFIT (`MFITParser.exerciseKey`: nome sem o trecho entre parênteses, sem acento e em minúsculas) no MFIT. A carga real volta pela mesma chave: no treinador, para a progressão; no MFIT, para o histórico de cargas do MFIT.
- **Eventos:** o relógio manda cada ação como evento com id e número de sequência: série feita, ajuste de uma série, pular, fazer agora e deixar de fora. O estado sai de aplicar os eventos em ordem de sequência; evento repetido (mesmo id) conta uma vez, e evento atrasado entra na posição certa.
- **Próxima série:** no bloco atual, o exercício com menos séries feitas (empate: a ordem do bloco). A carga planejada é a da última série feita daquele exercício; sem série feita, a do plano. Ajustar a carga de uma série muda o plano das seguintes.
- **Pular · fazer depois:** o bloco vai para o fim da fila com as séries que faltam e entra na fila pendente. Parar um exercício no meio usa o mesmo pular.
- **Fazer agora:** o bloco escolhido sai da fila pendente e entra no lugar do atual, e o atual vai para o fim e para a fila pendente. No exercício que já é o atual (o pendente que voltou no fim do treino), ele só sai da fila pendente.
- **Deixar de fora:** o bloco sai da fila pendente e o que foi feito fica registrado.
- **Resumo:** volume = repetições × carga (unilateral conta os dois lados; peso corporal conta 0). A variação compara só os exercícios que têm última vez e alguma série feita hoje, com o mesmo conjunto dos dois lados. Séries feitas contra as planejadas. "Fora do plano" conta as séries com repetições (ou segundos) diferentes do alvo.
- **Chip por exercício:** carga máxima feita acima da planejada → "+X kg"; abaixo → "−X kg"; mesma carga e repetições abaixo do total planejado → "−N reps"; exercício sem nenhuma série feita (deixado de fora, esquecido na fila ou não alcançado antes de salvar) → "pulado"; senão, "=". Carga diferente ganha das repetições.
- **Carga real:** a carga registrada de cada exercício é a da última série com carga, com "todas as séries fechadas" quando fez todas as séries com pelo menos as repetições do alvo. No treinador, esse registro alimenta a progressão e a carga sugerida do próximo treino; no MFIT, vai para o histórico de cargas do MFIT.
- **Relógio:** o `Training` guarda o treino do dia e roda sem o iPhone. Botões: o de baixo (LAP no 965) conclui a série e pula o descanso; o de cima (START) pausa com Retomar / Salvar / Descartar; UP/DOWN ou deslizar troca a visão (série, exercício, treino), que volta sozinha à principal em 8 s; no descanso, UP/DOWN abre o ajuste da série que acabou, em que START passa de campo e grava e o botão de baixo cancela; segurar UP (ou o botão de baixo no Venu 3) abre "Fazer agora" e "Pular · fazer depois". O ajuste de carga anda de 2,5 kg; de repetições, 1; de tempo, 5 s. O descanso vibra com dois pulsos aos 10 s e três no zero, e no zero o relógio vai sozinho para a próxima série (a série por tempo espera o botão para começar a contagem). Se o ajuste estiver aberto no zero, o relógio vai para a série quando o ajuste fecha. Bi-set vai de A1 para A2 sem descanso. Na série por tempo, o botão de baixo começa a contagem e a série fecha sozinha no zero. Pausar congela o descanso e a contagem.
- **Eventos do relógio:** cada ação vira um evento `{id, sequence, action}` com o id `<início do treino>-<sequência>`, no formato que `LiveStrengthQueue.decodeWatchEvents` lê (início da série em segundos desde 1970). Os eventos e as séries ficam no armazenamento do relógio a cada série.
- **Treino para o relógio:** depois de cada sync e sempre que o app abre, o iPhone manda ao relógio o treino de força de hoje e o de amanhã (`LiveStrengthWatch.message`). O MFIT do dia vem primeiro, a não ser que o treinador tenha trocado o dia; sem MFIT, vai o do treinador. A última vez do MFIT é o registro de cargas mais recente antes do dia do treino. Cada plano leva uma versão (hash do conteúdo), e o iPhone guarda os planos enviados por versão só depois que o relógio confirma o recebimento; o envio e a confirmação são por relógio. Ao abrir, o app de força no relógio pede o treino do dia (`needPlans`), e o iPhone reenvia na hora, porque uma mensagem que chega com o app fechado se perde. No início do treino, o relógio manda a versão do plano que está usando e o próprio plano. O iPhone monta a sessão com o plano daquela versão; se não conhece a versão, monta com o plano que veio do relógio, completando categoria e chave de carga pelo nome do exercício. Sem nenhum dos dois (treino de exemplo do build de debug), o iPhone não monta sessão e não envia séries ao Garmin. Se chegar série sem sessão aberta, o iPhone pede ao relógio (`resync`), no máximo uma vez a cada 30 s, que reenvie o início e as séries. O iPhone só reenvia quando o conteúdo muda. O relógio guarda os dois e abre o do dia; se o treino ainda não começou, troca na hora.
- **Canal relógio ↔ iPhone:** Bluetooth pelo Connect IQ Mobile SDK. O relógio manda cada evento na hora, em lotes de até 10, e repete a cada 5 s até o iPhone confirmar (`ack` com a maior sequência recebida, enviado só depois que o iPhone consegue ler o lote). No início do treino, o relógio avisa o iPhone, que mostra a notificação "Treino de força começou" quando o app não está na tela. Com o app fechado pelo sistema, o iOS relança o app pelo Bluetooth; fechado pelo usuário, os eventos esperam no relógio até o app abrir.
- **Live Activity:** o relógio manda a fase (série, descanso, fim do descanso, pausa), a FC e o fim do descanso quando a fase muda e a cada 15 s. O iPhone junta isso com os eventos (`LiveStrengthLive.card`): fazendo mostra a próxima série com o alvo, a última vez e as séries do exercício; descanso mostra a série feita, a próxima e a contagem; fim do descanso mostra o tempo extra ("+0:22"). O card da aba Hoje mostra os números do treino num card e, em outro, o exercício da vez com uma faixa do momento (fazendo, descanso ou hora da série). O topo traz as séries do treino e a FC. O iOS só deixa criar o Live Activity com o app na tela: ele aparece quando o app abre (pela notificação de início ou à mão) e fecha quando todas as séries terminam.
- **Card Relógio:** no dia com treino de força, antes de o treino começar, Treinador › Força abre com o card "Relógio": com o treino de hoje já confirmado pelo relógio (a versão do plano de hoje está entre os planos entregues), "salvo no relógio · funciona sem o iPhone" e como começar; sem confirmação, "ainda não chegou ao relógio" e "Enviar de novo", que reenvia a todos os relógios; sem relógio escolhido, "Escolher relógio". O card some quando o treino começa ou depois do resumo do dia.
- **Tela ao vivo:** durante o treino, Treinador › Força abre com o acompanhamento (`LiveStrengthLive.screen`): tempo, FC e séries do treino; o exercício da vez em dois cards, o momento (fazendo com o alvo, descanso com a contagem ou hora da série) e as séries em tabela Série / Feito / Plano / Última (repetição abaixo do alvo ou carga diferente do plano em amarelo, a próxima com contorno lime); e os outros exercícios em três seções: "A seguir" (na ordem da fila), "Para depois" (os pulados, com quantas séries faltam e "Fazer agora") e "Feitos" (recolhida, abre com um toque). Os exercícios são numerados em sequência. No bi-set, o card Agora mostra a rodada inteira ("Bi-set B · rodada 2 de 4", B1 + B2 e o descanso no fim) e a tabela vira Rodadas, uma coluna por exercício; o bi-set não se repete em A seguir. Na lista, o bi-set aparece agrupado ("BI-SET A · 3 rodadas · desc. 0:45", com A1 e A2 e as rodadas feitas). A aba Hoje mostra um card "Ao vivo · Força" com o mesmo resumo, que abre essa tela. Os dois somem quando todas as séries terminam ou 4 h depois do início.
- **Ações no iPhone:** na tela ao vivo, o card Agora tem "↻ Pular · fazer depois" e cada pulado da lista tem "Fazer agora". Com séries já feitas, pular pede confirmação dizendo quantas vão para o fim. O iPhone só manda o pedido (`command`); o relógio aplica com as mesmas regras do menu dele (pular só o exercício da vez, nada durante a pausa) e devolve o evento, e a tela mostra "Relógio atualizado" quando o evento volta. Com o relógio desconectado, os botões ficam apagados. Concluir, ajustar, pausar e salvar continuam só no relógio.
- **Carga pelo iPhone:** um toque no exercício (no card Agora ou em A seguir) abre o ajuste: carga em passos de 2,5 kg, "Peso corporal" e se vale para as séries que faltam ou só para a próxima. O iPhone manda o pedido (`setWeight`); o relógio aplica, grava o evento e devolve. A carga pedida passa na frente da carga da última série feita; "só a próxima" vale para uma série. Ajustar a carga de uma série no relógio desfaz o pedido. Peso corporal fica guardado pela chave de carga e vale para os próximos treinos com o exercício (o plano enviado ao relógio sai sem carga).
- **Correção depois do treino:** no resumo, um toque no exercício abre as séries feitas para corrigir repetições e carga. A correção entra como ajuste da série, atualiza o resumo, a carga do próximo treino e o histórico de cargas, e reenvia as séries para a mesma atividade no Garmin Connect, que já é do app.
- **Séries no Garmin Connect:** o Garmin conta séries pelos registros de série do `.FIT`, que um app Connect IQ não grava. Ao salvar, o relógio avisa o iPhone (`finished`, com duração e FC média). O iPhone procura nas últimas atividades a de força que começou até 3 min do início no relógio (`LiveStrengthUpload.match`), confere que ela não tem nenhuma série e envia as séries com os descansos entre elas (`LiveStrengthUpload.sets`, `PUT /activity-service/activity/{id}/exerciseSets`): início em UTC, duração, repetições e carga em gramas. O nome do exercício vai junto com a categoria. No treinador ele já vem do catálogo; no MFIT, o nome do professor é casado com o catálogo da Garmin (`StrengthCatalogMatch`): primeiro por uma tabela de nomes comuns de academia (supino, remada, puxada, rosca, tríceps, extensora, flexora, stiff, leg press...), que olha também o equipamento (halter, barra, cabo, Smith) e não aceita um exercício sem o modificador do nome (inclinado, unilateral, aberta...); depois, só se todas as palavras e o equipamento do nome estiverem no exercício do catálogo, sem modificador a mais. Sem casamento seguro, vai só a categoria. Quando casa, a categoria enviada passa a ser a do exercício do catálogo. No bi-set, quando a série do segundo exercício dura menos de 10 s (os dois exercícios feitos e os dois botões apertados no fim da rodada), o tempo da rodada é dividido igualmente entre os dois (`minimumSupersetSetSeconds`). O envio troca a lista inteira, por isso atividade que já tem série nunca recebe o envio. Como a atividade leva um tempo para chegar ao Garmin Connect, o iPhone tenta de novo depois de 1, 2 e 5 min, a cada sync e ao abrir o app, por até 24 h. Com as séries enviadas, a carga de cada série com carga vai para o histórico de cargas (`LiveStrengthReport.realLoads`), marcada como do relógio e ligada à atividade, para não ser importada de novo: no MFIT pela chave do MFIT, no treinador pela chave do nome, que a progressão do treinador lê pelo catálogo. A atividade no Garmin leva o nome do treino ("Superiores").
- **Resumo:** depois de salvar, Treinador › Força mostra o resumo do dia: volume e variação contra a última vez, duração e FC média, séries feitas contra as planejadas e quantas ficaram fora do plano, e cada exercício com as repetições (abaixo do alvo em amarelo), a carga e o chip da mudança. No fim, o card "Próximo <treino> · <dia>" mostra a próxima vez do mesmo treino (até 14 dias) e a carga de cada exercício com carga pela progressão do treinador: com todas as séries fechadas, "sobe para" (+2,5%, no mínimo 1 kg); sem fechar, "fica em" (`LiveStrengthReport.nextLoads`).
- **Carga do próximo treino:** ao salvar, a próxima carga de cada exercício fica guardada pela chave de carga. No envio ao relógio, o treino do treinador usa essa carga; o do MFIT usa a maior entre a do professor e a guardada, para não desfazer uma subida do professor.
