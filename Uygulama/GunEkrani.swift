import SwiftUI

struct GunEkrani: View {
    let ilkGun: Date
    @Environment(Depo.self) private var depo
    @Environment(\.renk) private var r
    @State private var secili: Date?
    @State private var hafta: Date?
    @State private var taslak: Taslak?

    private let gunler: [Date]
    private let haftalar: [Date]

    init(ilkGun: Date) {
        self.ilkGun = ilkGun
        let b = ilkGun.haftaBasi
        haftalar = (-60...60).map { b.ekle(gun: $0 * 7) }
        gunler = (-420...420).map { ilkGun.ekle(gun: $0) }
        _secili = State(initialValue: ilkGun)
        _hafta = State(initialValue: b)
    }
    private var gun: Date { secili ?? ilkGun }

    var body: some View {
        VStack(spacing: 0) {
            haftaSeridi
            Text(gun.yaz("d MMMM EEEE")).font(.system(size: 15, weight: .medium)).foregroundStyle(r.soluk)
                .contentTransition(.opacity).animation(.easeOut(duration: 0.15), value: gun)
                .padding(.top, 2).padding(.bottom, 8)
                .accessibilityIdentifier("gunBasligi")
            Rectangle().fill(r.cizgi).frame(height: 0.5)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(gunler, id: \.self) { g in
                        GunSayfasi(gun: g, olaylar: depo.gunler[g] ?? [], ac: { taslak = depo.taslak($0) }, ekle: { taslak = depo.yeniTaslak($0, sure: $1) })
                            .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $secili)
            .scrollIndicators(.hidden)
        }
        .background(r.zemin)
        .navigationTitle(gun.yaz("LLLL yyyy"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if gun != Date.now.gun { Button("Bugün") { git(.now.gun) } }
                Button { taslak = depo.yeniTaslak(bosSaat()) } label: { Image(systemName: "plus") }.accessibilityLabel("Bu güne ekle")
            }
        }
        .sheet(item: $taslak) { DuzenleEkrani(ilk: $0).modifier(Boya()) }
        .onChange(of: secili) { _, y in
            if let y, y.haftaBasi != hafta { withAnimation(.smooth) { hafta = y.haftaBasi } }
        }
        .sensoryFeedback(.selection, trigger: secili)
    }

    private func git(_ d: Date) {
        guard gunler.contains(d) else { return }
        // Uzak günlere kayarak değil doğrudan gidilir
        if abs(gun.gunFarki(d)) > 7 { secili = d } else { withAnimation(.smooth(duration: 0.35)) { secili = d } }
    }

    /// Günün ilk boş saati (bugünse şu andan, değilse 09:00'dan sonra)
    private func bosSaat() -> Date {
        var d = gun == Date.now.gun ? yuvarla(.now) : gun.ekle(dakika: 540)
        let E = (depo.gunler[gun] ?? []).filter { !$0.tumGun }
        while d.dakika < 22 * 60, let c = E.first(where: { $0.basla < d.ekle(dakika: 60) && $0.bitis > d }) {
            let s = c.bitis.dakika % 15
            d = c.bitis.ekle(dakika: s == 0 ? 0 : 15 - s)
            if d.gun != gun { return gun.ekle(dakika: 540) }
        }
        return d
    }

    private var haftaSeridi: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(haftalar, id: \.self) { h in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { i in gunDugmesi(h.ekle(gun: i)) }
                    }
                    .padding(.horizontal, 8)
                    .containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $hafta)
        .scrollIndicators(.hidden)
        .frame(height: 74)
    }

    private func gunDugmesi(_ g: Date) -> some View {
        let s = g == gun, b = g == Date.now.gun, E = depo.gunler[g] ?? []
        return Button { git(g) } label: {
            VStack(spacing: 3) {
                Text(String(g.yaz("EEE").prefix(3))).font(.system(size: 11, weight: .medium)).foregroundStyle(r.soluk)
                Text("\(cal.component(.day, from: g))").font(.system(size: 18, weight: s || b ? .bold : .medium)).monospacedDigit()
                    .foregroundStyle(s ? r.vurguYazi : b ? r.vurgu : r.yazi)
                    .frame(width: 36, height: 36).background { if s { Circle().fill(r.vurgu) } }
                HStack(spacing: 3) {
                    ForEach(Array(Set(E.map(\.tur))).sorted { $0.rawValue < $1.rawValue }.prefix(3)) { Circle().fill(r.cubuk($0)).frame(width: 5, height: 5) }
                }
                .frame(height: 5)
            }
            .frame(maxWidth: .infinity).contentShape(.rect)
        }
        .buttonStyle(Yumusak())
        .accessibilityLabel(g.yaz("d MMMM EEEE"))
        .accessibilityAddTraits(s ? .isSelected : [])
    }
}

