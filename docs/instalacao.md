# Instalar e manter instalado

O loop fica fora da App Store. Aqui está o que muda com a conta gratuita da Apple, como o Mac reinstala sozinho e como instalar no iPhone de outra pessoa.

## Primeiro uso

1. **Conta.** O app abre no login. O cadastro é só por convite e tem dois passos (nome e e-mail, depois a senha): o link do e-mail abre `loop://convite?c=…` no aparelho com o app instalado. O primeiro e-mail de `ADMIN_EMAILS` do servidor cria a conta sem convite e vê Você › Conta › Convites depois de confirmar o e-mail; os outros precisam de convite feito para o próprio e-mail. Sem o envio de e-mail configurado (`RESEND_API_KEY`, `MAIL_FROM` e `APP_URL`), ninguém confirma e ninguém administra.
2. **Relógio.** Escolha Garmin ou Apple Watch. Dá para trocar depois em Você › Relógio.
   - Garmin: e-mail e senha da Garmin e, se pedir, o código que chega por e-mail.
   - Apple Watch: autorize a leitura do Apple Saúde e a escrita de treinos agendados.
3. **Primeira carga.** O app baixa o histórico disponível e já fica usável com o que chegou. A carga completa leva alguns minutos.

## Integrações opcionais

| Onde | O que faz |
| --- | --- |
| Você › Strava | Escreve o resumo do treino na descrição da atividade e importa, com aprovação, as corridas do Strava sem par no Garmin dos últimos 12 meses (Corridas sem o relógio); avisa quando aparece uma nova |
| Você › MFIT | Lê o programa de força que o professor montou no MFIT Personal. Com "Enviar os treinos do MFIT" ligado, manda ao Garmin os treinos da semana publicada. "Usar os treinos do MFIT" pausa esses treinos sem desconectar a conta, com data de volta opcional |
| Você › Claude | Gera um token para o Claude Desktop ou o Claude Code montarem treinos de força pelo MCP em `https://loop.aglv.dev/mcp`. O app mostra o comando pronto; os treinos só entram depois que você revisa e aplica. Para administradores, o MCP também expõe `avaliacoes_imagens` e `resolver_avaliacao`, que listam e resolvem as avaliações de imagem dos exercícios |
| Você › Relógio › Token do mostrador | Token do mostrador Garmin; a agenda no relógio fica na própria página Relógio |
| Percursos, no menu lateral | Lista curta de percursos frequentes, vindos dos cursos do Garmin Connect, de um treino feito ou desenhados no mapa, com um ou mais percursos por tipo de treino ou dia da semana e troca pontual no Dia. O treino vinculado vai ao relógio com o pace de cada trecho ajustado à altimetria (subida, plano, descida) e a FC da zona como segundo alvo, e o Feito compara cada trecho com o alvo ajustado. "Salvar como percurso", no Feito, detecta as voltas e cria o curso no Garmin (`POST /course-service/course`); se o Garmin recusar, o percurso fica só no app e a tela exporta o GPX para importar no Garmin Connect. Prova fica de fora: lá vale o Pace Pro. Atualize o iPhone e o iPad juntos: um aparelho com versão anterior, se editar a lista, apaga os pontos de água e cruzamento e os vínculos além do primeiro de cada tipo |
| Você › Semana | Primeiro dia da semana, segunda (padrão) ou domingo. Vale para o plano, o placar, os gráficos, a publicação no Garmin, o e-mail da semana e o km da semana no mostrador, e segue para os outros aparelhos da conta. O plano do treinador não muda: as semanas dele continuam de segunda a domingo e cada treino fica no mesmo dia. Ao trocar, o app grava o mesmo dia na conta Garmin (`/userprofile-service/userprofile/settings`); fora disso só lê. Se a conta começa em outro dia ou a gravação falhou, a página e Você › Avisos mostram o aviso com o botão para usar o dia escolhido e o caminho manual no Garmin Connect |
| Você › Relógio | Escolhe Garmin ou Apple Watch e manda os treinos do treinador e, se ligado, os do MFIT para o relógio: só força, só corrida ou os dois. Os blocos de corrida levam o alvo de pace e a faixa de FC da zona; os strides do VO2 vão sem FC, com descanso parado de 1:00 depois de cada um. O app só mexe nos treinos que ele mesmo criou. A seção Mostrador escolhe a coluna do meio (VO2 máx, Prova ou Treino), o rodapé (Agenda, Treino ou Prova) e liga ou desliga a próxima semana no fim de semana, os segundos e o clima com a bateria |
| Plano › ⋯ | Plano de corrida, os dias do plano (corrida, longão e folga) com "Mudar dias", que vale da próxima semana em diante, e "Publicação no Garmin", o horário a partir do qual a semana é publicada (padrão 20:00) |

## Conta gratuita: reinstalar a cada 7 dias

Com a conta gratuita, o perfil de instalação vence 7 dias depois de **criado** e o app para de abrir. O Xcode reaproveita o perfil guardado em `~/Library/Developer/Xcode/UserData/Provisioning Profiles` enquanto ele vale, então compilar de novo não renova a validade. Para renovar, a Apple ID precisa estar em Xcode › Settings › Accounts: tire os perfis do app dessa pasta e compile com `-allowProvisioningUpdates`. Os dados ficam, porque o bundle id é o mesmo.

