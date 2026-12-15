# Sınavlarım (iPhone)

SwiftUI takvim uygulaması ve ana ekran widget'ı (2x2 ve 4x4). Etkinlikler iPhone'un kendi takviminde durur (EventKit), Google hesabı iPhone'da ekliyse Google Takvim'le eşitlenir.

- `Ortak`: uygulama ve widget'ın ortak kodu
- `Uygulama`: ekranlar, kayıt, bildirimler, Excel'den sınav alma
- `Widget`: ana ekran widget'ı
- `UITest`: simülatör testleri (`yerli` dalına gönderince çalışır)

`main` dalına her gönderimde `Sinavlarim.ipa` derlenir ve Releases sayfasına konur. Xcode projesi `project.yml`'den `xcodegen` ile üretilir. En düşük sürüm iOS 17.5.

Bir etkinliğin türü başlığından anlaşılır. Nota `#sınav`, `#ders`, `#çalışma`, `#ödev`, `#toplantı` ya da `#kişisel` yazılırsa o geçerli olur.
