# Escrita de números, datas e nomes

| O quê | Como | De onde sai |
| --- | --- | --- |
| Pace | `4:52/km`, sem espaço | `WorkoutConstants.paceUnit`, `NarrativeConstants.paceUnit` |
| Data curta | `07/02`, com dois dígitos | `Day.dayMonth`, em `LoopCore` |
| Intervalo no mesmo mês | `07 a 13/12` | `Day.paddedDay` e `Day.dayMonth` |
| VO2 em título e rótulo | `VO2 máx` | `TrainerText.kindName`, `TrainerText.displayTitle` |
| VO2 em frase | `VO2` | texto da própria frase |

O título interno do treino (`TrainerWorkout.title`) continua `VO2 9,8 km`, porque é o nome enviado à Garmin e usado para reconhecer o treino feito. A tela mostra o título por `TrainerText.displayTitle`.
