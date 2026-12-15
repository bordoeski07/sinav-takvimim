import EventKit
import SwiftUI
import WidgetKit

enum Tekrar: String, CaseIterable, Identifiable {
    case yok, gun, hafta, ikiHafta, ay, yil, ozel
    var id: String { rawValue }
    var ad: String {
        switch self {
        case .yok: "Yok"
        case .gun: "Her gün"
        case .hafta: "Her hafta"
        case .ikiHafta: "İki haftada bir"
        case .ay: "Her ay"
        case .yil: "Her yıl"
        case .ozel: "Özel"
        }
    }
    init(_ k: EKRecurrenceRule?) {
        guard let k else { self = .yok; return }
        let sade = (k.daysOfTheWeek?.count ?? 0) <= 1 && (k.daysOfTheMonth?.count ?? 0) <= 1 && k.setPositions == nil
        switch (k.frequency, k.interval) {
        case (.daily, 1) where sade: self = .gun
        case (.weekly, 1) where sade: self = .hafta
        case (.weekly, 2) where sade: self = .ikiHafta
        case (.monthly, 1) where sade: self = .ay
        case (.yearly, 1) where sade: self = .yil
        default: self = .ozel
        }
    }
    func kural(bitis: Date?) -> EKRecurrenceRule? {
        let f: EKRecurrenceFrequency
        switch self {
        case .yok, .ozel: return nil
        case .gun: f = .daily
        case .hafta, .ikiHafta: f = .weekly
        case .ay: f = .monthly
        case .yil: f = .yearly
        }
        return EKRecurrenceRule(recurrenceWith: f, interval: self == .ikiHafta ? 2 : 1, end: bitis.map { EKRecurrenceEnd(end: $0.gun.ekle(gun: 1).addingTimeInterval(-1)) })
    }
}

struct Taslak: Identifiable, Equatable {
    let id = UUID()
    var kaynak: Olay?
    var baslik = ""
    var tur: Tur?
    var tumGun = false
    var basla: Date
    var bitis: Date
    var yer = ""
    var not = ""
    var tekrar = Tekrar.yok
    var tekrarBitis: Date?
    var uyari: Int?
    var takvimID: String?
}

struct Bildiri: Identifiable {
    let id = UUID()
    var metin: String
    var geriAl: (() -> Void)?
}

@MainActor @Observable
final class Depo {
    @ObservationIgnored let store = EKEventStore()
    var izin = EKEventStore.authorizationStatus(for: .event)
    var hepsi: [Olay] = []
    var gunler: [Date: [Olay]] = [:]
    var bildiri: Bildiri?
    var takvimler: [EKCalendar] = []
    var gizli = Set(UserDefaults.standard.stringArray(forKey: "gizliTakvimler") ?? []) {
        didSet { UserDefaults.standard.set(Array(gizli), forKey: "gizliTakvimler"); Task { await yenile() } }
    }
    var hedefID = UserDefaults.standard.string(forKey: "hedefTakvim") {
        didSet { UserDefaults.standard.set(hedefID, forKey: "hedefTakvim") }
    }
    @ObservationIgnored private var izleyici: NSObjectProtocol?
    @ObservationIgnored private var sira = 0

    static let ilkAy = -12, sonAy = 24
    var izinli: Bool { izin == .fullAccess }

