import SwiftUI
import StoreKit

struct Inicio: View {
    @EnvironmentObject var sessao: Sessao
    @EnvironmentObject var protecao: Protecao
    @Environment(\.paleta) var p
    @Environment(\.openURL) var abrir
    @State private var aviso = false
    @State private var ativando = false
    @State private var pedirPin = false
    @State private var pin = ""
    @State private var erroPin: String?
    @State private var pedidoEm: Date? = Espera.pedidoEm
    @State private var agora = Date()
    @Environment(\.requestReview) private var pedirAvaliacao
    private let relogio = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Pagina {
            topo
            avisosGerais
            if sessao.ehGuardiao { blocoGuardiao } else { blocoTitular }
            Cartao {
                Rotulo("Momento difícil?", cor: p.ink)
                Corpo("Se bateu a tentação agora, respire. Você não está sozinh\(sessao.genero == "ela" ? "a" : "o") nesta luta.")
                NavigationLink { Momento() } label: { RotuloBotao("Preciso de ajuda agora", .primario) }
            }
            if sessao.ehGuardiao {
                Caminhada(dias: sessao.jornada.i("diasFirmes"), guardiao: true, nomeTitular: sessao.nomeConjuge)
                historico
            } else {
                NavigationLink { Jornada() } label: { Caminhada(dias: sessao.jornada.i("diasFirmes")) }.buttonStyle(.plain)
            }
            let v = Versiculo.doDia
            Versiculo(texto: v.0, ref: v.1)
        }
        .refreshable { await sessao.atualizar(); await protecao.carregar() }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $aviso) { AvisoDNS { aviso = false; Task { await ativar() } } }
        .onAppear {
            if Api.demo?.tela == "aviso" { aviso = true }
            if Api.demo?.tela == "espera" { let d = Date().addingTimeInterval(-152); Espera.pedidoEm = d; pedidoEm = d }
        }
        .onChange(of: sessao.jornada.i("diasFirmes")) { dias in
            // Pede a avaliação na App Store num momento bom: quando um marco é conquistado (uma vez por marco).
            // Apple 5.6.3: nunca na primeira abertura nem no cadastro. Só depois de pelo menos 7 dias
            // usando o app neste iPhone (conta antiga num iPhone novo também espera).
            let ud = UserDefaults.standard
            if ud.object(forKey: "primeiraAbertura") == nil { ud.set(Date(), forKey: "primeiraAbertura") }
            let desde = (ud.object(forKey: "primeiraAbertura") as? Date) ?? Date()
            guard Date().timeIntervalSince(desde) > 7 * 86400 else { return }
            guard Api.demo == nil, !sessao.ehGuardiao, let marco = [7, 21, 66, 90].last(where: { dias >= $0 }),
                  UserDefaults.standard.integer(forKey: "avaliacaoMarco") < marco else { return }
            UserDefaults.standard.set(marco, forKey: "avaliacaoMarco")
            pedirAvaliacao()
        }
    }

    var topo: some View {
        HStack {
            Marca()
            Spacer()
            Text(sessao.primeiroNome.isEmpty ? "Olá!" : "Olá, \(sessao.primeiroNome)").font(Fonte.regular(13)).foregroundColor(p.muted).lineLimit(1)
            NavigationLink { Notificacoes() } label: {
                Image(systemName: "bell").font(.system(size: 18)).foregroundColor(p.ink).frame(width: 44, height: 44)
                    .background(p.card).clipShape(Circle()).overlay(Circle().stroke(p.line))
                    .overlay(alignment: .topTrailing) {
                        if sessao.naoLidas > 0 {
                            Text("\(sessao.naoLidas)").font(Fonte.semibold(11)).foregroundColor(.white)
                                .frame(width: 19, height: 19).background(p.bad).clipShape(Circle()).offset(x: 3, y: -3)
                        }
                    }
            }.accessibilityLabel("Notificações")
            NavigationLink { Perfil() } label: {
                Image(systemName: "gearshape").font(.system(size: 18)).foregroundColor(p.ink).frame(width: 44, height: 44)
                    .background(p.card).clipShape(Circle()).overlay(Circle().stroke(p.line))
            }.accessibilityLabel("Perfil e configurações")
        }
    }

    // ---------- avisos para todos: conexão, alguém sem avisos, assinatura ----------
    @ViewBuilder var avisosGerais: some View {
        if sessao.semConexao {
            Cartao(variante: .alerta) {
                Rotulo("Sem conexão")
                Corpo("Não consegui falar com o servidor. A proteção do iPhone continua funcionando; só os dados da tela não atualizaram.", 13, forte: true)
                Botao("Tentar de novo", .suave) { Task { await sessao.atualizar(); await protecao.carregar() } }
            }
        }
        ForEach(Array(sessao.familia.a("semAvisos").enumerated()), id: \.offset) { _, m in
            if m.s("nome") != sessao.nome {
                Cartao(variante: .aviso) {
                    Rotulo("Atenção")
                    Titulo("\(m.s("nome")) não está recebendo os avisos", 20)
                    Corpo("O Aliança saiu do celular de \(m.s("nome")). Sem o app instalado e com a conta aberta, os avisos de proteção não chegam. Peça para reinstalar.", 13, forte: true)
                }
            }
        }
        let motivo = sessao.bloqueio.s("motivo")
        let ativo = sessao.bloqueio["bloqueioAtivo"] as? Bool ?? true
        if !ativo {
            Cartao(variante: .aviso) {
                Rotulo("Proteção pausada")
                Titulo(sessao.ehGuardiao ? "Assinatura pausada" : motivo == "cancelada" ? "Sua assinatura terminou" : motivo == "sem_cartao" ? "Ative seu teste grátis" : "Regularize o pagamento", 20)
                Corpo(sessao.ehGuardiao ? "O bloqueio da casa e os avisos estão desligados até \(sessao.nomeConjuge) regularizar a assinatura."
                      : motivo == "cancelada" ? "A assinatura foi encerrada, então o bloqueio e os avisos ao seu cônjuge estão desligados. Assine de novo e tudo volta em poucos minutos."
                      : motivo == "pagamento" ? "O pagamento não foi confirmado, então o bloqueio e os avisos ao seu cônjuge estão desligados. Assim que passar, tudo volta em poucos minutos."
                      : "Sem a assinatura ativa, o bloqueio e os avisos ao seu cônjuge ficam desligados. São 7 dias grátis; a 1ª cobrança só acontece no 8º dia, pela sua conta Apple.", 13, forte: true)
                if !sessao.ehGuardiao {
                    NavigationLink { AssinaturaTela() } label: { RotuloBotao(motivo == "pagamento" ? "Regularizar pagamento" : motivo == "cancelada" ? "Assinar de novo" : "Ativar 7 dias grátis", .destaque) }
                }
            }
        } else if motivo == "pagamento" && !sessao.ehGuardiao {
            Cartao(variante: .aviso) {
                Rotulo("Pagamento pendente")
                Corpo("Não conseguimos cobrar a assinatura. Regularize\(sessao.bloqueio.s("pausaEm").isEmpty ? "" : " até \(dataCurta(sessao.bloqueio.s("pausaEm")))"), senão a proteção e os avisos ao seu cônjuge são pausados.", 13, forte: true)
                NavigationLink { AssinaturaTela() } label: { RotuloBotao("Regularizar pagamento", .destaque) }
            }
        }
    }

    // ---------- proteção deste iPhone (titular e guardião) ----------
    @ViewBuilder var blocoProtecao: some View {
        switch protecao.estado {
        case .naoInstalada, .erro:
            Chamada(rotulo: "Atenção", titulo: "Proteção desativada",
                    texto: "Ligue agora: leva um toque. O conteúdo impróprio passa a ser bloqueado no Wi-Fi e no 4G/5G deste iPhone\(sessao.conjuge != nil && sessao.bloqueioAtivo ? ", e \(sessao.nomeConjuge) é avisad\(sessao.conjugeEla ? "a" : "o") se a proteção cair" : "").",
                    botao: ativando ? "Ativando…" : "Ativar proteção") { aviso = true }
            if case .erro(let m) = protecao.estado { MensagemErro(texto: m) }
        case .desligada:
            Chamada(rotulo: "Atenção", titulo: "Proteção desligada",
                    texto: "Religue agora: leva um toque. O conteúdo impróprio volta a ser bloqueado no Wi-Fi e no 4G/5G deste iPhone.",
                    botao: ativando ? "Ligando…" : "Religar proteção") {
                Task { ativando = true; await protecao.religar(); Religar.deveEstarLigada = true; await sessao.sinal(protegido: protecao.ligada); ativando = false }
            }
        case .ligada:
            // Com a assinatura pausada, o aviso lá em cima já explica: não dizer "Protegido" aqui.
            if sessao.bloqueioAtivo {
                Cartao(variante: .hero) {
                    Rotulo("Sua proteção")
                    Titulo("Protegid\(sessao.genero == "ela" ? "a" : "o") e caminhando", 23)
                    Corpo(sessao.conjuge != nil ? "\(sessao.nomeConjuge) é avisad\(sessao.conjugeEla ? "a" : "o") se a proteção cair." : "O conteúdo impróprio está bloqueado neste iPhone, no Wi-Fi e no 4G/5G.")
                }
            }
            if pedirPin { cartaoPin } else if pedidoEm != nil && !sessao.familia.b("temPin") { cartaoEspera } else {
                Button {
                    if sessao.familia.b("temPin") { pedirPin = true }
                    else { let d = Date(); Espera.pedidoEm = d; pedidoEm = d }
                } label: {
                    Text("Quero desligar a proteção").font(Fonte.semibold(13)).foregroundColor(p.muted).frame(maxWidth: .infinity)
                }
            }
        case .carregando:
            ProgressView().frame(maxWidth: .infinity).padding()
        }
    }

    // ---------- titular (quem é protegido) ----------
    @ViewBuilder var blocoTitular: some View {
        blocoProtecao
        if sessao.familia.b("temGuardiao") && !sessao.familia.b("temPinConjuge") {
            Cartao(variante: .aviso) {
                Rotulo("Falta um passo")
                Titulo("Crie o PIN de \(sessao.nomeConjuge)", 20)
                Corpo("Cada um guarda o PIN que libera o outro. Crie o de \(sessao.nomeConjuge) no Perfil.", 13, forte: true)
                NavigationLink { Perfil() } label: { RotuloBotao("Criar o PIN", .destaque) }
            }
        }
        if sessao.conjuge == nil && !sessao.ehGuardiao {
            Cartao {
                Rotulo("Seu cônjuge")
                Corpo("Convide seu cônjuge para caminhar com você. \(sessao.genero == "ela" ? "Ele" : "Ela") recebe os avisos e guarda o PIN que protege seu celular.")
                NavigationLink { ConvidarConjuge() } label: { RotuloBotao("Convidar meu cônjuge", .suave) }
            }
        }
    }

    var cartaoPin: some View {
        Cartao(variante: .aviso) {
            Rotulo("Essa ação precisa do seu cônjuge")
            Titulo("Peça o PIN de \(sessao.nomeConjuge)", 20)
            Corpo("Só \(sessao.nomeConjuge) pode liberar. É assim que vocês se protegem: ninguém desliga sozinho, num momento de fraqueza.", 13)
            Campo(rotulo: "PIN de \(sessao.nomeConjuge)", dica: "4 dígitos", valor: $pin, senha: true, teclado: .numberPad)
            MensagemErro(texto: erroPin)
            Botao("Confirmar e desligar", .perigo, ativo: pin.count == 4) {
                Task {
                    do {
                        let r = try await Api.post("/household/verificar-pin", ["pin": pin], sessao.token)
                        guard r.b("ok") else { erroPin = r.s("erro").isEmpty ? "PIN incorreto." : r.s("erro"); return }
                        await desligar()
                        pedirPin = false; pin = ""
                    } catch { erroPin = error.localizedDescription }
                }
            }
            Botao("Deixar como está", .fantasma) { pedirPin = false; pin = ""; erroPin = nil }
        }
    }

    // Sem PIN do cônjuge: o pedido de desligar espera o tempo escolhido no Perfil.
    var cartaoEspera: some View {
        let falta = Espera.falta(agora) ?? 0
        let t = Int(falta.rounded(.up))
        let texto = t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, (t % 3600) / 60, t % 60) : String(format: "%02d:%02d", t / 60, t % 60)
        return Cartao(variante: .aviso) {
            Rotulo("Pedido para desligar")
            Titulo(falta > 0 ? texto : "Pode desligar", 30, cor: p.gold)
            Corpo("Você escolheu esperar \(Espera.minutos() >= 60 ? "\(Espera.minutos() / 60) h" : "\(Espera.minutos()) minutos") antes de desligar. Esse impulso costuma passar. Enquanto isso, que tal o \"Preciso de ajuda agora\"?", 13, forte: true)
            Botao("Desligar agora", .perigo, ativo: falta == 0) {
                Task { await desligar() }
            }
            NavigationLink { Momento() } label: { RotuloBotao("Preciso de ajuda agora", .suave) }
            Botao("Quero continuar protegid\(sessao.genero == "ela" ? "a" : "o")", .fantasma) { Espera.pedidoEm = nil; pedidoEm = nil }
        }
        .onReceive(relogio) { agora = $0 }
    }

    private func desligar() async {
        Espera.pedidoEm = nil; pedidoEm = nil
        Religar.deveEstarLigada = false
        await protecao.remover(); await sessao.sinal(protegido: false)
    }

    private func ativar() async {
        ativando = true; defer { ativando = false }
        guard let id = await sessao.sinal(protegido: false) ?? sessao.dnsId else {
            protecao.estado = .erro("Não consegui falar com o servidor. Confira a internet e tente de novo."); return
        }
        await protecao.instalar(dnsId: id)
        Religar.deveEstarLigada = true
        await sessao.sinal(protegido: protecao.ligada)
    }


    // ---------- guardião (cônjuge que guarda o PIN) ----------
    @ViewBuilder var blocoGuardiao: some View {
        Cartao(variante: .hero) {
            Rotulo("Resumo")
            Titulo("Vocês caminham juntos", 22)
            Corpo("Você e \(sessao.nomeConjuge) cuidam um do outro. Você recebe os avisos, nunca os sites.")
        }
        if !sessao.familia.b("temPinConjuge") {
            Cartao(variante: .aviso) {
                Rotulo("Falta um passo")
                Titulo("Crie o PIN de \(sessao.nomeConjuge)", 20)
                Corpo("Só com esse PIN \(sessao.nomeConjuge) consegue desligar a proteção ou sair da conta. Quem cria é você, e você guarda.", 13, forte: true)
                NavigationLink { Perfil() } label: { RotuloBotao("Criar o PIN", .destaque) }
            }
        }
        blocoProtecao
        let titularHomem = sessao.conjuge?.s("genero") != "ela"
        Cartao {
            Rotulo("Como apoiar")
            Corpo("Primeiro escute, não interrogue. A luta é \(titularHomem ? "dele" : "dela") contra o hábito, não contra você. Combinem um próximo passo juntos, nunca um castigo.", forte: true)
            Divisor()
            Rotulo("Para fortalecer o casamento")
            Corpo(titularHomem
                  ? "• O Casamento Blindado — Renato e Cristiane Cardoso\n• Cada Homem Tem Sua Batalha — Stephen Arterburn\n• À Prova de Fogo (filme)\n• Aconselhamento de casais na sua igreja"
                  : "• O Casamento Blindado — Renato e Cristiane Cardoso\n• Cada Mulher Tem Sua Batalha — Shannon Ethridge\n• À Prova de Fogo (filme)\n• Aconselhamento de casais na sua igreja", forte: true)
        }
    }

    @ViewBuilder var historico: some View {
        let h = sessao.jornada.a("historico").prefix(8)
        HStack(spacing: 8) {
            Numero(valor: sessao.jornada.i("diasFirmes"), rotulo: "dias firme")
            Numero(valor: sessao.jornada.i("tentativasSemana"), rotulo: "tentativas/sem")
            Numero(valor: sessao.jornada.i("remocoes"), rotulo: "remoções")
        }
        if !h.isEmpty {
            Cartao {
                Rotulo("Histórico")
                ForEach(Array(h.enumerated()), id: \.offset) { i, e in
                    if i > 0 { Divisor() }
                    HStack(alignment: .top, spacing: 10) {
                        Text(dataCurta(e.s("ts"))).font(Fonte.regular(12)).foregroundColor(p.muted).frame(width: 66, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.s("titulo")).font(Fonte.semibold(12)).foregroundColor(e.s("tipo") == "tentativa" ? p.gold : e.s("tipo").contains("off") || e.s("tipo") == "remocao" ? p.bad : p.accent)
                            Text(corpoEvento(e.s("corpo"))).font(Fonte.regular(14)).foregroundColor(p.ink)
                        }
                    }
                }
            }
        }
    }
}

