# Cores

Vale para o app, os widgets, a landing, o e-mail semanal e os apps do relógio. As cores ficam em `App/Brand/BrandColors.swift`; landing, e-mail e Monkey C repetem os mesmos hex.

## Um papel por família

Cada família de cor tem um papel só, e uma cor não troca de papel entre telas.

- **Acento** (`accent`, `accentFill`): só ação e "agora". Botão principal, aba ativa, link de ação e o dia de hoje nos gráficos.
- **Estado** (bom, atenção, ruim: `ready`, `attention`, `danger`): sempre acompanhado de ícone ou forma (▲, !, ✕, ✓). A cor sozinha não carrega o estado, para quem não distingue cor e para o tema claro.
- **Intensidade** (leve, moderado, forte): luminosidade de um tom neutro, fora das cores de estado (ver abaixo).
- **Categoria** (corrida, força, prova, Claude: `fitness`, `strength`, `race`): só em selo ou ícone. Nunca pinta um número ou uma frase como se fosse estado.

### Intensidade

A intensidade do treino usa `BrandColors.intensityLight`, `intensityModerate` e `intensityHard`. No escuro, leve é escuro (`#4A525C`), moderado é médio (`#9AA3AD`) e forte é claro (`#E8ECEF`). No claro a escala inverte (`#C3C8CE`, `#8A929B`, `#2B3036`): forte é sempre o de maior contraste com o fundo. O forte leva listra diagonal (`DSStripes`, `Shape.dsStriped`) em `intensityStripe` (`#5D646C` no escuro, `#8A929B` no claro), para não depender só da luminosidade.

A mesma escala marca as faixas de prontidão (descanso 0–39, moderado 40–69, forte 70+): a régua do detalhe da prontidão e as barras dos últimos 30 dias usam leve, moderado e forte, com a faixa escrita ao lado. A barra de hoje no histórico é `accentFill`, porque é o "agora". O número da nota no oval segue com a cor de estado do veredito.

Tempo em zona de FC no detalhe do treino e no último treino (barra de zonas, faixas do gráfico de FC, régua de zonas e barras dos blocos) usa `BrandColors.zoneShades`, cinco degraus de luminosidade do mesmo cinza: no escuro `#353C44`, `#4A525C`, `#9AA3AD`, `#E8ECEF` e `#E8ECEF` listrado na Z5; no claro `#DCDFE3`, `#C3C8CE`, `#8A929B`, `#2B3036` e `#2B3036` listrado. O rótulo Zn vai escrito em cada trecho. No Plano, a barrinha de intensidade de cada dia da semana e a forma do treino no Dia usam a escala de intensidade (aquecimento, recuperação e desaquecimento em `intensityLight`, contínuo em `intensityModerate`, tiro em `intensityHard`), e o quadrado de cada etapa usa `zoneShades`. Chips de zona são neutros: texto `dim` com contorno `line`, e o chip ativo de Zonas e ritmos fica em tinta (`text`) com contorno da mesma cor. O gráfico de Zonas e ritmos também não usa matiz: a faixa do alvo em `neutralBar` claro, a sua linha em tinta (mais forte na zona em foco) e o limiar da meta tracejado em `dim`. Fora do alvo aparece com ▼ e a nota em `attentionText`, nunca só pela cor.

Na Força, o mapa corporal e a tabela de volume por grupo usam a mesma escala (`StrengthConstants.heat` = `intensityLight`, `intensityModerate`, `intensityHard`), com o número de séries escrito na célula. O gráfico de carga de um exercício fica em tinta: os treinos A, B... se distinguem pela forma do ponto (círculo, quadrado, triângulo, losango), e o recorde é uma linha tracejada em `dim` com rótulo. Subida de carga é ▲ em `accent`, queda é ▼ em `attentionText` e parado é = em `dim`. O recorde novo da Força é "▲ RP" em `accent`, sem o dourado.

Na Evolução, o tempo em zona por semana (`ZoneWeeksCard`) empilha as zonas com `ZoneShadeBar`, na mesma escala de `zoneShades` do detalhe do treino, com a Z5 listrada no gráfico e na legenda. O mapa de dias (`HeatmapCard`) é `text` com opacidade pelo km do dia, sem verde. Os selos de Conquistas (`BadgeIcon`) são o oval de pista: ganho com contorno em `text` e ★, faltando tracejado em `dim`; nenhum selo usa a cor da categoria. Recorde recente nas raias de recordes leva ★ e `record`.

Nas Provas, o bloco semana a semana (`RaceBlockCard`) usa barras `neutralBar` para o feito, `track` tracejado para a projeção, linha fina em `text` para o longão e só o hoje em `accent`. A régua véspera × resultado × meta (`GoalBulletChart`) fica em cinza: trilho `neutralBar`, resultado em ponto `text`, véspera e meta em `dim`. O cartão de compartilhar prova não usa o laranja de prova: a linha da prova é `dim` e a comparação fica em `text`, ou em `record` quando é RP.