    func basla() async {
        if izin == .notDetermined { _ = try? await store.requestFullAccessToEvents() }
        izin = EKEventStore.authorizationStatus(for: .event)
        if izleyici == nil {
            izleyici = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
                Task { @MainActor in await self?.yenile() }
            }
        }
        #if DEBUG
        if izinli, CommandLine.arguments.contains("-ornek") { Ornek.kur(store) }
        #endif
        await yenile()
        if izinli { await Bildirim.izinIste() }
        await Bildirim.kur(hepsi)
    }

    func yenile() async {
        izin = EKEventStore.authorizationStatus(for: .event)
        guard izinli else { hepsi = []; gunler = [:]; return }
        sira += 1
        let benim = sira, store = store, gizli = gizli
        let ay = cal.dateInterval(of: .month, for: .now)!.start
        let a = cal.date(byAdding: .month, value: Self.ilkAy, to: ay)!.ekle(gun: -7), b = cal.date(byAdding: .month, value: Self.sonAy + 1, to: ay)!.ekle(gun: 7)
        let (L, G) = await Task.detached(priority: .userInitiated) {
            let L = TakvimOku.olaylar(store, a, b, gizli: gizli)
            return (L, TakvimOku.gunlere(L))
        }.value
        guard benim == sira else { return }          // daha yeni bir okuma var
        takvimler = store.calendars(for: .event).filter { $0.type != .birthday }.sorted { ($0.source.title, $0.title) < ($1.source.title, $1.title) }
        if L != hepsi { hepsi = L; gunler = G }
        WidgetCenter.shared.reloadAllTimelines()
        await Bildirim.kur(L)
    }

    // MARK: Takvimler

    var yazilabilir: [EKCalendar] { takvimler.filter(\.allowsContentModifications) }
    static func googleMi(_ k: EKCalendar) -> Bool {
        let s = ((k.source?.title ?? "") + " " + k.title).lowercased()
        return s.contains("gmail") || s.contains("google")
    }
    var google: EKCalendar? {
        let L = yazilabilir.filter(Self.googleMi)
        return L.first { $0.title.contains("@") } ?? L.first
    }
    /// Yeni etkinlikler: seçtiğin takvim, yoksa Google, yoksa iPhone'un varsayılanı
    var hedef: EKCalendar? {
        yazilabilir.first { $0.calendarIdentifier == hedefID } ?? google ?? store.defaultCalendarForNewEvents ?? yazilabilir.first
    }

    var sonrakiSinav: Olay? {
        let s = Date.now
        return hepsi.first { $0.tur == .sinav && ($0.tumGun ? $0.basla.gun >= s.gun : $0.bitis > s) }
    }

    // MARK: Yazma

    private func ek(_ o: Olay) -> EKEvent? {
        let L = store.calendars(for: .event)
        return store.events(matching: store.predicateForEvents(withStart: o.basla.ekle(dakika: -1), end: o.bitis.ekle(dakika: 1), calendars: L))
            .first { $0.eventIdentifier == o.ekID && abs($0.startDate.timeIntervalSince(o.basla)) < 1 }
    }

    func taslak(_ o: Olay) -> Taslak {
        var t = Taslak(kaynak: o, baslik: o.baslik, tur: Tur.etiketten(o.not), tumGun: o.tumGun, basla: o.basla, bitis: o.bitis, yer: o.yer, not: Tur.etiketsiz(o.not), takvimID: o.takvimID)
        if let e = ek(o) {
            t.tekrar = Tekrar(e.recurrenceRules?.first)
            t.tekrarBitis = e.recurrenceRules?.first?.recurrenceEnd?.endDate
            t.uyari = e.alarms?.first { $0.absoluteDate == nil && $0.relativeOffset <= 0 }.map { Int(-$0.relativeOffset / 60) }
        }
        return t
    }
    func yeniTaslak(_ d: Date, sure: Int = 60) -> Taslak {
        Taslak(basla: d, bitis: d.ekle(dakika: sure), takvimID: hedef?.calendarIdentifier)
    }

    private func doldur(_ e: EKEvent, _ t: Taslak, eski: Taslak?) {
        e.title = t.baslik.trimmingCharacters(in: .whitespacesAndNewlines)
        e.isAllDay = t.tumGun
        e.startDate = t.tumGun ? t.basla.gun : t.basla
        e.endDate = t.tumGun ? max(t.bitis, t.basla).gun : max(t.bitis, t.basla)
        if t.yer != eski?.yer ?? "" { e.location = t.yer.isEmpty ? nil : t.yer }
        if t.not != eski?.not ?? "" || t.tur != eski?.tur {
            let n = [t.not, t.tur?.etiket ?? ""].filter { !$0.isEmpty }.joined(separator: "\n")
            e.notes = n.isEmpty ? nil : n
        }
        if let k = yazilabilir.first(where: { $0.calendarIdentifier == t.takvimID }) ?? (eski == nil ? hedef : nil), e.calendar?.calendarIdentifier != k.calendarIdentifier { e.calendar = k }
        // Dokunulmayan tekrar ve uyarılar olduğu gibi kalır
        if t.tekrar != eski?.tekrar ?? .yok || t.tekrarBitis?.gun != eski?.tekrarBitis?.gun, t.tekrar != .ozel {
            e.recurrenceRules = t.tekrar.kural(bitis: t.tekrarBitis).map { [$0] }
        }
        if t.uyari != eski?.uyari { e.alarms = t.uyari.map { [EKAlarm(relativeOffset: Double(-$0 * 60))] } }
    }

    @discardableResult
    func kaydet(_ t: Taslak, sonrakiler: Bool = false, haber: Bool = true) -> Bool {
        do {
            let e: EKEvent, eski: Taslak?
            if let k = t.kaynak {
                guard let x = ek(k) else { throw CocoaError(.fileNoSuchFile) }
                e = x; eski = taslak(k)
            } else {
                e = EKEvent(eventStore: store); eski = nil
            }
            doldur(e, t, eski: eski)
            guard e.calendar != nil else { bildir("Yazılabilir bir takvim yok. iPhone Ayarlar'dan bir takvim hesabı ekle."); return false }
            try store.save(e, span: sonrakiler ? .futureEvents : .thisEvent, commit: true)
            if haber { bildir(t.kaynak == nil ? "Eklendi" : "Kaydedildi") }
            Task { await yenile() }
            return true
        } catch {
            store.reset()
            bildir("Kaydedilemedi: \(error.localizedDescription)")
            Task { await yenile() }
            return false
        }
    }

    /// Sürükleyerek taşıma ve uzatma
    func tasi(_ o: Olay, basla: Date, bitis: Date) {
        guard basla != o.basla || bitis != o.bitis, let e = ek(o) else { return }
        e.startDate = basla; e.endDate = bitis
        do {
            try store.save(e, span: .thisEvent, commit: true)
            // Yeni hâlini hemen göster, okuma arkadan gelir
            var y = o
            y.basla = basla; y.bitis = bitis
            gunler[o.basla.gun] = gunler[o.basla.gun]?.map { $0.id == o.id ? y : $0 }
            let id = e.eventIdentifier
            bildir(o.tekrarli ? "Yalnızca bu gün taşındı" : "\(basla.saat)–\(bitis.saat)") { [weak self] in
                guard let self, let x = self.hepsi.first(where: { $0.ekID == id && $0.basla == basla }), let g = self.ek(x) else { return }
                g.startDate = o.basla; g.endDate = o.bitis
                try? self.store.save(g, span: .thisEvent, commit: true)
                Task { await self.yenile() }
            }
        } catch { store.reset(); bildir("Taşınamadı: \(error.localizedDescription)") }
        Task { await yenile() }
    }

    func sil(_ o: Olay, sonrakiler: Bool = false) {
        guard let e = ek(o) else { return }
        var yedek = taslak(o)
        yedek.kaynak = nil
        do {
            try store.remove(e, span: sonrakiler ? .futureEvents : .thisEvent, commit: true)
            bildir("Silindi", geriAl: o.tekrarli ? nil : { [weak self] in self?.kaydet(yedek, haber: false) })
        } catch { store.reset(); bildir("Silinemedi: \(error.localizedDescription)") }
        Task { await yenile() }
    }

    func bildir(_ m: String, geriAl: (() -> Void)? = nil) {
        withAnimation(.snappy) { bildiri = Bildiri(metin: m, geriAl: geriAl) }
    }
}

