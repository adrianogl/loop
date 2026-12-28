# Semanas até a prova no Hoje, no Plano e em Provas

Mock aprovado em 28/12/2026: https://claude.ai/artifact/XdLzPcVvfYjnu4btFyKRPA

## Por quê

O ciclo trabalha por semana, mas a distância até a prova só aparece em dias. No Hoje, a prova-alvo aparece dentro de Metas, e só quando tem tempo de meta. Em um plano por ciclo, o Plano não cita a prova.

## O que muda

**Hoje.** Bloco "Prova-alvo" logo acima de Metas, depois do Último treino, no iPhone e no iPad.

- Mostra a data, as semanas em número grande, os dias e a meta contra a previsão.
- Sem tempo de meta, mostra a previsão e "Definir meta", que abre o editor da prova.
- Tocar no bloco abre a página da prova.
- A prova-alvo sai de Metas. As outras metas ficam.

**Plano.**

- A linha acima do título da semana ganha "prova em 14 semanas".
- O cartão do ciclo ganha uma linha com distância, data, semanas e onde a prova cai ("cai na semana 2 do ciclo 2"). Tocar abre a página da prova.
- A partir de 4 semanas de calendário antes, o cartão avisa que o ciclo não reduz o volume, com o botão "Criar plano de prova". O formulário abre com a prova escolhida e nada muda até confirmar.
- Na semana da prova, o botão vira "Ajustar a semana". No dia da prova, o aviso some.
- Se o próximo plano já agendado é o dessa prova, o aviso não aparece.

**Provas.**

- Cada prova da lista mostra "14 semanas · 97 dias". Quando a previsão do tempo toma o lugar dos dias, as semanas ficam.
- O título da página da prova vira "em 14 semanas, 97 dias."
- O título do topo da lista continua em dias.

## Contagem

- Semanas de calendário, incluindo a atual e a da prova: `(semana da prova − semana de hoje) + 1`. Usa o primeiro dia da semana configurado no app, então o número muda junto com a semana na tela.
- 28/12/2026 até 04/04/2027 dá 14 semanas. Em 03/01 ainda são 14; em 04/01, 13.
- Na semana da prova, o número dá lugar a "é domingo", "é amanhã" ou "é hoje". "Amanhã" vale também quando a prova é no primeiro dia da semana seguinte.
- O cartão de meta do plano de prova passa a usar a mesma conta. Hoje ele divide os dias por 7 e arredonda para cima, e no fim da semana mostraria um número diferente do resto da tela.

## Qual prova

- Hoje e plano por ciclo: a próxima de prioridade A; sem nenhuma A, a mais próxima (`targetRace`, a regra que o menu lateral já usa).
- Plano de prova: a prova do próprio plano.
- Provas: todas, na ordem das datas.
- Sem prova futura cadastrada, nada aparece no Hoje nem no Plano.

## Onde a prova cai no ciclo

| Situação | Texto |
| --- | --- |
| no ciclo atual ou num previsto | "cai na semana N do ciclo M" |
| ciclo único, não contínuo | "cai na semana N do ciclo" |
| depois do fim do ciclo não contínuo | "depois do fim do ciclo" |
| nos dias de entrada ou além dos ciclos previstos | sem essa linha |

## Texto do aviso

Título: "O ciclo não reduz o volume antes da prova." O corpo segue o polimento que o plano de prova usa para a distância (`taperWeeks`):

- 2 semanas: "Um plano de prova baixa os km nas duas últimas semanas, para você chegar descansado."
- 1 semana: "Um plano de prova baixa os km na semana da prova, para você chegar descansado."
- na semana da prova: "Dá para deixar esta semana mais leve em Ajustar a semana."

## Abordagens

1. **Calcular no `LoopKit` e montar os textos no app (escolhida).** Uma conta só para as três telas, testada no Mac sem simulador.
2. **Calcular em cada tela.** Menos arquivos, mas repete a conta e deixa as telas discordarem, como já acontece com `weeksToTarget`.
3. **Fazer o ciclo reduzir o volume antes da prova.** Descartada: muda o motor e a regra de `prescricao.md`. A decisão foi mostrar e avisar.

## Fora do escopo

Motor de treino, regras de prescrição, menu lateral, widget, e-mails e mostrador. As 4 semanas do aviso são um critério de tela, não uma regra de treino.
