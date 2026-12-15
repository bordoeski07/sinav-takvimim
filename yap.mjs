// Ana uygulamadan (../index.html, ../parser.js) iPhone uygulamasının içeriğini (www) üretir.
// Ana uygulama değişince çalıştır:  node iphone/yap.mjs   sonra GitHub'a gönder.
import { readFileSync as oku, writeFileSync as yaz, mkdirSync } from 'node:fs';
const kop = (a, b) => yaz(b, oku(a));
const u = p => new URL(p, import.meta.url);
let h = oku(u('../index.html'), 'utf8').replace(/\r\n/g, '\n');
function degis(ad, eski, yeni) {
  const n = h.split(eski).length - 1;
  if (n !== 1) { console.error(`HATA: "${ad}" bölümü ana uygulamada ${n} kez bulundu, 1 olmalıydı. index.html değişmiş, yap.mjs içindeki bu adımı güncelle. Hiçbir dosya yazılmadı.`); process.exit(1); }
  h = h.replace(eski, () => yeni);
}
const satir = bas => { const L = h.split('\n').filter(x => x.trimStart().startsWith(bas)); return L.length === 1 ? L[0] : bas + ' (satır bulunamadı)'; };

degis('claude arama etiketi', satir('<meta name="claude:search"') + '\n', '');
degis('viewport', 'content="width=device-width,initial-scale=1">', `content="width=device-width,initial-scale=1,viewport-fit=cover">`);
degis('yazı tipi', satir('<link rel="stylesheet" href="https://fonts.googleapis.com') + '\n', '');
degis('stil', '<style>\n', `<style>
@font-face{font-family:Lexend;font-weight:100 900;font-display:swap;src:url(lexend-latin-ext-wght-normal.woff2) format("woff2");unicode-range:U+0100-02BA,U+02BD-02C5,U+02C7-02CC,U+02CE-02D7,U+02DD-02FF,U+0304,U+0308,U+0329,U+1D00-1DBF,U+1E00-1E9F,U+1EF2-1EFF,U+2020,U+20A0-20AB,U+20AD-20C0,U+2113,U+2C60-2C7F,U+A720-A7FF}
@font-face{font-family:Lexend;font-weight:100 900;font-display:swap;src:url(lexend-latin-wght-normal.woff2) format("woff2");unicode-range:U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0304,U+0308,U+0329,U+2000-206F,U+20AC,U+2122,U+2191,U+2193,U+2212,U+2215,U+FEFF,U+FFFD}
`);
degis('stil sonu', '</style></head>', 'header{padding-top:calc(10px + env(safe-area-inset-top,0px))}body{overscroll-behavior:none}\n</style>\n<link rel="stylesheet" href="gorunum.css">\n<script src="gorunum.js"></script></head>');
degis('betikler', '<script src="parser.js"></script>', '<script src="parser.js"></script>\n<script src="kopru.js"></script>\n<script src="yerel.js"></script>');
degis('excel kitaplığı', 'https://cdnjs.cloudflare.com/ajax/libs/xlsx/0.18.5/xlsx.full.min.js', 'xlsx.full.min.js');
degis('hatırlatıcı adı', '<label>Google Takvim hatırlatıcısı<', '<label>Hatırlatıcı<');
degis('bildirimleri kur', "banner('');loaded=true", "banner('');loaded=true;Yerel.hatirlat(ev.values(),on)");
degis('öne gelince yenile', 'if(!document.hidden)render()', 'if(!document.hidden){render();if(loaded)Yerel.hatirlat(ev.values(),on)}');
degis('kayıt hatası', "Kayıtlara ulaşılamıyor. Takvimi claude.ai\\'de kendi hesabınla açtığında etkinliklerin görünür.", 'Kayıtlar açılamadı. Uygulamayı kapatıp yeniden aç.');
h = h.split('Kayıt için claude.ai hesabınla oturum açman gerekiyor.').join('Kayıtlar açılamadı. Uygulamayı kapatıp yeniden aç.');
degis('okunamayan dosya', "Dosyayı sohbette Claude\\'a gönder, senin için eklesin.", 'Sınavları artı düğmesiyle elle ekleyebilirsin.');
degis('menü 1', satir('<button id="m1">'), ` <button id="mg">\${I('<circle cx="11" cy="11" r="8"/><path d="M11 3a8 8 0 010 16z" fill="currentColor"/>')}<span>Görünüm<small>Renkleri ve açık, koyu temayı seç</small></span></button>
 \${Yerel.bildirimKapali()?'<p class="bad">Bildirimler kapalı. iPhone Ayarlar > Bildirimler > Sınavlarım bölümünden aç.</p>':''}
 <button id="m1">\${I('<rect x="4" y="5" width="14" height="13" rx="2"/><path d="M4 9h14M8 3v4M14 3v4"/>')}<span>Telefon takvimine aktar<small>Gelecek etkinlikleri .ics dosyası olarak ver</small></span></button>`);
degis('görünüm bağla', '\nrender();\n', '\nrender();Gorunum.bagla(render);\n');
degis('menü 2', satir('<button id="m2">'), ` <button id="m2">\${I('<path d="M11 4v10M7 10l4 4 4-4M4 18h14"/>')}<span>Yedek al<small>Bütün kayıtları dosyaya kaydet</small></span></button>
 <button id="my2">\${I('<path d="M11 14V4M7 8l4-4 4 4M4 18h14"/>')}<span>Yedeği geri yükle<small>Yedekteki kayıtlar takvime eklenir</small></span></button><input type="file" id="yf" accept=".json,application/json" hidden>`);
degis('menü notu', satir('<p class="note">Telefonda Claude uygulamasından'), ' <p class="note">Kayıtların yalnızca bu telefonda durur. Uygulamayı silersen onlar da silinir, ara sıra yedek al.</p>`);');
degis('menü 1 işlevi', satir("$('#m1').onclick="), ` $('#mg').onclick=()=>Gorunum.ac(open,dlg);
 $('#m1').onclick=()=>{const L=[...ev.values()].filter(e=>e.date&&(e.repeat?!e.until||e.until>=today():(e.endDate||e.date)>=today()));dlg.close();L.length?Yerel.ver('takvim.ics','text/calendar',Yerel.ics(L)).catch(()=>toast('Dosya hazırlanamadı.')):toast('Aktarılacak etkinlik yok.')};`);
degis('menü 2 işlevi', satir("$('#m2').onclick="), ` $('#m2').onclick=()=>{dlg.close();Yerel.ver('takvim-yedek-'+today()+'.json','application/json',Yerel.yedek()).catch(()=>toast('Dosya hazırlanamadı.'))};
 $('#my2').onclick=()=>$('#yf').click();
 $('#yf').onchange=async()=>{const f=$('#yf').files[0];if(!f)return;try{const n=await Yerel.yukle(await f.text());dlg.close();toast(n+' kayıt yüklendi')}catch(x){console.error(x);dlg.close();toast('Bu dosya bir takvim yedeği değil.')}};`);

mkdirSync(u('www/'), { recursive: true });
yaz(u('www/index.html'), h); kop(u('../parser.js'), u('www/parser.js'));
for (const f of ['gorunum.css', 'gorunum.js', 'yerel.js', 'kopru.js', 'xlsx.full.min.js', 'lexend-latin-wght-normal.woff2', 'lexend-latin-ext-wght-normal.woff2']) kop(u('kaynak/' + f), u('www/' + f));
console.log('iPhone içeriği hazır (www).');
