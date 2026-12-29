# Como os dados andam

Origem de cada dado, onde ele fica guardado e o que passa pelo servidor. As rotas estão em [`server/README.md`](../server/README.md).

## Garmin

O login com a conta Garmin passa pelo servidor (SSO mobile da Garmin, com código por e-mail quando a conta pede). O servidor guarda a sessão cifrada e não guarda a senha. O app pega a sessão em `GET /api/v1/garmin/session` e busca os dados direto no Garmin Connect.

## Apple Watch

O app lê o Apple Saúde (treinos, rotas, FC, HRV, sono e FC de repouso) e manda os treinos do plano para o relógio pelo WorkoutKit. Nada do Apple Saúde vai para o servidor.

## Strava

O servidor guarda o token e, a pedido do app, lista as corridas do Strava (Run, TrailRun e VirtualRun) que não vieram de um aparelho Garmin (`GET /api/v1/strava/runs`) e busca as séries da corrida aprovada (`GET /api/v1/strava/run-streams`). No cadastro da prova, "Importar percurso do Strava" recebe o link de uma rota (do site, `strava://` ou o curto `strava.app.link`, que o servidor segue até achar o id) e o servidor devolve o GPX da rota (`GET /api/v1/strava/route-gpx`), que entra como o GPX importado. Rota privada de outra pessoa não abre com a conexão atual (`strava_route_unavailable`). A corrida é montada no aparelho e entra como uma do Garmin, com carga, análise e nota. Se a mesma corrida chegar depois pelo Garmin, a do Strava sai.

## MFIT no relógio

Com "Enviar os treinos do MFIT" ligado no detalhe do envio (Você › Relógio), os treinos do professor da semana publicada vão para o calendário do Garmin, com o exercício do catálogo da Garmin quando o nome casa e o nome do professor quando não casa. O envio automático leva junto.

## No aparelho

Dados diários, atividades e tudo o que é calculado ficam em SwiftData. Os `.FIT` são baixados, processados e descartados.

## No servidor

Conta e sessões, convites, a sessão da Garmin, o token do Strava, a nota que o mostrador lê, os tokens do MCP e os registros que sincronizam entre aparelhos (provas, metas, decisões, plano do treinador, treinos já enviados ao Garmin, leituras, preferências e conversas). As preferências incluem os ajustes do plano de força (equipamento, trocas de exercício e dores marcadas) e os treinos de força do Claude, para os dois aparelhos mandarem o mesmo treino ao relógio. No primeiro sync entre os dois, esses dados são somados: ficam os treinos do Claude, as trocas e as dores de ambos, e o iPhone vale só quando os dois têm algo para o mesmo dia, a não ser que o outro tenha sido editado depois da atualização. O registro de envios guarda também a data da última corrida usada e qual aparelho enviou. O servidor também guarda qual aparelho está enviando à Garmin; essa reserva vence em até 5 minutos. Os registros chegam em JSON e o servidor cifra com `DATA_KEY` (AES-256-GCM) antes de gravar.

O fechamento de cada semana também sincroniza, com limite de 26 semanas. Semana com dado do Apple Saúde ou importado do Strava fica só no aparelho. A cópia é gravada na publicação da semana ou depois que o aparelho recebeu os dados dos outros e sincronizou as atividades na última hora; antes disso, o fechamento calculado aparece só na tela. Se outro plano entrou no lugar do que fechou a semana, a cópia fica como estava.

## Catálogo de força

O treinador, a troca de exercício e os treinos do Claude usam o catálogo oficial de exercícios da Garmin (cerca de 1.350 exercícios, com nome em pt-BR e id `CATEGORIA/EXERCICIO`), embutido no app. O `scripts/garmin-catalog.py` gera o catálogo e deriva equipamento, padrão de movimento e região de dor. Os treinos do MFIT seguem com os exercícios do professor.

## Imagens e passos dos exercícios

A tela do exercício mostra um carrossel com as fotos do free-exercise-db (do próprio exercício e do equivalente), as imagens da wger e, por último, um desenho animado do padrão de movimento (16 padrões). 462 dos 1.358 exercícios do catálogo têm fotos revisadas, e os passos de execução estão em português.

