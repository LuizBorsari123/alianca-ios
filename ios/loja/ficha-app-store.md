# Aliança para iPhone: ficha da App Store

Tudo o que vai no App Store Connect, pronto para copiar. Atualizado em 11/12/2026.

## 1. App

| Campo | Valor |
|---|---|
| Nome (máx. 30) | Aliança: Proteção do Casal |
| Subtítulo (máx. 30) | Bloqueio de conteúdo adulto |
| Bundle ID | app.alianca.ios |
| SKU | alianca-ios |
| Idioma principal | Português (Brasil) |
| Categoria principal | Estilo de vida |
| Categoria secundária | Utilitários |
| URL de suporte | https://xn--aliana-0ua.app |
| URL de marketing | https://xn--aliana-0ua.app/comecar |
| URL da política de privacidade | https://xn--aliana-0ua.app/privacidade |
| Direitos autorais | 2026 LUIZ GUILHERME SILVA BORSARI LTDA |
| Classificação etária | 12+ (marcar "Temas maduros ou sugestivos: raros/leves"; o app não mostra conteúdo adulto) |

### Texto promocional (máx. 170)
Vocês caminham juntos: o Aliança bloqueia conteúdo adulto no iPhone e avisa o seu cônjuge se a proteção cair. Ele nunca vê os sites, só se a proteção está ligada.

### Descrição
O Aliança ajuda casais a vencer a pornografia juntos.

Ele bloqueia sites e conteúdos adultos no iPhone, no Wi-Fi e no 4G/5G, e transforma o cônjuge em guardião: se a proteção for desligada ou removida, ele recebe um aviso na hora. Sem vigiar: o guardião nunca vê quais sites você acessa, só se a proteção está ligada e quando houve uma tentativa bloqueada.

COMO FUNCIONA
• Bloqueio no iPhone inteiro: navegador e apps, no Wi-Fi e nos dados móveis.
• Proteção mútua: cada um protege o próprio celular e guarda o PIN do outro.
• Avisos ao cônjuge quando a proteção cai ou quando há uma tentativa bloqueada.
• "Momento difícil": um botão para respirar e chamar o cônjuge para um tempo a sós.
• Dias firmes: acompanhe a caminhada com marcos de 7, 21, 66 e 90 dias.
• Filhos: proteja também o celular das crianças com um código dos pais.
• Funciona também no Android e no computador (Windows), na mesma conta.

PRIVACIDADE
O Aliança usa o DNS criptografado do iPhone para filtrar endereços. O conteúdo das páginas não passa por nós. Não vendemos dados nem usamos para anúncios. Você exclui a conta quando quiser, dentro do app.

ASSINATURA
7 dias grátis; depois, R$ 9,90 por mês pela sua conta Apple. A assinatura renova automaticamente, a menos que seja cancelada pelo menos 24 horas antes do fim do período, em Ajustes → [seu nome] → Assinaturas.

Termos de uso: https://xn--aliana-0ua.app/termos
Privacidade: https://xn--aliana-0ua.app/privacidade

### Palavras-chave (máx. 100, sem espaços)
bloqueador,filtro,pornografia,casal,cristão,vício,dns,proteção,família,pureza,filhos,controle

### Prints (iPhone 6,9")
Os 6 prints 1320×2868 estão no branch `ios-out`, pasta `prints/loja/` (gerados a cada build).

## 2. Assinatura (Recursos → Assinaturas)

| Campo | Valor |
|---|---|
| Grupo | Aliança |
| Nome de referência | Aliança mensal |
| ID do produto | app.alianca.ios.mensal |
| Duração | 1 mês |
| Preço | R$ 9,90 (Brasil); demais países pela tabela automática |
| Oferta introdutória | Teste grátis de 1 semana, novos assinantes |
| Nome exibido | Aliança mensal |
| Descrição exibida | Proteção da casa e avisos ao cônjuge |

