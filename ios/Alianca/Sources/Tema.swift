import SwiftUI

// Paletas do Aliança (mesmos valores do Tema.kt do Android).
// "Ele" = sálvia, "Ela" = rosa; cada uma em claro e escuro.
struct Paleta {
    let ground, card, line, ink, muted, accent, accentSoft, gold, goldSoft, bad, badSoft,
        track, action, onAction, tint, onTint, premium, onPremium, lineStrong,
        chamadaFundo, chamadaTitulo, chamadaTexto, chamadaRotulo, chamadaBotao: Color

    static func de(genero: String, escuro: Bool) -> Paleta {
        let ela = genero == "ela"
        if escuro {
            return Paleta(
                ground: .hex(0x0D2126), card: .hex(0x1F3136), line: .hex(0x38484C), ink: .hex(0xF5F4EF),
                muted: ela ? .hex(0xDCA5AF) : .hex(0x8EB797),
                accent: ela ? .hex(0xD597A3) : .hex(0x7CAC87),
                accentSoft: ela ? .hex(0x3A1E26) : .hex(0x1A3521),
                gold: .hex(0xC4A66A), goldSoft: .hex(0x3A2B0A), bad: .hex(0xF08A80), badSoft: .hex(0x3D2220),
                track: .hex(0x38484C),
                action: ela ? .hex(0xD597A3) : .hex(0x7CAC87), onAction: .hex(0x0D2126),
                tint: ela ? .hex(0x3A1E26) : .hex(0x1A3521), onTint: ela ? .hex(0xEFD3D8) : .hex(0xCFE0D2),
                premium: .hex(0xC4A66A), onPremium: .hex(0x0D2126),
                lineStrong: ela ? .hex(0xDCA5AF) : .hex(0x8EB797),
                chamadaFundo: .white,
                chamadaTitulo: ela ? .hex(0x6B3543) : .hex(0x2F4D36), chamadaTexto: ela ? .hex(0x8C4A5A) : .hex(0x44674C),
                chamadaRotulo: ela ? .hex(0xA8606F) : .hex(0x5A8364), chamadaBotao: ela ? .hex(0x6B3543) : .hex(0x2F4D36))
        }
        return Paleta(
            ground: .hex(0xF5F4EF), card: .hex(0xEDEDE8), line: .hex(0xDADBD8), ink: .hex(0x0D2126),
            muted: .hex(0x536063),
            accent: ela ? .hex(0x8C4A5A) : .hex(0x44674C),
            accentSoft: ela ? .hex(0xF6E8EB) : .hex(0xE8EFE9),
            gold: .hex(0x7D6433), goldSoft: .hex(0xF2ECE2), bad: .hex(0xA4442F), badSoft: .hex(0xF6E2DC),
            track: .hex(0xDADBD8),
            action: .hex(0x0D2126), onAction: .hex(0xF5F4EF),
            tint: ela ? .hex(0xD597A3) : .hex(0x7CAC87), onTint: .hex(0x0D2126),
            premium: .hex(0xC4A66A), onPremium: .hex(0x0D2126), lineStrong: .hex(0x536063),
            chamadaFundo: .white,
            chamadaTitulo: ela ? .hex(0x6B3543) : .hex(0x2F4D36), chamadaTexto: ela ? .hex(0x8C4A5A) : .hex(0x44674C),
            chamadaRotulo: ela ? .hex(0xA8606F) : .hex(0x5A8364), chamadaBotao: ela ? .hex(0x6B3543) : .hex(0x2F4D36))
    }
}

extension Color {
    static func hex(_ v: UInt32) -> Color {
        Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

private struct PaletaKey: EnvironmentKey { static let defaultValue = Paleta.de(genero: "ele", escuro: false) }
extension EnvironmentValues {
    var paleta: Paleta { get { self[PaletaKey.self] } set { self[PaletaKey.self] = newValue } }
}

// Fonte da marca (General Sans), com tamanho que acompanha o "Texto maior" do iPhone.
enum Fonte {
    static func regular(_ t: CGFloat) -> Font { .custom("GeneralSans-Regular", size: t, relativeTo: .body) }
    static func medium(_ t: CGFloat) -> Font { .custom("GeneralSans-Medium", size: t, relativeTo: .body) }
    static func semibold(_ t: CGFloat) -> Font { .custom("GeneralSans-Semibold", size: t, relativeTo: .headline) }
}
