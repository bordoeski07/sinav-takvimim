import BackgroundTasks
import SwiftUI
import UserNotifications

/// Bildirim uygulama açıkken de görünür, dokununca o günü açar
final class BildirimGorevlisi: NSObject, UNUserNotificationCenterDelegate {
    static let tek = BildirimGorevlisi()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        if let s = response.notification.request.content.userInfo["gun"] as? String, let u = URL(string: s) {
            DispatchQueue.main.async { UIApplication.shared.open(u) }
        }
        completionHandler()
    }
}

/// Sınavlarım'ın kendi gönderdiği bildirimler: sınavdan 1 gün ve 2 saat önce, istenirse her sabah günün özeti.
/// Etkinliklere konan "Uyarı" ise iPhone'un takvim uyarısıdır.
enum Bildirim {
    static var sinav: Bool { UserDefaults.standard.object(forKey: "sinavBildirimi") as? Bool ?? true }
    static var sabah: Bool { UserDefaults.standard.bool(forKey: "sabahOzeti") }
    static var sabahDakika: Int { UserDefaults.standard.object(forKey: "sabahDakika") as? Int ?? 480 }

    static func izinIste() async {
        guard sinav || sabah else { return }
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    }

    struct Plan: Equatable { var id: String; var an: Date; var baslik: String; var metin: String; var gun: Date }

    static func planla(_ L: [Olay], simdi: Date = .now, sinav: Bool, sabah: Bool, sabahDakika: Int) -> [Plan] {
        var p: [Plan] = []
        if sinav {
            for o in L where o.tur == .sinav && o.basla > simdi && o.basla < simdi.ekle(gun: 120) {
                let s = o.tumGun ? o.basla.gun.ekle(dakika: 540) : o.basla
                let yer = o.yer.isEmpty ? "" : " · \(o.yer)", saat = o.tumGun ? "" : " \(o.basla.saat)"
                p.append(Plan(id: "s1|\(o.id)", an: s.ekle(gun: -1), baslik: o.baslik, metin: "Yarın\(saat)\(yer)", gun: o.basla.gun))
                if !o.tumGun { p.append(Plan(id: "s2|\(o.id)", an: s.ekle(dakika: -120), baslik: o.baslik, metin: "2 saat kaldı,\(saat)\(yer)", gun: o.basla.gun)) }
            }
        }
        p = Array(p.filter { $0.an > simdi }.sorted { $0.an < $1.an }.prefix(40))
        if sabah {
            let G = TakvimOku.gunlere(L)
            for i in 0..<14 {
                let g = simdi.gun.ekle(gun: i), an = g.ekle(dakika: sabahDakika)
                guard an > simdi, let E = G[g], !E.isEmpty else { continue }
                let ilk = E.first { !$0.tumGun }
                let kisa = E.prefix(3).map { $0.tumGun ? $0.baslik : "\($0.basla.saat) \($0.baslik)" }.joined(separator: ", ")
                p.append(Plan(id: "o|\(i)", an: an, baslik: "Bugün \(E.count) etkinliğin var" + (ilk.map { ", ilki \($0.basla.saat)" } ?? ""), metin: kisa + (E.count > 3 ? " ve \(E.count - 3) tane daha" : ""), gun: g))
            }
        }
        return p
    }

    static func kur(_ L: [Olay]) async {
        let m = UNUserNotificationCenter.current()
        guard await m.notificationSettings().authorizationStatus == .authorized else { return }
        let p = planla(L, sinav: sinav, sabah: sabah, sabahDakika: sabahDakika)
        m.removeAllPendingNotificationRequests()
        for x in p {
            let c = UNMutableNotificationContent()
            c.title = x.baslik; c.body = x.metin; c.sound = .default
            c.userInfo = ["gun": gunBaglantisi(x.gun).absoluteString]
            let t = UNCalendarNotificationTrigger(dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: x.an), repeats: false)
            try? await m.add(UNNotificationRequest(identifier: x.id, content: c, trigger: t))
        }
    }

    static func dene() async -> Bool {
        await izinIste()
        let m = UNUserNotificationCenter.current()
        guard await m.notificationSettings().authorizationStatus == .authorized else { return false }
        let c = UNMutableNotificationContent()
        c.title = "Sınavlarım çalışıyor"; c.body = "Bildirimler böyle görünecek."; c.sound = .default
        try? await m.add(UNNotificationRequest(identifier: "deneme", content: c, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)))
        return true
    }

    /// iPhone uygun gördüğünde uygulamayı arkada açar, takvim değiştiyse bildirimler ve widget yenilenir
    @MainActor static func arkaPlanIste(_ ad: String) {
        let i = BGAppRefreshTaskRequest(identifier: ad)
        i.earliestBeginDate = .now.ekle(dakika: 60)
        try? BGTaskScheduler.shared.submit(i)
    }
}
