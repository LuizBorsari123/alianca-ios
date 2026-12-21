import SwiftUI
import PhotosUI

struct Perfil: View {
    @EnvironmentObject var sessao: Sessao
    @EnvironmentObject var protecao: Protecao
    @Environment(\.paleta) var p
    @Environment(\.openURL) var abrir
    @State private var aparelhos: [JSON] = []
    @State private var codigoEmail = ""
    @State private var novoPin = ""
    @State private var pinSair = ""
    @State private var segredoExcluir = ""
    @State private var nomeFilho = ""
    @State private var idadeFilho = ""
    @State private var codigoFilho: String?
    @State private var msg: [String: String] = [:]
    @State private var excluir = false
    @State private var motivoSaida = ""
    @State private var detalheSaida = ""
    @State private var removendo: String?
    @State private var pinRemover = ""
    @State private var pinFilhosNovo = ""
    @State private var esperaSel = Espera.minutos()
    @State private var esperaPendente = Espera.pendente
    @State private var codigoPC: JSON = [:]
    @AppStorage("aparencia") private var aparencia = "Automático"
    @State private var fotoItem: PhotosPickerItem?
    @State private var fotoVersao = 0
    @State private var agora = Date()
    private let relogio = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Pagina {
            Cartao {
                HStack(spacing: 14) {
                    Group {
                        if let foto = FotoPerfil.imagem { Image(uiImage: foto).resizable().scaledToFill() }
                        else { Text(String(sessao.nome.prefix(1)).uppercased()).font(Fonte.medium(24)).foregroundColor(p.accent) }
                    }
                    .frame(width: 60, height: 60).background(p.accentSoft).clipShape(Circle())
                    VStack(alignment: .leading) {
                        Text(sessao.nome).font(Fonte.medium(18)).foregroundColor(p.ink)
                        Text(sessao.usuario.s("email")).font(Fonte.regular(13)).foregroundColor(p.muted)
                    }
                }
                PhotosPicker(selection: $fotoItem, matching: .images) { RotuloBotao("Trocar foto de perfil", .fantasma) }
                    .onChange(of: fotoItem) { item in
                        Task { if let d = try? await item?.loadTransferable(type: Data.self) { FotoPerfil.salvar(d); fotoVersao += 1 } }
                    }
                    .id(fotoVersao)
            }

            Cartao {
                Rotulo("Aparência")
                Segmentos(opcoes: ["Automático", "Claro", "Escuro"], selecao: $aparencia)
            }

            if !aparelhos.isEmpty {
                Rotulo("Aparelhos da família")
                Cartao {
                    ForEach(Array(aparelhos.enumerated()), id: \.offset) { i, a in
                        if i > 0 { Divisor() }
                        HStack {
                            VStack(alignment: .leading) {
                                Text(a.s("nome")).font(Fonte.semibold(15)).foregroundColor(p.ink)
                                Text(a.s("rotulo").isEmpty ? a.s("plataforma") : a.s("rotulo")).font(Fonte.regular(12)).foregroundColor(p.muted)
                            }
                            Spacer()
                            let st = a.s("status")
                            // Assinatura pausada: o app está ligado, mas o bloqueio não está valendo.
                            let pausado = st == "protegido" && !sessao.bloqueioAtivo
                            Selo(texto: pausado ? "Pausado" : st == "protegido" ? "Protegido" : st == "removido" ? "Desligado" : a.b("nuncaConectou") ? "Não instalado" : "Sem sinal",
                                 tipo: pausado ? .espera : st == "protegido" ? .ok : st == "removido" ? .alerta : .espera)
                        }
                        if removendo == a.s("id") {
                            let exigePin = a["exigePin"] as? Bool ?? true
                            let meu = a.s("donoId") == sessao.usuario.s("id")
                            if exigePin {
                                Corpo((meu ? "Digite o PIN de proteção (o que \(sessao.nomeConjuge) guarda)." : "Digite o PIN de proteção que você guarda para \(sessao.nomeConjuge).") + " Use para trocar de celular: o aparelho sai da proteção, a vaga fica livre e \(sessao.nomeConjuge) recebe um aviso.", 13, forte: true)
                                Campo(rotulo: "PIN", dica: "4 dígitos", valor: $pinRemover, senha: true, teclado: .numberPad)
                            } else {
                                Corpo("Este aparelho sai da proteção e a vaga fica livre. Use para trocar de celular. Quando seu cônjuge entrar na conta e criar o PIN, remover passa a exigir o PIN.", 13, forte: true)
                            }
                            Botao("Remover este aparelho", .perigo, ativo: !exigePin || pinRemover.count == 4) {
                                acao("remover") {
                                    _ = try await Api.post("/devices/\(a.s("id"))/remover", ["pin": pinRemover], sessao.token)
                                    removendo = nil; pinRemover = ""; await carregar()
                                }
                            }
                            Botao("Cancelar", .fantasma) { removendo = nil; pinRemover = "" }
                            MensagemErro(texto: msg["remover"])
                        } else if !sessao.ehFilho {
                            Button("Remover este aparelho") { removendo = a.s("id"); msg["remover"] = nil }
                                .font(Fonte.regular(13)).foregroundColor(p.muted)
                        }
                    }
                }
            }

            if !sessao.ehGuardiao {
                Cartao {
                    Rotulo("Assinatura")
                    NavigationLink { AssinaturaTela() } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text("Minha assinatura").font(Fonte.semibold(15)).foregroundColor(p.ink)
                                Text(sessao.emDia ? (sessao.situacao == "trial" ? "Teste grátis" : "Em dia") : sessao.bloqueio.s("motivo") == "cancelada" ? "Encerrada" : "Pendente").font(Fonte.regular(12)).foregroundColor(p.muted)
                            }
                            Spacer(); Image(systemName: "chevron.right").foregroundColor(p.muted)
                        }
                    }
                }
            }

            if !sessao.usuario.b("emailConfirmado") {
                Cartao(variante: .aviso) {
                    Rotulo("Confirme seu e-mail")
                    Corpo("Mandamos um código para o seu e-mail. Confirmar prova que é você mesmo e libera criar o PIN.", 13, forte: true)
                    Campo(rotulo: "Código do e-mail", dica: "000000", valor: $codigoEmail, teclado: .numberPad)
                    Botao("Confirmar", .destaque, ativo: codigoEmail.count >= 4) { acao("email") { _ = try await Api.post("/auth/email/confirmar", ["codigo": codigoEmail], sessao.token) } }
                    Botao("Reenviar o código", .fantasma) { acao("email") { _ = try await Api.post("/auth/email/reenviar", [:], sessao.token) } }
                    MensagemErro(texto: msg["email"])
                }
            }

            if sessao.conjuge != nil {
                if sessao.familia.b("temPin") {
                    Cartao {
                        Rotulo("Seu PIN de proteção")
                        Corpo("\(sessao.nomeConjuge) criou e guarda o PIN que libera a sua proteção. Sem ele, não dá para desligar a proteção nem sair da conta.", 13, forte: true)
                    }
                }
                if !sessao.familia.b("temPinConjuge") {
                    Cartao {
                        Rotulo("PIN de \(sessao.nomeConjuge)")
                        Corpo("Crie um PIN de 4 dígitos e guarde com você. Só com ele \(sessao.nomeConjuge) consegue desligar a proteção ou sair da conta.", 13, forte: true)
                        Campo(rotulo: "Novo PIN", dica: "4 dígitos", valor: $novoPin, senha: true, teclado: .numberPad)
                        Botao("Criar PIN", .destaque, ativo: novoPin.filter(\.isNumber).count == 4) {
                            acao("pin") { _ = try await Api.post("/household/pin", ["pin": novoPin, "para": "conjuge", "aparelhoId": Aparelho.id], sessao.token); novoPin = "" }
                        }
                        MensagemErro(texto: msg["pin"])
                    }
                }
            } else if !sessao.ehGuardiao {
                Cartao {
                    Rotulo("Seu cônjuge")
                    NavigationLink { ConvidarConjuge() } label: { RotuloBotao("Convidar meu cônjuge", .suave) }
                }
            }

            if !sessao.familia.b("temPin") && !sessao.ehFilho {
                Cartao {
                    Rotulo("Tempo para desligar")
                    Corpo("Enquanto não houver PIN do cônjuge, você escolhe quanto tempo esperar antes de conseguir desligar a proteção. Esse tempo ajuda o impulso a passar.", 13, forte: true)
                    Segmentos(opcoes: ["30 min", "1 hora", "2 horas"], selecao: Binding(
                        get: { esperaSel >= 120 ? "2 horas" : esperaSel >= 60 ? "1 hora" : "30 min" },
                        set: { v in
                            let m = v == "2 horas" ? 120 : v == "1 hora" ? 60 : 30
                            Espera.definir(m); esperaSel = Espera.minutos(); esperaPendente = Espera.pendente
                        }))
                    if let pend = esperaPendente {
                        Corpo("Vai mudar para \(pend.0 >= 60 ? "\(pend.0 / 60) h" : "\(pend.0) min") às \(pend.1.formatted(date: .omitted, time: .shortened)). Diminuir só vale depois do tempo atual.", 12)
                    }
                }
            }

            NavigationLink { Blindagem() } label: { linha("Trava extra (opcional)", "Tempo de Uso da Apple com o código do cônjuge") }.buttonStyle(.plain)

            if !sessao.ehFilho {
                Cartao {
                    Rotulo("Computador")
                    if codigoPC.isEmpty {
                        Corpo("Proteja também o computador (Windows). O bloqueio vale em todos os navegadores, e seu cônjuge é avisado se a proteção cair.", 13)
                        Botao("Proteger um computador", .suave) {
                            acao("pc") { codigoPC = try await Api.post("/devices/codigo-vinculo", [:], sessao.token) }
                        }
                    } else {
                        Corpo("1. No computador, abra aliança.app/windows, baixe e instale.\n2. Na página que abrir, digite este código:", 13, forte: true)
                        let c = codigoPC.s("codigo")
                        Titulo(c.count == 6 ? "\(c.prefix(3)) \(c.suffix(3))" : c, 34, cor: p.accent)
                        Corpo("O código vale por 15 minutos.", 12)
                        Botao("Gerar outro código", .fantasma) {
                            acao("pc") { codigoPC = try await Api.post("/devices/codigo-vinculo", [:], sessao.token) }
                        }
                    }
                    MensagemErro(texto: msg["pc"])
                }
            }

            if !sessao.ehFilho { filhos }

            // Sem "Cancelar assinatura" quando ela já está cancelada (só vale até o fim do período).
            if !sessao.ehGuardiao && sessao.emDia && sessao.assinatura.o("assinatura")["renova"] as? Bool != false
                && sessao.assinatura.o("assinatura").s("estado") != "cancelada" { cancelarAssinatura }

            Cartao {
                NavigationLink { Suporte() } label: { item("Suporte", "Fale com a gente por e-mail") }.buttonStyle(.plain)
                Divisor()
                Link(destination: URL(string: "https://xn--aliana-0ua.app/termos")!) { item("Termos de uso", nil) }
                Divisor()
                Link(destination: URL(string: "https://xn--aliana-0ua.app/privacidade")!) { item("Política de privacidade", nil) }
            }

            Cartao {
                Rotulo("Sair da conta")
                if sessao.conjuge != nil {
                    Corpo("Sair da conta exige o PIN que \(sessao.nomeConjuge) guarda. \(sessao.nomeConjuge) recebe um aviso quando você sai.", 13, forte: true)
                    Campo(rotulo: "PIN de \(sessao.nomeConjuge)", dica: "4 dígitos", valor: $pinSair, senha: true, teclado: .numberPad)
                }
                Botao("Sair da conta", .perigo, ativo: sessao.conjuge == nil || pinSair.count == 4) {
                    acao("sair") {
                        _ = try await Api.post("/auth/logout", ["pin": pinSair], sessao.token)
                        await protecao.remover(); sessao.sair()
                    }
                }
                MensagemErro(texto: msg["sair"])
            }

            Cartao {
                Rotulo("Excluir minha conta")
                let avisado = "\(sessao.nomeConjuge) é avisad\(sessao.conjugeEla ? "a" : "o")"
                Corpo((sessao.conjuge != nil && sessao.familia.b("temPin") ? "Para excluir, é preciso o PIN que \(sessao.nomeConjuge) criou e guarda. " : "Para excluir, confirme sua senha. ")
                      + (sessao.ehGuardiao ? "Ao confirmar: a assinatura da casa continua com \(sessao.nomeConjuge), \(avisado) na hora" : sessao.conjuge != nil ? "Ao confirmar: \(avisado) na hora" : "Ao confirmar: a casa é encerrada")
                      + " e, depois de 24 horas, seu cadastro, seus aparelhos e seus avisos são apagados. Até lá, dá para desistir aqui mesmo."
                      + (sessao.ehGuardiao ? "" : " Se você assina pela App Store, cancele também em Ajustes → [seu nome] → Assinaturas."), 13, forte: true)
                if !sessao.exclusaoEm.isEmpty {
                    Corpo("Exclusão pedida. \(sessao.conjuge != nil ? "\(sessao.nomeConjuge) já recebeu o aviso. " : "")A proteção continua ativa até \(dataCurta(sessao.exclusaoEm)); depois disso, a conta e os dados são apagados.", 13, forte: true)
                    Botao("Quero manter minha conta", .primario) {
                        acao("excluir") {
                            _ = try await Api.post("/conta/manter", [:], sessao.token)
                            sessao.exclusaoEm = ""
                            await sessao.atualizar()
                        }
                    }
                    MensagemErro(texto: msg["excluir"])
                } else if excluir {
                    let comPin = sessao.conjuge != nil && sessao.familia.b("temPin")
                    Text("Pode contar por quê? (opcional)").font(Fonte.semibold(13)).foregroundColor(p.muted)
                    Picker("Motivo", selection: $motivoSaida) {
                        Text("Escolha um motivo").tag("")
                        Text("Não consegui configurar").tag("nao_consegui_configurar")
                        Text("Achei caro").tag("caro")
                        Text("Meu cônjuge não quis participar").tag("conjuge_nao_quis")
                        Text("Não funcionou como eu esperava").tag("nao_funcionou")
                        Text("Só estava testando").tag("so_testando")
                        Text("Outro motivo").tag("outro")
                    }.pickerStyle(.menu).tint(p.ink)
                    if !motivoSaida.isEmpty { Campo(rotulo: "Quer contar mais? (opcional)", dica: "", valor: $detalheSaida) }
                    Campo(rotulo: comPin ? "PIN de \(sessao.nomeConjuge)" : "Sua senha", dica: comPin ? "4 dígitos" : "Para confirmar", valor: $segredoExcluir, senha: true, teclado: comPin ? .numberPad : .default)
                    if comPin {
                        // Apple 5.1.1(v): a pessoa sempre consegue excluir a própria conta, mesmo sem o PIN.
                        Link(destination: URL(string: "https://xn--aliana-0ua.app/excluir-conta")!) {
                            Text("Sem o PIN? Exclua com o seu e-mail e senha em aliança.app/excluir-conta").font(Fonte.semibold(13)).underline()
                        }
                    }
                    Botao("Excluir definitivamente", .perigo, ativo: !segredoExcluir.isEmpty) {
                        acao("excluir") {
                            let r = try await Api.post("/conta/excluir", [comPin ? "pin" : "senha": segredoExcluir], sessao.token)
                            if !motivoSaida.isEmpty { _ = try? await Api.post("/conta/motivo", ["tipo": "exclusao", "motivo": motivoSaida, "detalhe": String(detalheSaida.prefix(300)), "plataforma": "ios"], sessao.token) }
                            sessao.exclusaoEm = r.s("exclusaoEm"); excluir = false; segredoExcluir = ""
                        }
                    }
                    MensagemErro(texto: msg["excluir"])
                } else {
                    Botao("Excluir minha conta", .fantasma) { excluir = true }
                }
            }
            Text("Aliança para iPhone · v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")")
                .font(Fonte.regular(11)).foregroundColor(p.muted).frame(maxWidth: .infinity)
        }
        .navigationTitle("Perfil").navigationBarTitleDisplayMode(.inline)
        .onReceive(relogio) { agora = $0 }
        .task { await carregar() }
    }

    @ViewBuilder var filhos: some View {
        Cartao {
            Rotulo("Filhos")
            Corpo("Proteja também o celular dos seus filhos. Seu filho não vê nada de vocês, e vocês não veem os sites dele: só se a proteção está ligada.", 13, forte: true)
            ForEach(Array(sessao.familia.a("dependentes").enumerated()), id: \.offset) { _, d in
                HStack {
                    Text(d.s("nome")).font(Fonte.semibold(15)).foregroundColor(p.ink)
                    Spacer()
                    Button("Gerar código") {
                        acao("filho") { codigoFilho = try await Api.post("/household/dependente/\(d.s("id"))/codigo", [:], sessao.token).o("dependente").s("codigo") }
                    }.font(Fonte.semibold(13))
                }
            }
            if let codigoFilho, !codigoFilho.isEmpty {
                Corpo("No celular do filho: instale o Aliança, toque em \"Este é o celular de um filho\" e digite:", 12)
                Titulo(codigoFilho, 28, cor: p.accent)
            }
            if !sessao.familia.a("dependentes").isEmpty && !sessao.familia.b("temPinFilhos") {
                Divisor()
                Rotulo("PIN dos filhos")
                Corpo("Crie um PIN de 4 dígitos. Só com ele dá para desligar a proteção do celular dos seus filhos.", 13, forte: true)
                Campo(rotulo: "Novo PIN dos filhos", dica: "4 dígitos", valor: $pinFilhosNovo, senha: true, teclado: .numberPad)
                Botao("Criar PIN dos filhos", .destaque, ativo: pinFilhosNovo.filter(\.isNumber).count == 4) {
                    acao("filho") { _ = try await Api.post("/household/pin", ["pin": pinFilhosNovo, "para": "filhos", "aparelhoId": Aparelho.id], sessao.token); pinFilhosNovo = "" }
                }
                Divisor()
            }
            Campo(rotulo: "Nome do filho", dica: "Nome", valor: $nomeFilho)
            Campo(rotulo: "Idade (opcional)", dica: "", valor: $idadeFilho, teclado: .numberPad)
            Botao("Adicionar filho", .suave, ativo: !nomeFilho.trimmingCharacters(in: .whitespaces).isEmpty) {
                acao("filho") {
                    var corpo: JSON = ["nome": nomeFilho]
                    if let i = Int(idadeFilho) { corpo["idade"] = i }
                    let r = try await Api.post("/household/dependente", corpo, sessao.token)
                    nomeFilho = ""; idadeFilho = ""
                    let id = r.o("dependente").s("id")
                    if !id.isEmpty { codigoFilho = try await Api.post("/household/dependente/\(id)/codigo", [:], sessao.token).o("dependente").s("codigo") }
                    await sessao.atualizar()
                }
            }
            MensagemErro(texto: msg["filho"])
        }
    }

    @ViewBuilder var cancelarAssinatura: some View {
        let canc = sessao.assinatura.o("assinatura").o("cancelamento")
        let pelaApple = sessao.assinatura.o("assinatura")["apple"] != nil
        Cartao(variante: .aviso) {
            Rotulo("Cancelar assinatura")
            if pelaApple {
                Corpo("Sua assinatura é pela App Store. Cancele em Ajustes → [seu nome] → Assinaturas. A proteção segue até o fim do período pago, e seu cônjuge é avisado.", 13, forte: true)
                Botao("Abrir assinaturas da Apple", .fantasma) { abrir(URL(string: "https://apps.apple.com/account/subscriptions")!) }
            } else if canc.s("estado") == "carencia" {
                let falta = max(0, (ISO8601DateFormatter.comFracao.date(from: canc.s("confirmavelApos")) ?? Date()).timeIntervalSince(agora))
                Corpo("Antes de cancelar, respire. Muita gente volta atrás nesses minutos, e seu cônjuge já foi avisado.", 13, forte: true)
                if falta > 0 { Titulo(String(format: "%02d:%02d", Int(falta) / 60, Int(falta) % 60), 34, cor: p.gold) }
                Botao(falta > 0 ? "Confirmar (disponível em \(String(format: "%02d:%02d", Int(falta) / 60, Int(falta) % 60)))" : "Confirmar cancelamento", .perigo, ativo: falta == 0) { acao("cancelar") { _ = try await Api.post("/subscription/cancelar/confirmar", [:], sessao.token); await sessao.atualizar() } }
                Botao("Quero manter minha proteção", .fantasma) { acao("cancelar") { _ = try await Api.post("/subscription/cancelar/desistir", [:], sessao.token); await sessao.atualizar() } }
            } else {
                Corpo("Ao cancelar, abre uma janela de espera de alguns minutos e seu cônjuge é avisado. Excluir o app não cancela a assinatura.", 13, forte: true)
                Botao("Cancelar assinatura", .fantasma) { acao("cancelar") { _ = try await Api.post("/subscription/cancelar", [:], sessao.token); await sessao.atualizar() } }
            }
            MensagemErro(texto: msg["cancelar"])
        }
    }

    func linha(_ t: String, _ sub: String) -> some View {
        Cartao { item(t, sub) }
    }
    func item(_ t: String, _ sub: String?) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(t).font(Fonte.semibold(15)).foregroundColor(p.ink)
                if let sub { Text(sub).font(Fonte.regular(12)).foregroundColor(p.muted) }
            }
            Spacer(); Image(systemName: "chevron.right").foregroundColor(p.muted)
        }.contentShape(Rectangle())
    }

    func carregar() async {
        await sessao.atualizar()
        if let r = try? await Api.get("/devices", sessao.token) { aparelhos = r.a("aparelhos") }
    }

    func acao(_ chave: String, _ f: @escaping () async throws -> Void) {
        Task {
            msg[chave] = nil
            do { try await f(); await sessao.atualizar() } catch { msg[chave] = error.localizedDescription }
        }
    }
}