Em cada imagem, "Corresponde" ou "Não corresponde" grava a avaliação no aparelho na hora e sincroniza. Ao recusar, dá para escolher outra foto do free-exercise-db, buscar na wger, usar o desenho ou descrever o que está diferente. O `scripts/exercise-media.py` monta o `exercise-media.json` e a pasta `Images/` em `App/Strength/Media`. Licenças e autores: [`CREDITS.md`](../App/Strength/Media/CREDITS.md) (free-exercise-db em Unlicense, wger em CC-BY-SA).

## Semáforos e cruzamentos

Para não contar parada de semáforo como pausa do longão, o app baixa do OpenStreetMap (API Overpass) os semáforos e as faixas de pedestre de cada bloco de 0,05° (uns 5 km) onde houve parada nos últimos 28 dias. A consulta leva só o retângulo do bloco, não o trajeto nem o horário, e vai do aparelho direto para o Overpass, sem passar pelo servidor. O resultado fica no cache do aparelho (`crossing-map.json`) por 90 dias, só para os blocos com parada nos últimos 28 dias; bloco que falhou é tentado de novo no dia seguinte. Antes de fechar a semana, o app espera essa busca por até 20 s.

## Rota e pontos do percurso desenhado

Cada trecho que segue as ruas é uma rota a pé pedida à Apple (MapKit): vão os dois pontos do trecho, e na volta fechada também o trecho que fecha até a largada. Corrigir um ponto pede de novo só os trechos vizinhos. Com "À mão" ou "Linha reta", nenhum pedido de rota sai.

Os cruzamentos vêm do OpenStreetMap, pelos mesmos blocos de 0,05° dos semáforos. A consulta leva só o retângulo do bloco, nunca o traçado. São até 6 blocos por busca, os de maior trecho, e o cache `crossing-map.json` é o mesmo. A limpeza da busca de paradas pode apagar um bloco sem parada antes dos 90 dias, e o próximo desenho baixa de novo. Entram os semáforos e as faixas a até 12 m do traçado, e pontos a menos de 60 m um do outro viram um.

Os pontos de água e de cruzamento ficam na lista de percursos, junto do percurso, e sincronizam com ela entre os aparelhos, cifrados no servidor. Um aparelho com versão anterior ao desenho de percursos lê a lista, mas, se editar, grava sem os pontos, e a perda passa para os outros. O mesmo vale para os percursos marcados em Subidas e Rodagem com subidas, que uma versão sem esses tipos apaga.

Os rascunhos ficam em `course-sketches.json` e sincronizam num documento próprio (`courseSketches`), também cifrado. A junção é por rascunho: vale a versão salva por último, e o apagado deixa só o id e a data, para não voltar de outro aparelho. Os cruzamentos sugeridos não entram no rascunho; o app busca de novo ao abrir os pontos.

## Altitude do percurso

O percurso desenhado no mapa nasce sem altitude, e um curso do Garmin ou uma corrida salva também pode vir sem ela. O app busca a altitude durante o desenho ou ao abrir o detalhe de qualquer percurso sem altitude. Se uma corrida dos últimos 90 dias passou por pelo menos 90% do traçado, a até 25 m, o app usa a altitude gravada nela. O trecho que ela não cobriu repete a altitude conhecida mais próxima. Quando mais de uma serve, vale a que cobre mais; no empate, a mais recente.

Sem corrida assim, a altitude vem do mapa de relevo Terrain Tiles, em blocos Terrarium de zoom 12 (`https://s3.amazonaws.com/elevation-tiles-prod/terrarium/12/{x}/{y}.png`). O app lê o relevo a cada 50 m e passa mediana e depois média em 11 pontos, porque o valor cru aumenta a subida. Em percurso com menos de 1,6 km a janela encolhe para um terço das leituras, com mínimo de 3, porque uma janela mais longa que o percurso achata a subida. As duas fontes nunca se misturam no mesmo percurso.

O aparelho baixa direto da AWS e o pedido leva só o número do bloco, de uns 10 km de lado no equador, nunca o trajeto. Os blocos ficam em `Caches/relief/`, sem prazo. Se um bloco falhar, o percurso fica sem altitude.

Crédito do relevo: Terrain Tiles, da Mapzen, no AWS Open Data.

## Texto e conversa