/// Bir günün saat çizelgesi. Boş yere dokun: ekle. Etkinliğe dokun: aç. Basılı tut ve sürükle: taşı.
struct GunSayfasi: View {
    let gun: Date
    let olaylar: [Olay]
    let ac: (Olay) -> Void
    let ekle: (Date, Int) -> Void
    @Environment(Depo.self) private var depo
    @Environment(\.renk) private var r

    static let saatBoy: CGFloat = 60, sol: CGFloat = 52
    private var dk: CGFloat { Self.saatBoy / 60 }

    private struct Yer: Identifiable { var id: String { olay.id }; let olay: Olay; let bas: Int; let son: Int; var sutun = 0; var toplam = 1 }
    private struct Surukle: Equatable { var olay: Olay?; var bas: Int; var son: Int; var uzat = false; var fark = 0 }
    @State private var surukle: Surukle?

    private var yerler: [Yer] {
        var L = olaylar.filter { !$0.tumGun }.map { o in
            let a = o.basla < gun ? 0 : o.basla.dakika
            let b = o.bitis >= gun.ekle(gun: 1) ? 1440 : o.bitis.dakika
            return Yer(olay: o, bas: a, son: max(b, min(a + 20, 1440)))
        }.sorted { ($0.bas, -$0.son) < ($1.bas, -$1.son) }
        // Çakışanlar yan yana
        var i = 0
        while i < L.count {
            var j = i, son = 0, sutunlar: [Int] = []
            while j < L.count, j == i || L[j].bas < son {
                if let s = sutunlar.firstIndex(where: { $0 <= L[j].bas }) { L[j].sutun = s; sutunlar[s] = L[j].son } else { L[j].sutun = sutunlar.count; sutunlar.append(L[j].son) }
                son = max(son, L[j].son)
                j += 1
            }
            for k in i..<j { L[k].toplam = sutunlar.count }
            i = j
        }
        return L
    }

    private func cerceve(_ y: Yer, _ en: CGFloat) -> CGRect {
        let w = (en - Self.sol - 8) / CGFloat(y.toplam)
        return CGRect(x: Self.sol + w * CGFloat(y.sutun), y: CGFloat(y.bas) * dk, width: w - 3, height: max(CGFloat(y.son - y.bas) * dk - 2, 20))
    }

