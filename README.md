# Sınavlarım (iPhone)

Takvim uygulamasının iPhone sürümü. GitHub'a her gönderimde macOS üzerinde derlenir, `Sinavlarim.ipa` Releases sayfasına konur.

1. Releases sayfasından `Sinavlarim.ipa` dosyasını Windows bilgisayara indir.
2. iPhone'u kabloyla bağla, Sideloadly'de dosyayı seçip Apple hesabınla yükle.
3. iPhone'da Ayarlar > Genel > VPN ve Aygıt Yönetimi bölümünden hesabına güven. Ayarlar > Gizlilik ve Güvenlik > Geliştirici Modu'nu aç.
4. Ücretsiz Apple hesabıyla uygulama 7 gün açılır. Uygulamayı silmeden aynı dosyayı aynı hesapla yeniden yükle.

Ana uygulama (`../index.html`, `../parser.js`) değişince `node yap.mjs` çalıştır ve GitHub'a gönder.
iPhone'a özel kod `kaynak/yerel.js`, görünüm seçenekleri `kaynak/gorunum.css` ve `kaynak/gorunum.js` içinde. `www` klasörü üretilir, elle değiştirme.
Gerekli en düşük sürüm: iOS 17.5.
