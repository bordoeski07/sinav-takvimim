import SwiftUI

/// Yıl * 12 + ay. Kaydırma konumu bununla tutulur.
func ayNo(_ d: Date) -> Int { cal.component(.year, from: d) * 12 + cal.component(.month, from: d) - 1 }
func ayBasi(_ n: Int) -> Date { cal.date(from: DateComponents(year: n / 12, month: n % 12 + 1, day: 1))! }

struct AyEkrani: View {
    @Binding var yol: [Date]
    let alan: Namespace.ID
    @Environment(Depo.self) private var depo
    @Environment(\.renk) private var r
    @Environment(\.openURL) private var ac
    @AppStorage("ayNokta") private var nokta = false
    @State private var gorunen: Int? = ayNo(.now)
    @State private var acildi = false
    @State private var taslak: Taslak?
    @State private var pencere: Pencere?

    enum Pencere: String, Identifiable { case liste, ayar; var id: String { rawValue } }

    /// Hafta satırının boyu. Sabit kalır ki üstteki şerit değişince sayfa zıplamasın.
    private static let boy = max(80, min(106, (UIScreen.main.bounds.height - 330) / 5.4))
    private let aylar: [Int] = { let s = ayNo(.now); return Array((s + Depo.ilkAy)...(s + Depo.sonAy)) }()

    var body: some View {
        VStack(spacing: 0) {
            ust
            HStack(spacing: 0) {
                ForEach(["Pt", "Sa", "Ça", "Pe", "Cu", "Ct", "Pz"], id: \.self) { g in
                    Text(g).font(.system(size: 12, weight: .medium)).foregroundStyle(r.soluk).frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 8).padding(.bottom, 6)
            ScrollViewReader { kaydir in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(aylar, id: \.self) { n in
                            AyGorunum(ay: n, gunler: depo.gunler, nokta: nokta, boy: Self.boy, bugun: Date.now.gun, r: r, alan: alan) { yol.append($0) }
                                .equatable()
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.horizontal, 8)
                }
                .scrollPosition(id: $gorunen, anchor: .top)
                .scrollIndicators(.hidden)
                .accessibilityIdentifier("aylar")
                .onAppear {
                    guard !acildi else { return }
                    acildi = true
                    Task { @MainActor in kaydir.scrollTo(ayNo(.now), anchor: .top) }
                }
            }
        }
        .background(r.zemin)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $taslak) { DuzenleEkrani(ilk: $0).modifier(Boya()) }
        .sheet(item: $pencere) { p in
            Group {
                if p == .liste { ListeEkrani { g in pencere = nil; yol = [g] } } else { AyarEkrani() }
            }
            .modifier(Boya())
        }
    }

    private var ust: some View {
        let d = ayBasi(gorunen ?? ayNo(.now))
        return VStack(spacing: 12) {
            HStack(spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(d.yaz("LLLL")).font(.system(size: 30, weight: .semibold))
                    Text(d.yaz("yyyy")).font(.system(size: 17, weight: .medium)).foregroundStyle(r.soluk)
                }
                .contentTransition(.opacity)
                .animation(.easeOut(duration: 0.2), value: gorunen)
                .lineLimit(1).minimumScaleFactor(0.7)
                .accessibilityIdentifier("ayBasligi")
                Spacer(minLength: 4)
                if gorunen != ayNo(.now) {
                    Button("Bugün") { withAnimation(.smooth(duration: 0.5)) { gorunen = ayNo(.now) } }
                        .font(.system(size: 15, weight: .semibold)).padding(.horizontal, 13).frame(height: 38)
                        .background(r.yumusak, in: .capsule).foregroundStyle(r.vurgu)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                }
                dugme("magnifyingglass", "Ara ve listele") { pencere = .liste }
                dugme("slider.horizontal.3", "Ayarlar") { pencere = .ayar }
                Button { taslak = depo.yeniTaslak(yuvarla(.now)) } label: {
                    Image(systemName: "plus").font(.system(size: 17, weight: .semibold)).frame(width: 38, height: 38).background(r.vurgu, in: .circle).foregroundStyle(r.vurguYazi)
                }
                .accessibilityLabel("Etkinlik ekle")
            }
            .animation(.snappy, value: gorunen == ayNo(.now))
            if depo.izin == .denied || depo.izin == .restricted || depo.izin == .writeOnly {
                Button { ac(URL(string: UIApplication.openSettingsURLString)!) } label: {
                    serit { Image(systemName: "calendar.badge.exclamationmark"); Text("Takvim izni kapalı. Açmak için dokun, Takvimler > Tam Erişim'i seç.").font(.subheadline) }
                }
            } else if let s = depo.sonrakiSinav {
                Button { yol.append(s.basla.gun) } label: {
                    serit {
                        Text(kalan(s.basla)).font(.system(size: 19, weight: .bold)).fixedSize()
                        VStack(alignment: .leading, spacing: 1) {
                            Text(s.baslik).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                            Text([s.basla.yaz("d MMMM EEEE"), s.tumGun ? "" : s.basla.saat, s.yer].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: 13)).opacity(0.8).lineLimit(1)
                        }
                    }
                }
                .accessibilityIdentifier("sinavSeridi")
            }
        }
        .buttonStyle(Yumusak())
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 12)
    }

    private func serit(@ViewBuilder _ ic: () -> some View) -> some View {
        HStack(spacing: 13) { ic(); Spacer(minLength: 0) }
            .foregroundStyle(r.seritYazi).padding(.horizontal, 15).padding(.vertical, 11)
            .background(r.serit, in: .rect(cornerRadius: 18))
    }
    private func dugme(_ s: String, _ ad: String, _ is_: @escaping () -> Void) -> some View {
        Button(action: is_) { Image(systemName: s).font(.system(size: 16, weight: .medium)).frame(width: 38, height: 38).background(r.yumusak, in: .circle) }.accessibilityLabel(ad)
    }
}