Notificações do servidor da App Store (Versão 2), produção e sandbox:
`https://api.xn--aliana-0ua.app/billing/apple/notificacao`

## 3. Privacidade do app (questionário "Privacidade do app")

Dados coletados, todos **vinculados ao usuário**, **sem rastreamento**, finalidade **Funcionalidade do app**:
- Informações de contato: nome, e-mail.
- Identificadores: ID do usuário, ID do aparelho (gerado pelo app).
- Compras: histórico de compras (estado da assinatura).
- Outros dados de uso: se a proteção está ligada e o horário de tentativas bloqueadas (só a categoria).

Histórico de navegação: **não coletado**. As consultas de DNS são processadas na hora; o registro técnico do servidor fica só na memória (sem arquivo, apagado em minutos) e não é ligado a sites no histórico da família. Estatísticas por domínio desligadas (desde 12/12/2026).

## 4. Notas para o revisor (em inglês)

```
Aliança is a content-filtering app for married couples. It blocks adult websites on the
iPhone by configuring an encrypted DNS (DNS-over-HTTPS) with NEDNSSettingsManager
(Network Extension "dns-settings"). It is NOT a VPN service: no traffic tunnel, no VPN
servers. Only DNS lookups reach our filter; page contents never do. We do not sell data
or use it for ads (see Privacy Policy).

How to test:
1. Sign in with the demo account below (subscription already active).
2. On the home screen tap "Ativar proteção", read the disclosure and tap "Concordo e quero ligar".
3. iOS asks to allow the DNS configuration: tap Allow.
4. Settings > General > VPN & Device Management > DNS > select "Aliança".
5. Back in the app the card turns to "Protegido e caminhando". Adult sites now fail to load.

The spouse ("guardião") receives a notification if protection is turned off. Turning it off
inside the app requires the spouse's 4-digit PIN (demo PIN below).
Account deletion: Perfil (gear icon) > "Excluir minha conta".
Subscription: auto-renewable, Apple In-App Purchase (app.alianca.ios.mensal).

Demo account / Spouse PIN: copiar do e-mail "conta de demonstração para a revisão da Apple" em contato@aliança.app
```

## 5. Segredos do GitHub (você cola; eu não digito chaves)

Em **LuizBorsari123/alianca-app** e em **LuizBorsari123/alianca-backend** → Settings → Secrets and variables → Actions:

| Nome | De onde vem |
|---|---|
| APPLE_TEAM_ID | developer.apple.com → Membership (10 caracteres) |
| ASC_KEY_ID | App Store Connect → Usuários e acesso → Integrações → Chaves (papel: Admin) |
| ASC_ISSUER_ID | Mesma página, "Issuer ID" |
| ASC_KEY_P8 | Conteúdo do arquivo AuthKey_XXXX.p8 baixado (só baixa uma vez) |

A mesma chave serve para enviar ao TestFlight (repositório do app) e para as notificações do iPhone (o deploy do servidor grava sozinho).

## 6. Pendências

1. Conta de empresa aprovada pela Apple e anuidade paga.
2. Criar o app e a assinatura no App Store Connect com os dados acima.
3. Segredos do GitHub (item 5) → rodar "iOS" manualmente em Actions para enviar ao TestFlight.
4. Teste real no iPhone pelo TestFlight (bloqueio, sinal, aviso ao cônjuge, compra no sandbox).
5. ~~Conta de demonstração~~: criada em 12/12/2026 (revisao@aliança.app, assinatura ativa até 31/12/2027, PIN do cônjuge definido). Dados no e-mail do contato@.

Resolvido em 12/12/2026: o registro de consultas do DNS deixou de ser gravado em disco (antes: 90 dias).
Agora fica só na memória do AdGuard, as estatísticas por domínio estão desligadas e o IP do cliente é anonimizado.
A ponte dos avisos lê pela API e os sinais dos aparelhos continuam chegando.
