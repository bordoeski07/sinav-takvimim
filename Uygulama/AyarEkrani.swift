import EventKit
import SwiftUI
import UniformTypeIdentifiers

struct AyarEkrani: View {
    @Environment(Depo.self) private var depo
    @Environment(\.renk) private var r
    @Environment(\.dismiss) private var kapat
    @Environment(\.openURL) private var ac
    @AppStorage("gorunum") private var gorunum = Gorunum.bulut
    @AppStorage("tema") private var tema = Tema.oto
    @AppStorage("ayNokta") private var nokta = false
    @AppStorage("sinavBildirimi") private var sinavB = true
    @AppStorage("sabahOzeti") private var sabahB = false
    @AppStorage("sabahDakika") private var sabahDk = 480
    @State private var dosya = false
    @State private var bulunan: ExcelSonuc?
    @State private var uyari: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Görünüm") {
                    Picker("Tema", selection: $tema) { ForEach(Tema.allCases) { Text($0.ad).tag($0) } }.pickerStyle(.segmented)
                    HStack(spacing: 8) { ForEach(Gorunum.allCases) { g in renkDugmesi(g) } }
                    if r.koyu { Text("Renkler açık temada görünür.").font(.footnote).foregroundStyle(r.soluk) }
                    Picker("Ay görünümü", selection: $nokta) { Text("Başlıklar").tag(false); Text("Noktalar").tag(true) }
                }
                .listRowBackground(r.kart)
                Section {
                    Toggle("Sınavdan 1 gün ve 2 saat önce", isOn: $sinavB)
                    Toggle("Her sabah günün özeti", isOn: $sabahB)
                    if sabahB {
                        DatePicker("Özet saati", selection: Binding(get: { Date.now.gun.ekle(dakika: sabahDk) }, set: { sabahDk = $0.dakika }), displayedComponents: .hourAndMinute)
                    }
                    Button("Deneme bildirimi gönder") {
                        Task { uyari = await Bildirim.dene() ? "5 saniye içinde gelecek. Görmek için uygulamadan çık." : "Bildirimler kapalı. iPhone Ayarlar > Bildirimler > Sınavlarım bölümünden aç." }
                    }
                    .foregroundStyle(r.vurgu)
                } header: { Text("Bildirimler") } footer: { Text("Etkinliğe koyduğun \"Uyarı\" ise iPhone'un Takvim uygulamasından gelir.") }
                .listRowBackground(r.kart)
                Section {
                    Label(depo.google.map { "Google Takvim bağlı: \($0.title)" } ?? "Google Takvim iPhone'da bulunamadı", systemImage: depo.google == nil ? "exclamationmark.circle" : "checkmark.circle.fill")
                        .foregroundStyle(depo.google == nil ? r.yazi : r.vurgu)
                } header: { Text("Claude ile bağlantı") } footer: {
                    Text(depo.google == nil ? "iPhone Ayarlar > Uygulamalar > Takvim > Takvim Hesapları > Hesap Ekle > Google yolundan hesabını ekle ve Takvimler'i aç. Sonra Claude'un Google Takvim'e eklediği her şey burada görünür." : "Claude'un Google Takvim'ine ekledikleri burada, senin bu takvime eklediklerin Claude'da görünür. iPhone eşitlemeyi birkaç dakika geciktirebilir.")
                }
                .listRowBackground(r.kart)
                if depo.izinli {
                    Section("Takvimler") {
                        Picker("Yeni etkinlikler", selection: Binding(get: { depo.hedef?.calendarIdentifier }, set: { depo.hedefID = $0 })) {
                            ForEach(depo.yazilabilir, id: \.calendarIdentifier) { Text($0.title).tag(String?.some($0.calendarIdentifier)) }
                        }
                        ForEach(depo.takvimler, id: \.calendarIdentifier) { k in
                            Toggle(isOn: Binding(get: { !depo.gizli.contains(k.calendarIdentifier) }, set: { if $0 { depo.gizli.remove(k.calendarIdentifier) } else { depo.gizli.insert(k.calendarIdentifier) } })) {
                                VStack(alignment: .leading) { Text(k.title); Text(k.source?.title ?? "").font(.footnote).foregroundStyle(r.soluk) }
                            }
                        }
                    }
                    .listRowBackground(r.kart)
                }
                Section {
                    Button("Excel'den sınav ekle ya da yedek yükle") { dosya = true }.foregroundStyle(r.vurgu)
                } footer: { Text("Okulun xlsx, xls veya csv dosyası ya da eski Sınavlarım yedeği (json).") }
                .listRowBackground(r.kart)
            }
            .scrollContentBackground(.hidden).background(r.zemin)
            .navigationTitle("Ayarlar").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Bitti") { kapat() } } }
            .navigationDestination(item: $bulunan) { ExcelEkrani(sonuc: $0) { kapat() } }
            .fileImporter(isPresented: $dosya, allowedContentTypes: [.spreadsheet, .commaSeparatedText, .json, UTType(filenameExtension: "xlsx") ?? .data, UTType(filenameExtension: "xls") ?? .data]) { oku($0) }
            .alert(uyari ?? "", isPresented: Binding(get: { uyari != nil }, set: { if !$0 { uyari = nil } })) { Button("Tamam") {} }
            .onChange(of: [sinavB, sabahB]) { Task { await Bildirim.izinIste(); await Bildirim.kur(depo.hepsi) } }
            .onChange(of: sabahDk) { Task { await Bildirim.kur(depo.hepsi) } }
        }
        .presentationCornerRadius(30)
    }

    private func renkDugmesi(_ g: Gorunum) -> some View {
        let k = g.acik
        return Button { withAnimation(.smooth) { gorunum = g } } label: {
            VStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 13).fill(k.zemin).frame(height: 54)
                    .overlay(alignment: .top) { UnevenRoundedRectangle(topLeadingRadius: 13, topTrailingRadius: 13).fill(k.serit).frame(height: 20) }
                    .overlay(alignment: .bottom) { Circle().fill(k.vurgu).frame(width: 16, height: 16).padding(.bottom, 9) }
                    .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(gorunum == g ? r.vurgu : r.cizgi, lineWidth: gorunum == g ? 2.5 : 1) }
                Text(g.ad).font(.system(size: 12, weight: gorunum == g ? .bold : .medium)).foregroundStyle(r.yazi).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(gorunum == g ? .isSelected : [])
    }

    private func oku(_ s: Result<URL, Error>) {
        guard case .success(let u) = s else { return }
        let izin = u.startAccessingSecurityScopedResource()
        defer { if izin { u.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: u) else { uyari = "Dosya açılamadı."; return }
        if u.pathExtension.lowercased() == "json" {
            let n = Yedek.yukle(d, depo)
            uyari = n.map { "\($0) etkinlik takvimine eklendi." } ?? "Bu dosya bir Sınavlarım yedeği değil."
        } else if let x = Excel.oku(d, ad: u.lastPathComponent), !x.isEmpty {
            bulunan = ExcelSonuc(ad: u.lastPathComponent, sinavlar: x)
        } else {
            uyari = "Bu dosyada sınav bulunamadı."
        }
    }
}
