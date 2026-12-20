# Cores

Vale para o app, os widgets, a landing, o e-mail semanal e os apps do relógio. As cores ficam em `App/Brand/BrandColors.swift`; landing, e-mail e Monkey C repetem os mesmos hex.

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

Zona usada como texto usa `BrandColors.zoneText`, com o mesmo matiz e luminosidade ajustada até 4,5:1 sobre o fundo do chip da zona (15% da cor sobre `#F3F4F0` no claro e sobre o card `#181E26` no escuro). No claro: Z1 `#1D5EB1`, Z2 `#147622`, Z3 `#596F13`, Z4 `#866010`, Z5 `#B61E35`. No escuro só a Z5 muda, para `#F1687C`; as outras já passam. Barras, chips de fundo e gráficos seguem `BrandColors.zones`.

Atenção, prova e forma (`attention`, `race`, `form`) usadas como texto ou número usam `BrandColors.attentionText`, `raceText` e `formText`. No claro, as cores base (`#B87A00`, `#D45A1E`, `#A27F00`) não passam 4,5:1 em texto pequeno, e as variantes descem a luminosidade para `#976400`, `#B94F1A` e `#886B00`. No escuro, as variantes têm a mesma cor da base. Anéis, barras, gráficos, fundos, bordas e ícones seguem as cores base.

Os fundos do tema escuro sobem em degraus de × 1,618 de luminância: fundo (`#0D1014`), sidebar (`#151A20`), card (`#181E26`) e tile de ícone (`#222A34`).

## Exceções

- **Atenção** continua âmbar (`#FFC24C`, 40°) e não segue o passo 5. O passo 5 (43°) ficaria colado no dourado do recorde.
- **Recorde** (inclusive o de força) é dourado com matiz 50° e luminosidade 1/φ (61,8%), mais amarelo que a atenção (ver `docs/regras/analise.md`).
- **Intensidade moderada** (`BrandColors.difficultyModerate`, `#E8C547` no escuro, 47°) e **forte** (`difficultyHard`, `#FF9B4C`, 26,5°) ficam fora da sequência: o passo 5 (43°) já foi descartado pela atenção e o passo 6 (181°) não lê como esforço. Com leve na Z2, as três intensidades vão do verde ao laranja. No claro, as barras usam `#CCA519` e `#FF7100` e o texto desce para `#836A10` e `#B24F00` (`difficultyModerateText`, `difficultyHardText`), que passam 4,5:1 sobre o bloco interno.
- **Garmin** (`BrandColors.garmin`, `#007CC3` no claro e `#3FA9F5` no escuro) é cor de marca, fora da sequência áurea, e só marca dado que vem da Garmin.
- **Tema lilás** troca só o accent e a força (verde-água). As demais cores são as mesmas do tema pista.

Cor nova de estado usa o próximo passo livre da sequência. Para mudar uma cor existente, troque o hex em todos os lugares: `BrandColors`, `server/landing`, `server/src/weeklyEmailConstants.ts` e `Constants.mc` do Watchface, ForcaApp e EtapasField.
