# Avisos, notificações e e-mails

Quando cada aviso sai, o que ele abre e as regras de horário.

## Notificações

Toda notificação abre a tela da ação relacionada:

| Notificação | Abre |
| --- | --- |
| Prontidão da manhã | Hoje › Prontidão |
| Treino terminado | o treino |
| Ajuste do treinador por sinais | Plano › Mudanças do plano |
| Véspera e manhã de prova | Provas |
| Versão disponível, validade da instalação, instalação renovada | Hoje |
| Versão instalada | Você › Sobre |
| Garmin ou Strava desconectado | Mais e Você (o item da barra e o avatar ganham um ponto amarelo) |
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

## E-mail a cada mudança no plano

Com "E-mail a cada mudança no plano" ligado (Você › Avisos, padrão ligado), cada evento que muda treinos do plano gera um e-mail com o antes e depois de cada dia alterado e o motivo (`POST /api/v1/plan-change-email`): sinais do corpo, troca na véspera da perna pesada, longão adiado, Ajustar plano, edição manual e plano novo. Plano novo que não troca nenhum treino mostra só a primeira semana, com o total de km, no lugar do antes e depois. Manda o aparelho em que a mudança foi feita; mudança que chega pelo sync não gera outro e-mail. O e-mail sai só quando algum treino de hoje em diante muda de tipo, distância, blocos ou pace: reconstrução interna (nomes, regras novas de prescrição, semanas preenchidas) e o fechamento normal da semana, que já vai no e-mail da semana, não mandam nada. Os eventos ficam numa fila no aparelho, com um id calculado da versão do plano (o mesmo ajuste feito pelo iPhone e pelo iPad tem o mesmo id), e são reenviados com o mesmo id em falha de rede, 429 ou 5xx e enquanto o e-mail da conta não está confirmado; o servidor responde `already_sent` para o mesmo id. A fila guarda até 20 eventos dos últimos 7 dias.

## Sino e lista de avisos

O sino na linha da logo, em todas as abas, mostra o número de avisos não lidos e abre a lista de avisos. A lista é por aparelho e guarda os últimos 30 dias, em dois grupos: "Pede uma decisão" (versão nova, conta desconectada, treinos do Claude e sugestão do treinador não lidos) e "Para saber" (o resto), com "Marcar como lidos". Tocar num item abre a mesma tela da notificação. Enquanto não lidos, os avisos que abrem Mudanças do plano (ajuste por sinais, treino que mudou e "Plano atualizado" para mudança depois de amanhã, que entra só na lista, sem push) aparecem como card, com o status do envio ao Garmin e o botão Enviar quando há treino esperando. Entram todas as notificações acima, menos instalação renovada. Versão disponível e versão instalada entram como itens do próprio app, que somem ao tocar ou ao marcar como lidos. Garmin ou Strava desconectado sai da lista quando a conta reconecta, os treinos do Claude saem quando o lote é aplicado ou descartado, e a corrida do Strava sai ao importar ou ignorar. Aviso agendado só aparece na lista depois da hora marcada.

## Quando cada notificação sai

A prontidão da manhã sai quando o app encontra HRV e sono da noite numa sincronização em segundo plano. Há dois gatilhos: o sono novo no Apple Health, que o Garmin Connect grava ao sincronizar o relógio e acorda o app na hora, e o refresh em background a partir das 4h, que tenta a cada 15 minutos até as 11h e fica a critério do iOS. Nos dois casos, entre 4h e 11h, o app primeiro busca só os dados diários de ontem e de hoje (`SyncEngine.runMorning`) e manda o aviso, e só depois faz o sync completo, para caber no tempo que o iOS dá em segundo plano. Com o app aberto na tela, o sono do Health não dispara sync.

O aviso de treino terminado sai no iPhone em duas etapas. Quando o Apple Health acorda o app com uma corrida nova, antes de qualquer sync, sai "Corrida registrada" com distância, tempo e pace do treino no Saúde (só o tempo, se o Saúde não tiver distância), uma vez por corrida, abrindo a lista de treinos. Quando a corrida aparece no sync com o Garmin e a nota fica pronta, o aviso com a nota usa o mesmo identificador e substitui o primeiro na Central de Notificações e na caixa de avisos do app, abrindo a corrida; sem a primeira etapa, ele usa o id da atividade. Se a nota não sair, a primeira etapa fica. O Apple Health só acorda o app: treino, FC, distância ou caloria nova que o Garmin Connect grava no Health dispara um sync leve em segundo plano, e o refresh em background faz o mesmo como reserva. O sync leve busca só as 10 atividades mais recentes e o FIT das corridas novas; o aviso sai assim que a nota fica pronta (a nota espera o clima da corrida), e só depois o app atualiza previsões da Garmin, resumo do dia, servidor, mostrador, zonas e Strava. Com o app aberto, o aviso usa o sync normal da abertura e do pull, e um sync completo pedido durante o sync leve roda logo depois dele. Sem corrida pendente, o app consulta o Garmin no máximo uma vez a cada 10 min; dado que chega antes disso agenda a próxima consulta para o fim dos 10 min. Corrida nova no Health nunca espera, qualquer que seja o dado que acordou o app, e uma corrida que entrou no Health e ainda não apareceu no Garmin conta como pendente por até 30 min. Entra no aviso a corrida que terminou nas últimas 6 horas, depois de o aviso ser ligado, e cada atividade avisa uma vez só. Se a nota ainda não saiu, a corrida fica pendente: o app sincroniza de novo a cada 5 s enquanto o iOS dá tempo em segundo plano, até 6 vezes, e o refresh em background pedido para 2 min depois fica como reserva. Enquanto houver corrida pendente ou esperada, qualquer reagendamento do refresh mantém essa reserva. A corrida sai da fila sem aviso quando o FIT falhou demais ou foi processado sem nota, ou 6 horas depois do fim.

