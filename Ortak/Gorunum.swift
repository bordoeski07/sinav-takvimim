import SwiftUI

private func parca(_ h: UInt32) -> (Double, Double, Double) {
    (Double(h >> 16 & 255) / 255, Double(h >> 8 & 255) / 255, Double(h & 255) / 255)
}

extension Color {
    init(hex: UInt32) {
        let p = parca(hex)
        self.init(.sRGB, red: p.0, green: p.1, blue: p.2)
    }
    /// a renginden `oran` kadar, gerisi b
    static func karisim(_ a: UInt32, _ oran: Double, _ b: UInt32) -> Color {
        let x = parca(a), y = parca(b), k = 1 - oran
        return Color(.sRGB, red: x.0 * oran + y.0 * k, green: x.1 * oran + y.1 * k, blue: x.2 * oran + y.2 * k)
    }
}

struct Renkler: Equatable {
    var zemin, kart, yazi, soluk, cizgi, yumusak, vurgu, vurguYazi, serit, seritYazi: Color
    var koyu = false

    /// Etkinlik kutusunun zemini ve yazısı
    func kutu(_ t: Tur) -> Color { koyu ? Color(hex: t.hex) : .karisim(t.hex, 0.13, 0xFFFFFF) }
    func kutuYazi(_ t: Tur) -> Color { koyu ? .white : .karisim(t.hex, 0.72, 0x1B1B28) }
    func cubuk(_ t: Tur) -> Color { koyu ? .karisim(t.hex, 0.6, 0xFFFFFF) : .karisim(t.hex, 0.7, 0xFFFFFF) }

    static let koyuTema = Renkler(zemin: .init(hex: 0x191720), kart: .init(hex: 0x232029), yazi: .init(hex: 0xF3F0FA), soluk: .init(hex: 0xACA5BD), cizgi: .init(hex: 0x353140), yumusak: .init(hex: 0x2A2632), vurgu: .init(hex: 0xFFD02E), vurguYazi: .init(hex: 0x1D1A26), serit: .init(hex: 0x3F340B), seritYazi: .init(hex: 0xFFE79A), koyu: true)
}

enum Gorunum: String, CaseIterable, Identifiable {
    case bulut, lavanta, adacayi, seftali, klasik
    var id: String { rawValue }
    var ad: String {
        switch self {
        case .bulut: "Bulut"
        case .lavanta: "Lavanta"
        case .adacayi: "Adaçayı"
        case .seftali: "Şeftali"
        case .klasik: "Klasik"
        }
    }
    private static func r(_ z: UInt32, _ y: UInt32, _ s: UInt32, _ c: UInt32, _ u: UInt32, _ v: UInt32, _ se: UInt32, _ sy: UInt32) -> Renkler {
        Renkler(zemin: .init(hex: z), kart: .white, yazi: .init(hex: y), soluk: .init(hex: s), cizgi: .init(hex: c), yumusak: .init(hex: u), vurgu: .init(hex: v), vurguYazi: .white, serit: .init(hex: se), seritYazi: .init(hex: sy))
    }
    var acik: Renkler {
        switch self {
        case .bulut: Self.r(0xF7F9FC, 0x27323F, 0x566374, 0xE1E8F0, 0xE8EEF5, 0x3F6796, 0xE1EBF7, 0x274463)
        case .lavanta: Self.r(0xFDFCFF, 0x2E2740, 0x655E77, 0xECE7F6, 0xF2EEFB, 0x6A55A6, 0xE9E2FB, 0x3A2F5C)
        case .adacayi: Self.r(0xF7F9F5, 0x26332A, 0x56645A, 0xE0E8DD, 0xE9F0E6, 0x4C7056, 0xDDEADD, 0x2B4533)
        case .seftali: Self.r(0xFFFBF8, 0x3B2A23, 0x74615A, 0xF4E6DE, 0xFCEEE6, 0xA9573A, 0xFFE6D8, 0x55301F)
        case .klasik: Self.r(0xFFFFFF, 0x1D1A26, 0x625D70, 0xE4E1EA, 0xF5F3F8, 0x1D1A26, 0xFFD02E, 0x1D1A26)
        }
    }
    func renkler(koyu: Bool) -> Renkler { koyu ? .koyuTema : acik }
}

private struct RenkKey: EnvironmentKey { static let defaultValue = Gorunum.bulut.acik }
extension EnvironmentValues {
    var renk: Renkler {
        get { self[RenkKey.self] }
        set { self[RenkKey.self] = newValue }
    }
}
