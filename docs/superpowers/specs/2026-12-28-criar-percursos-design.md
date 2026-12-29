# Criar percursos

Mock aprovado em 28/12/2026: https://claude.ai/artifact/K7pLmexhpPvrCLgaa4Yk93

## Por quê

Poucos percursos bons, que sirvam para treinos de várias distâncias. Hoje o percurso vem só de um curso do Garmin ou de uma corrida feita, e o app corta apenas o fim: um treino de 8 km num percurso de 5 km de ida e 5 de volta termina a 2 km da largada, com o ritmo ajustado para o trajeto errado.

## O que entra

- Desenhar um percurso no mapa, seguindo as ruas ou à mão, com desfazer.
- Volta fechada ou ida e volta. Na ida e volta, a pessoa desenha só a ida.
- Distância arredondada, subida total e altimetria.
- Cruzamentos sugeridos pelo mapa e água marcada à mão.
- No treino do dia, o percurso cortado na distância certa, com o ponto de virar.

As formas atuais continuam: curso do Garmin e "Salvar como percurso".

## Regras

**Corte.** `L` é o tamanho medido da volta, ou da ida. `T` é a distância do treino, que nunca muda.

| Caso | O que acontece |
| --- | --- |
| Ida e volta, `T` até `2L` | vira em `T/2` |
| Ida e volta, `T` maior que `2L` | idas e voltas completas; o resto vira ida e volta a partir da largada |
| Volta fechada, faltam até 500 m para fechar | mantém a volta; o treino acaba antes da largada |
| Volta fechada, faltam mais de 500 m | voltas completas; o resto vira ida e volta a partir da largada |
| Sobram até 100 m depois de uma volta ou ida e volta completa | o treino passa da largada, sem criar outra virada |

Numa volta de 18,2 km: 8 km vira no km 4; 18 km é uma volta, 210 m antes da largada; 20 km é uma volta e mais 1,8 km. Vale também para os percursos já salvos.

**Arredondamento.** Para baixo, de 500 em 500 m, com folga de 50 m para subir: 9,97 → 10; 9,8 → 9,5; 10,3 → 10; 18,2 → 18. Na ida e volta, conta o total. É só o número mostrado; o cálculo usa o medido. Percurso com menos de 450 m mostra o medido.

**Altitude.** Se uma corrida dos últimos 90 dias passou por pelo menos 90% do traçado, a até 25 m, vale a altitude do relógio. Senão, vale o mapa de relevo Terrarium, zoom 12, com mediana e depois média de 500 m. As duas fontes não se misturam no mesmo percurso, porque a diferença entre elas criaria uma subida falsa na emenda.

Num teste com três corridas, o erro médio do ritmo com o relevo, comparado com o relógio, foi de até 0,8 s/km. Num trecho de 400 m chegou a 25 s/km. Sem o filtro, o relevo aumentava muito a subida.

**Cruzamentos.** Semáforos e faixas do OpenStreetMap a até 12 m do traçado. Pontos a menos de 60 m um do outro viram um só.

## O que fica fora

- Ponto de água e de virar no relógio. Depende do teste no Forerunner 965 com o curso "Teste loop". A API do Garmin já aceitou os pontos.
- Aviso de tiro em cima de cruzamento.
- Sugestão automática de rota e pontos de água vindos do mapa, que não tem nenhum no percurso testado.
- Percurso em prova, que continua com o Pace Pro.

## Restrições

- **Sync entre versões:** não criar valor novo em `CourseOrigin` nem em `CourseKind`. Um aparelho com a versão antiga não conseguiria ler a lista e mostraria Percursos vazio.
- **Privacidade:** o relevo e os cruzamentos pedem só o bloco do mapa, nunca o trajeto. A rota a pé manda à Apple os dois pontos de cada trecho. O app não pede a localização: o mapa abre na largada da última corrida.
- **Sem internet:** a rota vira linha reta com aviso, e o percurso pode ser salvo sem altitude.

## Alternativas

| Caminho | Por que não |
| --- | --- |
| Desenhar no Garmin Connect e importar | é o que existe hoje; não guarda água nem cruzamento e não corta |
| Rota pelo OpenStreetMap | mais um serviço externo; a Apple já vem no aparelho |
| Altitude da Open-Meteo | manda o trajeto a terceiros |
| **Tela própria com MapKit e relevo em blocos** | escolhida: sem servidor, sem chave e com o trajeto no aparelho |
