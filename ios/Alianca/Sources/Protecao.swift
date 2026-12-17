import Foundation
import NetworkExtension

// Bloqueio no iPhone: o DNS criptografado do Aliança (DNS sobre HTTPS) configurado
// pelo próprio app com NEDNSSettingsManager. Funciona em qualquer iPhone (iOS 14+),
// no Wi-Fi e nos dados móveis. Depois de instalado, a pessoa liga uma vez em
// Ajustes → Geral → VPN e Gerenciamento de Dispositivo → DNS → Aliança.
@MainActor
final class Protecao: ObservableObject {
    enum Estado: Equatable { case carregando, naoInstalada, desligada, ligada, erro(String) }
    @Published var estado: Estado = .carregando

    private var observador: NSObjectProtocol?

    init() {
        if let demo = Api.demo { estado = demo.protecao; return }
        observador = NotificationCenter.default.addObserver(forName: .NEDNSSettingsConfigurationDidChange, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in await self?.carregar() }
        }
    }

    var ligada: Bool { estado == .ligada }

    func carregar() async {
        if Api.demo != nil { return }
        let m = NEDNSSettingsManager.shared()
        do {
            try await m.loadFromPreferences()
            if m.dnsSettings == nil { estado = .naoInstalada }
            else { estado = m.isEnabled ? .ligada : .desligada }
        } catch {
            estado = .erro("Não consegui ler a configuração de DNS do iPhone. \(error.localizedDescription)")
        }
    }

    // Grava (ou atualiza) a configuração com o endereço deste aparelho.
    // O iOS mostra a pergunta "Permitir que Aliança adicione configurações de DNS?".
    func instalar(dnsId: String) async {
        if Api.demo != nil { estado = .desligada; return }
        let m = NEDNSSettingsManager.shared()
        do {
            try await m.loadFromPreferences()
            let s = NEDNSOverHTTPSSettings(servers: [Api.ipDns])
            s.serverURL = URL(string: "\(Api.dohBase)/\(dnsId)")
            m.dnsSettings = s
            m.localizedDescription = "Aliança"
            // Vale em todas as redes (Wi-Fi e dados móveis).
            m.onDemandRules = [NEOnDemandRuleConnect()]
            try await m.saveToPreferences()
            await carregar()
        } catch {
            estado = .erro("O iPhone não deixou gravar a proteção. Toque em Ativar de novo e escolha Permitir.")
        }
    }

    // Se o endereço gravado não for o deste aparelho (ex.: trocou de conta), regrava.
    func conferirEndereco(dnsId: String) async {
        if Api.demo != nil { return }
        let m = NEDNSSettingsManager.shared()
        try? await m.loadFromPreferences()
        guard let atual = (m.dnsSettings as? NEDNSOverHTTPSSettings)?.serverURL?.absoluteString else { return }
        if atual != "\(Api.dohBase)/\(dnsId)" { await instalar(dnsId: dnsId) }
    }

    func remover() async {
        if Api.demo != nil { return }
        let m = NEDNSSettingsManager.shared()
        try? await m.loadFromPreferences()
        try? await m.removeFromPreferences()
        await carregar()
    }
}
