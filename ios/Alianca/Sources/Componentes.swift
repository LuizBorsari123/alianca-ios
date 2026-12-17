import SwiftUI

// Componentes visuais (espelham o Componentes.kt do Android).

struct Rotulo: View {
    @Environment(\.paleta) var p
    let texto: String; var cor: Color? = nil
    init(_ t: String, cor: Color? = nil) { texto = t; self.cor = cor }
    var body: some View {
        Text(texto.uppercased()).font(Fonte.semibold(11.5)).tracking(1).foregroundColor(cor ?? p.muted)
    }
}

struct Titulo: View {
    @Environment(\.paleta) var p
    let texto: String; var tamanho: CGFloat = 25; var cor: Color? = nil
    init(_ t: String, _ tam: CGFloat = 25, cor: Color? = nil) { texto = t; tamanho = tam; self.cor = cor }
    var body: some View {
        Text(texto).font(Fonte.semibold(tamanho)).foregroundColor(cor ?? p.ink).fixedSize(horizontal: false, vertical: true)
    }
}

struct Corpo: View {
    @Environment(\.paleta) var p
    let texto: String; var tamanho: CGFloat = 14; var forte = false; var cor: Color? = nil
    init(_ t: String, _ tam: CGFloat = 14, forte: Bool = false, cor: Color? = nil) { texto = t; tamanho = tam; self.forte = forte; self.cor = cor }
    var body: some View {
        Text(texto).font(Fonte.regular(tamanho)).foregroundColor(cor ?? (forte ? p.ink : p.muted))
            .lineSpacing(tamanho * 0.3).fixedSize(horizontal: false, vertical: true)
    }
}

enum VarianteCartao { case normal, hero, aviso, alerta }

struct Cartao<C: View>: View {
    @Environment(\.paleta) var p
    var variante: VarianteCartao = .normal
    @ViewBuilder let conteudo: C
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { conteudo }
            .padding(15).frame(maxWidth: .infinity, alignment: .leading)
            .background(fundo).clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(variante == .normal ? p.line : .clear, lineWidth: 1))
    }
    var fundo: Color {
        switch variante { case .normal: p.card; case .hero: p.accentSoft; case .aviso: p.goldSoft; case .alerta: p.badSoft }
    }
}

enum TipoBotao { case primario, destaque, premium, suave, perigo, fantasma }

struct Botao: View {
    @Environment(\.paleta) var p
    let texto: String; var tipo: TipoBotao = .primario; var ativo = true; var carregando = false
    let acao: () -> Void
    init(_ t: String, _ tipo: TipoBotao = .primario, ativo: Bool = true, carregando: Bool = false, acao: @escaping () -> Void) {
        texto = t; self.tipo = tipo; self.ativo = ativo; self.carregando = carregando; self.acao = acao
    }
    var body: some View {
        Button(action: acao) {
            ZStack {
                if carregando { ProgressView().tint(frente) } else { Text(texto).font(Fonte.semibold(15)).multilineTextAlignment(.center) }
            }
            .frame(maxWidth: .infinity, minHeight: 48).padding(.horizontal, 12)
            .foregroundColor(frente).background(fundo).clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(tipo == .fantasma ? p.line : .clear, lineWidth: 1))
        }
        .buttonStyle(.plain).disabled(!ativo || carregando).opacity(ativo ? 1 : 0.38)
    }
    var fundo: Color {
        switch tipo { case .primario: p.action; case .destaque: p.tint; case .premium: p.premium; case .suave: p.accentSoft; case .perigo: p.bad; case .fantasma: .clear }
    }
    var frente: Color {
        switch tipo { case .primario: p.onAction; case .destaque: p.onTint; case .premium: p.onPremium; case .suave: p.accent; case .perigo: .white; case .fantasma: p.muted }
    }
}

struct Campo: View {
    @Environment(\.paleta) var p
    let rotulo: String; let dica: String
    @Binding var valor: String
    var senha = false; var teclado: UIKeyboardType = .default
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Rotulo(rotulo)
            Group {
                if senha { SecureField(dica, text: $valor).keyboardType(teclado) } else { TextField(dica, text: $valor).keyboardType(teclado) }
            }
            .font(Fonte.regular(16)).foregroundColor(p.ink)
            .textInputAutocapitalization(teclado == .emailAddress || senha ? .never : .sentences)
            .autocorrectionDisabled(teclado == .emailAddress || senha)
            .padding(.horizontal, 14).frame(height: 52)
            .background(p.ground).clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(p.lineStrong, lineWidth: 1))
            .onChange(of: valor) { v in
                // PIN: só números e no máximo 4 dígitos (igual ao Android).
                if senha && teclado == .numberPad {
                    let d = String(v.filter(\.isNumber).prefix(4)); if d != v { valor = d }
                }
            }
        }
    }
}