Garmin desconectado sai só quando a sincronização em segundo plano recebe chave recusada, uma vez até a conexão voltar. Strava desconectado sai quando a sessão expira. Treinos do Claude saem uma vez por lote recebido. As três esperam até 7h quando chegam entre 22h e 7h.

O refresh em background também roda o envio automático ao Garmin, depois do ajuste do plano, e busca o programa do MFIT. Com o envio automático ligado, o treino que o plano mudou chega ao relógio sem abrir o app. O envio roda no iPhone e no iPad, um de cada vez: antes de escrever na Garmin, o aparelho pega uma reserva no servidor (`POST /api/v1/send-lease`), sincroniza, confere o calendário da Garmin, envia, sincroniza de novo e libera. Sem rede ou com a reserva no outro aparelho, nada sai e a próxima execução tenta de novo. Com a conta no limite de espaço, só o iPhone envia. Sem conta do loop conectada, ou com um servidor sem essa rota, só o iPhone envia. O relógio recebe sempre o treino prescrito: prontidão e vento só entram na análise do treino feito, e a temperatura não entra em nada.

Só a semana publicada fica no relógio. Com a semana começando no domingo (Você › Semana), ela vai de domingo a sábado e a publicação acontece no sábado, o último dia; a recuperação de uma publicação perdida passa a ser no domingo. Com segunda, no sábado, depois que o longão aparece no sync ou às 20h, o que vier primeiro (no domingo, quando o longão da semana foi adiado), o app publica a semana seguinte na primeira vez que roda (em segundo plano ou aberto; se não rodar no sábado, publica no domingo ou na segunda). Na primeira execução depois da instalação, publica na hora a semana atual. Encerrar a semana em Ajustar a semana publica na hora, no iPhone ou no iPad. No iPad sem a conta Garmin, o e-mail sai na hora e o relógio recebe a semana quando o iPhone rodar. O treinador fecha a semana, o envio automático manda a semana nova, e sai o aviso "Semana N no relógio" com quantos treinos foram e quantos km a semana anterior fechou. Quando a semana fechada tem análise parcial do ciclo, o mesmo aviso termina com "Veja também como está o ciclo.", sem aviso à parte. Com "E-mail com a semana" ligado (Você › Avisos), o servidor manda por e-mail a semana fechada dia a dia (planejado × feito com nota, e a força com origem e feito ou não), uma análise em quatro partes (o que foi bem, o que não fechou, carga e recuperação, o que muda; na semana de análise parcial entra "Como está o ciclo", e carga e recuperação vai junto dela quando as quatro partes já existem) e a semana nova com a estrutura de cada corrida, com o tempo estimado de cada etapa, e os exercícios de cada sessão de força (`POST /api/v1/weekly-email`). Com a chave do Gemini cadastrada e dentro dos limites, o app pede o texto da semana antes de montar o e-mail e espera até 30 s aberto ou 12 s em segundo plano; se ele não chegar, o e-mail sai com o texto do app. O envio dos treinos ao relógio não espera esse texto, e o servidor aceita um e-mail por semana. Esse aviso substituiu o relatório de domingo às 20h; o card do relatório no Hoje continua. Os treinos que o app mandou ficam no Garmin até a semana ser publicada; depois disso, todo envio automático apaga os de semanas anteriores e os de depois da semana publicada. Se o último envio ao Garmin falhou, a Semana mostra o aviso no topo e leva a Você › Relógio.

Treino de hoje ou amanhã mudou sai quando um ajuste do treinador muda o tipo, o nome, a distância, os blocos ou o pace de um desses dias, desde que o dia ainda não tenha corrida feita. O texto traz o treino novo (no limiar e no VO2, os blocos e o descanso) e, com relógio Garmin e corrida do treinador, diz se o relógio já tem a versão nova ou se falta enviar. Entre 22h e 7h não sai push: o aviso da manhã troca a linha da corrida por "Treino de hoje mudou: …". Com o aviso da manhã desligado, ou quando ele já saiu, o push espera até 7h. Mudança no treino de hoje depois das 22h não avisa.