struct Numero: View {
    @Environment(\.paleta) var p
    let valor: Int; let rotulo: String
    var body: some View {
        VStack(alignment: .leading) {
            Text("\(valor)").font(Fonte.medium(22)).foregroundColor(p.ink)
            Text(rotulo).font(Fonte.regular(11)).foregroundColor(p.muted)
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(p.card).clipShape(RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).stroke(p.line))
    }
}


// Aviso antes de gravar a configuração de DNS (o que passa por ela, o que registramos e com quem compartilhamos).
struct AvisoDNS: View {
    @Environment(\.paleta) var p
    @Environment(\.dismiss) var fechar
    let concordar: () -> Void
    var body: some View {
        Pagina {
            Titulo("Antes de ligar a proteção", 22).padding(.top, 8)
            Corpo("Para bloquear conteúdo impróprio, o Aliança liga uma VPN local neste iPhone. Ela não leva sua navegação para servidor nenhum: só troca o DNS pelo DNS criptografado do Aliança.", 15, forte: true)
            Corpo("• O que passa pelo filtro: só as consultas de endereço (DNS) de sites e apps, enviadas criptografadas. O conteúdo das páginas não passa por nós.", 14, forte: true)
            Corpo("• O que registramos: se a proteção está ligada e, quando um endereço é bloqueado, só o horário e a categoria \"conteúdo impróprio\". Nunca o site, o link ou o histórico.", 14, forte: true)
            Corpo("• Com quem compartilhamos: o cônjuge que você convidar recebe um aviso se a proteção for desligada ou removida e quando houver uma tentativa bloqueada, sem nenhum site. Não vendemos dados nem usamos para anúncios.", 14, forte: true)
            Corpo("Você pode rever isso na Política de privacidade e excluir sua conta quando quiser, em Perfil.", 13)
            Corpo("Em seguida, o iPhone pergunta uma única vez se permite adicionar as configurações de VPN. Toque em Permitir (pode pedir o código do iPhone). Depois disso o app liga sozinho.", 13, forte: true)
            Botao("Concordo e quero ligar") { concordar() }
            Botao("Agora não", .fantasma) { fechar() }
        }
        .presentationDetents([.large])
    }
}

