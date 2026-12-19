# EtapasField (Monkey C)

Campo de dados "Etapas" da corrida nativa do Forerunner 965. O `README.md` explica o que o campo faz e o build.

- Sem comentários no código. Constantes em `source/Constants.mc`, em módulos (`Palette`, `StepPos`, `BlockPos`, `RunKeys`, `Layout`, `Words`...). `Palette`, `Fonts` e `Draw` seguem os valores do ForcaApp.
- `RunKeys`, `StepPos`, `BlockPos` e `RunLimits` são o contrato do `run` v2 com o servidor (`server/src/validate.ts`) e o `WatchRun` do LoopKit. `RunPlan.parse` recusa o que o servidor recusaria. Mudou um, muda os três lados e os testes.
- Lógica em `Session`, `RunPlan`, `Pace` e `Texts`, sem `Dc`. Desenho em `Screens` e `Draw`. Teste novo usa `FakeServices` e `FakeRunner` (`test/FakeServices.mc`); `SampleRun` tem os `run` de exemplo dos testes e do build de debug.
- Testes `(:test)` em `test/`: `./test-local.sh` com o simulador aberto. Se o `monkeydo` não responder, feche e abra o simulador.
- Sem background: no relógio o temporal event do data field devolveu −104. O `run` baixa em foreground ao abrir a corrida.
- `BuildToken.WATCH_TOKEN` fica vazio no git; o `build-local.sh` embute o token numa cópia temporária. Não commitar `.prg`, `developer_key*`, `.FIT`, token nem log do relógio.
- Tela nova ou mudança de layout precisa de mock aprovado. Conferir no simulador do 965 contra o mock.