// Foto de perfil: fica só neste iPhone (não vai para o servidor), como no Android.
enum FotoPerfil {
    private static var url: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("foto-perfil.jpg") }
    static var imagem: UIImage? { UIImage(contentsOfFile: url.path) }
    static func salvar(_ d: Data) {
        guard let img = UIImage(data: d) else { return }
        let lado: CGFloat = 400, escala = lado / max(1, min(img.size.width, img.size.height))
        let tam = CGSize(width: img.size.width * escala, height: img.size.height * escala)
        let r = UIGraphicsImageRenderer(size: tam).image { _ in img.draw(in: CGRect(origin: .zero, size: tam)) }
        try? r.jpegData(compressionQuality: 0.85)?.write(to: url)
    }
}

extension ISO8601DateFormatter {
    static let comFracao: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f }()
}

struct Suporte: View {
    @Environment(\.paleta) var p
    @Environment(\.openURL) var abrir
    @State private var copiado = false
    var body: some View {
        Pagina {
            Cartao {
                Rotulo("E-mail de suporte")
                Corpo("Escreva pra gente: resposta em até 24h úteis. Para resetar o PIN de proteção, o suporte confirma com seu cônjuge antes.", 13, forte: true)
                Text("contato@aliança.app").font(Fonte.semibold(16)).foregroundColor(p.accent)
                Botao(copiado ? "Copiado" : "Copiar e-mail", .suave) { UIPasteboard.general.string = "contato@aliança.app"; copiado = true }
                Botao("Abrir meu app de e-mail", .fantasma) { abrir(URL(string: "mailto:contato@xn--aliana-0ua.app")!) }
            }
            Cartao {
                Rotulo("PIN de proteção")
                Corpo("Você não troca o PIN sozinho de propósito: se pudesse, bastaria trocá-lo para burlar a proteção num momento de fraqueza. Por isso o reset passa pelo suporte, que confirma com seu cônjuge.", 13, forte: true)
            }
        }
        .navigationTitle("Suporte").navigationBarTitleDisplayMode(.inline)
    }
}
