import SwiftUI
import SafariServices
import StoreKit
import UserNotifications

// ---------- Notificações ----------
struct Notificacoes: View {
    @EnvironmentObject var sessao: Sessao
    @Environment(\.paleta) var p
    @State private var lista: [JSON] = []
    @State private var carregou = false
    var body: some View {
        Pagina {
            if carregou && lista.isEmpty {
                Cartao(variante: .hero) { Rotulo("Tudo em paz"); Corpo("Nenhuma notificação por aqui agora.", forte: true) }
            }
            ForEach(Array(lista.enumerated()), id: \.offset) { _, m in
                Cartao {
                    HStack {
                        Text(m.s("titulo")).font(Fonte.semibold(15)).foregroundColor(p.ink)
                        Spacer()
                        if !m.b("lida") { Selo(texto: "Novo", tipo: .espera) }
                    }
                    Corpo(corpoEvento(m.s("corpo")), forte: true)
                    Text(dataCurta(m.s("ts"))).font(Fonte.regular(12)).foregroundColor(p.muted)
                    if m.b("responderConvite") {
                        NavigationLink { ConviteTela() } label: { RotuloBotao("Responder", .destaque) }
                    }
                }
            }
        }
        .navigationTitle("Notificações").navigationBarTitleDisplayMode(.inline)
        .task { await carregar(marcar: true) }
        .refreshable { await carregar(marcar: false) }
    }
    // Abriu a lista = viu as notificações: marca como lidas e zera o sino (o "Novo" continua nesta visita).
    func carregar(marcar: Bool) async {
        if let r = try? await Api.get("/messages", sessao.token) {
            lista = r.a("mensagens")
            if marcar {
                for m in lista where !m.b("lida") && !m.b("responderConvite") {
                    _ = try? await Api.post("/messages/\(m.s("id"))/lida", [:], sessao.token)
                }
                sessao.naoLidas = lista.filter { !$0.b("lida") && $0.b("responderConvite") }.count
            } else { sessao.naoLidas = r.i("naoLidas") }
        }
        carregou = true
    }
}

// ---------- Convite (um tempo de vocês dois) ----------
struct ConviteTela: View {
    @EnvironmentObject var sessao: Sessao
    @State private var estado: JSON = [:]
    @State private var quando = ""
    @State private var erro: String?
    @State private var enviado = false
    var body: some View {
        Pagina {
            Cartao(variante: .hero) {
                Rotulo("Um tempo de vocês dois")
                Titulo("Reencontro, não escape", 22)
                Corpo("Às vezes o que a gente procura ali é conexão. Um tempo a sós, só de vocês.")
            }
            if estado.b("possoResponder") {
                Cartao {
                    Rotulo("Seu cônjuge te chamou")
                    Corpo("Se quiser e puder, diga quando. Se não for a hora, tudo bem.", forte: true)
                    Campo(rotulo: "Quando?", dica: "ex: agora, hoje à noite", valor: $quando)
                    Botao("Aceitar", .destaque) { Task { await responder(true) } }
                    Botao("Agora não", .fantasma) { Task { await responder(false) } }
                }
            } else if enviado {
                Cartao(variante: .hero) {
                    Rotulo("Chamado enviado")
                    Titulo("✓ Enviado", 26)
                    Corpo("Seu cônjuge recebe o aviso assim que o celular estiver conectado à internet.", forte: true)
                    if !estado.s("podeChamarEm").isEmpty { Corpo("Se não houver resposta, você pode chamar de novo às \(dataCurta(estado.s("podeChamarEm")).suffix(5)).", 13) }
                }
            } else {
                Cartao {
                    Rotulo("Chamar meu cônjuge")
                    let c = estado.o("convite")
                    if !c.isEmpty && c.s("estado") != "pendente" {
                        Corpo("Última resposta: \(c.s("estado") == "aceito" ? "topou" : "agora não")\(c.s("quando").isEmpty ? "" : " (\(c.s("quando")))").", 13, forte: true)
                    }
                    Botao("Chamar agora", .destaque) {
                        Task {
                            do { estado = try await Api.post("/convite", [:], sessao.token); enviado = true }
                            catch { erro = error.localizedDescription }
                        }
                    }
                }
            }
            MensagemErro(texto: erro)
        }
        .navigationTitle("Convite").navigationBarTitleDisplayMode(.inline)
        .task { if let r = try? await Api.get("/convite", sessao.token) { estado = r } }
    }
    func responder(_ aceita: Bool) async {
        do { _ = try await Api.post("/convite/responder", ["aceita": aceita, "quando": quando], sessao.token); estado = try await Api.get("/convite", sessao.token) }
        catch { erro = error.localizedDescription }
    }
}

