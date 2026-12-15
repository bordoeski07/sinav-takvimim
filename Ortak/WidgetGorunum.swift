import SwiftUI

struct WidgetVeri {
    var simdi: Date
    var izinli = true
    var gunler: [(gun: Date, olaylar: [Olay])] = []
    var sinav: Olay?

    /// Biten etkinlikler düşer, bugünden başlayarak dolu günler sıralanır
    static func kur(_ L: [Olay], simdi: Date) -> WidgetVeri {
        let g = TakvimOku.gunlere(L.filter { $0.tumGun || $0.bitis > simdi })
        let gunler = (0..<14).map { simdi.gun.ekle(gun: $0) }.compactMap { d in g[d].map { (gun: d, olaylar: $0) } }
        let sinav = L.filter { $0.tur == .sinav && ($0.tumGun ? $0.basla.gun >= simdi.gun : $0.bitis > simdi) }.min { $0.basla < $1.basla }
        return WidgetVeri(simdi: simdi, gunler: gunler, sinav: sinav)
    }
}

func gunBaglantisi(_ d: Date) -> URL { URL(string: "sinavlarim://gun/\(d.yaz("yyyy-MM-dd"))")! }

/// 4x4 widget'ın içi. Uygulama da aynı görünümü önizlemede kullanır.
struct WidgetIci: View {
    let veri: WidgetVeri
    @Environment(\.renk) private var r

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: -2) {
                    Text(veri.simdi.yaz("EEEE")).font(.system(size: 14, weight: .semibold)).foregroundStyle(r.vurgu)
                    Text(veri.simdi.yaz("d")).font(.system(size: 42, weight: .semibold)).foregroundStyle(r.yazi)
                }
                .fixedSize()
                if let s = veri.sinav {
                    Link(destination: gunBaglantisi(s.basla)) { sinavKarti(s) }
                } else {
                    Spacer()
                }
            }
            if !veri.izinli {
                bos("Takvim izni gerekiyor", "Sınavlarım'ı aç ve takvim erişimine izin ver.")
            } else if veri.gunler.isEmpty {
                bos("Önümüzdeki iki hafta boş", "Yeni etkinlik eklemek için dokun.")
            } else {
                liste
            }
        }
        .fontDesign(.rounded)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func sinavKarti(_ s: Olay) -> some View {
        HStack(spacing: 10) {
            Text(kalan(s.basla, veri.simdi)).font(.system(size: 20, weight: .bold)).fixedSize()
            VStack(alignment: .leading, spacing: 1) {
                Text(s.baslik).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text([s.basla.yaz("d MMM EEE"), s.tumGun ? "" : s.basla.saat].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: 12)).opacity(0.8).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(r.seritYazi)
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(r.serit, in: .rect(cornerRadius: 16))
    }

    private func bos(_ a: String, _ b: String) -> some View {
        VStack(spacing: 4) {
            Text(a).font(.system(size: 16, weight: .semibold)).foregroundStyle(r.yazi)
            Text(b).font(.system(size: 13)).foregroundStyle(r.soluk).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private struct Satir: Identifiable { let id: String; let gun: Date; let olay: Olay?; var fazla = 0 }

    private func satirlar(_ boy: CGFloat) -> [Satir] {
        var yer = Double(boy), s: [Satir] = []
        for (g, L) in veri.gunler {
            guard yer >= 22 + 27 else { break }
            s.append(Satir(id: "g\(g.timeIntervalSince1970)", gun: g, olay: nil)); yer -= 22
            for (i, o) in L.enumerated() {
                let kalanAdet = L.count - i
                if yer < 27 || (yer < 54 && kalanAdet > 1) {
                    if yer >= 18 { s.append(Satir(id: "f\(g.timeIntervalSince1970)", gun: g, olay: nil, fazla: kalanAdet)) }
                    yer = 0
                    break
                }
                s.append(Satir(id: "\(g.timeIntervalSince1970)\(o.id)", gun: g, olay: o)); yer -= 27
            }
        }
        return s
    }

    private var liste: some View {
        GeometryReader { g in satirListesi(satirlar(g.size.height)) }
    }
    private func satirListesi(_ L: [Satir]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(L) { s in
                Link(destination: gunBaglantisi(s.gun)) {
                    if let o = s.olay {
                        HStack(spacing: 8) {
                            Capsule().fill(r.cubuk(o.tur)).frame(width: 4, height: 18)
                            Text(o.tumGun || o.basla.gun != s.gun ? "Gün" : o.basla.saat).font(.system(size: 13, weight: .medium)).monospacedDigit().foregroundStyle(r.soluk).frame(width: 42, alignment: .leading)
                            Text(o.baslik).font(.system(size: 14, weight: o.tur == .sinav ? .semibold : .medium)).foregroundStyle(r.yazi).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .frame(height: 27)
                    } else if s.fazla > 0 {
                        Text("\(s.fazla) etkinlik daha").font(.system(size: 12)).foregroundStyle(r.soluk).frame(height: 18)
                    } else {
                        Text(s.gun.gunAdi(veri.simdi)).font(.system(size: 12, weight: .semibold)).foregroundStyle(r.soluk).frame(height: 22)
                    }
                }
            }
        }
    }
}

/// 2x2 widget'ın içi: tarih, sınava kalan gün ve sıradaki iki etkinlik
struct KucukWidgetIci: View {
    let veri: WidgetVeri
    @Environment(\.renk) private var r

    private var siradaki: [(gun: Date, olay: Olay)] {
        var gorulen = Set<String>()
        return Array(veri.gunler.flatMap { g in g.olaylar.map { (gun: g.gun, olay: $0) } }.filter { gorulen.insert($0.olay.id).inserted }.prefix(2))
    }
    private func zaman(_ g: Date, _ o: Olay) -> String {
        let n = veri.simdi.gunFarki(g)
        let gun = n == 0 ? "" : n == 1 ? "Yarın" : g.yaz("d MMM")
        let saat = o.tumGun || o.basla.gun != g ? (n == 0 ? "Tüm gün" : "") : n == 0 ? o.aralik : o.basla.saat
        return [gun, saat].filter { !$0.isEmpty }.joined(separator: " ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 6) {
                VStack(alignment: .leading, spacing: -3) {
                    Text(veri.simdi.yaz("EEE")).font(.system(size: 12, weight: .semibold)).foregroundStyle(r.vurgu)
                    Text(veri.simdi.yaz("d")).font(.system(size: 31, weight: .semibold)).foregroundStyle(r.yazi)
                }
                .fixedSize()
                Spacer(minLength: 0)
                if let s = veri.sinav {
                    VStack(spacing: -1) {
                        Text(kalan(s.basla, veri.simdi)).font(.system(size: 16, weight: .bold))
                        Text("sınav").font(.system(size: 10.5, weight: .medium)).opacity(0.8)
                    }
                    .lineLimit(1).fixedSize()
                    .foregroundStyle(r.seritYazi).padding(.horizontal, 10).padding(.vertical, 6)
                    .background(r.serit, in: .rect(cornerRadius: 13))
                }
            }
            if !veri.izinli {
                Text("Uygulamayı açıp takvim izni ver").font(.system(size: 13, weight: .medium)).foregroundStyle(r.soluk)
            } else if siradaki.isEmpty {
                Text("Önümüzdeki iki hafta boş").font(.system(size: 13, weight: .medium)).foregroundStyle(r.soluk)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(siradaki, id: \.olay.id) { s in
                        HStack(spacing: 7) {
                            Capsule().fill(r.cubuk(s.olay.tur)).frame(width: 3.5, height: 28)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(s.olay.baslik).font(.system(size: 13, weight: .semibold)).foregroundStyle(r.yazi)
                                Text(zaman(s.gun, s.olay)).font(.system(size: 11.5, weight: .medium)).monospacedDigit().foregroundStyle(r.soluk)
                            }
                            .lineLimit(1)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .fontDesign(.rounded)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
