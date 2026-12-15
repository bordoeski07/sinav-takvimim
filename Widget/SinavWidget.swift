import AppIntents
import EventKit
import SwiftUI
import WidgetKit

enum RenkSecimi: String, AppEnum {
    case bulut, lavanta, adacayi, seftali, klasik
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Görünüm"
    static var caseDisplayRepresentations: [RenkSecimi: DisplayRepresentation] = [.bulut: "Bulut", .lavanta: "Lavanta", .adacayi: "Adaçayı", .seftali: "Şeftali", .klasik: "Klasik"]
}

struct WidgetAyari: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Görünüm"
    @Parameter(title: "Görünüm", default: .bulut) var gorunum: RenkSecimi
}

struct Girdi: TimelineEntry {
    let date: Date
    let veri: WidgetVeri
    let gorunum: Gorunum
}

struct Saglayici: AppIntentTimelineProvider {
    private static let store = EKEventStore()

    private func oku(_ simdi: Date) -> [Olay] {
        TakvimOku.olaylar(Self.store, simdi.gun, simdi.gun.ekle(gun: 120))
    }
    private func girdi(_ L: [Olay], _ d: Date, _ a: WidgetAyari) -> Girdi {
        var v = WidgetVeri.kur(L, simdi: d)
        v.izinli = TakvimOku.izinli
        return Girdi(date: d, veri: v, gorunum: Gorunum(rawValue: a.gorunum.rawValue) ?? .bulut)
    }
    func placeholder(in context: Context) -> Girdi { Girdi(date: .now, veri: WidgetVeri(simdi: .now), gorunum: .bulut) }
    func snapshot(for a: WidgetAyari, in context: Context) async -> Girdi { girdi(oku(.now), .now, a) }
    func timeline(for a: WidgetAyari, in context: Context) async -> Timeline<Girdi> {
        Self.store.refreshSourcesIfNecessary()
        let simdi = Date.now, L = oku(simdi), son = simdi.ekle(dakika: 360)
        // Her etkinlik bittiğinde ve gece yarısında liste kendini yeniler
        let anlar = Set(L.map(\.bitis) + [simdi.gun.ekle(gun: 1)]).filter { $0 > simdi && $0 < son }.sorted().prefix(20)
        return Timeline(entries: ([simdi] + anlar).map { girdi(L, $0, a) }, policy: .after(simdi.ekle(dakika: 45)))
    }
}

struct WidgetKabi: View {
    let g: Girdi
    @Environment(\.colorScheme) private var sema
    @Environment(\.widgetFamily) private var boyut
    var body: some View {
        let r = g.gorunum.renkler(koyu: sema == .dark)
        Group {
            if boyut == .systemSmall { KucukWidgetIci(veri: g.veri).widgetURL(gunBaglantisi(g.veri.gunler.first?.gun ?? g.date)) } else { WidgetIci(veri: g.veri) }
        }
        .environment(\.renk, r).containerBackground(r.koyu ? r.zemin : r.kart, for: .widget)
    }
}

struct SinavWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "SinavWidget", intent: WidgetAyari.self, provider: Saglayici()) { WidgetKabi(g: $0) }
            .configurationDisplayName("Günüm ve sınavlarım")
            .description("Bugün, yarın ve sıradaki sınava kalan gün.")
            .supportedFamilies([.systemSmall, .systemLarge])
    }
}

@main
struct Widgetlar: WidgetBundle {
    var body: some Widget { SinavWidget() }
}