#if DEBUG
/// Simülatör testleri için örnek veriler
enum Ornek {
    static func kur(_ s: EKEventStore) {
        for k in s.calendars(for: .event) where k.title == "Örnek" { try? s.removeCalendar(k, commit: true) }
        let k = EKCalendar(for: .event, eventStore: s)
        k.title = "Örnek"
        k.source = s.defaultCalendarForNewEvents?.source ?? s.sources.first { $0.sourceType == .local }
        do { try s.saveCalendar(k, commit: true) } catch { print("ORNEK HATA", error); return }
        func e(_ g: Int, _ b: String, _ a: String?, _ z: String? = nil, yer: String? = nil, hafta: Bool = false) {
            let x = EKEvent(eventStore: s), d = Date.now.gun.ekle(gun: g)
            func t(_ q: String) -> Date { let p = q.split(separator: ":").map { Int($0)! }; return d.ekle(dakika: p[0] * 60 + p[1]) }
            x.title = b; x.calendar = k; x.location = yer
            if let a, let z { x.startDate = t(a); x.endDate = t(z) } else { x.isAllDay = true; x.startDate = d; x.endDate = d }
            if hafta { x.recurrenceRules = [Tekrar.hafta.kural(bitis: d.ekle(gun: 120))!] }
            try? s.save(x, span: .thisEvent, commit: false)
        }
        e(0, "FIZ102", "08:30", "09:40", yer: "A101", hafta: true)
        e(0, "MAT101", "10:00", "11:10", yer: "B204", hafta: true)
        e(0, "Spor", "16:00", "17:10", hafta: true)
        e(0, "Kulüp toplantısı", "18:30", "19:30")
        e(0, "Matematik çalış", "19:00", "21:30")
        e(0, "Kitap oku", "22:30", "23:30")
        e(1, "KIM101", "10:00", "11:10", hafta: true)
        e(1, "Matematik: eski sorular", "17:00", "19:00")
        e(2, "MAT101 2. midterm", "19:00", "21:00", yer: "Amfi 2")
        e(4, "FIZ102 final", "11:45", "14:45", yer: "Z50")
        e(6, "Proje teslimi", nil)
        e(9, "KIM101 quiz", "09:00", "09:30")
        e(-5, "Diş randevusu", "14:00", "15:00")
        try? s.commit()
    }
}
#endif