O texto e a resposta partem de números já calculados. Quem escreve, nesta ordem: o Gemini, do Google, se a pessoa cadastrou a própria chave; a Apple Intelligence, no aparelho, que só junta e reordena as frases do app; e, sem ela, o app, com frases montadas dos mesmos números. A conversa precisa de um dos dois primeiros.

A chave do Gemini é cadastrada em Você › Ajustes › "Análise com IA" e vale para a conta do loop: o sync leva a chave, cifrada no servidor, para os outros aparelhos da conta, e cada um guarda a sua cópia no Keychain. Ela não vai para o iCloud. Remover a chave tira de todos os aparelhos; sair da conta apaga só a cópia daquele aparelho, e ela volta no próximo login. O app fala direto com o Google; o servidor do loop guarda a chave, mas não participa das chamadas.

Vão para o Google: ritmo, FC, distância, subida, paradas, alvo, temperatura, nota e prontidão do dia do treino, a diferença para o treino parecido anterior, outros treinos do mesmo tipo, os km da semana com a média de 4 semanas, a meta de tempo, a estratégia e as parciais de prova, as médias de prontidão, sono e HRV da semana, a prontidão média do ciclo e o que você escreve nas conversas e em Pedir mudança. Não vão nome, local, data, id, nome de prova, sono e HRV de um dia, nem corrida do Apple Saúde ou importada do Strava. Se um número depende de um treino que não pode sair, ele fica de fora, incluída a prontidão com esse treino nos 28 dias de carga. O que você digita na conversa vai como foi escrito.

O pedido leva `store: false`. Com faturamento ativo, o Google não usa os dados para melhorar os produtos dele e registra pedido e resposta por tempo limitado, para detectar abuso. Na chave gratuita, ele pode usar o que recebe. O gasto é cobrado na conta Google da pessoa. O app calcula o total, limita a US$ 3,20 por mês e sincroniza só os valores, cifrados, para somar iPhone e iPad. Os textos aprovados também sincronizam, cifrados.

A v1.143.1 e as anteriores pedem o texto da análise detalhada pelo servidor do loop, com uma chave única. O servidor guarda uma chave calculada do id da atividade (SHA-256) com o custo da geração, por até 12 meses além do atual.

Os tópicos do card Análise, no detalhe do treino, seguem a mesma ordem. A nota, o título e a orientação para o próximo treino são sempre montados por regra, sem o modelo.

## Mostrador e campo Etapas

Connect IQ para o Forerunner 965: prontidão, VO2max, km da semana e o próximo compromisso da agenda. A coluna do meio e o rodapé seguem Você › Relógio › Mostrador, enviados no campo `layout` da face; sem o campo, fica VO2max e agenda. Sem evento nos próximos 7 dias, o rodapé da agenda mostra o próximo treino de corrida do plano (`nextRuns`, até 7, só da semana que já saiu); sem treino pela frente, mostra a próxima prova com os dias que faltam e a previsão atual, não a meta (`nextRace`). Sem prova cadastrada, entra a meta de tempo com prazo mais próximo. O km planejado da semana vem do app (`weekPlannedKm`). O km feito vem da complication da Garmin; só quando a conta Garmin começa a semana em outro dia que o de Você › Semana (ou o app não sabe), o app manda `weekDoneKm`, contado a partir do dia escolhido, e o mostrador usa esse valor. Quando há corrida hoje no calendário do Garmin, o mostrador também leva o `run`, o plano do dia que o campo Etapas lê. No dia em que a gamificação dá um selo, a face leva o `badge` (título, dia e sequência) e o rodapé mostra a comemoração no lugar da escolha de Você › Relógio › Mostrador.

Campo Connect IQ para a corrida nativa do Forerunner 965. Mostra o treino inteiro por bloco, até quatro por vez: o anterior com o pace médio, o atual em destaque com uma barra (na série, um segmento por tiro, verde no ritmo e âmbar fora) e os dois seguintes com distância e alvo. O cabeçalho traz o tipo e "x de y km", e o rodapé "Faltam z km". O treino, o curso, o GPS, os alertas e a gravação continuam nativos; o campo só lê.

O plano vem pela face do mostrador: o app manda o `run` do dia junto com a prontidão. Ao abrir a corrida, o campo baixa `GET /api/v1/watch/readiness` com o token do relógio, o mesmo do mostrador, e guarda o `run` no relógio. Sem rede, usa o que já está guardado.