O app lê a validade do próprio perfil (`embedded.mobileprovision`). No dia anterior ao vencimento e no último dia, o Hoje mostra uma linha com a hora em que o app vence (âmbar na véspera, vermelha no último dia) e o app notifica às 8h. Tocar na linha abre os passos para renovar, com o estado do Wi-Fi do aparelho. No `.ipa` dos convites, gerado com `LOOP_INVITE_INSTALL=YES`, os passos são os do Sideloadly.

### Reinstalação automática no Mac

`scripts/auto_install.py` compila a `main` num worktree próprio, gera um perfil novo e instala nos aparelhos a que faltam 4 dias ou menos para vencer. `scripts/setup-auto-install.sh` agenda o script no launchd a cada 30 minutos, das 7h às 22h. Ele só compila quando algum desses aparelhos está ao alcance, e reaproveita o build enquanto a `main` for a mesma e o perfil tiver 5 dias ou mais. A configuração fica fora do repositório, em `~/.config/loop/auto-install.json`:

```json
{
  "repo": "/caminho/do/loop",
  "worktree": "/caminho/do/loop-autoinstall",
  "team": "SEU_TEAM_ID",
  "imessage": "+55...",
  "devices": [{"id": "UDID", "name": "iPhone"}]
}
```

```bash
scripts/setup-auto-install.sh                                  # agenda no launchd
python3 scripts/auto_install.py --dry-run                      # mostra o que faria agora
python3 scripts/auto_install.py --force                        # reinstala em todos os aparelhos agora
python3 scripts/auto_install.py --init-expiry 2026-11-26T16:21:07Z   # grava a validade atual dos aparelhos
python3 scripts/auto_install.py --test-notify                  # notificação e iMessage de teste
```

Na mesma rede do Mac, ou por cabo, a instalação é direta. Deixe o aparelho desbloqueado. Se ela não tiver dado certo até as 12h do dia em que faltam 2 para vencer, o Mac mostra uma notificação e manda um iMessage para o número da configuração. O mesmo aviso sai, no máximo uma vez por dia, quando o Xcode está sem a conta Apple. Se o build falhar por outro motivo, o script espera 3 horas para tentar o mesmo commit. Com falha, os perfis antigos voltam para a pasta do Xcode. O log fica em `~/.config/loop/auto-install.log`.

Depois de cada instalação, o script abre o app em segundo plano (`xcrun devicectl device process launch --no-activate --device <UDID> dev.aglv.loop`), sem trazer para a tela. Faça o mesmo ao instalar à mão: é isso que faz o aparelho avisar na hora.

### Instalar longe do Mac

O [RoamRun](https://github.com/mh-mobile/RoamRun) leva a conexão do Xcode até o aparelho pelo Tailscale. A reinstalação automática usa a ponte para todo aparelho cadastrado nele, reconhecido pelo UDID, quando não o encontra na rede do Mac. Sem o RoamRun, nada muda.

1. `brew install --cask mh-mobile/tap/roamrun`, e Tailscale 1.106.3 ou mais novo no Mac e no aparelho, na mesma conta.
2. Com o aparelho no Wi-Fi do Mac: RoamRun › Add Device, uma vez por aparelho.
3. Longe do Mac, o aparelho precisa estar em algum Wi-Fi (o Acesso Pessoal de outro celular serve, só a rede móvel não), com o Tailscale ligado e a tela acesa.

O script liga o Tailscale do Mac se ele estiver parado, sobe a ponte (duas tentativas), instala, abre o app e desliga a ponte. Para fazer à mão:

```bash
roamrun up iphone -d && roamrun status iphone --wait 60
roamrun install iphone DerivedData/Build/Products/Release-iphoneos/loop.app
roamrun down iphone
roamrun doctor iphone                                          # mostra em que passo parou
```

## Instalar em iPhone de outra pessoa (sideload)

Sem conta paga de desenvolvedor, a outra pessoa instala o `.ipa` pelo Sideloadly, assinando com a Apple ID dela. O download é só por convite: o e-mail do convite traz um código de instalação, e a página pede esse código antes de liberar o arquivo. A validade é a mesma: 7 dias, e o aviso de vencimento do app funciona igual. O passo a passo para quem instala está em [loop.aglv.dev/instalar](https://loop.aglv.dev/instalar).

```bash
scripts/gerar-ipa.sh                 # compila Release sem assinatura e grava ~/.config/loop/ipa/loop.ipa
npm --prefix server run deploy       # envia o .ipa ao Vercel Blob privado (ipa/loop-X.Y.Z.ipa) e publica
```

O `.ipa` não entra no git nem na pasta pública. O deploy lê o token do Blob de `~/.config/loop/blob-token`, envia a versão nova se ela ainda não estiver lá e apaga as anteriores, porque o plano gratuito tem 1 GB e cada `.ipa` ocupa perto de 60 MB. Com o Blob suspenso, o deploy avisa e publica o site mesmo assim; o download em `/instalar` só volta quando a Vercel liberar. Gere de novo a cada release, antes do deploy.
