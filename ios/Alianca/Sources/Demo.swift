import Foundation

// Modo demonstração: abre o app com dados de exemplo, sem servidor.
// Uso (simulador): -demoTela inicio|inicioDesligada|inicioNova|guardiao|filho|assinatura|perfil|notificacoes|entrada|aviso  -demoGenero ele|ela
struct Demo {
    let tela: String
    let genero: String

    static func doArgumento() -> Demo? {
        let a = UserDefaults.standard
        guard let t = a.string(forKey: "demoTela") else { return nil }
        return Demo(tela: t, genero: a.string(forKey: "demoGenero") ?? "ele")
    }

    var telaInicial: String { tela }
    var semConta: Bool { tela == "entrada" }

    var protecao: Protecao.Estado {
        switch tela {
        case "inicioNova", "aviso": return .naoInstalada
        case "inicioDesligada": return .desligada
        default: return .ligada
        }
    }

    var papel: String { tela == "guardiao" ? "guardiao" : tela == "filho" ? "dependente" : "titular" }

    func resposta(_ metodo: String, _ caminho: String, _ corpo: JSON?) -> JSON {
        let ela = genero == "ela"
        let eu: JSON = ["id": "u1", "nome": papel == "dependente" ? "Pedro" : (ela ? "Maria" : "Luiz"),
                        "email": ela ? "maria@email.com" : "luiz@email.com", "genero": genero, "papel": papel, "emailConfirmado": true]
        let conj: JSON = ["id": "u2", "nome": ela ? "Luiz" : "Maria", "genero": ela ? "ele" : "ela",
                          "papel": papel == "guardiao" ? "titular" : "guardiao"]
        let agora = ISO8601DateFormatter().string(from: Date())
        switch caminho {
        case "/me":
            return ["usuario": eu, "familia": ["temGuardiao": tela != "inicioNova", "temPin": tela != "espera", "temPinConjuge": tela != "guardiao",
                                               "membros": tela == "inicioNova" ? [eu] : [eu, conj], "dependentes": []]]
        case "/journey":
            return ["diasFirmes": 24, "meta": 90, "proximoMarco": 66, "faltamParaProximo": 42, "tentativasSemana": 2, "remocoes": 0,
                    "historico": [["titulo": "Tentativa bloqueada", "corpo": "Conteúdo impróprio bloqueado no celular.", "ts": agora, "tipo": "tentativa"],
                                  ["titulo": "Proteção ligada", "corpo": "A proteção foi ativada.", "ts": agora, "tipo": "protecao_on"]]]
        case "/subscription":
            let ativa = tela != "assinatura"
            return ["assinatura": ["situacao": ativa ? "trial" : "pendente", "emDia": ativa], "resumo": ["proximaCobranca": "22/12/2026 · R$ 9,90"],
                    "bloqueio": ["bloqueioAtivo": ativa, "motivo": ativa ? "" : "sem_cartao"]]
        case "/messages":
            return ["naoLidas": 2, "mensagens": [
                ["id": "m1", "titulo": "Tentativa bloqueada", "corpo": "Uma tentativa de acesso a conteúdo impróprio foi bloqueada no celular de Luiz.", "ts": agora, "lida": false],
                ["id": "m2", "titulo": "Um tempo de vocês dois", "corpo": "Maria te chamou para um tempo a sós.", "ts": agora, "lida": false, "responderConvite": true],
                ["id": "m3", "titulo": "Proteção ligada", "corpo": "A proteção do celular foi ativada.", "ts": agora, "lida": true]]]
        case "/devices":
            return ["aparelhos": [["nome": "iPhone de Luiz", "rotulo": "iPhone de Luiz", "status": "protegido"],
                                  ["nome": "iPhone de Maria", "rotulo": "iPhone de Maria", "status": "protegido"]]]
        case "/app/heartbeat":
            return ["ok": true, "dnsId": "demo1234", "bloqueioAtivo": true]
        default:
            return ["ok": true]
        }
    }
}
