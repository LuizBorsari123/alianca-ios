import Foundation
import Network
import NetworkExtension

// VPN local do Aliança — mesmo desenho do Android (AliancaVpn + Resolvedor), já validado:
// • o iPhone recebe um "DNS" falso (198.18.0.2) que existe só dentro desta VPN;
// • só esse endereço passa pela VPN (o resto da internet segue normal, sem desvio);
// • cada consulta de DNS que chega é enviada ao servidor do Aliança por DNS sobre HTTPS,
//   conectando pelo IP fixo (sem depender de DNS, evitando o "loop") e validando o
//   certificado pelo nome dns.aliança.app; a resposta volta para o iPhone.
final class PacketTunnelProvider: NEPacketTunnelProvider {
    static let ipServidor = "168.75.71.223"
    static let hostServidor = "dns.xn--aliana-0ua.app"
    static let ipVpn = "198.18.0.1"
    static let ipProxy = "198.18.0.2"

    private var caminho = "/dns-query"
    private let fila = DispatchQueue(label: "app.alianca.dns", attributes: .concurrent)
    private let travaCache = NSLock()
    private var cache: [Data: (resposta: Data, validade: Date)] = [:]

    override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
        let conf = (protocolConfiguration as? NETunnelProviderProtocol)?.providerConfiguration ?? [:]
        if let doh = conf["doh"] as? String, let u = URL(string: doh), !u.path.isEmpty { caminho = u.path }

