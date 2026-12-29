# Confirmações e resultados

Vale para o app. A pergunta que escolhe o padrão é se a ação volta atrás.

## Três padrões

| Padrão | Quando | Peça |
| --- | --- | --- |
| Destrutivo isolado | Não dá para desfazer, ou mexe na conta, no Garmin ou no servidor: apagar conta, remover ou apagar convite, apagar dados locais, apagar o plano, apagar prova, meta e percurso, excluir treino gravado pelo loop | `DSConfirmSheet` com `style: .destructive` |
| Desfazer | A ação volta atrás e fica no aparelho: semana leve, excluir treino que veio do Garmin | `dsUndoBar` com `DSUndoItem` |
| Confirmação curta | A ação pausa ou troca algo: desconectar Garmin, Strava e MFIT, tokens do relógio, encerrar ciclo e plano de força | `DSConfirmSheet` com `style: .neutral` |

- O sheet troca o parágrafo por raias: o que sai, o que fica e o que para (`DSConfirmRow`, com `tone: .attention` para "! para"). Quando a ação não tem o que listar, o texto que explica o efeito vai no subtítulo.
- No destrutivo, a opção segura vem primeiro e tem nome ("Manter a conta", não "Cancelar"). O botão vermelho fica sozinho no fim, com contorno. Quando dá para guardar o que seria perdido, como no desenho de percurso, essa opção vem antes das outras, em verde (`saveTitle`).
- Só a confirmação que é a ação principal da tela usa botão verde (`style: .primary`), como enviar a estratégia ao Garmin.
- A faixa de desfazer fica 6 segundos com o tempo num traço fino. O que vai ao servidor roda no `commit`, quando a faixa fecha ou a tela some; desfazer antes disso não chama o servidor.

## Um modal por vez

Nenhum modal abre outro. Toda folha usa `dsModal` (ou `dsConfirmation`), que abre a janela quando não há outra e, dentro de uma, navega para a etapa seguinte com botão de voltar. O conteúdo usa `DSModalStack` no lugar de `NavigationStack`, `dsModalCancel` no botão de cancelar e `dsModalDetents` na altura; dentro de uma etapa os três se ajustam sozinhos. Quem termina o fluxo chama `dsCloseModal`, que fecha a janela inteira.

"Fechar" ou "Cancelar" fica sempre à esquerda, em texto, e a direita fica só para a ação da folha (Salvar, Concluir, Ler todos). Folha com barra de navegação usa `dsModalCancel`; folha com cabeçalho próprio usa `DSModalHeader`.

Pergunta feita dentro de um modal (apagar prova, apagar meta, encerrar plano de força) aparece no lugar do botão tocado, com `DSInlineConfirm`. A exceção são as janelas do iOS: compartilhar, escolher arquivo e escolher foto. `DSModalRuleTests` falha se uma tela usar `.sheet`, `.fullScreenCover`, `.popover`, `.alert` ou `.confirmationDialog` direto.

## Resultado

O resultado aparece onde a ação foi feita, como linha com marca (`DSStatusLine`): ✓ deu certo em `accent`, ! em `attentionText` quando basta esperar, ✕ em `danger` quando é com a pessoa. Com `title`, a primeira linha leva a marca e o título e o texto vem embaixo em `dim`. Resultado de ação que não tem lugar na tela, como enviar ao Strava, aparece na faixa de baixo (`ActivityDeleteFailureBar`) com o mesmo tom. Nada para a tela com um alerta de OK.

## Entrada

Login, cadastro, recuperar senha, convite, confirmar e-mail e nova senha usam campos em raia (`DSFieldLane`: placeholder à esquerda, rótulo à direita, linha de cima em `danger` no campo com erro). O oval da marca (`TrackStateMark`) mostra o estado: girando enquanto carrega, fechado com ✓ em accent quando deu certo e tracejado em âmbar com ! quando falta um passo.
