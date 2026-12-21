# Confirmações e resultados

Vale para o app. A pergunta que escolhe o padrão é se a ação volta atrás.

## Três padrões

| Padrão | Quando | Peça |
| --- | --- | --- |
| Destrutivo isolado | Não dá para desfazer: apagar conta, remover convidado, apagar dados locais, apagar o plano, excluir treino gravado pelo loop | `DSConfirmSheet` com `style: .destructive` |
| Desfazer | A ação volta atrás: semana leve, apagar prova, meta, percurso e convite, excluir treino que veio do Garmin | `dsUndoBar` com `DSUndoItem` |
| Confirmação curta | A ação pausa ou troca algo: desconectar Garmin, Strava e MFIT, tokens do relógio, encerrar ciclo e plano de força | `DSConfirmSheet` com `style: .neutral` |

- O sheet troca o parágrafo por raias: o que sai, o que fica e o que para (`DSConfirmRow`, com `tone: .attention` para "! para").
- No destrutivo, a opção segura vem primeiro e tem nome ("Manter a conta", não "Cancelar"). O botão vermelho fica sozinho no fim, com contorno.
- Só a confirmação que é a ação principal da tela usa botão verde (`style: .primary`), como enviar a estratégia ao Garmin.
- A faixa de desfazer fica 6 segundos com o tempo num traço fino. O que vai ao servidor roda no `commit`, quando a faixa fecha ou a tela some; desfazer antes disso não chama o servidor.

## Resultado

O resultado aparece onde a ação foi feita, como linha com ícone (`DSResultLine`): ▲ deu certo em `accent`, ! em `attentionText` quando basta esperar, ✕ em `danger` quando é com a pessoa. Nada para a tela com um alerta de OK.

## Entrada

Login, cadastro, recuperar senha, convite, confirmar e-mail e nova senha usam campos em raia (`DSFieldLane`: placeholder à esquerda, rótulo à direita, linha de cima em `danger` no campo com erro). O oval da marca (`TrackStateMark`) mostra o estado: girando enquanto carrega, fechado com ✓ em accent quando deu certo e tracejado em âmbar com ! quando falta um passo.