struct Segmentos: View {
    @Environment(\.paleta) var p
    let opcoes: [String]
    @Binding var selecao: String
    var body: some View {
        HStack(spacing: 6) {
            ForEach(opcoes, id: \.self) { o in
                Button { selecao = o } label: {
                    Text(o).font(Fonte.semibold(14)).frame(maxWidth: .infinity).padding(.vertical, 11)
                        .foregroundColor(o == selecao ? p.onTint : p.muted)
                        .background(o == selecao ? p.tint : p.ground).clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(o == selecao ? p.tint : p.line, lineWidth: 1))
                }.buttonStyle(.plain)
            }
        }
    }
}

struct Selo: View {
    @Environment(\.paleta) var p
    enum Tipo { case ok, alerta, espera }
    let texto: String; var tipo: Tipo = .ok
    var body: some View {
        Text(texto).font(Fonte.semibold(11)).padding(.horizontal, 10).padding(.vertical, 4)
            .foregroundColor(tipo == .ok ? p.accent : tipo == .alerta ? p.bad : p.gold)
            .background(tipo == .ok ? p.accentSoft : tipo == .alerta ? p.badSoft : p.goldSoft).clipShape(Capsule())
    }
}

struct Divisor: View {
    @Environment(\.paleta) var p
    var body: some View { Rectangle().fill(p.line).frame(height: 1) }
}

struct Marca: View {
    @Environment(\.paleta) var p
    var body: some View {
        HStack(spacing: 8) {
            Image("Logo").resizable().scaledToFit().frame(width: 30)
            Text("Aliança").font(Fonte.semibold(22)).foregroundColor(p.ink)
        }
        .accessibilityElement(children: .combine).accessibilityLabel("Aliança")
    }
}

// Cartão de chamada (branco, botão escuro pulsando) para a ação mais importante da tela.
struct Chamada: View {
    @Environment(\.paleta) var p
    let rotulo: String; let titulo: String; let texto: String; let botao: String
    let acao: () -> Void
    @State private var pulso = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Rotulo(rotulo, cor: p.chamadaRotulo)
            Text(titulo).font(Fonte.semibold(24)).foregroundColor(p.chamadaTitulo)
            Text(texto).font(Fonte.regular(15)).foregroundColor(p.chamadaTexto).fixedSize(horizontal: false, vertical: true)
            Button(action: acao) {
                Text(botao).font(Fonte.semibold(17)).foregroundColor(.white)
                    .frame(maxWidth: .infinity, minHeight: 54).background(p.chamadaBotao).clipShape(Capsule())
                    .background(Capsule().fill(p.chamadaBotao).opacity(pulso ? 0 : 0.28).scaleEffect(x: pulso ? 1.06 : 1, y: pulso ? 1.25 : 1))
                    .scaleEffect(pulso ? 1.035 : 1)
            }
            .buttonStyle(.plain).padding(.top, 6)
            .onAppear { withAnimation(.easeInOut(duration: 0.85).repeatForever(autoreverses: true)) { pulso = true } }
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .background(p.chamadaFundo).clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct Caminhada: View {
    @Environment(\.paleta) var p
    let dias: Int; var guardiao = false; var nomeTitular = ""
    let marcos = [7, 21, 66, 90]
    var body: some View {
        Cartao {
            Rotulo(guardiao ? "A caminhada de \(nomeTitular.isEmpty ? "seu cônjuge" : nomeTitular)" : "Sua caminhada", cor: p.ink)
            HStack(alignment: .lastTextBaseline, spacing: 10) {
                Text("\(dias)").font(Fonte.semibold(64)).foregroundColor(p.accent)
                VStack(alignment: .leading) {
                    Text(dias == 1 ? "dia firme" : "dias firmes").font(Fonte.semibold(18)).foregroundColor(p.ink)
                    Text("meta de 90 dias").font(Fonte.regular(13)).foregroundColor(p.muted)
                }
            }
            if let c = marcos.last(where: { dias >= $0 }) {
                Corpo(guardiao ? "Marco de \(c) dias conquistado. Comemore com \(nomeTitular)." : "Você conquistou o marco de \(c) dias. Isso é vitória de verdade.", 15, forte: true)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(p.track)
                    Capsule().fill(p.accent).frame(width: g.size.width * min(Double(dias) / 90, 1))
                }
            }.frame(height: 10)
            HStack(spacing: 8) {
                ForEach(marcos, id: \.self) { m in
                    Text(dias >= m ? "✓ \(m)" : "\(m)").font(Fonte.semibold(13)).frame(maxWidth: .infinity).padding(.vertical, 6)
                        .foregroundColor(dias >= m ? p.onTint : p.muted).background(dias >= m ? p.tint : .clear).clipShape(Capsule())
                        .overlay(Capsule().stroke(dias >= m ? p.tint : p.line, lineWidth: 1))
                }
            }
            if let prox = marcos.first(where: { dias < $0 }) {
                Corpo((prox - dias == 1 ? "Falta 1 dia" : "Faltam \(prox - dias) dias") + " para o marco de \(prox) dias. " + (guardiao ? "Uma palavra sua hoje ajuda." : "Um dia de cada vez."), 13)
            }
        }
    }
}