// ---------- Convidar o cônjuge (gera o código) ----------
struct ConvidarConjuge: View {
    @EnvironmentObject var sessao: Sessao
    @Environment(\.paleta) var p
    @State private var nome = ""
    @State private var codigo = ""
    @State private var erro: String?
    var body: some View {
        Pagina {
            Cartao(variante: .hero) {
                Rotulo("Seu cônjuge")
                Titulo("Quem vai caminhar com você?", 22)
                Corpo("Seu cônjuge recebe os avisos e guarda o PIN que protege seu celular. Vocês cuidam um do outro.")
            }
            if codigo.isEmpty {
                Cartao {
                    Campo(rotulo: "Nome do cônjuge", dica: "Nome", valor: $nome)
                    Botao("Gerar código de convite", .destaque, ativo: !nome.trimmingCharacters(in: .whitespaces).isEmpty) {
                        Task {
                            do { codigo = try await Api.post("/household/guardiao", ["nome": nome.trimmingCharacters(in: .whitespaces)], sessao.token).s("codigoPareamento") }
                            catch { erro = error.localizedDescription }
                        }
                    }
                }
            } else {
                Cartao {
                    Rotulo("Código para seu cônjuge")
                    Titulo(codigo.count == 6 ? "\(codigo.prefix(3)) \(codigo.suffix(3))" : codigo, 32, cor: p.accent)
                    Corpo(sessao.genero == "ela" ? "Ele entra no app dele com esse código. Vocês ficam conectados." : "Ela entra no app dela com esse código. Vocês ficam conectados.", 13)
                    ShareLink(item: textoConvite(codigo)) { RotuloBotao("Compartilhar código", .suave) }
                }
            }
            MensagemErro(texto: erro)
        }
        .navigationTitle("Convidar cônjuge").navigationBarTitleDisplayMode(.inline)
        .task { if let c = sessao.familia["codigoPareamento"] as? String { codigo = c } }
    }
}

