import Foundation
import UIKit
import AppTrackingTransparency

typealias JSON = [String: Any]

struct ApiErro: LocalizedError {
    let mensagem: String
    var errorDescription: String? { mensagem }
}

// Cliente do servidor do Aliança. Mesmas rotas do app Android (Api.kt).
enum Api {
    static let base = URL(string: "https://xn--aliana-0ua.app")!
    static let dohBase = "https://dns.xn--aliana-0ua.app/dns-query"
    static let ipDns = "168.75.71.223"

    // Modo demonstração (prints da loja e testes no simulador): respostas prontas, sem rede.
    static var demo: Demo? = Demo.doArgumento()

    static func get(_ caminho: String, _ token: String?) async throws -> JSON {
        try await chamar("GET", caminho, nil, token)
    }

    static func post(_ caminho: String, _ corpo: JSON = [:], _ token: String?) async throws -> JSON {
        try await chamar("POST", caminho, corpo, token)
    }

    private static func chamar(_ metodo: String, _ caminho: String, _ corpo: JSON?, _ token: String?) async throws -> JSON {
        if let demo { return demo.resposta(metodo, caminho, corpo) }
        var req = URLRequest(url: base.appendingPathComponent(caminho))
        req.httpMethod = metodo
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("ios", forHTTPHeaderField: "X-Alianca-Plataforma")
        if let token { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let corpo { req.httpBody = try JSONSerialization.data(withJSONObject: corpo) }
        let dados: Data
        let resp: URLResponse
        do {
            (dados, resp) = try await URLSession.shared.data(for: req)
        } catch {
            throw ApiErro(mensagem: "Sem conexão com o servidor. Confira a internet e tente de novo.")
        }
        let json = (try? JSONSerialization.jsonObject(with: dados)) as? JSON ?? [:]
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 && token != nil {
            NotificationCenter.default.post(name: .sessaoExpirada, object: nil)
        }
        guard (200..<300).contains(status) else {
            throw ApiErro(mensagem: json["erro"] as? String ?? "Algo deu errado (\(status)). Tente de novo.")
        }
        return json
    }

    // ---- rotas ----
    static func signup(nome: String, email: String, senha: String, genero: String, whatsapp: String = "") async throws -> JSON {
        try await post("/auth/signup", ["nome": nome, "email": email, "senha": senha, "genero": genero, "aceite": true, "whatsapp": whatsapp, "plataforma": "ios", "rastreio": Rastreio.permitido], nil)
    }
    // funil (onde as pessoas param): nunca trava a tela, falha em silêncio
    static func funil(_ evento: String, _ detalhe: String = "", token: String? = nil) {
        Task { _ = try? await post("/funil", ["evento": evento, "detalhe": String(detalhe.prefix(100)), "plataforma": "ios", "rastreio": Rastreio.permitido], token) }
    }
    static func login(email: String, senha: String) async throws -> JSON {
        try await post("/auth/login", ["email": email, "senha": senha], nil)
    }
    static func parear(codigo: String, email: String, senha: String) async throws -> JSON {
        try await post("/auth/guardiao/entrar", ["codigo": codigo, "email": email, "senha": senha, "aceite": true], nil)
    }
    static func entrarFilho(codigo: String) async throws -> JSON {
        try await post("/auth/dependente/entrar", ["codigo": codigo], nil)
    }
    static func esqueci(email: String) async throws -> JSON {
        try await post("/auth/esqueci", ["email": email], nil)
    }
}

extension Notification.Name {
    static let sessaoExpirada = Notification.Name("alianca.sessaoExpirada")
}

// Leitura tolerante de JSON (o servidor às vezes omite campos).
extension Dictionary where Key == String, Value == Any {
    func s(_ k: String) -> String { (self[k] as? String) ?? "" }
    func i(_ k: String) -> Int { (self[k] as? Int) ?? Int((self[k] as? Double) ?? 0) }
    func b(_ k: String) -> Bool { (self[k] as? Bool) ?? false }
    func o(_ k: String) -> JSON { (self[k] as? JSON) ?? [:] }
    func a(_ k: String) -> [JSON] { (self[k] as? [JSON]) ?? [] }
}

// Janela da Apple "Permitir que Aliança rastreie sua atividade?" (App Tracking Transparency).
// Quem permite tem cadastro, teste e compra enviados ao Meta para medir os anúncios.
// Nada sobre bloqueios, avisos do casal ou o que foi acessado sai do Aliança.
enum Rastreio {
    static var permitido: Bool { ATTrackingManager.trackingAuthorizationStatus == .authorized }
    @MainActor static func pedir(token: String?) async {
        guard Api.demo == nil else { return } // modo de demonstração (prints da loja): sem a janela
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        try? await Task.sleep(nanoseconds: 1_200_000_000) // a janela só aparece com o app já na tela
        guard UIApplication.shared.applicationState == .active else { return }
        let r = await ATTrackingManager.requestTrackingAuthorization()
        Api.funil(r == .authorized ? "rastreio_permitiu" : "rastreio_recusou", token: token)
    }
}
