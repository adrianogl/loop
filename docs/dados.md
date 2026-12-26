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

Conta e sessões, convites, a sessão da Garmin, o token do Strava, a nota que o mostrador lê, os tokens do MCP e os registros que sincronizam entre aparelhos (provas, metas, decisões, plano do treinador, treinos já enviados ao Garmin, leituras, preferências e conversas). Os registros chegam em JSON e o servidor cifra com `DATA_KEY` (AES-256-GCM) antes de gravar.

## Catálogo de força

O treinador, a troca de exercício e os treinos do Claude usam o catálogo oficial de exercícios da Garmin (cerca de 1.350 exercícios, com nome em pt-BR e id `CATEGORIA/EXERCICIO`), embutido no app. O `scripts/garmin-catalog.py` gera o catálogo e deriva equipamento, padrão de movimento e região de dor. Os treinos do MFIT seguem com os exercícios do professor.

## Imagens e passos dos exercícios

A tela do exercício mostra um carrossel com as fotos do free-exercise-db (do próprio exercício e do equivalente), as imagens da wger e, por último, um desenho animado do padrão de movimento (16 padrões). 462 dos 1.358 exercícios do catálogo têm fotos revisadas, e os passos de execução estão em português.

Em cada imagem, "Corresponde" ou "Não corresponde" grava a avaliação no aparelho na hora e sincroniza. Ao recusar, dá para escolher outra foto do free-exercise-db, buscar na wger, usar o desenho ou descrever o que está diferente. O `scripts/exercise-media.py` monta o `exercise-media.json` e a pasta `Images/` em `App/Strength/Media`. Licenças e autores: [`CREDITS.md`](../App/Strength/Media/CREDITS.md) (free-exercise-db em Unlicense, wger em CC-BY-SA).

## Semáforos e cruzamentos

Para não contar parada de semáforo como pausa do longão, o app baixa do OpenStreetMap (API Overpass) os semáforos e as faixas de pedestre de cada bloco de 0,05° (uns 5 km) onde houve parada nos últimos 28 dias. A consulta leva só o retângulo do bloco, não o trajeto nem o horário, e vai do aparelho direto para o Overpass, sem passar pelo servidor. O resultado fica no cache do aparelho (`crossing-map.json`) por 90 dias, só para os blocos com parada nos últimos 28 dias; bloco que falhou é tentado de novo no dia seguinte. Antes de fechar a semana, o app espera essa busca por até 20 s.

## Texto e conversa

Foundation Models da Apple, no aparelho, a partir de números já calculados. Sem o modelo, o app usa templates com os mesmos números.

O texto da análise detalhada é a exceção. Com Você › Ajustes › "Análise com IA" ligada (vem desligada), o app manda os números da corrida ao servidor, que pede o texto ao Gemini, do Google. Vão ritmo, FC, distância, subida, paradas, alvo, temperatura, nota, prontidão do dia, a diferença para o treino parecido anterior, outros treinos do mesmo tipo, os km da semana e a meta de tempo. Se um dos treinos usados na comparação ou nos km da semana não puder sair, esse dado fica de fora. Não vão nome, local, data, id, sono, HRV nem corrida do Apple Saúde ou importada do Strava; quando há corrida do Apple Saúde no histórico, a nota e a prontidão também ficam de fora. Vão as corridas da semana em que você ligou em diante; as mais antigas, só quando você abre a análise detalhada. Desligar interrompe novos envios, e os textos já escritos continuam. O texto aprovado sincroniza, cifrado, entre os aparelhos da conta. Para dois aparelhos não pedirem a mesma corrida, o app manda ao servidor do loop uma chave calculada do id da atividade (SHA-256). O servidor guarda a chave com o custo da geração, por até 12 meses além do atual, e não a repassa ao Google. A chave usa o plano pago da API: o Google não usa os números para melhorar os produtos dele e registra pedido e resposta por tempo limitado, para detectar abuso e cumprir obrigação legal. Com a opção desligada, sem internet ou no limite, o app monta o texto com os mesmos números.

O card Análise do detalhe do treino é sempre montado por regra, sem o modelo.

## Mostrador e campo Etapas

Connect IQ para o Forerunner 965: prontidão, VO2max, km da semana e o próximo compromisso da agenda. A coluna do meio e o rodapé seguem Você › Relógio › Mostrador, enviados no campo `layout` da face; sem o campo, fica VO2max e agenda. O km planejado da semana vem do app (`weekPlannedKm`). O km feito vem da complication da Garmin; só quando a conta Garmin começa a semana em outro dia que o de Você › Semana (ou o app não sabe), o app manda `weekDoneKm`, contado a partir do dia escolhido, e o mostrador usa esse valor. Quando há corrida hoje no calendário do Garmin, o mostrador também leva o `run`, o plano do dia que o campo Etapas lê. No dia em que a gamificação dá um selo, a face leva o `badge` (título, dia e sequência) e o rodapé mostra a comemoração no lugar da escolha de Você › Relógio › Mostrador.

Campo Connect IQ para a corrida nativa do Forerunner 965. Mostra o treino inteiro por bloco, até quatro por vez: o anterior com o pace médio, o atual em destaque com uma barra (na série, um segmento por tiro, verde no ritmo e âmbar fora) e os dois seguintes com distância e alvo. O cabeçalho traz o tipo e "x de y km", e o rodapé "Faltam z km". O treino, o curso, o GPS, os alertas e a gravação continuam nativos; o campo só lê.

O plano vem pela face do mostrador: o app manda o `run` do dia junto com a prontidão. Ao abrir a corrida, o campo baixa `GET /api/v1/watch/readiness` com o token do relógio, o mesmo do mostrador, e guarda o `run` no relógio. Sem rede, usa o que já está guardado.
