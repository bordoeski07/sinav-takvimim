// iPhone uygulaması: kayıtları telefonun içinde tutar, hatırlatıcıları iOS bildirimi olarak kurar.
const Yerel = (() => {
  const p2 = n => String(n).padStart(2, '0');
  const sonra = (d, n) => { const [y, m, g] = d.split('-').map(Number), t = new Date(y, m - 1, g + n); return `${t.getFullYear()}-${p2(t.getMonth() + 1)}-${p2(t.getDate())}`; };
  const M = new Map(), dinle = [];
  let idb = null;
  const ist = r => new Promise((ok, no) => { r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error); });
  const ac = new Promise((ok, no) => {
    const r = indexedDB.open('takvim', 1);
    r.onupgradeneeded = () => r.result.createObjectStore('kayit');
    r.onsuccess = () => ok(r.result); r.onerror = () => no(r.error);
  });
  async function yaz(isler) {                       // [[yol, veri | undefined]] tek seferde yazılır
    await new Promise((ok, no) => {
      const t = idb.transaction('kayit', 'readwrite'), s = t.objectStore('kayit');
      for (const [k, v] of isler) v === undefined ? s.delete(k) : s.put(v, k);
      t.oncomplete = ok;
      t.onerror = t.onabort = () => no(t.error?.name === 'QuotaExceededError' ? { code: 'quota_exceeded' } : t.error);
    });
    for (const [k, v] of isler) v === undefined ? M.delete(k) : M.set(k, v);
    haber();
  }
  const kopya = x => JSON.parse(JSON.stringify(x));
  const anlik = () => ({ docs: [...M].filter(([k]) => k.startsWith('events/')).map(([k, v]) => ({ id: k.slice(7), data: () => v })), metadata: { fromCache: false } });
  const haber = () => dinle.forEach(f => f(anlik()));
  const db = {
    doc: p => ({ set: d => yaz([[p, kopya(d)]]), delete: () => yaz([[p, undefined]]), get: async () => ({ exists: M.has(p), data: () => M.get(p) }) }),
    collection: () => ({ limit: () => ({ onSnapshot: f => { dinle.push(f); f(anlik()); } }) }),
  };
  const hazir = ac.then(async d => {
    idb = d;
    const s = d.transaction('kayit').objectStore('kayit'), [k, v] = await Promise.all([ist(s.getAllKeys()), ist(s.getAll())]);
    k.forEach((x, i) => M.set(x, v[i]));
    return db;
  });
  window.claude = { use: async n => n === 'db' ? hazir : null };

  // Dosyayı iOS paylaş menüsüyle verir
  const K = window.Kopru;
  async function ver(ad, tur, metin) {
    const { uri } = await K.Filesystem.writeFile({ path: ad, data: metin, directory: K.Directory.Cache, encoding: K.Encoding.UTF8 });
    try { await K.Share.share({ files: [uri] }); } catch (e) { if (!/cancel/i.test(e?.message || '')) throw e; }
  }

  // Bildirimler: iOS en çok 64 bekleyen bildirime izin verir, en yakın 60 tanesi kurulur.
  // Her kayıtta ve uygulama her öne geldiğinde liste baştan kurulur.
  const metinGun = (d, an) => {
    const g = Math.round((new Date(d + 'T12:00') - new Date(gun(an) + 'T12:00')) / 864e5);
    return g === 0 ? 'Bugün' : g === 1 ? 'Yarın' : new Date(d + 'T12:00').toLocaleDateString('tr-TR', { day: 'numeric', month: 'long', weekday: 'long' });
  };
  const gun = t => `${t.getFullYear()}-${p2(t.getMonth() + 1)}-${p2(t.getDate())}`;
  function plan(olaylar, varMi, simdi = new Date()) {
    const o = [];
    for (const e of olaylar) {
      if (!+e.remind || !e.date) continue;
      const ekle = d => {                            // saati olmayan etkinlikte sabah 09:00 esas alınır
        const at = new Date(`${d}T${e.start || '09:00'}:00`); at.setMinutes(at.getMinutes() - +e.remind);
        if (at > simdi) o.push({ at, title: e.title, body: [metinGun(d, at) + (e.start ? ' ' + e.start : ''), e.place].filter(Boolean).join(' · ') });
      };
      if (!e.repeat) { ekle(e.date); continue; }
      const bas = gun(simdi), ilk = e.date > bas ? e.date : bas;
      for (let i = 0, n = 0; i < 400 && n < 60; i++) { const d = sonra(ilk, i); if (varMi(e, d)) { ekle(d); n++; } }
    }
    return o.sort((a, b) => a.at - b.at).slice(0, 60);
  }
  let izin = '', sira = Promise.resolve(), bekle;
  async function kurHepsi(L) {
    const N = K.LocalNotifications, eski = (await N.getPending()).notifications;
    if (L.length) {
      izin = (await N.checkPermissions()).display;
      if (izin.startsWith('prompt')) izin = (await N.requestPermissions()).display;
    }
    if (eski.length) await N.cancel({ notifications: eski.map(x => ({ id: x.id })) });
    if (L.length && izin === 'granted') await N.schedule({ notifications: L.map((x, i) => ({ id: i + 1, title: x.title, body: x.body, sound: 'default.caf', schedule: { at: x.at } })) });
  }
  function hatirlat(olaylar, varMi) {
    clearTimeout(bekle);
    bekle = setTimeout(() => { const L = plan([...olaylar], varMi); sira = sira.then(() => kurHepsi(L)).catch(e => console.error('Bildirimler kurulamadı', e)); }, 400);
  }
  const bildirimKapali = () => izin === 'denied';

  const yedek = () => JSON.stringify({ takvimYedegi: 1, tarih: new Date().toISOString(), kayitlar: Object.fromEntries(M) }, null, 1);
  async function yukle(metin) {
    const k = JSON.parse(metin);
    if (k?.takvimYedegi !== 1 || typeof k.kayitlar !== 'object') throw Error('yedek değil');
    const L = Object.entries(k.kayitlar).filter(([p, v]) => /^(events\/[\w-]{1,80}|settings\/main)$/.test(p) && v && typeof v === 'object' && !Array.isArray(v));
    await yaz(L.map(([p, v]) => [p, kopya(v)]));
    return L.filter(([p]) => p.startsWith('events/')).length;
  }

  // Takvim dosyası (.ics)
  function ics(L) {
    const kac = s => String(s).replace(/\\/g, '\\\\').replace(/\r?\n/g, '\\n').replace(/([,;])/g, '\\$1');
    const g = d => d.replace(/-/g, ''), z = (d, t) => `${g(d)}T${t.replace(':', '')}00`;
    const en = new TextEncoder(), katla = s => { let o = '', n = 0; for (const c of s) { const b = en.encode(c).length; if (n + b > 73) { o += '\r\n '; n = 1; } o += c; n += b; } return o; };
    const damga = new Date().toISOString().replace(/[-:]|\.\d+/g, ''), o = ['BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//Sinav takvimim//TR', 'CALSCALE:GREGORIAN'];
    for (const e of L) {
      o.push('BEGIN:VEVENT', `UID:${e.id}@sinav-takvimim`, `DTSTAMP:${damga}`, `SUMMARY:${kac(e.title)}`);
      if (e.start) {
        let d = e.endDate || e.date, t = e.end;
        if (!t) { const m = +e.start.slice(0, 2) * 60 + +e.start.slice(3) + 60; t = p2(Math.floor(m / 60) % 24) + ':' + p2(m % 60); if (m >= 1440 && !e.endDate) d = sonra(d, 1); }
        o.push(`DTSTART:${z(e.date, e.start)}`, `DTEND:${z(d, t)}`);
      } else o.push(`DTSTART;VALUE=DATE:${g(e.date)}`, `DTEND;VALUE=DATE:${g(sonra(e.endDate || e.date, 1))}`);
      const f = { gun: 'DAILY', hafta: 'WEEKLY', ay: 'MONTHLY', yil: 'YEARLY' }[e.repeat];
      if (f) o.push(`RRULE:FREQ=${f}${e.until ? `;UNTIL=${g(e.until)}${e.start ? 'T235959' : ''}` : ''}`);
      for (const d of f ? e.skip : []) o.push(e.start ? `EXDATE:${z(d, e.start)}` : `EXDATE;VALUE=DATE:${g(d)}`);
      if (e.place) o.push(`LOCATION:${kac(e.place)}`);
      if (e.note) o.push(`DESCRIPTION:${kac(e.note)}`);
      if (+e.remind) o.push('BEGIN:VALARM', 'ACTION:DISPLAY', `DESCRIPTION:${kac(e.title)}`, `TRIGGER:-PT${+e.remind}M`, 'END:VALARM');
      o.push('END:VEVENT');
    }
    return [...o, 'END:VCALENDAR', ''].map(katla).join('\r\n');
  }
  return { ver, yedek, yukle, ics, plan, hatirlat, bildirimKapali };
})();
