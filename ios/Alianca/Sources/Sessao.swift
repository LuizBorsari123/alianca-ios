import Foundation
import Security
import SwiftUI

// Estado da conta: token (no Keychain), dados do usuário e da família.
@MainActor
final class Sessao: ObservableObject {
    @Published var token: String?
    @Published var usuario: JSON = [:]
    @Published var familia: JSON = [:]
    @Published var jornada: JSON = [:]
    @Published var assinatura: JSON = [:]
    @Published var bloqueio: JSON = [:]
    @Published var naoLidas = 0
    @Published var dnsId: String?
    @Published var carregando = false
    @Published var semConexao = false
    @Published var exclusaoEm = ""
    @Published var onboarding = false   // passos 2 e 3 do cadastro guiado, depois de criar a conta
    @Published var paywall = false      // logo depois do cadastro: vai direto para a assinatura

    var nome: String { nomeBonito(usuario.s("nome")) }
    var primeiroNome: String { String(nome.split(separator: " ").first ?? "") }
    var papel: String { usuario.s("papel") }
    var genero: String { usuario.s("genero").isEmpty ? (UserDefaults.standard.string(forKey: "genero") ?? "ele") : usuario.s("genero") }
    var ehGuardiao: Bool { papel == "guardiao" }
    var ehFilho: Bool { papel == "dependente" }
    var conjuge: JSON? {
        familia.a("membros").first { $0.s("id") != usuario.s("id") && ["titular", "guardiao"].contains($0.s("papel")) }
    }
    var nomeConjuge: String { let n = nomeBonito(conjuge?.s("nome") ?? ""); return n.isEmpty ? "seu cônjuge" : n }
    var conjugeEla: Bool { conjuge?.s("genero") == "ela" || (conjuge?.s("genero").isEmpty ?? true && genero == "ele") }
    /// Assinatura pausada: o app está instalado, mas o bloqueio não está valendo.
    var bloqueioAtivo: Bool { bloqueio["bloqueioAtivo"] as? Bool ?? true }
    var emDia: Bool { assinatura.o("assinatura").b("emDia") }
    var situacao: String { assinatura.o("assinatura").s("situacao") }

    init() {
        if let d = Api.demo { token = d.semConta ? nil : "demo" } else { token = Chaveiro.ler() }
        NotificationCenter.default.addObserver(forName: .sessaoExpirada, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.sair() }
        }
    }

    func entrou(_ r: JSON) {
        guard let t = r["token"] as? String else { return }
        Chaveiro.salvar(t)
        token = t
        usuario = r.o("usuario")
        UserDefaults.standard.set(usuario.s("genero"), forKey: "genero")
        Task { await atualizar() }
    }

    func sair() {
        Chaveiro.apagar()
        onboarding = false; paywall = false; token = nil; usuario = [:]; familia = [:]; jornada = [:]; assinatura = [:]; dnsId = nil
    }

    // Recarrega tudo o que a tela inicial precisa.
    func atualizar() async {
        guard let token else { return }
        carregando = true
        defer { carregando = false }
        if let me = try? await Api.get("/me", token) {
            semConexao = false
            usuario = me.o("usuario"); familia = me.o("familia"); exclusaoEm = me.s("exclusaoEm")
            UserDefaults.standard.set(usuario.s("genero"), forKey: "genero")
        } else { semConexao = Api.demo == nil }
        async let j = try? Api.get("/journey", token)
        async let s = try? Api.get("/subscription", token)
        async let m = try? Api.get("/messages", token)
        if let v = await j { jornada = v }
        if let v = await s { assinatura = v; bloqueio = v.o("bloqueio") }
        if let v = await m { naoLidas = v.i("naoLidas") }
    }

    // Sinal da proteção para o servidor (o cônjuge é avisado se ela cair).
    // A resposta traz o dnsId deste iPhone, usado no endereço do DNS.
    @discardableResult
    func sinal(protegido: Bool) async -> String? {
        guard let token else { return nil }
        guard let r = try? await Api.post("/app/heartbeat", ["protegido": protegido, "plataforma": "ios", "aparelhoId": Aparelho.id], token) else { return nil }
        if let id = r["dnsId"] as? String { dnsId = id }
        bloqueio = r
        return dnsId
    }
}

enum Aparelho {
    // Identificador estável deste iPhone para o Aliança (não é o do sistema).
    static var id: String {
        if let v = UserDefaults.standard.string(forKey: "aparelhoId") { return v }
        let v = UUID().uuidString
        UserDefaults.standard.set(v, forKey: "aparelhoId")
        return v
    }
}

enum Chaveiro {
    private static let conta = "alianca.token"
    static func salvar(_ v: String) {
        apagar()
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: conta,
                                kSecValueData as String: Data(v.utf8), kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]
        SecItemAdd(q as CFDictionary, nil)
    }
    static func ler() -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: conta,
                                kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var r: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess, let d = r as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    static func apagar() {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: conta]
        SecItemDelete(q as CFDictionary)
    }
}
