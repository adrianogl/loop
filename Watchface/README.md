# Mostrador loop (Forerunner 965)

Mostrador Connect IQ com a identidade do app: foto de fundo em escala de cinza bem escura, logo e data, temperatura e umidade, bateria, hora em Archivo sólida e os segundos ao lado, prontidão com régua (descanso, moderado, forte), VO2max com a variação de 3 meses, km da semana com barra feito/planejado/meta e o próximo compromisso da agenda. No modo sempre ligado ficam só a data, a hora e o próximo compromisso, sem a foto.

## De onde vem cada dado

| Dado | Fonte no relógio |
| --- | --- |
| Temperatura e umidade | `Weather.getCurrentConditions()` |
| Bateria | `System.getSystemStats().battery` |
| VO2max | complication do sistema (`Toybox.Complications`) |
| km feitos na semana | complication `WEEKLY_RUN_DISTANCE`, que segue a conta Garmin. Quando a conta começa a semana em outro dia que o de Mais › Semana (ou o app não sabe), o app manda `weekDoneKm`, contado a partir do dia escolhido, e o mostrador usa ele |
| Prontidão, variação do VO2 em 3 meses, km planejados e meta da semana, próximos eventos da agenda | servidor de sync do app loop, buscado em background a cada 15 min e guardado em `Application.Storage` |
| Meta semanal sem o app | configurações do mostrador no Garmin Connect |

## Escolhas do app

Mais › Relógio › Mostrador, no app, manda o `layout` junto com a face. Sem o campo (app antigo ou escolha padrão), o mostrador fica como sempre foi.

| Escolha | Opções | O que muda |
| --- | --- | --- |
| Coluna do meio | VO2 máx (padrão), Prova, Treino | Prova: dias até a prova em lima (HOJE no dia) e, embaixo, o nome da prova com a meta (ou a previsão, sem meta) em h:mm. Treino: a parte do título do treino de hoje que começa no primeiro número ("9 km", "5×1000 m") e o tipo embaixo; sem treino, "--" e TREINO |
| Rodapé | Agenda (padrão), Treino, Prova | Treino: uma linha com TREINO em lima e o título do treino de hoje. Prova: uma linha com os dias até a prova e o nome com a meta |
| Próxima semana no fim de semana | ligado (padrão) | No sábado e no domingo, o rodapé mostra a próxima semana. Na agenda, perde para evento de hoje; no Treino, para treino de hoje; na Prova, para o dia da prova |
| Segundos | ligado (padrão) | Desligado, a hora fica sem os segundos na tela ativa |
| Clima e bateria | ligado (padrão) | Desligado, some a linha de temperatura, umidade e bateria |

Os dados da prova (`raceName`, `raceDay`, `raceGoal`, `racePrediction`) e o `workout` já vinham na face; o mostrador passa a lê-los. Prova que já passou mostra "--". O modo sempre ligado segue o mesmo rodapé.

No dia em que a pessoa ganha um selo do bloco, o app manda o `badge` na face (`title`, `day` e `streak`, a sequência de semanas no plano) e republica o mostrador assim que a gamificação registra o selo. Quando o `day` do selo é hoje no relógio, o rodapé troca a escolha (Agenda, Treino ou Prova) pela comemoração: SELO NOVO em lima seguido de "· N SEMANAS NO PLANO" (ou "· N SEMANAS", ou nada, se não couber) e, embaixo, o nome do selo, cortado com reticências se passar da largura do rodapé. No dia seguinte o rodapé volta ao normal. O modo sempre ligado mostra o mesmo rodapé, com as cores apagadas. Sem o campo, nada muda.

A prontidão ocupa o primeiro número, com o selo AI, e a cor segue a faixa: abaixo de 40 descanso, de 40 a 69 moderado, a partir de 70 forte. Os km planejados só aparecem se a nota for do dia.

O app lê o Calendário do iPhone (Ajustes › Mostrador › Mostrar a agenda no relógio) e manda até 10 eventos dos próximos 7 dias, sem os de dia inteiro e os cancelados. O mostrador mostra o primeiro que ainda não começou: HOJE com quanto falta, AMANHÃ ou o dia da semana. O título desce de fonte e, se ainda não couber, é cortado na última palavra com reticências.

