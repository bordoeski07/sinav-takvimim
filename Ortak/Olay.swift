import EventKit
import SwiftUI

let tr = Locale(identifier: "tr_TR")

/// Haftası pazartesi başlayan Türkçe takvim
let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.locale = tr
    c.firstWeekday = 2
    c.timeZone = .autoupdatingCurrent
    return c
}()

extension Date {
    var gun: Date { cal.startOfDay(for: self) }
    func ekle(gun n: Int) -> Date { cal.date(byAdding: .day, value: n, to: self) ?? self }
    func ekle(dakika n: Int) -> Date { addingTimeInterval(Double(n) * 60) }
    func gunFarki(_ d: Date) -> Int { cal.dateComponents([.day], from: gun, to: d.gun).day ?? 0 }
    var haftaBasi: Date { cal.dateInterval(of: .weekOfYear, for: self)?.start ?? gun }
    var dakika: Int { cal.component(.hour, from: self) * 60 + cal.component(.minute, from: self) }
    func yaz(_ kalip: String) -> String {
        let f = DateFormatter()
        f.locale = tr
        f.dateFormat = kalip
        return f.string(from: self)
    }
    var saat: String { yaz("HH:mm") }
    /// Bugün, Yarın ya da "19 Aralık Cumartesi"
    func gunAdi(_ simdi: Date = .now) -> String {
        switch simdi.gunFarki(self) {
        case 0: "Bugün"
        case 1: "Yarın"
        default: yaz("d MMMM EEEE")
        }
    }
}

func sade(_ s: String) -> String {
    s.replacingOccurrences(of: "ı", with: "i")
        .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US"))
        .trimmingCharacters(in: .whitespacesAndNewlines)
}

private func uyar(_ s: String, _ kalip: String) -> Bool { s.range(of: kalip, options: .regularExpression) != nil }

enum Tur: String, CaseIterable, Identifiable, Codable {
    case sinav, ders, calisma, odev, toplanti, kisisel
    var id: String { rawValue }

    var ad: String {
        switch self {
        case .sinav: "Sınav"
        case .ders: "Ders"
        case .calisma: "Çalışma"
        case .odev: "Ödev"
        case .toplanti: "Toplantı"
        case .kisisel: "Kişisel"
        }
    }
    /// Etkinliğin notuna yazılan etiket. Böylece widget ve Google Takvim tarafı da türü bilir.
    var etiket: String { "#" + ad.lowercased(with: tr) }

    var hex: UInt32 {
        switch self {
        case .sinav: 0xCF1D38
        case .ders: 0x2347C5
        case .calisma: 0x3A7A3C
        case .odev: 0xA04800
        case .toplanti: 0x0B696E
        case .kisisel: 0x75389A
        }
    }

    static func etiketten(_ not: String?) -> Tur? {
        guard let not, not.contains("#") else { return nil }
        let n = sade(not)
        return allCases.first { uyar(n, NSRegularExpression.escapedPattern(for: sade($0.etiket)) + "\\b") }
    }
    static func etiketsiz(_ not: String) -> String {
        var s = not
        for t in allCases { s = s.replacingOccurrences(of: t.etiket, with: "") }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    static func bul(_ baslik: String, _ not: String?) -> Tur { etiketten(not) ?? tahmin(baslik) }

    static func tahmin(_ baslik: String) -> Tur {
        let t = sade(baslik)
        if uyar(t, "calis|\\bcoz|\\bsorular|tekrar|prova|\\bkonu|^[^:]{3,30}: ") { return .calisma }
        if uyar(t, "toplanti|gorusme|meeting|randevu") { return .toplanti }
        if uyar(t, "teslim|\\bodev|son gun|deadline|essay|\\bproje") { return .odev }
        if uyar(t, "\\b(sinav|sinavi|midterm|final|finali|vize|vizesi|quiz|butunleme|exam)\\b") { return .sinav }
        if uyar(t, "^[a-z]{2,6} ?\\d{3}|\\bders|\\blab\\b") { return .ders }
        return .kisisel
    }
}

struct Olay: Identifiable, Hashable {
    let id: String
    var ekID: String = ""
    var baslik: String
    var yer = ""
    var not = ""
    var basla: Date
    var bitis: Date
    var tumGun = false
    var tur: Tur
    var tekrarli = false
    var duzenlenebilir = true
    var takvimID = ""

    var aralik: String { tumGun ? "Tüm gün" : "\(basla.saat)–\(bitis.saat)" }

    init(_ e: EKEvent) {
        ekID = e.eventIdentifier ?? UUID().uuidString
        id = "\(ekID)|\(Int(e.startDate.timeIntervalSince1970))"
        baslik = (e.title?.isEmpty == false ? e.title : nil) ?? "Adsız"
        yer = e.location ?? ""
        not = e.notes ?? ""
        basla = e.startDate
        bitis = max(e.endDate, e.startDate)
        tumGun = e.isAllDay
        tur = Tur.bul(baslik, e.notes)
        tekrarli = e.hasRecurrenceRules
        duzenlenebilir = e.calendar?.allowsContentModifications ?? false
        takvimID = e.calendar?.calendarIdentifier ?? ""
    }

    /// Etkinliğin göründüğü günler
    var gunler: [Date] {
        let ilk = basla.gun
        let son = (tumGun || bitis > basla ? bitis.addingTimeInterval(-1) : bitis).gun
        let n = min(max(ilk.gunFarki(son), 0), 60)
        return (0...n).map { ilk.ekle(gun: $0) }
    }
}

enum TakvimOku {
    static var izinli: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    static func olaylar(_ store: EKEventStore, _ a: Date, _ b: Date, gizli: Set<String> = []) -> [Olay] {
        guard izinli else { return [] }
        let L = store.calendars(for: .event).filter { $0.type != .birthday && !gizli.contains($0.calendarIdentifier) }
        guard !L.isEmpty else { return [] }
        var gorulen = Set<String>()
        return store.events(matching: store.predicateForEvents(withStart: a, end: b, calendars: L))
            .filter { $0.status != .canceled && $0.startDate != nil && $0.endDate != nil }
            .map(Olay.init)
            .filter { gorulen.insert($0.id).inserted }
            .sorted { ($0.basla, $0.baslik) < ($1.basla, $1.baslik) }
    }

    static func gunlere(_ L: [Olay]) -> [Date: [Olay]] {
        var s: [Date: [Olay]] = [:]
        for o in L { for g in o.gunler { s[g, default: []].append(o) } }
        return s.mapValues { $0.sorted { ($0.tumGun ? 0 : 1, $0.basla) < ($1.tumGun ? 0 : 1, $1.basla) } }
    }
}

func kalan(_ d: Date, _ simdi: Date = .now) -> String {
    let n = simdi.gunFarki(d)
    return n <= 0 ? "Bugün" : n == 1 ? "Yarın" : "\(n) gün"
}
