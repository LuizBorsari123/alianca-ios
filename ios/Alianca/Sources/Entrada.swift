import SwiftUI

struct BoasVindas: View {
    @Environment(\.paleta) var p
    var body: some View {
        Pagina {
            Marca().padding(.top, 18)
            Cartao(variante: .hero) {
                Rotulo("Bem-vindo")
                Titulo("Proteção e cuidado para a casa toda", 24)
                Corpo("Em poucos passos você ativa o bloqueio, convida seu cônjuge e começa. Leva menos de 5 minutos.")
            }
            NavigationLink { Cadastro() } label: { RotuloBotao("Criar conta", .primario) }
            NavigationLink { Entrar() } label: { RotuloBotao("Já tenho conta", .fantasma) }
            NavigationLink { Parear() } label: {
                Text("Sou o cônjuge, tenho um código").font(Fonte.semibold(14)).foregroundColor(p.accent).frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            NavigationLink { CodigoFilho() } label: {
                Text("Este é o celular de um filho (tenho um código)").font(Fonte.semibold(14)).foregroundColor(p.muted).frame(maxWidth: .infinity)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

// Aparência de botão para NavigationLink.
struct RotuloBotao: View {
    @Environment(\.paleta) var p
    let texto: String; let tipo: TipoBotao
    init(_ t: String, _ tipo: TipoBotao) { texto = t; self.tipo = tipo }
    var body: some View {
        Text(texto).font(Fonte.semibold(15)).frame(maxWidth: .infinity, minHeight: 48)
            .foregroundColor(tipo == .fantasma ? p.muted : tipo == .destaque ? p.onTint : tipo == .suave ? p.accent : p.onAction)
            .background(tipo == .fantasma ? Color.clear : tipo == .destaque ? p.tint : tipo == .suave ? p.accentSoft : p.action)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(tipo == .fantasma ? p.line : .clear, lineWidth: 1))
    }
}

/// Dados do cadastro em andamento (só na memória, enquanto o app está aberto): se a pessoa
/// voltar sem querer, o que já digitou continua lá.
enum RascunhoCadastro {
    static var nome = "", email = "", whatsapp = "", senha = "", sou = "Ele", nomeConj = ""
}

struct Cadastro: View {
    @EnvironmentObject var sessao: Sessao
    @Environment(\.paleta) var p
    @State private var nome = RascunhoCadastro.nome
    @State private var email = RascunhoCadastro.email
    @State private var whatsapp = RascunhoCadastro.whatsapp
    @State private var senha = RascunhoCadastro.senha
    @State private var sou = RascunhoCadastro.sou
    @State private var erro: String?
    @State private var enviando = false
    var body: some View {
        Pagina {
            CabecalhoPassos(passo: 1)
            Cartao {
                Rotulo("Seus dados")
                Campo(rotulo: "Nome", dica: "Como quer ser chamado", valor: $nome)
                Campo(rotulo: "E-mail", dica: "voce@email.com", valor: $email, teclado: .emailAddress)
                Campo(rotulo: "WhatsApp (opcional)", dica: "DDD + número. Só para te ajudar na configuração, se precisar.", valor: $whatsapp, teclado: .phonePad)
                Campo(rotulo: "Crie uma senha", dica: "mínimo 6", valor: $senha, senha: true)
                AjudaSenha(senha: senha)
                Rotulo("Sou")
                Segmentos(opcoes: ["Ele", "Ela"], selecao: $sou)
                Corpo("O visual do app acompanha essa escolha.", 13)
            }
            Termos()
            MensagemErro(texto: erro)
            Botao("Continuar", ativo: !nome.trimmingCharacters(in: .whitespaces).isEmpty && email.contains("@") && senha.count >= 6, carregando: enviando) {
                Task {
                    enviando = true; defer { enviando = false }
                    do {
                        let r = try await Api.signup(nome: nome.trimmingCharacters(in: .whitespaces), email: email.trimmingCharacters(in: .whitespaces), senha: senha, genero: sou == "Ela" ? "ela" : "ele", whatsapp: whatsapp.filter(\.isNumber))
                        RascunhoCadastro.senha = ""
                        sessao.onboarding = true
                        sessao.entrou(r)
                    } catch { erro = error.localizedDescription }
                }
            }
        }
        .navigationTitle("Criar conta").navigationBarTitleDisplayMode(.inline)
        .onChange(of: nome) { RascunhoCadastro.nome = $0 }
        .onChange(of: email) { RascunhoCadastro.email = $0 }
        .onChange(of: whatsapp) { RascunhoCadastro.whatsapp = $0 }
        .onChange(of: senha) { RascunhoCadastro.senha = $0 }
        .onChange(of: sou) { RascunhoCadastro.sou = $0 }
    }
}

// "Passo X de 3" + bolinhas (igual ao cadastro guiado do Android).
struct CabecalhoPassos: View {
    @Environment(\.paleta) var p
    let passo: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Marca()
                Spacer()
                if (1...3).contains(passo) { Text("Passo \(passo) de 3").font(Fonte.regular(13)).foregroundColor(p.muted) }
            }
            if passo >= 1 {
                HStack(spacing: 6) { ForEach(0..<3) { i in Circle().fill(i < passo ? p.accent : p.track).frame(width: 8, height: 8) } }
            }
        }
    }
}

// Passos 2 e 3, já com a conta criada. Depois vai direto para a assinatura (sem telas repetidas).
struct PassosCadastro: View {
    @EnvironmentObject var sessao: Sessao
    @Environment(\.paleta) var p
    @State private var passo = min(Api.demo.flatMap { Int($0.tela.dropFirst(5)) } ?? 2, 3)
    @State private var nomeConj = RascunhoCadastro.nomeConj
    @State private var codigo = ""
    @State private var gerando = false
    @State private var erro: String?
    var body: some View {
        let ela = sessao.genero == "ela"
        Pagina {
            CabecalhoPassos(passo: passo)
            if passo == 2 {
                Cartao(variante: .hero) {
                    Rotulo("Seu cônjuge")
                    Titulo("Quem vai caminhar com você?", 22)
                    Corpo("Seu cônjuge recebe os avisos e guarda o PIN que protege seu celular. Vocês cuidam um do outro.")
                }
                if codigo.isEmpty {
                    Cartao {
                        Campo(rotulo: "Nome do cônjuge", dica: "Nome", valor: $nomeConj)
                        Botao("Gerar código de convite", .destaque, ativo: !nomeConj.trimmingCharacters(in: .whitespaces).isEmpty, carregando: gerando) {
                            Task {
                                gerando = true; defer { gerando = false }
                                do { codigo = try await Api.post("/household/guardiao", ["nome": nomeConj.trimmingCharacters(in: .whitespaces)], sessao.token).s("codigoPareamento") }
                                catch { erro = error.localizedDescription }
                            }
                        }
                    }
                    MensagemErro(texto: erro)
                    Botao("Pular por agora", .fantasma) { passo = 3 }
                } else {
                    Cartao {
                        Rotulo("Código para seu cônjuge")
                        Titulo(codigo.count == 6 ? "\(codigo.prefix(3)) \(codigo.suffix(3))" : codigo, 32, cor: p.accent)
                        Corpo(ela ? "Ele entra no app dele com esse código. Vocês ficam conectados." : "Ela entra no app dela com esse código. Vocês ficam conectados.", 13)
                        ShareLink(item: textoConvite(codigo)) { RotuloBotao("Compartilhar código", .suave) }
                    }
                    Botao("Continuar") { passo = 3 }
                }
            } else {
                let n = nomeBonito(nomeConj).split(separator: " ").first.map(String.init) ?? ""
                Cartao {
                    Rotulo("PIN de proteção")
                    Titulo("Um PIN que fica com \(n.isEmpty ? "seu cônjuge" : n)", 20)
                    Corpo("Quando seu cônjuge entrar com o código, \(ela ? "ele" : "ela") cria no celular \(ela ? "dele" : "dela") um PIN de 4 dígitos, e só \(ela ? "ele" : "ela") sabe. Esse PIN é pedido para desligar a proteção, por isso você não desliga sozinh\(ela ? "a" : "o") num momento de fraqueza.", 13, forte: true)
                }
                Botao("Continuar") { sessao.paywall = true; sessao.onboarding = false }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: nomeConj) { RascunhoCadastro.nomeConj = $0 }
    }
}

struct Termos: View {
    @Environment(\.paleta) var p
    var body: some View {
        HStack(spacing: 4) {
            Text("Ao continuar, você aceita os").foregroundColor(p.muted)
            Link("Termos", destination: URL(string: "https://xn--aliana-0ua.app/termos")!)
            Text("e a").foregroundColor(p.muted)
            Link("Privacidade", destination: URL(string: "https://xn--aliana-0ua.app/privacidade")!)
        }
        .font(Fonte.regular(12)).tint(p.accent)
    }
}

struct Entrar: View {
    @EnvironmentObject var sessao: Sessao
    @State private var email = ""
    @State private var senha = ""
    @State private var erro: String?
    @State private var aviso: String?
    @State private var enviando = false
    var body: some View {
        Pagina {
            Cartao(variante: .hero) { Rotulo("Entrar"); Titulo("Entrar na sua conta", 22) }
            Cartao {
                Campo(rotulo: "E-mail", dica: "voce@email.com", valor: $email, teclado: .emailAddress)
                Campo(rotulo: "Senha", dica: "••••••••", valor: $senha, senha: true)
            }
            MensagemErro(texto: erro)
            if let aviso { Corpo(aviso, forte: true) }
            Botao("Entrar", ativo: email.contains("@") && !senha.isEmpty, carregando: enviando) {
                Task {
                    enviando = true; defer { enviando = false }
                    do { sessao.entrou(try await Api.login(email: email.trimmingCharacters(in: .whitespaces), senha: senha)) }
                    catch { erro = error.localizedDescription }
                }
            }
            Botao("Esqueci minha senha", .fantasma, ativo: email.contains("@")) {
                Task {
                    _ = try? await Api.esqueci(email: email.trimmingCharacters(in: .whitespaces))
                    aviso = "Se houver uma conta com esse e-mail, mandamos um link para criar uma senha nova."
                }
            }
        }
        .navigationTitle("Entrar").navigationBarTitleDisplayMode(.inline)
    }
}

struct Parear: View {
    @EnvironmentObject var sessao: Sessao
    @State private var codigo = ""
    @State private var email = ""
    @State private var senha = ""
    @State private var erro: String?
    @State private var enviando = false
    var body: some View {
        Pagina {
            Cartao(variante: .hero) {
                Rotulo("Cônjuge")
                Titulo("Entrar com o código do cônjuge", 22)
                Corpo("Use o código que seu cônjuge gerou no app dele. Vocês ficam conectados e cuidam um do outro.")
            }
            Cartao {
                Campo(rotulo: "Código (6 dígitos)", dica: "000000", valor: $codigo, teclado: .numberPad)
                Campo(rotulo: "Seu e-mail", dica: "voce@email.com", valor: $email, teclado: .emailAddress)
                Campo(rotulo: "Crie uma senha", dica: "mínimo 6", valor: $senha, senha: true)
                AjudaSenha(senha: senha)
            }
            Termos()
            MensagemErro(texto: erro)
            Botao("Entrar na conta", ativo: codigo.filter(\.isNumber).count == 6 && email.contains("@") && senha.count >= 6, carregando: enviando) {
                Task {
                    enviando = true; defer { enviando = false }
                    do { sessao.entrou(try await Api.parear(codigo: codigo.filter(\.isNumber), email: email.trimmingCharacters(in: .whitespaces), senha: senha)) }
                    catch { erro = error.localizedDescription }
                }
            }
        }
        .navigationTitle("Cônjuge").navigationBarTitleDisplayMode(.inline)
    }
}

struct CodigoFilho: View {
    @EnvironmentObject var sessao: Sessao
    @State private var codigo = ""
    @State private var erro: String?
    @State private var enviando = false
    var body: some View {
        Pagina {
            Cartao(variante: .hero) {
                Rotulo("Celular do filho")
                Titulo("Digite o código dos pais", 22)
                Corpo("O pai ou a mãe gera o código no app deles, em Perfil → Filhos. O código vale por 24 horas.")
            }
            Cartao { Campo(rotulo: "Código (6 dígitos)", dica: "000000", valor: $codigo, teclado: .numberPad) }
            MensagemErro(texto: erro)
            Botao("Conectar este celular", ativo: codigo.filter(\.isNumber).count == 6, carregando: enviando) {
                Task {
                    enviando = true; defer { enviando = false }
                    do { sessao.entrou(try await Api.entrarFilho(codigo: codigo.filter(\.isNumber))) }
                    catch { erro = error.localizedDescription }
                }
            }
        }
        .navigationTitle("Celular do filho").navigationBarTitleDisplayMode(.inline)
    }
}