    var body: some View {
        let tum = olaylar.filter(\.tumGun), Y = yerler
        VStack(spacing: 0) {
            if !tum.isEmpty {
                VStack(spacing: 4) {
                    ForEach(tum) { o in
                        Button { ac(o) } label: {
                            HStack(spacing: 8) { Text(o.baslik).font(.system(size: 14, weight: .semibold)).lineLimit(1); Spacer(); Text("Tüm gün").font(.system(size: 12)).opacity(0.8) }
                                .foregroundStyle(r.kutuYazi(o.tur)).padding(.horizontal, 12).padding(.vertical, 8).background(r.kutu(o.tur), in: .rect(cornerRadius: 12))
                        }
                        .buttonStyle(Yumusak())
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 8)
            }
            ScrollViewReader { kaydir in
                ScrollView {
                    GeometryReader { g in cizelge(Y, g.size.width) }
                        .frame(height: Self.saatBoy * 24)
                        .background(alignment: .top) {
                            VStack(spacing: 0) { ForEach(0..<24, id: \.self) { Color.clear.frame(height: Self.saatBoy).id($0) } }
                        }
                        .padding(.top, 10).padding(.bottom, 40)
                }
                .scrollIndicators(.hidden)
                .scrollDisabled(surukle != nil)
                .onAppear {
                    let ilk = Y.first.map { $0.bas / 60 } ?? 8
                    let h = gun == Date.now.gun ? max(min(Date.now.dakika / 60 - 2, 16), 0) : max(min(ilk, 15) - 1, 0)
                    kaydir.scrollTo(h, anchor: .top)
                }
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: surukle != nil)
        .sensoryFeedback(.selection, trigger: surukle?.bas)
        .sensoryFeedback(.selection, trigger: surukle?.son)
    }

    private func cizelge(_ Y: [Yer], _ en: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<25, id: \.self) { h in
                HStack(spacing: 8) {
                    Text(String(format: "%02d:00", h % 24)).font(.system(size: 11, weight: .medium)).monospacedDigit().foregroundStyle(r.soluk).frame(width: Self.sol - 12, alignment: .trailing)
                    Rectangle().fill(r.cizgi).frame(height: 0.5)
                }
                .frame(height: 14).offset(y: CGFloat(h) * Self.saatBoy - 7)
                .accessibilityHidden(true)
            }
            ForEach(Y) { y in
                let c = cerceve(y, en)
                kutu(y.olay, c.height)
                    .frame(width: c.width, height: c.height).offset(x: c.minX, y: c.minY)
                    .opacity(surukle?.olay?.id == y.olay.id ? 0.3 : 1)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(y.olay.baslik), \(y.olay.aralik)")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { ac(y.olay) }
            }
            if gun == Date.now.gun {
                TimelineView(.everyMinute) { t in
                    HStack(spacing: 0) {
                        Text(t.date.saat).font(.system(size: 11, weight: .bold)).monospacedDigit().foregroundStyle(.white).padding(.horizontal, 5).padding(.vertical, 2).background(Color(hex: 0xD63A50), in: .capsule)
                        Rectangle().fill(Color(hex: 0xD63A50)).frame(height: 1.5)
                    }
                    .frame(height: 18).padding(.leading, 5).offset(y: CGFloat(t.date.dakika) * dk - 9)
                }
                .accessibilityHidden(true)
            }
            DokunAlani(dokun: { p in dokundu(p, Y, en) }, basili: { d, p in basiliTut(d, p, Y, en) })
            if let s = surukle {
                let h = CGFloat(s.son - s.bas) * dk
                VStack(alignment: .leading, spacing: 1) {
                    Text(s.olay?.baslik ?? "Yeni etkinlik").font(.system(size: 14, weight: .semibold)).lineLimit(1)
                    Text("\(saatYaz(s.bas))–\(saatYaz(s.son))").font(.system(size: 12, weight: .medium)).monospacedDigit()
                }
                .foregroundStyle(r.vurguYazi).padding(.horizontal, 10).padding(.vertical, 5)
                .frame(width: en - Self.sol - 11, height: max(h - 2, 24), alignment: .topLeading)
                .background(r.vurgu, in: .rect(cornerRadius: 12))
                .shadow(color: .black.opacity(0.2), radius: 12, y: 5)
                .offset(x: Self.sol, y: CGFloat(s.bas) * dk)
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
    }

    private func kutu(_ o: Olay, _ boy: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Capsule().fill(r.koyu ? .white.opacity(0.55) : r.cubuk(o.tur)).frame(width: 3.5)
            VStack(alignment: .leading, spacing: 1) {
                Text(o.baslik).font(.system(size: boy < 30 ? 12 : 14, weight: .semibold)).lineLimit(boy > 70 ? 2 : 1)
                if boy > 38 { Text(o.aralik + (o.yer.isEmpty ? "" : " · \(o.yer)")).font(.system(size: 12)).opacity(0.85).lineLimit(1) }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(r.kutuYazi(o.tur))
        .padding(.horizontal, 6).padding(.vertical, boy < 30 ? 2 : 5)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(r.kutu(o.tur), in: .rect(cornerRadius: 10))
        .clipShape(.rect(cornerRadius: 10))
    }

    private func saatYaz(_ m: Int) -> String { String(format: "%02d:%02d", m / 60 % 24, m % 60) }
    private func vuran(_ p: CGPoint, _ Y: [Yer], _ en: CGFloat) -> Yer? { Y.last { cerceve($0, en).insetBy(dx: -1, dy: -2).contains(p) } }

    private func dokundu(_ p: CGPoint, _ Y: [Yer], _ en: CGFloat) {
        if let y = vuran(p, Y, en) { return ac(y.olay) }
        let m = min(max(Int(p.y / dk) / 30 * 30, 0), 23 * 60)
        ekle(gun.ekle(dakika: m), 60)
    }

    private func basiliTut(_ d: DokunAlani.Durum, _ p: CGPoint, _ Y: [Yer], _ en: CGFloat) {
        let m = Int(p.y / dk)
        func c(_ x: Int) -> Int { Int((Double(x) / 15).rounded()) * 15 }
        switch d {
        case .basladi:
            if let y = vuran(p, Y, en) {
                guard y.olay.duzenlenebilir, y.olay.basla >= gun, y.olay.bitis <= gun.ekle(gun: 1) else { depo.bildir("Bu etkinlik buradan taşınamaz"); return }
                let k = cerceve(y, en), son = y.olay.bitis.gun > gun ? 1440 : y.olay.bitis.dakika
                withAnimation(.snappy(duration: 0.15)) { surukle = Surukle(olay: y.olay, bas: y.bas, son: max(son, y.bas), uzat: k.height > 44 && p.y > k.maxY - 16, fark: m - y.bas) }
            } else {
                let b = min(max(c(m - 15), 0), 1380)
                withAnimation(.snappy(duration: 0.15)) { surukle = Surukle(olay: nil, bas: b, son: b + 60, fark: m - b) }
            }
        case .surdu:
            guard var s = surukle else { return }
            if s.uzat { s.son = min(max(c(m), s.bas + 15), 1440) } else {
                let u = s.son - s.bas
                s.bas = min(max(c(m - s.fark), 0), 1440 - u); s.son = s.bas + u
            }
            if s != surukle { surukle = s }
        case .bitti:
            guard let s = surukle else { return }
            surukle = nil
            if let o = s.olay { depo.tasi(o, basla: gun.ekle(dakika: s.bas), bitis: gun.ekle(dakika: s.son)) } else { ekle(gun.ekle(dakika: s.bas), s.son - s.bas) }
        case .iptal:
            surukle = nil
        }
    }
}

/// Dokunma ve basılı tutmayı UIKit'ten alır, böylece sayfa kaydırması takılmaz
struct DokunAlani: UIViewRepresentable {
    enum Durum { case basladi, surdu, bitti, iptal }
    var dokun: (CGPoint) -> Void
    var basili: (Durum, CGPoint) -> Void

    final class Yonetici: NSObject {
        var o: DokunAlani
        init(_ o: DokunAlani) { self.o = o }
        @objc func dokundu(_ g: UITapGestureRecognizer) { o.dokun(g.location(in: g.view)) }
        @objc func basili(_ g: UILongPressGestureRecognizer) {
            let p = g.location(in: g.view)
            switch g.state {
            case .began: o.basili(.basladi, p)
            case .changed: o.basili(.surdu, p)
            case .ended: o.basili(.bitti, p)
            case .cancelled, .failed: o.basili(.iptal, p)
            default: break
            }
        }
    }
    func makeCoordinator() -> Yonetici { Yonetici(self) }
    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.backgroundColor = .clear
        v.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator, action: #selector(Yonetici.dokundu)))
        let b = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Yonetici.basili))
        b.minimumPressDuration = 0.32
        v.addGestureRecognizer(b)
        return v
    }
    func updateUIView(_ v: UIView, context: Context) { context.coordinator.o = self }
}
