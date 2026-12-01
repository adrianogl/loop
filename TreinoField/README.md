# Treino (Connect IQ)

Campo de dados para a corrida nativa do Forerunner 965. Roda dentro de qualquer corrida e mostra o que o treino estruturado do Garmin não mostra bem: pace grande com a faixa da etapa, etapa e distância no topo, anel com uma etapa por segmento, próximo trecho do percurso, deriva da FC, descanso com contagem e um resumo no fim. O treino, o curso, o GPS, os alertas e a gravação continuam nativos; o campo só lê.

## Como funciona

- Ao abrir a corrida, o campo pede `GET https://training.aglv.dev/api/v1/watch/readiness` com o token do relógio (o mesmo do mostrador) e guarda o `run` do dia em `Application.Storage`. Sem rede, usa o que já está guardado; tenta de novo a cada minuto, até 5 vezes. 401 e 404 encerram as tentativas. O formato do `run` é o mesmo que o `WatchRun` do TrainingKit monta e o servidor valida.
- O passo atual é contado por `onWorkoutStarted` e `onWorkoutStepComplete`. A faixa vem do passo nativo (`Activity.getCurrentWorkoutStep`, m/s → s/km) e, sem ela, do `run`. O app manda o `run.heat` vazio e nenhum passo marcado, então a faixa é a prescrita, sem correção de calor.
- Se a duração do passo nativo não bate com o `run`, ou não há `run` do dia, o campo entra em "sem plano": pace e faixa do passo nativo, sem anel e sem total.
- Pace grande: média dos últimos 30 s no contínuo; no tiro, média desde o início do tiro.
- Deriva: FC/velocidade contra o primeiro terço da etapa contínua, só em etapa de 15 min ou mais e só em trecho plano ou sem percurso. Alerta acima de 5% em Z1–Z2 e acima de 8% em Z3 ou mais, pela `zone` do passo; sem zona, pela largura da faixa (12 s ou mais conta como Z1–Z2). O nome da etapa contínua no topo é o `label` do `run` (TREINO quando falta).

## Telas

Tela cheia (contínuo, tiro, descanso, esperando GPS, corrida livre, sem plano, fim), meia tela (cima ou baixo, pelas obscurity flags) e uma versão compacta com pace e estado da faixa para os slots pequenos. Mock aprovado: artboard "Telas" do campo Treino.

## Build e testes

Pré-requisitos: Java 17, Connect IQ SDK com `fr965`, a chave de desenvolvedor do mostrador (`DEVELOPER_KEY`; sem ela, `../Watchface/developer_key.der` e, num worktree, a do checkout principal) e o token do relógio em `~/.config/training-sync/watch-token` (ou `WATCH_TOKEN_FILE`).

```bash
./build-local.sh           # gera bin/TreinoField.prg (release) com o token embutido
DEBUG=1 ./build-local.sh   # build de debug: sem run guardado, mostra um longão de exemplo antes do START
./test-local.sh            # testes (:test) no simulador, que precisa estar aberto
```

O token entra só no build, numa cópia temporária do projeto. No git, `BuildToken.WATCH_TOKEN` fica vazio. Também dá para colar o token nas configurações do campo pelo Garmin Connect (`watchToken`).

Para instalar, copie `bin/TreinoField.prg` para `GARMIN/APPS` no relógio e adicione o campo "Treino" a uma tela da corrida.
