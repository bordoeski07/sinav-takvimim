// Görünüm seçimi. <head> içinde, sayfa çizilmeden önce çalışır.
const Gorunum = (() => {
  const G = { bulut: ['Bulut', 'Beyaz kartlar, açık mavi'], lavanta: ['Lavanta', 'Yuvarlak başlık, lila'], adacayi: ['Adaçayı', 'Çizgisiz ay, noktalı günler'], seftali: ['Şeftali', 'Karo günler, sıcak renkler'], klasik: ['Klasik', 'Önceki sarı görünüm'] };
  const T = { oto: 'Otomatik', acik: 'Açık', koyu: 'Koyu' };
  const oku = (k, o, v) => { try { const x = localStorage.getItem('tk_' + k); return Object.hasOwn(o, x) ? x : v; } catch { return v; } };
  const yaz = (k, v) => { try { localStorage.setItem('tk_' + k, v); } catch {} };
  let g = oku('gorunum', G, 'bulut'), t = oku('tema', T, 'oto'), ciz = () => {};
  const sistem = matchMedia('(prefers-color-scheme:dark)'), kok = document.documentElement;
  const koyu = () => t === 'koyu' || (t === 'oto' && sistem.matches);
  function uygula() {
    kok.dataset.gorunum = g; kok.classList.toggle('y', !koyu() && g !== 'klasik');
    t === 'oto' ? delete kok.dataset.theme : kok.dataset.theme = t === 'koyu' ? 'dark' : 'light';
    window.Kopru?.SystemBars?.setStyle({ style: koyu() ? 'DARK' : 'LIGHT' }).catch(() => {});   // saat ve pil yazısının rengi
    ciz();
  }
  sistem.addEventListener('change', uygula);
  uygula();
  const ornek = k => `<i class="gk" data-gorunum="${k}" aria-hidden="true"><i class="a"><u>2 gün</u>Aralık</i><i class="b">${[14, 15, 16, 17, 21, 22, 23, 24].map((n, i) => `<i style="${{ 1: '--e:#9db8e8', 3: '--e:#eaa0ab', 4: '--e:#c3a5d8', 6: '--e:#e3bb94' }[i] || ''}">${n}</i>`).join('')}</i></i>`;
  function ac(open, dlg) {
    open('Görünüm', `<div class="seg" style="max-width:none;flex:none" role="group" aria-label="Tema">${Object.entries(T).map(([k, a]) => `<button data-t="${k}">${a}</button>`).join('')}</div>
 <div class="gs" role="group" aria-label="Görünüm">${Object.entries(G).map(([k, [a, b]]) => `<button class="gb" data-g="${k}">${ornek(k)}<span>${a}<small>${b}</small></span></button>`).join('')}</div><p class="note" id="gn"></p>`);
    const isaret = () => {
      dlg.querySelectorAll('[data-t]').forEach(b => b.setAttribute('aria-pressed', b.dataset.t === t));
      dlg.querySelectorAll('[data-g]').forEach(b => b.setAttribute('aria-pressed', b.dataset.g === g));
      dlg.querySelector('#gn').textContent = koyu() ? 'Şu an koyu tema açık. Seçtiğin görünümü açık temada görürsün, koyu tema hep aynı kalır.' : 'Seçtiğin görünüm hemen uygulanır. Koyu tema hep aynı kalır.';
    };
    dlg.querySelectorAll('[data-t]').forEach(b => b.onclick = () => { yaz('tema', t = b.dataset.t); uygula(); isaret(); });
    dlg.querySelectorAll('[data-g]').forEach(b => b.onclick = () => { yaz('gorunum', g = b.dataset.g); uygula(); isaret(); });
    isaret();
  }
  return { ac, bagla: f => { ciz = f; uygula(); } };
})();