// ---------- Assinatura (App Store) ----------
struct AssinaturaTela: View {
    @EnvironmentObject var sessao: Sessao
    @StateObject private var loja = Loja()
    @Environment(\.paleta) var p
    var obrigatoria = false
    var body: some View {
        Pagina {
            if sessao.emDia {
                Cartao(variante: .hero) {
                    Rotulo(sessao.situacao == "trial" ? "Teste grátis ativo" : "Assinatura ativa")
                    Titulo(sessao.situacao == "trial" ? "Seu teste grátis está valendo" : "Sua assinatura está em dia", 24)
                    let a = sessao.assinatura.o("assinatura")
                    if !a.s("vigenteAte").isEmpty {
                        let ate = a.s("vigenteAte")
                        Corpo("\(dataPassou(ate) ? "Terminou em" : a["renova"] as? Bool == false ? "Vale até" : sessao.situacao == "trial" ? "Primeira cobrança em" : "Renova em") \(dataCurta(ate).prefix(5))", forte: true)
                    }
                    Corpo("Para mudar ou cancelar, use a assinatura da sua conta Apple. A proteção segue até o fim do período pago, e seu cônjuge é avisado se a renovação for cancelada.", 13)
                }
                Botao("Gerenciar assinatura", .suave) { Task { await gerenciar() } }
            } else {
                Cartao(variante: .hero) {
                    Rotulo(loja.temTeste ? "7 dias grátis" : "Assinatura mensal")
                    Titulo(loja.temTeste ? "Depois, \(loja.preco) / mês" : "\(loja.preco) / mês", 26, cor: p.accent)
                    Corpo("Proteção para a casa toda, no Wi-Fi e no 4G/5G, com avisos ao cônjuge. " + (loja.temTeste ? "Use 7 dias sem pagar nada; a 1ª cobrança só acontece no 8º dia. Cancele antes e não paga nada." : "Cancele quando quiser."), forte: true)
                }
                if loja.temTeste {
                    Cartao {
                        Rotulo("Como funciona o teste")
                        Corpo("Hoje: a proteção liga na hora, sem cobrança.", 14, forte: true)
                        Corpo("Dia 5: avisamos você que o teste está acabando.", 14, forte: true)
                        Corpo("Dia 8: 1ª cobrança de \(loja.preco). Cancele antes e não paga nada.", 14, forte: true)
                    }
                }
                Cartao {
                    Rotulo("O que vocês recebem")
                    Corpo("✓ Bloqueio de conteúdo impróprio no celular inteiro, até na navegação privada", 14, forte: true)
                    Corpo("✓ Aviso ao cônjuge se alguém desligar a proteção", 14, forte: true)
                    Corpo("✓ Seu cônjuge não vê seu histórico, só os avisos importantes", 14, forte: true)
                }
                Cartao {
                    Rotulo("Como funciona a cobrança")
                    Corpo("A cobrança é feita pela sua conta Apple. A assinatura renova sozinha todo mês pelo mesmo valor, a menos que seja cancelada pelo menos 24 horas antes do fim do período, em Ajustes → [seu nome] → Assinaturas.", 13, forte: true)
                    HStack(spacing: 14) {
                        Link("Termos de uso", destination: URL(string: "https://xn--aliana-0ua.app/termos")!)
                        Link("Privacidade", destination: URL(string: "https://xn--aliana-0ua.app/privacidade")!)
                    }.font(Fonte.semibold(13))
                }
                MensagemErro(texto: loja.erro)
                Botao(loja.temTeste ? "Começar 7 dias grátis" : "Assinar por \(loja.preco)/mês", .premium, carregando: loja.comprando) {
                    Task { if await loja.comprar(token: sessao.token) { await sessao.atualizar(); sessao.paywall = false } }
                }
                Botao("Restaurar compras", .fantasma) { Task { await loja.restaurar(); await sessao.atualizar(); if sessao.emDia { sessao.paywall = false } } }
            }
            if obrigatoria && !sessao.emDia {
                Botao("Decidir depois", .fantasma) {
                    Api.funil("pagamento_decidir_depois", token: sessao.token)
                    Lembrete.agendarTeste(temTeste: loja.temTeste)
                    sessao.paywall = false
                }
                Button { Api.funil("pagamento_saiu_da_conta", token: sessao.token); sessao.sair() } label: {
                    Text("Sair da conta").font(Fonte.regular(13)).foregroundColor(p.muted).frame(maxWidth: .infinity)
                }
            }
        }
        .navigationTitle("Assinatura").navigationBarTitleDisplayMode(.inline)
        .onAppear { Api.funil("pagamento_viu", token: sessao.token) }
        .task { await loja.carregar(); if obrigatoria && sessao.emDia { sessao.paywall = false } }
    }

    func gerenciar() async {
        if let cena = UIApplication.shared.connectedScenes.first as? UIWindowScene {
            try? await AppStore.showManageSubscriptions(in: cena)
        }
    }
}

extension URL: Identifiable { public var id: String { absoluteString } }

struct Safari: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController { SFSafariViewController(url: url) }
    func updateUIViewController(_ c: SFSafariViewController, context: Context) {}
}

// "Decidir depois": lembrete local no dia seguinte (igual ao Android).
enum Lembrete {
    static func agendarTeste(temTeste: Bool) {
        let c = UNMutableNotificationContent()
        c.title = temTeste ? "Seus 7 dias grátis estão esperando" : "Sua proteção está esperando"
        c.body = temTeste ? "Ative o teste grátis do Aliança e ligue a proteção. Leva um minuto." : "Assine o Aliança e ligue a proteção. Leva um minuto."
        c.sound = .default
        let gatilho = UNTimeIntervalNotificationTrigger(timeInterval: 24 * 3600, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "lembrete-teste", content: c, trigger: gatilho))
    }
}