struct Momento: View {
    @EnvironmentObject var sessao: Sessao
    var body: some View {
        Pagina {
            Cartao(variante: .hero) {
                Rotulo("Respire")
                Titulo("Você não está sozinh\(sessao.genero == "ela" ? "a" : "o") nesta luta", 23)
                Corpo("Esse impulso passa. Dê um passo de cada vez e, se puder, chame quem caminha com você.")
            }
            Cartao {
                Rotulo("Dê o próximo passo")
                Corpo("Em vez da tela, procure conexão. Convide seu cônjuge para um tempo a sós: reencontro, não escape.", forte: true)
                NavigationLink { ConviteTela() } label: { RotuloBotao("Chamar meu cônjuge", .destaque) }
            }
            Versiculo(texto: "Fiel é Deus, que não vos deixará tentar acima do que podeis; antes, com a tentação dará também o escape.", ref: "1 Coríntios 10:13")
        }
        .navigationTitle("Momento difícil").navigationBarTitleDisplayMode(.inline)
    }
}

struct Jornada: View {
    @EnvironmentObject var sessao: Sessao
    @State private var confirmar = false
    var body: some View {
        Pagina {
            Caminhada(dias: sessao.jornada.i("diasFirmes"))
            if confirmar {
                Cartao(variante: .aviso) {
                    Rotulo("Recomeçar do zero?")
                    Corpo("Sua caminhada volta a contar do zero. Sem culpa.", forte: true)
                    Botao("Recomeçar", .perigo) {
                        Task { _ = try? await Api.post("/journey/recaida", [:], sessao.token); await sessao.atualizar(); confirmar = false }
                    }
                    Botao("Agora não", .fantasma) { confirmar = false }
                }
            } else {
                Cartao {
                    Rotulo("Recomeçar")
                    Corpo("Teve uma recaída? Sem culpa: registre e recomece. Um dia de cada vez.", 13, forte: true)
                    Botao("Registrar uma recaída", .fantasma) { confirmar = true }
                }
            }
        }
        .navigationTitle("Dias firmes").navigationBarTitleDisplayMode(.inline)
    }
}

