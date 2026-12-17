import NetworkExtension

// VPN local do Aliança (igual ao Android): não passa tráfego por servidor nenhum.
// Só troca o DNS do iPhone pelo DNS criptografado (DNS sobre HTTPS) do Aliança,
// que bloqueia conteúdo adulto. Nenhuma rota é capturada, então o tráfego segue normal.
final class PacketTunnelProvider: NEPacketTunnelProvider {
    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        let conf = (protocolConfiguration as? NETunnelProviderProtocol)?.providerConfiguration ?? [:]
        let url = conf["doh"] as? String ?? "https://dns.xn--aliana-0ua.app/dns-query"
        let ips = conf["ips"] as? [String] ?? []

        let ajustes = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
        let dns = NEDNSOverHTTPSSettings(servers: ips)
        dns.serverURL = URL(string: url)
        dns.matchDomains = [""]          // vale para todos os domínios
        ajustes.dnsSettings = dns
        let v4 = NEIPv4Settings(addresses: ["198.18.0.1"], subnetMasks: ["255.255.255.255"])
        v4.includedRoutes = []           // não captura tráfego: só o DNS muda
        ajustes.ipv4Settings = v4
        ajustes.mtu = 1500
        setTunnelNetworkSettings(ajustes) { erro in completionHandler(erro) }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        completionHandler()
    }
}
