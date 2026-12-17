import Foundation
import UserNotifications

// Tempo de espera para desligar a proteção quando ainda não há PIN do cônjuge
// (igual ao EsperaDesligar.kt). A pessoa escolhe 30 min, 1 h ou 2 h; não existe "na hora".
// Aumentar vale na hora. Diminuir só vale depois de passar o tempo atual.
enum Espera {
    static let minimo = 30
    private static var d: UserDefaults { .standard }

    static func minutos(_ agora: Date = Date()) -> Int {
        if let novo = d.object(forKey: "esperaNova") as? Int, let apos = d.object(forKey: "esperaNovaApos") as? Date, agora >= apos {
            d.set(novo, forKey: "esperaMin"); d.removeObject(forKey: "esperaNova"); d.removeObject(forKey: "esperaNovaApos")
        }
        return max(minimo, d.object(forKey: "esperaMin") as? Int ?? minimo)
    }

    /// Devolve quando a mudança passa a valer (nil = vale agora).
    @discardableResult
    static func definir(_ novo: Int, _ agora: Date = Date()) -> Date? {
        let atual = minutos(agora), novo = max(minimo, novo)
        if novo >= atual {
            d.set(novo, forKey: "esperaMin"); d.removeObject(forKey: "esperaNova"); d.removeObject(forKey: "esperaNovaApos")
            return nil
        }
        let quando = agora.addingTimeInterval(Double(atual) * 60)
        d.set(novo, forKey: "esperaNova"); d.set(quando, forKey: "esperaNovaApos")
        return quando
    }

    static var pendente: (Int, Date)? {
        guard let n = d.object(forKey: "esperaNova") as? Int, let q = d.object(forKey: "esperaNovaApos") as? Date else { return nil }
        return (n, q)
    }

    // Pedido de desligar em andamento.
    static var pedidoEm: Date? {
        get { d.object(forKey: "pedidoDesligarEm") as? Date }
        set { d.set(newValue, forKey: "pedidoDesligarEm") }
    }
    static func falta(_ agora: Date = Date()) -> TimeInterval? {
        guard let p = pedidoEm else { return nil }
        return max(0, p.addingTimeInterval(Double(minutos(agora)) * 60).timeIntervalSince(agora))
    }
}

// A proteção deve continuar ligada? (a pessoa só desliga de propósito, pelo app)
// Se o DNS for desligado nos Ajustes, o app lembra de religar.
enum Religar {
    static var deveEstarLigada: Bool {
        get { UserDefaults.standard.bool(forKey: "deveEstarLigada") }
        set { UserDefaults.standard.set(newValue, forKey: "deveEstarLigada") }
    }

    static func lembrarSeNecessario(ligada: Bool) {
        guard deveEstarLigada, !ligada else { return }
        let ultimo = UserDefaults.standard.object(forKey: "religarAvisadoEm") as? Date ?? .distantPast
        guard Date().timeIntervalSince(ultimo) > 6 * 3600 else { return }
        UserDefaults.standard.set(Date(), forKey: "religarAvisadoEm")
        let c = UNMutableNotificationContent()
        c.title = "Sua proteção está desligada"
        c.body = "Religue em Ajustes → Geral → VPN e Gerenciamento de Dispositivo → DNS → Aliança. Seu cônjuge foi avisado."
        c.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "religar", content: c, trigger: nil))
    }
}