        let ajustes = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
        let v4 = NEIPv4Settings(addresses: [Self.ipVpn], subnetMasks: ["255.255.255.255"])
        v4.includedRoutes = [NEIPv4Route(destinationAddress: Self.ipProxy, subnetMask: "255.255.255.255")]
        ajustes.ipv4Settings = v4
        let dns = NEDNSSettings(servers: [Self.ipProxy])
        dns.matchDomains = [""]              // todas as consultas vão para o DNS do Aliança
        ajustes.dnsSettings = dns
        ajustes.mtu = 1500
        setTunnelNetworkSettings(ajustes) { [weak self] erro in
            if erro == nil { self?.lerPacotes() }
            completionHandler(erro)
        }
    }

    override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
        completionHandler()
    }

    // ---------- pacotes ----------

    private func lerPacotes() {
        packetFlow.readPackets { [weak self] pacotes, protocolos in
            guard let self else { return }
            for (i, p) in pacotes.enumerated() where protocolos[i].int32Value == AF_INET {
                self.tratar(p)
            }
            self.lerPacotes()
        }
    }

    // IPv4 + UDP para a porta 53 → pergunta ao servidor → devolve a resposta.
    private func tratar(_ pacote: Data) {
        let b = [UInt8](pacote)
        guard b.count >= 28, b[0] >> 4 == 4, b[9] == 17 else { return }
        let ihl = Int(b[0] & 0x0F) * 4
        guard b.count >= ihl + 8 else { return }
        let portaDestino = Int(b[ihl + 2]) << 8 | Int(b[ihl + 3])
        guard portaDestino == 53 else { return }
        let ipOrigem = Array(b[12..<16]), ipDestino = Array(b[16..<20])
        let portaOrigem = Array(b[ihl..<(ihl + 2)])
        let consulta = Data(b[(ihl + 8)...])
        guard consulta.count >= 12 else { return }

        let devolver: (Data) -> Void = { [weak self] resposta in
            guard let self else { return }
            let pkt = Self.montarUDP(origem: ipDestino, destino: ipOrigem, portaOrigem: [0, 53],
                                     portaDestino: portaOrigem, dados: [UInt8](resposta))
            self.packetFlow.writePackets([pkt], withProtocols: [NSNumber(value: AF_INET)])
        }
        if let r = doCache(consulta) { devolver(r); return }
        fila.async { [weak self] in
            self?.perguntar(consulta, tentativa: 1) { resposta in
                guard let resposta, resposta.count >= 12 else { return }
                self?.guardar(consulta, resposta)
                devolver(resposta)
            }
        }
    }

    static func montarUDP(origem: [UInt8], destino: [UInt8], portaOrigem: [UInt8], portaDestino: [UInt8], dados: [UInt8]) -> Data {
        let total = 20 + 8 + dados.count
        var ip: [UInt8] = [0x45, 0, UInt8(total >> 8), UInt8(total & 0xFF), 0, 0, 0x40, 0, 64, 17, 0, 0]
        ip += origem + destino
        var soma: UInt32 = 0
        for i in stride(from: 0, to: 20, by: 2) { soma += UInt32(ip[i]) << 8 | UInt32(ip[i + 1]) }
        while soma >> 16 != 0 { soma = (soma & 0xFFFF) + (soma >> 16) }
        let ck = ~UInt16(soma)
        ip[10] = UInt8(ck >> 8); ip[11] = UInt8(ck & 0xFF)
        let udpLen = 8 + dados.count
        let udp: [UInt8] = portaOrigem + portaDestino + [UInt8(udpLen >> 8), UInt8(udpLen & 0xFF), 0, 0]  // checksum 0: permitido no IPv4
        return Data(ip + udp + dados)
    }

    // ---------- cache (respeita o ID de cada consulta) ----------

    private func doCache(_ consulta: Data) -> Data? {
        let chave = consulta.dropFirst(2)
        travaCache.lock(); defer { travaCache.unlock() }
        guard let item = cache[Data(chave)], item.validade > Date() else { return nil }
        var r = item.resposta
        r[r.startIndex] = consulta[consulta.startIndex]; r[r.startIndex + 1] = consulta[consulta.startIndex + 1]
        return r
    }

    private func guardar(_ consulta: Data, _ resposta: Data) {
        travaCache.lock(); defer { travaCache.unlock() }
        if cache.count > 2000 { cache.removeAll() }
        cache[Data(consulta.dropFirst(2))] = (resposta, Date().addingTimeInterval(60))
    }

    // ---------- DNS sobre HTTPS pelo IP fixo, validando o certificado pelo nome ----------

    private func perguntar(_ consulta: Data, tentativa: Int, concluir: @escaping (Data?) -> Void) {
        let tls = NWProtocolTLS.Options()
        sec_protocol_options_set_tls_server_name(tls.securityProtocolOptions, Self.hostServidor)
        sec_protocol_options_add_tls_application_protocol(tls.securityProtocolOptions, "http/1.1")
        let tcp = NWProtocolTCP.Options()
        tcp.connectionTimeout = 6
        let conexao = NWConnection(host: NWEndpoint.Host(Self.ipServidor), port: 443, using: NWParameters(tls: tls, tcp: tcp))

        var terminou = false
        let trava = NSLock()
        let fim: (Data?) -> Void = { [weak self] r in
            trava.lock()
            if terminou { trava.unlock(); return }
            terminou = true
            trava.unlock()
            conexao.cancel()
            if r == nil && tentativa < 2 { self?.perguntar(consulta, tentativa: tentativa + 1, concluir: concluir) }
            else { concluir(r) }
        }

        conexao.stateUpdateHandler = { estado in
            switch estado {
            case .ready:
                var req = Data("POST \(self.caminho) HTTP/1.1\r\nHost: \(Self.hostServidor)\r\nContent-Type: application/dns-message\r\nAccept: application/dns-message\r\nContent-Length: \(consulta.count)\r\nConnection: close\r\n\r\n".utf8)
                req.append(consulta)
                conexao.send(content: req, completion: .contentProcessed { erro in if erro != nil { fim(nil) } })
                Self.receber(conexao, acumulado: Data(), fim: fim)
            case .failed, .cancelled:
                fim(nil)
            default: break
            }
        }
        conexao.start(queue: fila)
        fila.asyncAfter(deadline: .now() + 8) { fim(nil) }
    }

    private static func receber(_ c: NWConnection, acumulado: Data, fim: @escaping (Data?) -> Void) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 65536) { dados, _, completo, erro in
            var tudo = acumulado
            if let dados { tudo.append(dados) }
            if let corpo = corpoHTTP(tudo) { fim(corpo); return }
            if completo || erro != nil { fim(corpoHTTP(tudo, aceitarSemTamanho: true)); return }
            receber(c, acumulado: tudo, fim: fim)
        }
    }

    // Devolve o corpo quando a resposta HTTP 200 chegou inteira.
    private static func corpoHTTP(_ d: Data, aceitarSemTamanho: Bool = false) -> Data? {
        guard let sep = d.range(of: Data("\r\n\r\n".utf8)) else { return nil }
        let cab = String(decoding: d[d.startIndex..<sep.lowerBound], as: UTF8.self)
        guard cab.hasPrefix("HTTP/1.1 200") || cab.hasPrefix("HTTP/1.0 200") else { return aceitarSemTamanho ? nil : (cab.isEmpty ? nil : Data()) }
        let corpo = d[sep.upperBound...]
        for linha in cab.split(separator: "\r\n") where linha.lowercased().hasPrefix("content-length:") {
            let n = Int(linha.split(separator: ":")[1].trimmingCharacters(in: .whitespaces)) ?? -1
            return corpo.count >= n && n >= 0 ? Data(corpo.prefix(n)) : nil
        }
        return aceitarSemTamanho ? Data(corpo) : nil
    }
}
