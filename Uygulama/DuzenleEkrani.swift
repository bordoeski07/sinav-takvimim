import SwiftUI

struct DuzenleEkrani: View {
    @Environment(Depo.self) private var depo
    @Environment(\.dismiss) private var kapat
    @Environment(\.renk) private var r
    @State private var t: Taslak
    @State private var soru: Soru?
    @FocusState private var odak: Bool
    private let ilk: Taslak

    enum Soru { case sil, kaydet }

    init(ilk: Taslak) { self.ilk = ilk; _t = State(initialValue: ilk) }

    private var kaynak: Olay? { ilk.kaynak }
    private var kilitli: Bool { kaynak.map { !$0.duzenlenebilir } ?? false }
    private var tahmin: Tur { Tur.tahmin(t.baslik) }
    private var bos: Bool { t.baslik.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Başlık", text: $t.baslik, axis: .vertical).font(.system(size: 20, weight: .semibold)).focused($odak).accessibilityIdentifier("baslik")
                    ScrollView(.horizontal) {
                        HStack(spacing: 7) { ForEach(Tur.allCases) { turDugmesi($0) } }
                    }
                    .scrollIndicators(.hidden)
                } footer: {
                    if t.tur == nil, !bos { Text("Tür başlıktan anlaşıldı: \(tahmin.ad). Yanlışsa doğrusuna dokun.") }
                }
                .listRowBackground(r.kart)
                Section {
                    Toggle("Tüm gün", isOn: $t.tumGun)
                    DatePicker("Başlangıç", selection: Binding(get: { t.basla }, set: { y in
                        let sure = t.bitis.timeIntervalSince(t.basla)
                        t.basla = y; t.bitis = y.addingTimeInterval(max(sure, 0))
                    }), displayedComponents: t.tumGun ? .date : [.date, .hourAndMinute])
                    DatePicker("Bitiş", selection: $t.bitis, in: t.basla..., displayedComponents: t.tumGun ? .date : [.date, .hourAndMinute])
                    if !t.tumGun {
                        HStack(spacing: 7) {
                            ForEach([30, 60, 90, 120, 180], id: \.self) { m in
                                let s = Int(t.bitis.timeIntervalSince(t.basla) / 60) == m
                                Button(m == 30 ? "30 dk" : m % 60 == 0 ? "\(m / 60) sa" : "1,5 sa") { t.bitis = t.basla.ekle(dakika: m) }
                                    .font(.system(size: 14, weight: .medium)).frame(maxWidth: .infinity).frame(height: 34)
                                    .background(s ? r.vurgu : r.yumusak, in: .capsule).foregroundStyle(s ? r.vurguYazi : r.yazi).buttonStyle(.plain)
                            }
                        }
                    }
                }
                .listRowBackground(r.kart)
                Section {
                    TextField("Yer", text: $t.yer)
                    Picker("Tekrar", selection: $t.tekrar) { ForEach(Tekrar.allCases.filter { $0 != .ozel || ilk.tekrar == .ozel }) { Text($0.ad).tag($0) } }
                    if t.tekrar != .yok, t.tekrar != .ozel {
                        Toggle("Tekrarın son günü", isOn: Binding(get: { t.tekrarBitis != nil }, set: { t.tekrarBitis = $0 ? t.basla.ekle(gun: 98) : nil }))
                        if let b = t.tekrarBitis { DatePicker("Son gün", selection: Binding(get: { b }, set: { t.tekrarBitis = $0 }), in: t.basla..., displayedComponents: .date) }
                    }
                    Picker("Uyarı", selection: $t.uyari) {
                        Text("Yok").tag(Int?.none)
                        ForEach(uyarilar, id: \.self) { Text(uyariAdi($0)).tag(Int?.some($0)) }
                    }
                    Picker("Takvim", selection: $t.takvimID) { ForEach(depo.yazilabilir, id: \.calendarIdentifier) { Text($0.title).tag(String?.some($0.calendarIdentifier)) } }
                }
                .listRowBackground(r.kart)
                Section { TextField("Not", text: $t.not, axis: .vertical).lineLimit(3...8) }.listRowBackground(r.kart)
                if kaynak != nil, !kilitli {
                    Section { Button("Etkinliği sil", role: .destructive) { soru = .sil }.foregroundStyle(.red).frame(maxWidth: .infinity) }.listRowBackground(r.kart)
                }
            }
            .disabled(kilitli)
            .scrollContentBackground(.hidden).background(r.zemin)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(kaynak == nil ? "Yeni etkinlik" : kilitli ? "Salt okunur" : "Düzenle").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(kilitli ? "Kapat" : "Vazgeç") { kapat() } }
                if !kilitli {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(kaynak == nil ? "Ekle" : "Kaydet") { kaynak?.tekrarli == true && t != ilk ? soru = .kaydet : kaydet(false) }.fontWeight(.semibold).disabled(bos)
                    }
                }
            }
            .confirmationDialog(soru == .sil ? "Bu etkinlik silinsin mi?" : "Bu etkinlik tekrarlanıyor", isPresented: Binding(get: { soru != nil }, set: { if !$0 { soru = nil } }), titleVisibility: .visible, presenting: soru) { s in
                if s == .sil {
                    Button(kaynak?.tekrarli == true ? "Yalnızca bu günü sil" : "Sil", role: .destructive) { sil(false) }
                    if kaynak?.tekrarli == true { Button("Bunu ve sonrakileri sil", role: .destructive) { sil(true) } }
                } else {
                    Button("Yalnızca bu günü değiştir") { kaydet(false) }
                    Button("Bunu ve sonrakileri değiştir") { kaydet(true) }
                }
                Button("Vazgeç", role: .cancel) {}
            }
        }
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
        .onAppear { if kaynak == nil, ilk.baslik.isEmpty { odak = true } }
    }

    private func turDugmesi(_ x: Tur) -> some View {
        let s = (t.tur ?? (bos ? nil : tahmin)) == x
        return Button { t.tur = t.tur == x ? nil : x } label: {
            Text(x.ad).font(.system(size: 14, weight: .semibold)).padding(.horizontal, 13).frame(height: 34)
                .foregroundStyle(s ? .white : r.koyu ? r.yazi : r.kutuYazi(x)).background(s ? Color(hex: x.hex) : r.koyu ? r.yumusak : r.kutu(x), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(s ? .isSelected : [])
    }

    private var uyarilar: [Int] {
        let L = [0, 10, 30, 60, 120, 1440, 2880]
        return ilk.uyari.map { L.contains($0) ? L : (L + [$0]).sorted() } ?? L
    }
    private func uyariAdi(_ m: Int) -> String {
        m == 0 ? "Başladığında" : m % 1440 == 0 ? "\(m / 1440) gün önce" : m % 60 == 0 ? "\(m / 60) saat önce" : "\(m) dakika önce"
    }
    private func kaydet(_ sonrakiler: Bool) { if depo.kaydet(t, sonrakiler: sonrakiler) { kapat() } }
    private func sil(_ sonrakiler: Bool) { if let k = kaynak { depo.sil(k, sonrakiler: sonrakiler) }; kapat() }
}