Relógio sem o treino de amanhã sai às 20h quando algum treino de amanhã (corrida do treinador, força do treinador ou MFIT com envio ligado) está "novo" ou "mudou" em Enviar ao Garmin. Só com relógio Garmin e conta Garmin conectada. O app agenda o aviso quando roda antes das 20h, aberto ou no refresh em background, e cancela quando o treino é enviado. O texto diz qual treino falta ou que o relógio ainda tem a versão anterior.

A noite não chegou sai às 10h quando a prontidão de hoje ainda não tem HRV nem sono, só com o aviso da manhã ligado. O app deixa o aviso das 10h do dia seguinte agendado e cancela quando os dados da noite chegam, então ele sai mesmo que o iOS não rode o app de manhã.

Treino novo no MFIT sai quando o programa do professor muda: treino novo, removido ou com exercícios alterados. Sai uma vez por versão do programa, e a primeira leitura do MFIT não avisa. Com "Enviar os treinos do MFIT" ligado, diz se o treino já está no relógio ou se falta enviar. Entre 22h e 7h espera até 7h.

## Aviso de versão nova

O app lê `versao.json` do servidor ao abrir (no máximo a cada 6 horas) e no refresh em background. O arquivo guarda a última versão, a última versão que mudou o app (`versao_app`), até 3 notas tiradas dos commits `feat` e `fix` que mexeram em `App/`, `Packages/`, `Widgets/` ou `Shared/`, as mesmas entradas como `novidades` e o `historico` com notas, novidades e data das últimas 10 versões que mudaram o app. Cada novidade tem `titulo`, `detalhe` e `onde`, lidos das linhas `Novidade:`, `Detalhe:` e `Onde:` no corpo do commit; sem elas, o título é o assunto do commit. `onde` é o caminho do deep link sem o `loop://` (`treinos`, `treinador/forca`) e vira o botão que abre a tela. O app antigo continua lendo `notas`. Quem pulou versões vê as notas de todas elas, da mais nova para a mais antiga, até 3. Quando a versão instalada é anterior a `versao_app`, o sino mostra o item "Versão X" em "Pede uma decisão", com os títulos das novidades, a seção Versão de Você › Sobre mostra a versão disponível e o app agenda uma notificação diária às 8h, que abre Você › Sobre e é cancelada quando a versão nova é instalada. Release só de servidor, landing ou docs não gera aviso. O release corrige os nomes próprios das notas (MFIT, Garmin Connect…) e põe a primeira letra maiúscula. Você › Sobre mostra a versão e o build na seção Versão, as novidades das últimas 3 versões até a instalada (ou a disponível) com o link de cada tela e, no rodapé, o commit e o horário do build.

## Aviso de troca para o loop

O app antigo (`dev.aglv.training`) avisa quem ainda usa ele que o app passou a se chamar loop. O aviso só liga quando o `versao.json` traz o campo `loop` com `disponivel: true` e o link de instalação:

```json
"loop": {"disponivel": true, "instalar": "https://loop.aglv.dev/instalar"}
```

Sem o campo, com `disponivel: false` ou sem `instalar`, nada muda. O `scripts/release.sh` mantém o campo como estiver ao reescrever o arquivo; para ligar, edite o `versao.json` e faça o deploy. Com o campo ligado:

- o Hoje mostra no topo um card com os passos da troca, "Baixar o loop", que abre o link, e "Agora não", que esconde o card por 3 dias;
- Você ganha uma linha fixa "Baixar o loop" no topo, sem opção de dispensar;
- sai uma notificação só, às 8h do dia seguinte ao primeiro dia em que o app viu o campo ligado, e tocar nela abre o Hoje. Ela segue o tipo "App novo" em Você › Avisos, ligado por padrão;
- o aviso de versão nova some (card, notificação diária e versão disponível em Você › Sobre), porque o app antigo não recebe mais versões.

## Aviso de versão instalada

Ao abrir, inclusive em segundo plano logo depois da instalação, o app compara a versão com a última que rodou no aparelho. Versão nova gera a notificação "loop X: <título>" com o detalhe, quando a versão tem uma novidade só, ou "loop X instalado" com os títulos; tocar abre a tela da primeira novidade ou, sem tela, Você › Sobre. As notas vêm do `versao.json` embutido no build, então aparecem mesmo que o app ainda não tenha baixado o arquivo do servidor. Mesma versão com perfil de validade mais longa gera "Instalação renovada". Na mesma passada, o app cancela o aviso de versão disponível e recalcula os avisos de validade, que antes continuavam chegando depois da instalação. Se o app só perceber a troca quando for aberto na tela, o sino mostra o item "Novo na X" em "Para saber", até o fim do dia ou até ser tocado.