Na Evolução e nas Provas, os gráficos ficam em tinta. As barras mensais e as de força por semana são `neutralBar`, com a barra atual em `text`; as sparklines das raias são `dim`; no gráfico da métrica a média é `text`, a projeção é tracejada em `text` a 70% e a linha da Garmin é pontilhada e mais fina em `dim` e só o dia de hoje é `accent`. A estratégia por km da prova usa `neutralBar` e a subida em `text`, e o pace fixado à mão é sublinhado, não verde. As parciais da prova concluída usam `text` para os km abaixo da média e `neutralBar` para os acima. Variação de indicador e checklist de prova seguem o estado com ícone: ▲ em `accent`, ! ou ▼ em `attentionText` e = em `dim`. Nos treinos contra os parecidos da análise detalhada, as categorias viram `zoneShades` 1 a 3 e só hoje fica em `accentFill`.

Gráfico de intensidade não tem legenda colorida: cada barra leva embaixo a letra L, M ou F junto do dia. Onde a intensidade aparece como selo, o selo traz a palavra (leve, moderado, forte) ao lado de uma amostra neutra.

### Ajustes e percursos

Nas páginas de configuração, estado vai num selo de texto com marca (`DSStateBadge`, `DSStatusLine`): ✓ em `accent` para conectado, ativo ou em dia; ! em `attentionText` para entrar de novo, pedido pendente ou versão nova; ✕ em `danger` para falha; = em `dim` para desconectado, sem token ou expirado. Toggle ligado fica em tinta (`text`), não no accent, e o ✓ das listas de escolha também. O accent fica para o link de ação e para o ✓ de estado bom. Ação destrutiva (sair, apagar conta, excluir) é texto em `danger`, sem fundo.

O mapa e a altimetria dos percursos usam luminosidade, sem matiz: subida em `intensityHard` e com linha mais grossa, plano em `intensityModerate` e descida em `intensityLight`, com a legenda escrita embaixo. A mesma escala vale no percurso do Dia. A miniatura do card do percurso é em tinta (`text`), e os chips de vínculo e de origem são neutros.

## Regra

As cores de estado partem do verde do accent (matiz 76°) e giram pelo ângulo áureo (137,5°). Assim, cada cor nova cai no maior vão de matiz que sobrou e não fica parecida com as anteriores.

| Passo | Matiz | Cor | Escuro | Claro |
| --- | --- | --- | --- | --- |
| 0 | 76° | accent (tema pista) | `#C8F05A` | `#4E6A00` |
| 1 | 213° | fitness, Z1 | `#5C9DF0` | `#2069C5` |
| 2 | 351° | perigo, descanso, Z5 | `#F05C72` | `#C52039` |
| 3 | 128° | Z2 | `#5CF071` | `#20C538` |
| 4 | 266° | força (tema pista) | `#B586F4` | `#6820C5` |

No tema escuro, a saturação é 83% e a luminosidade 65%, menos na força, que sobe para 74% porque o texto dela fica sobre o próprio fundo tingido (`strengthGlow`) e precisa manter 4,5:1. No tema claro, as cores usadas em texto descem a luminosidade até o contraste de 4,5:1 com o fundo branco.

Zona usada como texto usa `BrandColors.zoneText`, com o mesmo matiz e luminosidade ajustada até 4,5:1 sobre o fundo do chip da zona (15% da cor sobre `#F3F4F0` no claro e sobre o card `#181E26` no escuro). No claro: Z1 `#1D5EB1`, Z2 `#147622`, Z3 `#596F13`, Z4 `#866010`, Z5 `#B61E35`. No escuro só a Z5 muda, para `#F1687C`; as outras já passam. Barras e gráficos que ainda separam zonas por cor seguem `BrandColors.zones`; chips de zona não usam matiz (ver acima).

Atenção, prova e forma (`attention`, `race`, `form`) usadas como texto ou número usam `BrandColors.attentionText`, `raceText` e `formText`. No claro, as cores base (`#B87A00`, `#D45A1E`, `#A27F00`) não passam 4,5:1 em texto pequeno, e as variantes descem a luminosidade para `#976400`, `#B94F1A` e `#886B00`. No escuro, as variantes têm a mesma cor da base. Anéis, barras, gráficos, fundos, bordas e ícones seguem as cores base.

Os fundos do tema escuro sobem em degraus de × 1,618 de luminância: fundo (`#0D1014`), sidebar (`#151A20`), card (`#181E26`) e tile de ícone (`#222A34`).

## Exceções

- **Atenção** continua âmbar (`#FFC24C`, 40°) e não segue o passo 5. O passo 5 (43°) ficaria colado no dourado do recorde.
- **Recorde** é dourado com matiz 50° e luminosidade 1/φ (61,8%), mais amarelo que a atenção (ver `docs/regras/analise.md`).
- **Intensidade** não usa matiz e fica fora da sequência: é cinza por luminosidade (ver "Intensidade" acima). Vale também para as faixas de prontidão e para o tempo em zona.
- **Garmin** (`BrandColors.garmin`, `#007CC3` no claro e `#3FA9F5` no escuro) é cor de marca, fora da sequência áurea, e só marca dado que vem da Garmin.
- **Tema lilás** troca só o accent e a força (verde-água). As demais cores são as mesmas do tema pista.

Cor nova de estado usa o próximo passo livre da sequência. Para mudar uma cor existente, troque o hex em todos os lugares: `BrandColors`, `server/landing`, `server/src/weeklyEmailConstants.ts` e `Constants.mc` do Watchface, ForcaApp e EtapasField.
