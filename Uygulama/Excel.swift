import JavaScriptCore
import SwiftUI

struct ExcelSinav: Codable, Hashable, Identifiable {
    var title: String, date: String, start: String?, end: String?, place: String?, cls: String?, note: String?, type: String?
    var id: String { "\(date)|\(start ?? "")|\(title)|\(cls ?? "")" }
    var tarih: Date? { tarihOku(date, start) }
    var baslik: String {
        guard let type, !type.isEmpty, !sade(title + " " + (note ?? "")).contains(sade(type)) else { return title }
        return "\(title) (\(type))"
    }
}
struct ExcelSonuc: Hashable { var ad: String; var sinavlar: [ExcelSinav] }

func tarihOku(_ g: String, _ s: String?) -> Date? {
    let a = g.split(separator: "-").compactMap { Int($0) }
    guard a.count == 3, let d = cal.date(from: DateComponents(year: a[0], month: a[1], day: a[2])) else { return nil }
    let b = (s ?? "").split(separator: ":").compactMap { Int($0) }
    return b.count == 2 ? d.ekle(dakika: b[0] * 60 + b[1]) : d
}

/// Önceki sürümün okul dosyası okuyucusu (parser.js) aynen kullanılır
enum Excel {
    static func oku(_ d: Data, ad: String) -> [ExcelSinav]? {
        guard let c = JSContext(), let x = kod("xlsx.full.min"), let p = kod("parser") else { return nil }
        c.exceptionHandler = { _, e in print("JS", e?.toString() ?? "") }
        c.evaluateScript("var global=this,window=undefined;")
        c.evaluateScript(x)
        c.evaluateScript(p)
        c.setObject(d.base64EncodedString(), forKeyedSubscript: "B64" as NSString)
        c.setObject(ad, forKeyedSubscript: "AD" as NSString)
        let s = c.evaluateScript("""
        (()=>{const A='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/',T={};for(let i=0;i<64;i++)T[A[i]]=i;
        const s=B64.replace(/=+$/,''),u=new Uint8Array(Math.floor(s.length*3/4));let n=0,b=0,k=0;
        for(const h of s){b=b<<6|T[h];n+=6;if(n>=8){n-=8;u[k++]=b>>n&255}}
        return JSON.stringify(Sinav.book(XLSX,u,AD).flatMap(s=>s.exams.map(e=>({...e,type:e.type||s.type}))))})()
        """)
        guard let s, s.isString, let v = s.toString().data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode([ExcelSinav].self, from: v)
    }
    private static func kod(_ ad: String) -> String? {
        Bundle.main.url(forResource: ad, withExtension: "js").flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }
}

struct ExcelEkrani: View {
    let sonuc: ExcelSonuc
    let bitti: () -> Void
    @Environment(Depo.self) private var depo
    @Environment(\.renk) private var r
    @AppStorage("derslerim") private var dersler = ""
    @State private var secili = Set<String>()
    @State private var ara = ""

    private func benim(_ s: ExcelSinav) -> Bool {
        dersler.split(separator: ",").map { sade(String($0)).replacingOccurrences(of: " ", with: "") }.contains { $0.count > 1 && sade(s.title).replacingOccurrences(of: " ", with: "").contains($0) }
    }
    private var gorunen: [ExcelSinav] {
        let q = sade(ara)
        let L = sonuc.sinavlar.filter { q.isEmpty || sade("\($0.title) \($0.place ?? "") \($0.cls ?? "")").contains(q) }
        return Array((L.filter(benim) + L.filter { !benim($0) }).prefix(300))
    }

