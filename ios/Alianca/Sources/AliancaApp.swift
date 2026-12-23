import SwiftUI
import BackgroundTasks

@main
struct AliancaApp: App {
    @UIApplicationDelegateAdaptor(Avisos.self) private var avisos
    @StateObject private var sessao = Sessao()
    @StateObject private var protecao = Protecao()
    @Environment(\.scenePhase) private var fase

    init() { Sinal.registrar() }

    var body: some Scene {
        WindowGroup {
            Raiz()
                .environmentObject(sessao)
                .environmentObject(protecao)
        }
        .onChange(of: fase) { f in
            if f == .active { Task { await aoAbrir() } }
            if f == .background { Sinal.agendar() }
        }
    }

    // Ao abrir o app: confere a proteção, manda o sinal e recarrega a tela.
    private func aoAbrir() async {
        guard sessao.token != nil else { return }
        Avisos.pedir()
        await protecao.carregar()
        if protecao.ligada { Religar.deveEstarLigada = true }
        Religar.lembrarSeNecessario(ligada: protecao.ligada || protecao.estado == .carregando)
        if let id = await sessao.sinal(protegido: protecao.ligada), protecao.estado != .naoInstalada {
            await protecao.conferirEndereco(dnsId: id)
        }
        await Loja().conferirAssinaturaAtual()
        await sessao.atualizar()
    }
}

// A paleta é calculada aqui (numa View) para acompanhar o modo claro/escuro do iPhone.
struct Raiz: View {
    @EnvironmentObject var sessao: Sessao
    @Environment(\.colorScheme) private var esquema
    @AppStorage("aparencia") private var aparencia = "Automático"
    var body: some View {
        let forcado: ColorScheme? = aparencia == "Claro" ? .light : aparencia == "Escuro" ? .dark : nil
        let p = Paleta.de(genero: sessao.genero, escuro: (forcado ?? esquema) == .dark)
        Telas().environment(\.paleta, p).tint(p.accent).background(p.ground.ignoresSafeArea())
            .preferredColorScheme(forcado)
            .task {
                if UserDefaults.standard.object(forKey: "primeiraAbertura") == nil { UserDefaults.standard.set(Date(), forKey: "primeiraAbertura") }
                await Rastreio.pedir(token: sessao.token)
            }
    }
}

struct Telas: View {
    @EnvironmentObject var sessao: Sessao
    var body: some View {
        Group {
            if sessao.token == nil { NavigationStack { BoasVindas() } }
            else if sessao.onboarding || Api.demo?.tela.hasPrefix("passo") == true { NavigationStack { PassosCadastro() } }
            else if sessao.paywall && !sessao.ehGuardiao && !sessao.ehFilho { NavigationStack { AssinaturaTela(obrigatoria: true) } }
            else if sessao.ehFilho { NavigationStack { InicioFilho() } }
            else if Api.demo?.tela == "assinatura" { NavigationStack { AssinaturaTela(obrigatoria: true) } }
            else if Api.demo?.tela == "perfil" { NavigationStack { Perfil() } }
            else if Api.demo?.tela == "notificacoes" { NavigationStack { Notificacoes() } }
            else if Api.demo?.tela == "momento" { NavigationStack { Momento() } }
            else { NavigationStack { Inicio() } }
        }
    }
}

// Sinal em segundo plano: o iOS acorda o app de vez em quando (não há hora certa)
// e o app conta ao servidor se a proteção continua ligada.
enum Sinal {
    static let id = "app.alianca.ios.sinal"
    static func registrar() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: id, using: nil) { tarefa in
            agendar()
            let t = Task { @MainActor in
                let p = Protecao(); await p.carregar()
                let s = Sessao(); await s.sinal(protegido: p.ligada)
                Religar.lembrarSeNecessario(ligada: p.ligada)
                tarefa.setTaskCompleted(success: true)
            }
            tarefa.expirationHandler = { t.cancel() }
        }
    }
    static func agendar() {
        let r = BGAppRefreshTaskRequest(identifier: id)
        r.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
        try? BGTaskScheduler.shared.submit(r)
    }
}
