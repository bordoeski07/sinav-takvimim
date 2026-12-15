// Okulun Excel dosyasından sınavları çıkarır. Liste (başlıklı tablo) ve ızgara (gün × saat / sınıf) düzenlerini tanır.
const Sinav = (() => {
  const pad = n => String(n).padStart(2, '0');
  const iso = (y, m, d) => `${y}-${pad(m)}-${pad(d)}`;
  const norm = s => String(s ?? '').toLocaleLowerCase('tr').normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/ı/g, 'i').replace(/\s+/g, ' ').trim();
  const key = s => norm(s).replace(/[^a-z0-9]/g, '');
  const AY = { ocak: 1, subat: 2, mart: 3, nisan: 4, mayis: 5, haziran: 6, temmuz: 7, agustos: 8, eylul: 9, ekim: 10, kasim: 11, aralik: 12, january: 1, february: 2, march: 3, april: 4, may: 5, june: 6, july: 7, august: 8, september: 9, october: 10, november: 11, december: 12 };
  const ayRe = new RegExp(`(\\d{1,2})\\s*(${Object.keys(AY).join('|')})\\s*,?\\s*(\\d{4})?`);
  const ok = (y, m, d) => { const t = new Date(y, m - 1, d); return y > 1999 && y < 2100 && t.getMonth() === m - 1 && t.getDate() === d ? iso(y, m, d) : null; };
  // Yıl yazmıyorsa bugüne en yakın yıl
  const guess = (m, d, now) => [-1, 0, 1].map(k => ok(now.getFullYear() + k, m, d)).filter(Boolean).sort((a, b) => Math.abs(new Date(a) - now) - Math.abs(new Date(b) - now))[0] || null;

  function parseDate(s, now = new Date(), loose = false) {
    const t = norm(s); let m;
    if (m = t.match(/(\d{4})[-./](\d{1,2})[-./](\d{1,2})/)) return ok(+m[1], +m[2], +m[3]);
    if (m = t.match(/(\d{1,2})\s*([./-])\s*(\d{1,2})\s*\2\s*(\d{4}|\d{2})(?!\d)/)) return ok(m[4].length === 2 ? 2000 + +m[4] : +m[4], +m[3], +m[1]);
    if (m = t.match(ayRe)) return m[3] ? ok(+m[3], AY[m[2]], +m[1]) : guess(AY[m[2]], +m[1], now);
    if (loose && (m = t.match(/^(\d{1,2})[./](\d{1,2})(?![\d:])/))) return guess(+m[2], +m[1], now);
    return null;
  }
  function parseTimes(s) {
    const t = String(s ?? '').replace(/\d{1,4}\s*([-./])\s*\d{1,2}\s*\1\s*\d{2,4}(?!\d)/g, ' ');
    const out = [], re = /(^|[^\d.:])(\d{1,2})[:.](\d{2})(?:[:.]00)?(?![\d]|[.:]\d)/g; let m;
    while (m = re.exec(t)) if (+m[2] < 24 && +m[3] < 60) out.push(pad(m[2]) + ':' + m[3]);
    return out;
  }

  // SheetJS sayfası → {t: metin, d: tarih, h: [saatler]} ızgarası; birleşik hücreler doldurulur
  function grid(XLSX, ws, now, d1904) {
    if (!ws['!ref']) return [];
    const R = XLSX.utils.decode_range(ws['!ref']), rows = [];
    const er = Math.min(R.e.r, R.s.r + 4000), ec = Math.min(R.e.c, R.s.c + 80);
    for (let r = R.s.r; r <= er; r++) {
      const row = [];
      for (let c = R.s.c; c <= ec; c++) {
        const x = ws[XLSX.utils.encode_cell({ r, c })], o = { t: '', d: null, h: [] };
        if (x && x.v != null && x.t !== 'e') {
          o.t = String(x.t === 's' ? x.v : x.w ?? x.v).trim();
          if (x.t === 'n' && x.z && XLSX.SSF.is_date(x.z)) {
            const p = XLSX.SSF.parse_date_code(x.v, { date1904: d1904 });
            if (p) {
              if (x.v >= 1) o.d = ok(p.y, p.m, p.d);
              if (x.v < 1 || x.v % 1 > 1e-6) o.h = [pad(p.H) + ':' + pad(p.M)];
            }
          } else { o.d = parseDate(o.t, now); o.h = parseTimes(o.t); }
        }
        row.push(o);
      }
      rows.push(row);
    }
    for (const g of ws['!merges'] || []) {
      const src = rows[g.s.r - R.s.r]?.[g.s.c - R.s.c]; if (!src || !src.t) continue;
      for (let r = g.s.r; r <= Math.min(g.e.r, er); r++) for (let c = g.s.c; c <= Math.min(g.e.c, ec); c++) rows[r - R.s.r][c - R.s.c] = { ...src, m: g.e.c > g.s.c };
    }
    return rows;
  }

  const COL = [
    ['skip', /^(sira|no|s\.? ?no|#|ogrenci sayisi|mevcut|sure)/],
    ['date', /tarih|\bdate\b/],
    ['end', /bitis|\bend\b/],
    ['time', /saat|\btime\b|baslangic|\bstart\b|oturum/],
    ['type', /sinav (tur|sekl|tip)|^tur(u)?$|^type$/],
    ['place', /derslik|salon|sinav yeri|^yer|\broom\b|amfi|\bplace\b|location|sinav sinif/],
    ['teacher', /ogretim|ogretmen|hoca|sorumlu|instructor|lecturer|gozetmen/],
    ['cls', /sinif|sube|bolum|program|section|grup|\bgroup\b|\bclass\b|yariyil|donem/],
    ['code', /(ders|course).*(kod|code)|^kod|^code/],
    ['title', /ders.*ad|^ders(ler|in|i)?$|^course|^sinav( adi)?$|^exam|^subject/],
    ['day', /^gun|^day/],
  ];
  function header(row) {
    const map = {};
    row.forEach((c, i) => {
      const t = norm(c.t); if (!t || t.length > 40 || c.d) return;
      const k = COL.find(([, re]) => re.test(t))?.[0];
      if (k && map[k] == null) map[k] = i;
    });
    const texts = new Set(row.map(c => c.t).filter(Boolean));
    return (map.code != null || map.title != null) && (map.date != null || map.time != null || map.day != null) && texts.size >= 2 ? map : null;
  }
  const KOD = /^[A-ZÇĞİÖŞÜ]{2,6}\s?-?\d{3,4}[A-Z]?\b/;
  const join = (code, name) => !code ? name : !name ? code : key(name).includes(key(code)) ? name : `${code} ${name}`;
  const clean = s => String(s ?? '').replace(/\s+/g, ' ').trim();

  function list(rows, r0, H, now) {
    const out = []; let carry = null, lastT = [];
    const get = (row, k) => H[k] == null ? '' : clean(row[H[k]]?.t);
    for (let r = r0 + 1; r < rows.length; r++) {
      const row = rows[r]; if (!row.some(c => c.t)) continue;
      const h2 = header(row); if (h2) { H = h2; continue; }
      const code = get(row, 'code'), name = get(row, 'title');
      const any = row.find(c => c.d);
      const titleCell = row[H.title ?? H.code];
      if (any && (!(code || name) || titleCell.d)) { carry = any.d; lastT = []; continue; }
      let d = H.date != null ? row[H.date].d || parseDate(row[H.date].t, now, true) : null;
      if (!d && H.day != null) d = row[H.day].d;
      if (!d && H.date == null) d = any?.d;
      if (d) { if (d !== carry) lastT = []; carry = d; } else d = carry;
      if (!(code || name) || !d) continue;
      // Tarih hücresi dolu ama okunamıyorsa (ör. "ilan edilecek") önceki tarihi yapıştırma
      if (H.date != null && row[H.date].t && !row[H.date].d && !parseDate(row[H.date].t, now, true)) continue;
      let t = H.time != null ? row[H.time].h : [];
      if (!t.length && H.date != null) t = row[H.date].h;
      const raw = get(row, 'time');
      if (!t.length && !raw) t = lastT; else lastT = t;
      const end = (H.end != null && row[H.end].h[0]) || t[1] || '';
      out.push({ date: d, start: t[0] || '', end, title: join(code, name), place: get(row, 'place'), cls: get(row, 'cls'), note: [get(row, 'type'), get(row, 'teacher'), raw && !t.length ? raw : ''].filter(Boolean).join(' · ') });
    }
    return out;
  }

  function cells(o, base, cls) {
    const lines = o.t.split(/\r?\n/).map(clean).filter(Boolean); if (!lines.length) return [];
    const codes = lines.filter(l => KOD.test(l));
    const t = o.h.length ? o.h : base.h, mk = (title, rest) => ({ date: base.d, start: t[0] || '', end: t[1] || '', title, place: '', cls, note: [rest, t.length ? '' : base.label].filter(Boolean).join(' · ') });
    if (codes.length > 1) return codes.map(l => mk(l, ''));
    return [mk(lines[0], lines.slice(1).join(' · '))];
  }
  function matrix(rows) {
    const byR = new Map(), byC = new Map(), put = (m, k, v) => (m.get(k) || m.set(k, new Set()).get(k)).add(v);
    rows.forEach((row, r) => row.forEach((c, i) => { if (c.d) { put(byR, r, c.d); put(byC, i, c.d); } }));
    const best = m => [...m].sort((a, b) => b[1].size - a[1].size)[0];
    const R = best(byR), C = best(byC); if (!R) return [];
    const out = [], isTxt = c => c.t && !c.d && !/^\d+$/.test(c.t) && /[a-zçğıöşü]{2}/i.test(c.t);
    const pureTime = c => c.h.length && c.t.replace(/[\d.:\s\-–—]/g, '').length < 3;
    const gunAdi = /^(pazartesi|sali|carsamba|persembe|cuma|cumartesi|pazar)$/, slot = /^\d{1,2}\s*\.?\s*(ders|oturum|seans)?( saati)?$/;
    if (C[1].size >= R[1].size) {                      // tarihler aşağı doğru
      const c0 = C[0], first = rows.findIndex(r => r[c0].d);
      const head = rows.slice(0, first).reverse().find(r => new Set(r.map(c => c.t).filter(Boolean)).size > 1) || [];
      const W = rows[0].length, n = [...Array(W)].map((_, i) => i === c0 ? 0 : rows.slice(first).filter(r => pureTime(r[i])).length);
      const tc = Math.max(...n) ? n.indexOf(Math.max(...n)) : -1; let d = null;
      for (let r = first; r < rows.length; r++) {
        d = rows[r][c0].d || d; const tcell = tc < 0 ? null : rows[r][tc];
        const sl = rows[r].find((c, i) => i !== c0 && slot.test(norm(c.t)));
        rows[r].forEach((c, i) => {
          if (i === c0 || i === tc || !isTxt(c) || gunAdi.test(norm(c.t)) || slot.test(norm(c.t)) || c.t === rows[r][c0].t) return;
          const hd = head[i] || { t: '', h: [] }, ht = hd.h.length > 0;
          out.push(...cells(c, { d, h: tcell?.h.length ? tcell.h : ht ? hd.h : rows[r][c0].h, label: sl ? clean(sl.t).replace(/^\d+\.?$/, m => parseInt(m) + '. ders') : '' }, ht ? '' : clean(hd.t)));
        });
      }
    } else {                                           // tarihler yana doğru
      const r0 = R[0], c1 = rows[r0].findIndex(c => c.d); let top = rows[r0];
      for (let r = r0 + 1; r < rows.length; r++) {
        if (rows[r].filter(c => c.d).length > 1) { top = rows[r]; continue; }
        const left = rows[r].slice(0, c1), tcell = left.find(c => c.h.length), sl = left.find(c => slot.test(norm(c.t)));
        const lab = left.filter(c => c !== tcell && c !== sl && c.t).map(c => clean(c.t))[0] || '';
        for (let i = c1; i < rows[r].length; i++) {
          const c = rows[r][i];
          if (!top[i]?.d || !isTxt(c) || gunAdi.test(norm(c.t))) continue;
          out.push(...cells(c, { d: top[i].d, h: tcell?.h || [], label: sl ? clean(sl.t).replace(/^\d+\.?$/, m => parseInt(m) + '. ders') : '' }, lab));
        }
      }
    }
    return out;
  }

  // Aynı dersin birden çok salonu tek sınav olur
  function merge(list) {
    const m = new Map();
    for (const e of list) {
      const k = [e.date, e.start, key(e.title)].join('|'), p = m.get(k);
      if (!p) { m.set(k, { ...e }); continue; }
      for (const f of ['place', 'cls']) if (e[f] && !p[f].split(', ').includes(e[f])) p[f] = [p[f], e[f]].filter(Boolean).join(', ');
      if (e.end > p.end) p.end = e.end;
    }
    return [...m.values()].sort((a, b) => (a.date + a.start + a.title).localeCompare(b.date + b.start + b.title));
  }
  function kindOf(text) {
    const t = norm(text);
    return /butunleme|\bbut\b|make.?up|resit/.test(t) ? 'Bütünleme' : /mazeret/.test(t) ? 'Mazeret' : /\bfinal|yariyil sonu|yil sonu|donem sonu/.test(t) ? 'Final' : /\bvize|ara ?sinav|midterm/.test(t) ? 'Vize' : /quiz|kisa sinav/.test(t) ? 'Quiz' : /yazili/.test(t) ? 'Yazılı' : '';
  }
  function sheet(rows, now = new Date()) {
    for (let r = 0; r < Math.min(rows.length, 60); r++) { const H = header(rows[r]); if (H) { const l = list(rows, r, H, now); if (l.length) return merge(l); } }
    return merge(matrix(rows));
  }
  function book(XLSX, data, name = '', now = new Date()) {
    const wb = XLSX.read(data, { type: 'array', cellNF: true }), d1904 = !!wb.Workbook?.WBProps?.date1904;
    return wb.SheetNames.map(n => {
      const rows = grid(XLSX, wb.Sheets[n], now, d1904);
      const top = rows.slice(0, 6).flat().map(c => c.t).join(' ');
      return { name: n, rows, exams: sheet(rows, now), type: kindOf(n) || kindOf(top) || kindOf(name) };
    }).filter(s => s.rows.some(r => r.some(c => c.t)));
  }
  return { book, sheet, merge, parseDate, parseTimes, norm, key, kindOf };
})();
if (typeof module !== 'undefined') module.exports = Sinav;