    var body: some View {
        List {
            Section { TextField("Derslerim, örneğin: MAT101, FIZ102", text: $dersler).autocorrectionDisabled() } footer: { Text("\(sonuc.sinavlar.count) sınav bulundu. Derslerin en üste gelir ve seçilir.") }.listRowBackground(r.kart)
            ForEach(gorunen) { s in
                Button { if !secili.insert(s.id).inserted { secili.remove(s.id) } } label: {
                    HStack(spacing: 12) {
                        Image(systemName: secili.contains(s.id) ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(secili.contains(s.id) ? r.vurgu : r.soluk)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.baslik).font(.system(size: 16, weight: .semibold)).foregroundStyle(r.yazi)
                            Text([s.tarih?.yaz("d MMMM yyyy EEEE") ?? s.date, s.start ?? "", s.place ?? "", s.cls ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: 13)).foregroundStyle(r.soluk)
                        }
                    }
                }
            }
            .listRowBackground(r.kart)
        }
        .scrollContentBackground(.hidden).background(r.zemin)
        .searchable(text: $ara, prompt: "Listede ara")
        .navigationTitle("Sınavlarını seç").navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            Button { ekle() } label: {
                Text(secili.isEmpty ? "Sınav seç" : "\(secili.count) sınavı ekle").font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 52)
                    .background(r.vurgu.opacity(secili.isEmpty ? 0.4 : 1), in: .capsule).foregroundStyle(r.vurguYazi)
            }
            .buttonStyle(Yumusak()).disabled(secili.isEmpty).padding(.horizontal, 20).padding(.bottom, 8)
        }
        .onAppear(perform: sec).onChange(of: dersler) { sec() }
    }

    private func sec() { secili = Set(sonuc.sinavlar.filter(benim).map(\.id)) }

    private func ekle() {
        var yeni = 0, guncel = 0
        for s in sonuc.sinavlar where secili.contains(s.id) {
            guard let d = s.tarih else { continue }
            let saatli = !(s.start ?? "").isEmpty
            // Dosya yeniden yüklenirse aynı sınav çoğalmaz, tarihi değiştiyse güncellenir
            let ayni = depo.hepsi.filter { $0.tur == .sinav && $0.basla > .now && sade($0.baslik) == sade(s.baslik) }
            if ayni.contains(where: { $0.basla == d }) { continue }
            let ikiz = sonuc.sinavlar.filter { sade($0.baslik) == sade(s.baslik) && secili.contains($0.id) }.count > 1
            var t = ayni.count == 1 && !ikiz && ayni[0].duzenlenebilir ? depo.taslak(ayni[0]) : depo.yeniTaslak(d)
            t.kaynak == nil ? (yeni += 1) : (guncel += 1)
            t.baslik = s.baslik; t.tur = .sinav; t.tumGun = !saatli; t.basla = d
            let son = tarihOku(s.date, s.end)
            t.bitis = saatli ? (son.map { $0 > d ? $0 : d.ekle(dakika: 120) } ?? d.ekle(dakika: 120)) : d
            t.yer = s.place ?? t.yer
            if t.kaynak == nil { t.not = [s.cls ?? "", s.note ?? ""].filter { !$0.isEmpty }.joined(separator: " · ") }
            if !depo.kaydet(t, haber: false) { return }
        }
        depo.bildir(yeni + guncel == 0 ? "Hepsi zaten takvimde" : "\(yeni) sınav eklendi" + (guncel > 0 ? ", \(guncel) tanesi güncellendi" : ""))
        bitti()
    }
}

/// İlk sürümün (web) yedek dosyası
enum Yedek {
    @MainActor static func yukle(_ d: Data, _ depo: Depo) -> Int? {
        guard let k = try? JSONSerialization.jsonObject(with: d) as? [String: Any], k["takvimYedegi"] != nil, let L = k["kayitlar"] as? [String: Any] else { return nil }
        let turler: [String: Tur] = ["sinav": .sinav, "ders": .ders, "odev": .odev, "toplanti": .toplanti, "kisisel": .kisisel, "tatil": .kisisel]
        var n = 0
        for (yol, v) in L where yol.hasPrefix("events/") {
            guard let e = v as? [String: Any], let g = e["date"] as? String else { continue }
            let s = e["start"] as? String
            guard let a = tarihOku(g, s) else { continue }
            var t = depo.yeniTaslak(a)
            t.baslik = e["title"] as? String ?? "Adsız"
            if depo.hepsi.contains(where: { $0.basla == a && sade($0.baslik) == sade(t.baslik) }) { continue }
            let tur = turler[e["kind"] as? String ?? ""] ?? .kisisel
            t.tur = Tur.tahmin(t.baslik) == tur ? nil : tur
            t.tumGun = s == nil
            let son = tarihOku(e["endDate"] as? String ?? g, s == nil ? nil : e["end"] as? String)
            t.bitis = son.map { $0 > a ? $0 : s == nil ? a : a.ekle(dakika: 60) } ?? a.ekle(dakika: 60)
            t.yer = e["place"] as? String ?? ""
            t.not = e["note"] as? String ?? ""
            t.tekrar = ["gun": .gun, "hafta": .hafta, "ay": .ay, "yil": .yil][e["repeat"] as? String ?? ""] ?? .yok
            if let u = e["until"] as? String { t.tekrarBitis = tarihOku(u, nil) }
            t.uyari = (e["remind"] as? String).flatMap { Int($0) }
            if depo.kaydet(t, haber: false) { n += 1 }
        }
        return n
    }
}
