import StoreKit
import SwiftUI

// Assinatura pela App Store (StoreKit 2). A compra é conferida no servidor do Aliança,
// que libera a proteção e avisa o cônjuge se a renovação for cancelada.
@MainActor
final class Loja: ObservableObject {
    static let produtoId = "app.alianca.ios.mensal"
    @Published var produto: Product?
    @Published var temTeste = false
    @Published var comprando = false
    @Published var erro: String?

    private var escuta: Task<Void, Never>?

    init() {
        if Api.demo != nil { return }
        // Renovações, reembolsos e compras aprovadas depois (ex.: "Pedir para comprar").
        escuta = Task.detached { [weak self] in
            for await r in StoreKit.Transaction.updates { await self?.tratar(r) }
        }
    }

    deinit { escuta?.cancel() }

    var preco: String { produto?.displayPrice ?? "R$ 9,90" }

    func carregar() async {
        if Api.demo != nil { temTeste = true; return }
        do {
            produto = try await Product.products(for: [Self.produtoId]).first
            if let s = produto?.subscription {
                let elegivel = await s.isEligibleForIntroOffer
                temTeste = s.introductoryOffer?.paymentMode == .freeTrial && elegivel
            }
        } catch { erro = "Não consegui falar com a App Store. Tente de novo." }
    }

    func comprar(token: String?) async -> Bool {
        guard let produto else { await carregar(); return false }
        comprando = true; defer { comprando = false }
        do {
            var opcoes: Set<Product.PurchaseOption> = []
            if let token, let c = try? await Api.get("/billing/apple/conta", token), let uuid = UUID(uuidString: c.s("conta")) {
                opcoes.insert(.appAccountToken(uuid))
            }
            Api.funil("pagamento_tocou", token: token)
            switch try await produto.purchase(options: opcoes) {
            case .success(let r): let ok = await tratar(r); Api.funil(ok ? "pagamento_ok" : "pagamento_erro", token: token); return ok
            case .pending: erro = "A compra está aguardando aprovação. Assim que for aprovada, a proteção liga."; Api.funil("pagamento_pendente", token: token); return false
            case .userCancelled: Api.funil("pagamento_desistiu", token: token); return false
            @unknown default: return false
            }
        } catch { erro = "A compra não foi concluída. \(error.localizedDescription)"; Api.funil("pagamento_erro", error.localizedDescription, token: token); return false }
    }

    // Restaurar compras (troca de aparelho ou reinstalação).
    func restaurar() async {
        try? await AppStore.sync()
        await conferirAssinaturaAtual(soDestaConta: false) // pedido explícito: vale qualquer compra deste Apple ID
    }

    // Ao abrir o app: manda ao servidor a assinatura vigente (rede de segurança). Só a compra feita
    // por ESTA conta do Aliança (appAccountToken): sem isso, a assinatura de um Apple ID passaria
    // sozinha para qualquer conta que entrasse no mesmo iPhone (e a revisão da Apple nunca veria a
    // tela de assinatura numa conta com assinatura vencida).
    func conferirAssinaturaAtual(soDestaConta: Bool = true) async {
        if Api.demo != nil { return }
        var minha: UUID? = nil
        if soDestaConta {
            guard let token = Chaveiro.ler(), let c = try? await Api.get("/billing/apple/conta", token), let u = UUID(uuidString: c.s("conta")) else { return }
            minha = u
        }
        for await r in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let t) = r, t.productID == Self.produtoId else { continue }
            if let minha, t.appAccountToken != minha { continue }
            await enviar(jws: r.jwsRepresentation)
        }
    }

    @discardableResult
    private func tratar(_ r: VerificationResult<StoreKit.Transaction>) async -> Bool {
        guard case .verified(let t) = r else { erro = "A App Store não confirmou a compra."; return false }
        // Renovação/atualização de uma compra de OUTRA conta do Aliança neste iPhone: não associa aqui.
        if let dono = t.appAccountToken, let token = Chaveiro.ler(), let c = try? await Api.get("/billing/apple/conta", token),
           let minha = UUID(uuidString: c.s("conta")), dono != minha { await t.finish(); return false }
        let ok = await enviar(jws: r.jwsRepresentation)
        if ok { await t.finish() }
        return ok
    }

    @discardableResult
    private func enviar(jws: String) async -> Bool {
        guard let token = Chaveiro.ler() else { return false }
        var corpo: JSON = ["transacao": jws]
        if let status = try? await produto?.subscription?.status.first, case .verified = status.renewalInfo {
            corpo["renovacao"] = status.renewalInfo.jwsRepresentation
        }
        do { _ = try await Api.post("/billing/apple/confirmar", corpo, token); return true }
        catch { erro = error.localizedDescription; return false }
    }
}