struct Blindagem: View {
    @EnvironmentObject var sessao: Sessao
    var body: some View {
        let q = sessao.ehFilho ? "o pai ou a mãe" : "o cônjuge"
        Pagina {
            Cartao(variante: .hero) {
                Rotulo("Opcional")
                Titulo("Trava extra com o Tempo de Uso", 22)
                Corpo("Você não precisa fazer nada disto: a proteção do Aliança já fica sempre ativa sozinha e religa ao reiniciar o iPhone. Se quiserem ir além, o Tempo de Uso da Apple, com o código na mão \(sessao.ehFilho ? "dos seus pais" : "do seu cônjuge"), impede apagar o app.")
            }
            Cartao {
                Rotulo("Parte 1 · Código do Tempo de Uso (\(q) faz)")
                Corpo("1. Ajustes → Tempo de Uso.\n2. Toque em \"Usar código do Tempo de Uso\" e crie um código de 4 dígitos. Quem digita é \(q). Quem usa o iPhone não deve saber o código.\n3. Conteúdo e Privacidade → ligue Restrições de Conteúdo e Privacidade.\n4. Restrições de Conteúdo → Conteúdo Web → \"Limitar sites adultos\".", forte: true)
            }
            Cartao {
                Rotulo("Parte 2 · Travar mudanças")
                Corpo("Ainda em Conteúdo e Privacidade, em \"Permitir alterações\", marque \"Não permitir\" em:\n• Alterações de conta\n• VPN e DNS (quando aparecer)\n• Alterações de código", forte: true)
            }
            Cartao {
                Rotulo("Com honestidade")
                Corpo("Essa é a proteção máxima para um iPhone comum. Se a proteção do Aliança for desligada, \(sessao.ehFilho ? "seus pais recebem" : "seu cônjuge recebe") um aviso.")
            }
        }
        .navigationTitle("Trava extra").navigationBarTitleDisplayMode(.inline)
    }
}

