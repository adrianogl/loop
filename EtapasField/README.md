# Etapas (Connect IQ)

Campo de dados para a corrida nativa do Forerunner 965. Roda dentro de qualquer corrida e mostra o treino do dia inteiro, bloco por bloco: o que já foi feito, o bloco atual e os próximos. O treino, o curso, o GPS, os alertas e a gravação continuam nativos; o campo só lê.

## Como funciona

- Ao abrir a corrida, o campo pede `GET https://loop.aglv.dev/api/v1/watch/readiness` com o token do relógio (o mesmo do mostrador) e guarda o `run` do dia em `Application.Storage`. Sem rede, usa o que já está guardado; tenta de novo a cada minuto, até 5 vezes. 401 e 404 encerram as tentativas.
- O `run` é a versão 2, a mesma que o `WatchRun` do LoopKit monta e o servidor valida: `steps` com um passo por etapa do treino do Garmin, cada um com o índice do bloco, e `blocks` com 1 a 20 blocos (aquecimento, contínuo, série, trote ou pausa, desaquecimento), cada um com distância, faixa, repetições e nome de até 12 caracteres. `run` em outro formato é ignorado.
- O passo atual é contado por `onWorkoutStarted` e `onWorkoutStepComplete`. A faixa vem do passo nativo (`Activity.getCurrentWorkoutStep`, m/s → s/km) e, sem ela, do `run`.
- Se a duração do passo nativo não bate com o `run`, ou não há `run` do dia, o campo entra em "sem plano" e usa só o passo nativo.

## Tela

A tela é a lista dos blocos do treino, com no máximo 4 visíveis: no primeiro bloco, o atual e os 3 seguintes; depois, o anterior, o atual e os 2 seguintes; no fim, a lista encosta no último bloco.

## Build e testes

Pré-requisitos: Java 17, Connect IQ SDK com `fr965`, a chave de desenvolvedor do mostrador (`DEVELOPER_KEY`; sem ela, `../Watchface/developer_key.der` e, num worktree, a do checkout principal) e o token do relógio em `~/.config/loop/watch-token` (ou `WATCH_TOKEN_FILE`).

```bash
./build-local.sh           # gera bin/EtapasField.prg (release) com o token embutido
DEBUG=1 ./build-local.sh   # build de debug: sem run guardado, mostra um longão de exemplo antes do START
./test-local.sh            # testes (:test) no simulador, que precisa estar aberto
```

O token entra só no build, numa cópia temporária do projeto. No git, `BuildToken.WATCH_TOKEN` fica vazio. Também dá para colar o token nas configurações do campo pelo Garmin Connect (`watchToken`).

Para instalar, copie `bin/EtapasField.prg` para `GARMIN/APPS` no relógio e adicione o campo "Etapas" a uma tela da corrida.