/// Sonraki yarım saat
func yuvarla(_ d: Date) -> Date { d.gun.ekle(dakika: min((d.dakika / 30 + 1) * 30, 23 * 60)) }

struct Yumusak: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.95 : 1).opacity(configuration.isPressed ? 0.8 : 1).animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

struct AyGorunum: View, Equatable {
    let ay: Int
    let gunler: [Date: [Olay]]
    let nokta: Bool
    let boy: CGFloat
    let bugun: Date
    let r: Renkler
    let alan: Namespace.ID
    let sec: (Date) -> Void

    private var haftalar: [[Date?]] {
        let b = ayBasi(ay), bos = (cal.component(.weekday, from: b) + 5) % 7, n = cal.range(of: .day, in: .month, for: b)!.count
        let h: [Date?] = Array(repeating: nil, count: bos) + (0..<n).map { b.ekle(gun: $0) }
        return stride(from: 0, to: h.count, by: 7).map { i in (0..<7).map { i + $0 < h.count ? h[i + $0] : nil } }
    }

    // Kaydırırken yalnızca içeriği değişen aylar yeniden çizilir
    static func == (a: Self, b: Self) -> Bool {
        guard a.ay == b.ay, a.nokta == b.nokta, a.boy == b.boy, a.bugun == b.bugun, a.r == b.r else { return false }
        return a.haftalar.joined().allSatisfy { g in g.map { a.gunler[$0] == b.gunler[$0] } ?? true }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(ayBasi(ay).yaz(ay % 12 == 0 ? "LLLL yyyy" : "LLLL")).font(.system(size: 20, weight: .semibold)).foregroundStyle(r.yazi)
                .padding(.leading, 8).frame(height: 46, alignment: .bottomLeading).padding(.bottom, 6)
            ForEach(Array(haftalar.enumerated()), id: \.offset) { _, h in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { i in
                        if let g = h[i] { hucre(g, sonu: i > 4) } else { Color.clear.frame(maxWidth: .infinity) }
                    }
                }
                .frame(height: boy)
                .overlay(alignment: .top) { Rectangle().fill(r.cizgi).frame(height: 0.5) }
            }
        }
        .padding(.bottom, 14)
    }

    private func hucre(_ g: Date, sonu: Bool) -> some View {
        let E = gunler[g] ?? [], b = g == bugun, sigan = max(1, Int((boy - 38) / 16)), k = E.count > sigan ? sigan - 1 : E.count
        return Button { sec(g) } label: {
            VStack(spacing: 2) {
                Text("\(cal.component(.day, from: g))").font(.system(size: 17, weight: b ? .bold : .medium)).monospacedDigit()
                    .foregroundStyle(b ? r.vurguYazi : sonu ? r.soluk : r.yazi)
                    .frame(width: 31, height: 31).background { if b { Circle().fill(r.vurgu) } }
                if nokta {
                    HStack(spacing: 3.5) { ForEach(E.prefix(4)) { Circle().fill(r.cubuk($0.tur)).frame(width: 7, height: 7) } }.padding(.top, 2)
                } else {
                    ForEach(E.prefix(k)) { o in
                        Text(o.baslik).font(.system(size: 10, weight: o.tur == .sinav ? .bold : .medium)).lineLimit(1).fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(r.kutuYazi(o.tur)).padding(.horizontal, 3).frame(minWidth: 0, maxWidth: .infinity, alignment: .leading).frame(height: 14)
                            .background(r.kutu(o.tur)).clipShape(.rect(cornerRadius: 4))
                    }
                    if E.count > k { Text("+\(E.count - k)").font(.system(size: 10, weight: .medium)).foregroundStyle(r.soluk) }
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 4).padding(.horizontal, 1.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(Yumusak())
        .modifier(YakinlasKaynak(id: g, alan: alan))
        .accessibilityLabel("\(g.yaz("d MMMM EEEE")), \(E.isEmpty ? "boş" : "\(E.count) etkinlik")")
        .accessibilityIdentifier("gun-\(g.yaz("yyyy-MM-dd"))")
    }
}
