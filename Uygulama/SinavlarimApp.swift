import SwiftUI
import UserNotifications
import WidgetKit

@main
struct SinavlarimApp: App {
    @State private var depo = Depo()
    @Environment(\.scenePhase) private var faz
    static let gorev = "com.mehmeteski.sinavtakvimim.yenile"

    init() { UNUserNotificationCenter.current().delegate = BildirimGorevlisi.tek }

    var body: some Scene {
        WindowGroup {
            Kok().environment(depo)
        }
        .onChange(of: faz) { _, yeni in
            if yeni == .active { Task { await depo.yenile() } }
            if yeni == .background { Bildirim.arkaPlanIste(Self.gorev) }
        }
        .backgroundTask(.appRefresh(Self.gorev)) {
            await depo.yenile()
            await Bildirim.arkaPlanIste(Self.gorev)
        }
    }
}

enum Tema: String, CaseIterable, Identifiable {
    case oto, acik, koyu
    var id: String { rawValue }
    var ad: String { self == .oto ? "Otomatik" : self == .acik ? "Açık" : "Koyu" }
    var sema: ColorScheme? { self == .oto ? nil : self == .acik ? .light : .dark }
}

/// Seçili görünümü bütün ekranlara dağıtır. Alttan açılan pencereler de bunu kullanır.
struct Boya: ViewModifier {
    @AppStorage("gorunum") private var gorunum = Gorunum.bulut
    @AppStorage("tema") private var tema = Tema.oto
    @Environment(\.colorScheme) private var sema
    func body(content: Content) -> some View {
        let r = gorunum.renkler(koyu: (tema.sema ?? sema) == .dark)
        content.environment(\.renk, r).tint(r.vurgu).fontDesign(.rounded).foregroundStyle(r.yazi).preferredColorScheme(tema.sema)
    }
}

struct Kok: View {
    @Environment(Depo.self) private var depo
    @State private var yol: [Date] = []
    @Namespace private var alan

    var body: some View {
        NavigationStack(path: $yol) {
            AyEkrani(yol: $yol, alan: alan)
                .navigationDestination(for: Date.self) { g in
                    GunEkrani(ilkGun: g).modifier(Yakinlas(id: g, alan: alan))
                }
        }
        .overlay(alignment: .bottom) { BildiriKutusu() }
        #if DEBUG
        .overlay { if CommandLine.arguments.contains("-widget") { WidgetOnizleme() } }
        #endif
        .modifier(Boya())
        .environment(\.locale, tr)
        .environment(\.calendar, cal)
        .task { await depo.basla() }
        .onOpenURL { u in
            let f = DateFormatter()
            f.calendar = cal
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd"
            if u.host() == "gun", let d = f.date(from: u.lastPathComponent) { yol = [d.gun] }
        }
    }
}

/// iOS 18 ve sonrasında gün, dokunulan kutudan büyüyerek açılır
struct Yakinlas: ViewModifier {
    let id: Date
    let alan: Namespace.ID
    func body(content: Content) -> some View {
        if #available(iOS 18, *) { content.navigationTransition(.zoom(sourceID: id, in: alan)) } else { content }
    }
}
struct YakinlasKaynak: ViewModifier {
    let id: Date
    let alan: Namespace.ID
    func body(content: Content) -> some View {
        if #available(iOS 18, *) { content.matchedTransitionSource(id: id, in: alan) } else { content }
    }
}

struct BildiriKutusu: View {
    @Environment(Depo.self) private var depo
    @Environment(\.renk) private var r
    var body: some View {
        if let b = depo.bildiri {
            HStack(spacing: 12) {
                Text(b.metin).font(.subheadline.weight(.medium))
                if let g = b.geriAl {
                    Button("Geri al") { depo.bildiri = nil; g() }.font(.subheadline.weight(.bold)).foregroundStyle(r.koyu ? r.vurgu : r.serit)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 13)
            .background(r.koyu ? Color(hex: 0x353140) : r.yazi, in: .capsule)
            .shadow(color: .black.opacity(0.15), radius: 12, y: 4)
            .padding(.horizontal, 20).padding(.bottom, 12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .id(b.id)
            .task(id: b.id) {
                try? await Task.sleep(for: .seconds(b.geriAl == nil ? 3 : 6))
                if !Task.isCancelled, depo.bildiri?.id == b.id { withAnimation { depo.bildiri = nil } }
            }
        }
    }
}

#if DEBUG
struct WidgetOnizleme: View {
    @Environment(Depo.self) private var depo
    @Environment(\.renk) private var r
    private let excel = (Excel.oku(Data("Ders Kodu,Ders Adı,Tarih,Saat,Derslik\nMAT101,Matematik,17.12.2026,19:00-21:00,Amfi 2\nFIZ102,Fizik,19.12.2026,11:45-14:45,Z50\n".utf8), ad: "final.csv") ?? []).map { "\($0.baslik) \($0.date) \($0.start ?? "")-\($0.end ?? "") \($0.place ?? "")" }.joined(separator: "; ")
    var body: some View {
        VStack {
            Text(excel).font(.caption).accessibilityIdentifier("excel")
            WidgetIci(veri: .kur(depo.hepsi, simdi: .now)).padding(16).frame(width: 338, height: 354).background(r.koyu ? r.zemin : r.kart, in: .rect(cornerRadius: 24))
            HStack {
                KucukWidgetIci(veri: .kur(depo.hepsi, simdi: .now)).padding(16).frame(width: 170, height: 170).background(r.koyu ? r.zemin : r.kart, in: .rect(cornerRadius: 24))
                KucukWidgetIci(veri: .kur(depo.hepsi, simdi: .now)).padding(16).frame(width: 148, height: 148).background(Gorunum.lavanta.acik.kart, in: .rect(cornerRadius: 24)).environment(\.renk, Gorunum.lavanta.acik)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.gray)
    }
}
#endif
