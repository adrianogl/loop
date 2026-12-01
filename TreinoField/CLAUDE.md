# TreinoField (Monkey C)

Campo de dados "Treino" da corrida nativa do Forerunner 965. O `README.md` explica o que o campo faz e o build.

- Sem comentários no código. Constantes em `source/Constants.mc`, em módulos (`Palette`, `StepPos`, `RunKeys`, `Layout`, `Words`...). `Palette`, `Fonts` e `Draw` seguem os valores do ForcaApp; o `Ring` usa a mesma largura e o mesmo espaço entre segmentos, mas encosta na borda (`INSET` 1, pedido do Adriano em 01/12).
- `RunKeys`, `StepPos` e `RunLimits` são o contrato do `run` com o servidor e o `WatchRun` do TrainingKit. Mudou um, muda os três lados e os testes.
- Lógica em `Session`, `RunPlan`, `Pace`, `Drift` e `Texts`, sem `Dc`. Desenho em `Screens`, `Draw` e `Ring`. Teste novo usa `FakeServices` e `FakeRunner` (`test/FakeServices.mc`).
- Testes `(:test)` em `test/`: `./test-local.sh` com o simulador aberto. Se o `monkeydo` não responder, feche e abra o simulador.
- Sem background: no relógio o temporal event do data field devolveu −104. O `run` baixa em foreground ao abrir a corrida.
- `BuildToken.WATCH_TOKEN` fica vazio no git; o `build-local.sh` embute o token numa cópia temporária. Não commitar `.prg`, `developer_key*`, `.FIT`, token nem log do relógio.
- Tela nova ou mudança de layout precisa de mock aprovado. Conferir no simulador do 965 contra o mock.
