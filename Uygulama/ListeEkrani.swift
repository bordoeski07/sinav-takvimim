import SwiftUI

struct ListeEkrani: View {
    let git: (Date) -> Void
    @Environment(Depo.self) private var depo
    @Environment(\.renk) private var r
    @Environment(\.dismiss) private var kapat
    @State private var ara = ""
    @State private var tur: Tur?

    private var gunler: [(Date, [Olay])] {
        let q = sade(ara), b = Date.now.gun
        let L = depo.hepsi.filter { o in
            (tur == nil || o.tur == tur) && (q.isEmpty ? o.bitis >= b : sade("\(o.baslik) \(o.yer) \(o.not)").contains(q))
        }
        return Dictionary(grouping: L.prefix(400)) { q.isEmpty ? max($0.basla.gun, b) : $0.basla.gun }.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    var body: some View {
        NavigationStack {
            List {
                ScrollView(.horizontal) {
                    HStack(spacing: 7) {
                        suzgec("Hepsi", nil)
                        ForEach(Tur.allCases) { suzgec($0.ad, $0) }
                    }
                }
                .scrollIndicators(.hidden).listRowBackground(Color.clear).listRowSeparator(.hidden).listRowInsets(.init(top: 0, leading: 16, bottom: 4, trailing: 0))
                ForEach(gunler, id: \.0) { g, L in
                    Section {
                        ForEach(L) { o in
                            Button { git(o.basla.gun) } label: { satir(o) }
                                .swipeActions { if o.duzenlenebilir, !o.tekrarli { Button("Sil", role: .destructive) { depo.sil(o) } } }
                        }
                    } header: {
                        HStack { Text(g.gunAdi()).foregroundStyle(r.yazi); Spacer(); Text(g.gunAdi() == "Bugün" || g.gunAdi() == "Yarın" ? g.yaz("d MMMM") : g > .now ? kalan(g) : g.yaz("yyyy")) }.font(.system(size: 14, weight: .semibold)).foregroundStyle(r.soluk).textCase(nil)
                    }
                    .listRowBackground(r.kart)
                }
            }
            .scrollContentBackground(.hidden).background(r.zemin)
            .overlay { if gunler.isEmpty { ContentUnavailableView(ara.isEmpty ? "Yaklaşan etkinlik yok" : "Sonuç yok", systemImage: "calendar") } }
            .searchable(text: $ara, placement: .navigationBarDrawer(displayMode: .always), prompt: "Ders, yer veya not ara")
            .navigationTitle("Etkinlikler").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Bitti") { kapat() } } }
        }
        .presentationCornerRadius(30)
    }

    private func suzgec(_ ad: String, _ x: Tur?) -> some View {
        Button { withAnimation(.snappy) { tur = x } } label: {
            Text(ad).font(.system(size: 14, weight: .semibold)).padding(.horizontal, 13).frame(height: 34).background(tur == x ? r.vurgu : r.yumusak, in: .capsule).foregroundStyle(tur == x ? r.vurguYazi : r.yazi)
        }
        .buttonStyle(.plain)
    }
    private func satir(_ o: Olay) -> some View {
        HStack(spacing: 11) {
            Capsule().fill(r.cubuk(o.tur)).frame(width: 4, height: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(o.baslik).font(.system(size: 16, weight: .semibold)).foregroundStyle(r.yazi)
                Text([o.aralik, o.yer].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: 13)).foregroundStyle(r.soluk)
            }
            Spacer(minLength: 0)
        }
        .contentShape(.rect)
    }
}