Sem evento nos próximos 7 dias, o rodapé da agenda mostra o próximo treino de corrida do plano (`nextRuns`, até 7, só da semana que já saiu); sem treino pela frente, mostra a próxima prova com os dias que faltam e a previsão atual, não a meta (`nextRace`). Sem prova cadastrada, entra a meta de tempo com prazo mais próximo. O treino de hoje sai da lista quando a corrida do dia é registrada. No fim de semana, a próxima semana continua na frente. O modo sempre ligado segue o mesmo rodapé.

A hora usa a Archivo (OFL), só com os dígitos e os dois pontos. Na tela ativa, peso 900 sólido, cada caractere é um PNG com alpha em `resources/drawables/clock` (`packingFormat="png"`): fonte bitmap customizada sai sem antialias e o contorno fica serrilhado. No sempre ligado, peso 700 em fonte bitmap (`resources/fonts`), para ficar abaixo do limite de 10% de pixels acesos no AMOLED.

## Prontidão do app

1. No app loop do iPhone, gerar o token em Ajustes › Mostrador.
2. No Garmin Connect do celular, abrir o mostrador e colar o token em Configurações › Token do relógio.

O mostrador busca a nota e os dados do mostrador em `GET /api/v1/watch/readiness` a cada 15 minutos, em background, pelo celular (Bluetooth) ou Wi-Fi. A nota só aparece se for do dia de hoje no relógio; depois da meia-noite volta "--" até chegar a nova. Enquanto o HRV e o sono da noite não chegam (ou só um chegou, antes das 10h), o app manda "Aguardando" sem nota e o mostrador mostra AGUARDANDO. Quando a Garmin não registra o sono, o app manda a prontidão da própria Garmin; se nem ela existir, manda só a semana e a agenda, e a nota fica "--". Sem token, com token revogado (401) ou sem nota no servidor (404), aparece "--". Sem rede, fica a última nota recebida, se for de hoje.

## Build

Pré-requisitos: Java, Connect IQ SDK (via SDK Manager) com o device `fr965` baixado e uma chave de desenvolvedor.

```bash
openssl genrsa -out developer_key.pem 4096
openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt

monkeyc -f monkey.jungle -d fr965 -o bin/LoopFace.prg -y developer_key.der
connectiq
monkeydo bin/LoopFace.prg fr965
```

Para instalar no relógio, copiar `bin/LoopFace.prg` para `GARMIN/APPS` com o relógio ligado no Mac por USB.

No simulador, conferir o modo sempre ligado em Settings → Display Mode e o mapa de burn-in em View → Burn-in.

### Token sem a loja

Instalado pelo cabo, o mostrador não aparece nas configurações do Garmin Connect, então não há onde colar o token. Nesse caso, salve o token em `~/.config/loop/watch-token` e compile com `./build-local.sh`: ele copia o mostrador para uma pasta temporária, embute o token em `BuildToken.mc` e gera `bin/LoopFace.prg`. No repositório, `BuildToken.WATCH_TOKEN` fica sempre vazio. Se a configuração do Garmin Connect tiver um token, ela tem prioridade.

### Foto de fundo

A foto não fica no repositório. No git, `resources/drawables/background.png` é um fundo preto. O `./build-local.sh` troca esse arquivo por `~/.config/loop/watch-background.png` (ou pelo caminho em `WATCH_BACKGROUND_FILE`), se ele existir.

Para trocar a foto:

```bash
python3 scripts/prepare_background.py ~/foto.jpg ~/.config/loop/watch-background.png 0.4
./build-local.sh
```

O script recorta o quadrado de 454 px (o último argumento é o centro vertical do recorte, de 0 a 1), converte para cinza e reduz para os 16 tons de 0 a `#3C3C3C` da paleta em `drawables.xml`. A paleta curta mantém o bitmap em 4 bits; a foto escura deixa o texto legível e economiza bateria no AMOLED.