struct InicioFilho: View {
    @EnvironmentObject var sessao: Sessao
    @EnvironmentObject var protecao: Protecao
    @State private var aviso = false
    @State private var pedindoPin = false
    @State private var pinPais = ""
    @State private var erroPin: String?
    var body: some View {
        Pagina {
            HStack { Marca(); Spacer(); Corpo(sessao.primeiroNome.isEmpty ? "Olá!" : "Olá, \(sessao.primeiroNome)", 13) }
            Cartao(variante: protecao.ligada ? .hero : .alerta) {
                Rotulo("Este celular")
                Titulo(protecao.ligada ? "Protegido pela sua família" : "Proteção desligada", 23)
                Corpo(protecao.ligada ? "Sites e conteúdos impróprios ficam bloqueados neste celular, no Wi-Fi e nos dados móveis. Ninguém vê o que você acessa: seus pais só sabem se a proteção está ligada." : "Toque para ligar a proteção deste celular.")
                if protecao.estado == .desligada { Botao("Religar proteção", .destaque) { Task { await protecao.religar(); Religar.deveEstarLigada = true; await sessao.sinal(protegido: protecao.ligada) } } }
                else if !protecao.ligada { Botao("Ativar proteção", .destaque) { aviso = true } }
                else if sessao.familia.b("temPinFilhos") || sessao.familia.b("temPin") {
                    if !pedindoPin { Botao("Desligar (pede o PIN dos pais)", .fantasma) { pedindoPin = true } }
                } else { Corpo("Para desligar, fale com seu pai ou sua mãe.", 13) }
            }
            if pedindoPin {
                Cartao(variante: .aviso) {
                    Rotulo("PIN dos pais")
                    Campo(rotulo: "PIN dos pais", dica: "4 dígitos", valor: $pinPais, senha: true, teclado: .numberPad)
                    MensagemErro(texto: erroPin)
                    Botao("Confirmar e desligar", .perigo, ativo: pinPais.count == 4) {
                        Task {
                            do {
                                let r = try await Api.post("/household/verificar-pin", ["pin": pinPais], sessao.token)
                                guard r.b("ok") else { erroPin = r.s("erro").isEmpty ? "PIN incorreto." : r.s("erro"); return }
                                Religar.deveEstarLigada = false
                                await protecao.remover(); await sessao.sinal(protegido: false)
                                pedindoPin = false; pinPais = ""
                            } catch { erroPin = error.localizedDescription }
                        }
                    }
                    Botao("Deixar como está", .fantasma) { pedindoPin = false; pinPais = ""; erroPin = nil }
                }
            }
            Cartao {
                Rotulo("Precisa conversar?")
                Corpo("Se algo te incomodou ou você viu algo que não queria, conte para alguém de confiança. Você não está sozinho.", 13)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $aviso) {
            AvisoDNS {
                aviso = false
                Task { if let id = await sessao.sinal(protegido: false) { await protecao.instalar(dnsId: id); Religar.deveEstarLigada = true; await sessao.sinal(protegido: protecao.ligada) } }
            }
        }
    }
}
