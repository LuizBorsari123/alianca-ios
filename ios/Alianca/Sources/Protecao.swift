import Foundation
import NetworkExtension

// Bloqueio no iPhone, igual ao Android: uma VPN local do Aliança (extensão AliancaTunel)
// que só troca o DNS pelo DNS criptografado do Aliança. A pessoa toca em "Ativar proteção",
// o iPhone pergunta UMA vez "Permitir adicionar configurações de VPN?" e o app liga sozinho,
// sem precisar ir em Ajustes. "Conectar sob demanda" mantém a proteção ligada em qualquer rede.
@MainActor
final class Protecao: ObservableObject {
    enum Estado: Equatable { case carregando, naoInstalada, desligada, ligada, erro(String) }
    @Published var estado: Estado = .carregando

    static let extensao = "app.alianca.ios.tunel"
    private var observador: NSObjectProtocol?
    private var gerente: NETunnelProviderManager?

    init() {
        if let demo = Api.demo { estado = demo.protecao; return }
        observador = NotificationCenter.default.addObserver(forName: .NEVPNStatusDidChange, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.atualizarEstado() }
        }
    }

    var ligada: Bool { estado == .ligada }

    private func carregarGerente() async throws -> NETunnelProviderManager? {
        let todos = try await NETunnelProviderManager.loadAllFromPreferences()
        let m = todos.first { ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == Self.extensao }
        gerente = m
        return m
    }

    private func atualizarEstado() {
        guard let m = gerente else { estado = .naoInstalada; return }
        switch m.connection.status {
        case .connected: estado = .ligada
        case .connecting, .reasserting: estado = m.isEnabled ? .ligada : .desligada
        default: estado = .desligada
        }
    }

    func carregar() async {
        if Api.demo != nil { return }
        do {
            _ = try await carregarGerente()
            atualizarEstado()
        } catch {
            estado = .erro("Não consegui ler a proteção do iPhone. \(error.localizedDescription)")
        }
    }

    // Instala (ou atualiza) a VPN local com o endereço deste aparelho e já liga.
    // Na 1ª vez o iPhone mostra "Permitir que Aliança adicione configurações de VPN?".
    func instalar(dnsId: String) async {
        if Api.demo != nil { estado = .ligada; return }
        do {
            await removerDnsAntigo()
            let m = try await carregarGerente() ?? NETunnelProviderManager()
            let p = NETunnelProviderProtocol()
            p.providerBundleIdentifier = Self.extensao
            p.serverAddress = "Aliança"
            p.providerConfiguration = ["doh": "\(Api.dohBase)/\(dnsId)", "ips": [Api.ipDns]]
            p.disconnectOnSleep = false
            m.protocolConfiguration = p
            m.localizedDescription = "Aliança"
            m.isEnabled = true
            m.onDemandRules = [NEOnDemandRuleConnect()]   // reconecta sozinha, no Wi-Fi e no 4G/5G
            m.isOnDemandEnabled = true
            try await m.saveToPreferences()
            try await m.loadFromPreferences()              // exigido pelo iOS antes de ligar
            gerente = m
            try m.connection.startVPNTunnel()
            estado = .ligada
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            atualizarEstado()
        } catch {
            let ns = error as NSError
            if ns.domain == NEVPNErrorDomain && ns.code == NEVPNError.configurationReadWriteFailed.rawValue {
                estado = .erro("Para proteger o iPhone, toque em Ativar de novo e escolha Permitir.")
            } else {
                estado = .erro("Não consegui ligar a proteção. Toque em Ativar de novo. (\(ns.localizedDescription))")
            }
        }
    }

    // Religa sem perguntar nada (a configuração já foi permitida antes).
    func religar() async {
        if Api.demo != nil { estado = .ligada; return }
        guard let m = (try? await carregarGerente()) ?? nil else { estado = .naoInstalada; return }
        m.isEnabled = true
        m.isOnDemandEnabled = true
        try? await m.saveToPreferences()
        try? await m.loadFromPreferences()
        try? m.connection.startVPNTunnel()
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        atualizarEstado()
    }

    // Se o endereço gravado não for o deste aparelho (ex.: trocou de conta), regrava.
    func conferirEndereco(dnsId: String) async {
        if Api.demo != nil { return }
        guard let m = (try? await carregarGerente()) ?? nil,
              let atual = (m.protocolConfiguration as? NETunnelProviderProtocol)?.providerConfiguration?["doh"] as? String else { return }
        if atual != "\(Api.dohBase)/\(dnsId)" { await instalar(dnsId: dnsId) }
        else if m.connection.status != .connected && Religar.deveEstarLigada { await religar() }
    }

    func remover() async {
        if Api.demo != nil { estado = .naoInstalada; return }
        if let m = (try? await carregarGerente()) ?? nil {
            m.isOnDemandEnabled = false
            try? await m.saveToPreferences()
            m.connection.stopVPNTunnel()
            try? await m.removeFromPreferences()
        }
        gerente = nil
        await removerDnsAntigo()
        estado = .naoInstalada
    }

    // Versões de teste anteriores usavam a configuração de DNS (que exigia ir em Ajustes): limpa.
    private func removerDnsAntigo() async {
        let d = NEDNSSettingsManager.shared()
        try? await d.loadFromPreferences()
        if d.dnsSettings != nil { try? await d.removeFromPreferences() }
    }
}
