export const MAIL_MAX_WIDTH = 560
export const MAIL_SITE_HOST = 'training.aglv.dev'
export const MAIL_FONTS_URL =
  'https://fonts.googleapis.com/css2?family=Archivo:wdth,wght@62..125,400..900&family=Inter:wght@400;500;600;700&display=swap'
export const MAIL_FONT_DISPLAY = "Archivo,'Arial Black',Arial,sans-serif"
export const MAIL_FONT_BODY = 'Inter,Arial,sans-serif'
export const MAIL_FONT_MONO = "'SF Mono',Menlo,Consolas,'Courier New',monospace"
export const MAIL_COLORS = {
  page: '#07080a',
  text: '#f2f2f0',
  body: '#c9cdd1',
  muted: '#8f959c',
  accent: '#c8f05a',
  accentText: '#0b0d0a',
  line: '#22262a',
  card: '#121517',
  tile: '#1a2410',
  tileLine: '#3c5214',
  warn: '#f0b45a',
} as const
export const MAIL_LINK_HINT = 'Se o botão não abrir, copie este link:'

export const MAIL_COPY = {
  verify: {
    preheader: 'Confirme o e-mail da sua conta no trAIning.',
    eyebrow: 'Sua conta',
    title: 'Confirme seu e-mail',
    body: 'Toque no botão para confirmar o e-mail da sua conta no trAIning. O link vale por 24 horas.',
    button: 'Confirmar e-mail',
    footer: 'Você recebeu este e-mail porque criou uma conta no trAIning.',
  },
  reset: {
    preheader: 'Crie uma senha nova para a sua conta no trAIning.',
    eyebrow: 'Sua conta',
    title: 'Crie uma senha nova',
    body: 'Toque no botão para criar uma senha nova. O link vale por 30 minutos.',
    button: 'Criar senha nova',
    footer: 'Se não foi você, ignore este e-mail. Sua senha continua a mesma.',
  },
  invite: {
    eyebrow: 'Convite',
    body: 'O trAIning lê os dados da sua Garmin e mostra a prontidão do dia, a análise dos treinos e a previsão das provas. O app é só para iPhone e ainda não está na App Store: você instala pelo computador, com o código abaixo.',
    installStep: 'Instale o app',
    installText: 'A página mostra o passo a passo e libera o download com o código.',
    installButton: 'Instalar o trAIning',
    accountStep: 'Crie a sua conta',
    accountText: 'Abra este botão no iPhone, já com o app instalado. Este link vale 7 dias.',
    button: 'Criar minha conta',
    linkHint: 'Link para criar a conta:',
    footer: 'Projeto pessoal, sem vínculo com a Garmin.',
  },
  install: {
    eyebrow: 'Instalação',
    body: 'Use este código na página de instalação para baixar o trAIning, inclusive as versões novas. O código anterior deixou de valer.',
    button: 'Instalar o trAIning',
    footer: 'Projeto pessoal, sem vínculo com a Garmin.',
  },
  installCode: {
    label: 'Seu código de instalação',
    hint: 'Vale enquanto o convite estiver ativo, também para versões novas.',
  },
  inviteRequest: {
    preheader: 'Alguém pediu um convite para o trAIning.',
    eyebrow: 'Admin',
    title: 'Novo pedido de convite',
    labels: { name: 'Nome', email: 'E-mail', watch: 'Relógio' },
    noMessage: 'Sem mensagem.',
    button: 'Ver no app',
    footer: 'Aviso automático do admin do trAIning.',
  },
  garminCatalog: {
    preheader: 'A lista de exercícios de força da Garmin mudou.',
    eyebrow: 'Admin',
    title: 'O catálogo de exercícios da Garmin mudou',
    body: 'A lista de exercícios de força da Garmin está diferente do retrato que o app usa. Rode o script no seu Mac, revise a classificação dos novos e faça o deploy. Enquanto isso, o treinador continua usando a lista atual.',
    labels: { added: 'Novos', removed: 'Removidos', renamed: 'Renomeados', checked: 'Verificado em' },
    sections: { added: 'Novos', removed: 'Removidos', renamed: 'Renomeados' },
    referenced: 'Está no mapa de ids antigos: precisa de um novo destino.',
    noName: 'sem nome em pt-BR',
    button: 'Abrir o repositório',
    footer: 'Aviso automático do admin do trAIning. Verificação mensal, dia 1.',
  },
} as const