struct Versiculo: View {
    @Environment(\.paleta) var p
    let texto: String; let ref: String
    var body: some View {
        Cartao {
            Rotulo("Palavra de hoje")
            Text("“\(texto)”").font(Fonte.regular(19)).foregroundColor(p.ink).fixedSize(horizontal: false, vertical: true)
            Text(ref.uppercased()).font(Fonte.semibold(12)).tracking(0.6).foregroundColor(p.gold)
        }
    }
    static let lista: [(String, String)] = [
        ("Vigiai e orai, para que não entreis em tentação.", "Mateus 26:41"),
        ("Fiel é Deus, que não vos deixará tentar acima do que podeis; antes, com a tentação dará também o escape.", "1 Coríntios 10:13"),
        ("Melhor é serem dois do que um; porque se um cair, o outro levanta o seu companheiro.", "Eclesiastes 4:9-10"),
        ("Bem-aventurados os limpos de coração, porque eles verão a Deus.", "Mateus 5:8"),
        ("Cria em mim, ó Deus, um coração puro.", "Salmos 51:10"),
    ]
    static var doDia: (String, String) {
        let d = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 0
        return lista[d % lista.count]
    }
}

// Fundo da tela + rolagem padrão.
struct Pagina<C: View>: View {
    @Environment(\.paleta) var p
    @ViewBuilder let conteudo: C
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) { conteudo }
                .padding(.horizontal, 16).padding(.vertical, 12)
        }
        .background(p.ground.ignoresSafeArea())
        .scrollDismissesKeyboard(.interactively)
    }
}

struct MensagemErro: View {
    @Environment(\.paleta) var p
    let texto: String?
    var body: some View {
        if let texto, !texto.isEmpty {
            Text(texto).font(Fonte.medium(14)).foregroundColor(p.bad).fixedSize(horizontal: false, vertical: true)
        }
    }
}

func dataCurta(_ iso: String) -> String {
    let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    guard let d = f.date(from: iso) ?? ISO8601DateFormatter().date(from: iso) else { return "" }
    let s = DateFormatter(); s.locale = Locale(identifier: "pt_BR"); s.dateFormat = "dd/MM HH:mm"
    return s.string(from: d)
}

/// "joão da silva" vira "João da Silva"; quem escreveu com maiúsculas fica como escreveu (igual ao Android).
func nomeBonito(_ nome: String) -> String {
    let n = nome.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    if n != n.lowercased() { return n }
    let minusc: Set<String> = ["da", "de", "do", "das", "dos", "e"]
    return n.split(separator: " ").enumerated().map { i, w in
        let p = String(w)
        return i > 0 && minusc.contains(p) ? p : p.prefix(1).uppercased() + p.dropFirst()
    }.joined(separator: " ")
}

/// Textos antigos do histórico ("Situação: trial.") em português claro.
func corpoEvento(_ c: String) -> String {
    switch c {
    case "Situação: trial.": return "Teste grátis começou."
    case "Situação: ativa.": return "Assinatura ativa."
    case "Situação: cancelada.": return "Assinatura encerrada."
    case "Situação: vencida.": return "Pagamento pendente."
    case "Situação: pendente.": return "Aguardando pagamento."
    default: return c.prefix(1).uppercased() + c.dropFirst()
    }
}

/// Data já passou? (para "Terminou em" no lugar de "Vale até").
func dataPassou(_ iso: String) -> Bool {
    guard let d = ISO8601DateFormatter.comFracao.date(from: iso) ?? ISO8601DateFormatter().date(from: iso) else { return false }
    return d < Date()
}

/// Mostra quantos caracteres faltam na senha, para o botão apagado não ficar sem explicação.
struct AjudaSenha: View {
    @Environment(\.paleta) var p
    let senha: String
    var body: some View {
        let falta = 6 - senha.count
        Text(senha.isEmpty ? "A senha precisa ter pelo menos 6 caracteres." : falta > 0 ? "Faltam \(falta) caractere\(falta > 1 ? "s" : "") na senha." : "Senha ok.")
            .font(Fonte.regular(12)).foregroundColor(!senha.isEmpty && falta <= 0 ? p.accent : p.muted)
    }
}

/// Texto do convite para o cônjuge, com os links para baixar (Android e iPhone).
func textoConvite(_ codigo: String) -> String {
    "Entre comigo no Aliança! Baixe o app (Android: https://aliança.app/android · iPhone: https://aliança.app/iphone), toque em \"Sou o cônjuge, tenho um código\" e use o código \(codigo)."
}
