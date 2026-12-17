import UIKit
import UserNotifications

// Notificações instantâneas (push da Apple): o cônjuge recebe na hora quando a proteção cai.
final class Avisos: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    static var tokenPendente: String?

    func application(_ app: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    // Pede permissão (uma vez) e registra o aparelho no serviço de push da Apple.
    static func pedir() {
        if Api.demo != nil { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            guard ok else { return }
            DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() }
        }
    }

    func application(_ app: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken dados: Data) {
        let token = dados.map { String(format: "%02x", $0) }.joined()
        Avisos.tokenPendente = token
        Task { await Avisos.enviar() }
    }

    func application(_ app: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {}

    static func enviar() async {
        guard let token = tokenPendente, let sessao = Chaveiro.ler() else { return }
        #if DEBUG
        let ambiente = "dev"
        #else
        let ambiente = "prod"
        #endif
        if (try? await Api.post("/app/apns-token", ["token": token, "ambiente": ambiente], sessao)) != nil { tokenPendente = nil }
    }

    // Com o app aberto, o aviso também aparece no topo da tela.
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification,
                                withCompletionHandler fim: @escaping (UNNotificationPresentationOptions) -> Void) {
        fim([.banner, .sound, .list])
    }
}
