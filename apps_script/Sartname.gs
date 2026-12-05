// ---- Satın alma şartnameleri (RASYON / 2026 / ŞARTNAMELER) ----
// Şartname, satın alınan ürünün 1 kg'ında bulunması gereken asgari içeriği belirler (teslim edilen ürün bu değerin altında olamaz).
// Değerler tablodaki gibi alınır; sapma payı hesaba katılmaz. Belgeler yalnızca okunur, hiçbir dosyaya yazılmaz.
// KVKK: şartnamelerde kişisel veri yoktur; yalnızca ürün adı, birim ve değer saklanır.
var SR_KLASOR_ = '1bvcMXlE9aNg4nc79zjvIbiJBeG0EAmov';
var SR_DOSYA_ = 'sartname.json';
var SR_SURUM_ = 1;

var SR_VARLIK_ = { Uuml: 'Ü', uuml: 'ü', Ouml: 'Ö', ouml: 'ö', Ccedil: 'Ç', ccedil: 'ç', Auml: 'Ä', auml: 'ä', Acirc: 'Â', acirc: 'â',
  Icirc: 'Î', icirc: 'î', Ucirc: 'Û', ucirc: 'û', ndash: '–', mdash: '—', rsquo: '’', lsquo: '‘', ldquo: '“', rdquo: '”', deg: '°', middot: '·' };

function srHtmlMetin_(h) {
  return String(h).replace(/<br[^>]*>/gi, ' ').replace(/<[^>]+>/g, '').replace(/&nbsp;/g, ' ').replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&#39;/g, "'")
    .replace(/&#(\d+);/g, function (m, n) { return String.fromCharCode(+n); })
    .replace(/&([A-Za-z]+);/g, function (m, n) { return SR_VARLIK_[n] || m; }).replace(/\s+/g, ' ').trim();
}

/** Belgenin HTML dışa aktarımındaki tablolar: [[hücre, …], …]. */
function srTablolar_(html) {
  var l = [], m, re = /<table[\s\S]*?<\/table>/gi;
  while ((m = re.exec(html))) {
    var satirlar = [], r, rr = /<tr[\s\S]*?<\/tr>/gi;
    while ((r = rr.exec(m[0]))) {
      var h = [], c, rc = /<t[dh][\s\S]*?<\/t[dh]>/gi;
      while ((c = rc.exec(r[0]))) h.push(srHtmlMetin_(c[0]));
      if (h.some(function (x) { return x; })) satirlar.push(h);
    }
    l.push(satirlar);
  }
  return l;
}

/** Tablodaki değer yalnızca sayıysa sayı (nokta binlik ayırıcı, virgül ondalık), değilse null ("qps", "minimum %99" …). */
function srSayi_(x) {
  var s = String(x || '').replace(/\s/g, '');
  return /^\d[\d.,]*$/.test(s) ? seSayi_(s) : null;
}

function srCoz_(html) {
  var tablolar = [];
  srTablolar_(html).forEach(function (t) {
    var bas = -1, kAd = 0, kBirim = -1, kDeger = -1, baslik = '';
    for (var i = 0; i < t.length && bas < 0; i++) {
      var a = t[i].map(function (x) { return rsAscii_(x); });
      for (var j = 0; j < a.length; j++) {
        if (/^birim/.test(a[j])) kBirim = j;
        else if (/istenen|istenilen/.test(a[j])) kDeger = j;
      }
      if (kDeger >= 0) bas = i;
      else if (t[i].filter(function (x) { return x; }).length === 1) baslik = t[i].filter(function (x) { return x; })[0];
    }
    if (bas < 0) return;
    var kalemler = [];
    for (var r = bas + 1; r < t.length; r++) {
      var ad = t[r][kAd] || '', deger = t[r][kDeger] || '';
      if (!ad || !deger) continue;
      kalemler.push({ ad: ad, birim: kBirim >= 0 ? t[r][kBirim] || '' : '', deger: deger, sayi: srSayi_(deger) });
    }
    if (kalemler.length) tablolar.push({ baslik: baslik, kalemler: kalemler });
  });
  return tablolar;
}

function srDosyalar_(kl, l, derinlik) {
  var it = kl.getFiles();
  while (it.hasNext()) { var f = it.next(); if (f.getMimeType() === MimeType.GOOGLE_DOCS) l.push(f); }
  if (derinlik < 3) { var ki = kl.getFolders(); while (ki.hasNext()) srDosyalar_(ki.next(), l, derinlik + 1); }
  return l;
}

/** Şartnameleri okur (değişmeyen belge yeniden okunmaz) ve önbelleğe yazar. */
function srListe_() {
  var onb = kmJsonOku_(SR_DOSYA_, null) || {}, eski = onb.surum === SR_SURUM_ ? onb.dosyalar || {} : {}, yeni = {};
  srDosyalar_(DriveApp.getFolderById(SR_KLASOR_), [], 0).forEach(function (f) {
    var id = f.getId(), imza = String(f.getLastUpdated().getTime());
    if (eski[id] && eski[id].imza === imza) { yeni[id] = eski[id]; return; }
    var o;
    try {
      var r = UrlFetchApp.fetch('https://www.googleapis.com/drive/v3/files/' + id + '/export?mimeType=text%2Fhtml',
        { headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() }, muteHttpExceptions: true });
      if (r.getResponseCode() !== 200) throw new Error('Belge alınamadı (' + r.getResponseCode() + ')');
      o = { tablolar: srCoz_(r.getContentText()) };
    } catch (e) { o = { hata: String(e).slice(0, 200) }; }
    o.imza = imza; o.ad = f.getName().trim(); o.anahtar = rsAnahtar_(f.getName());
    o.guncelleme = Utilities.formatDate(f.getLastUpdated(), 'Europe/Istanbul', 'dd.MM.yyyy');
    yeni[id] = o;
  });
  kmJsonYaz_(SR_DOSYA_, { surum: SR_SURUM_, dosyalar: yeni });
  return srOnb_();
}

/** Ekran için önbellekteki şartnameler (belge okumaz). */
function srOnb_() {
  var o = kmJsonOku_(SR_DOSYA_, {}) || {}, d = o.dosyalar || {};
  return Object.keys(d).map(function (id) { var x = JSON.parse(JSON.stringify(d[id])); delete x.imza; return x; })
    .sort(function (a, b) { return String(a.ad).localeCompare(String(b.ad), 'tr'); });
}

/** Editörden elle çalıştırmak için (adı "_" ile biten işlevler listede görünmez). */
function sartnameleriOku() { srListe_(); try { kmJsonYaz_(RS_HAFIF_, rsHafif_(kmJsonOku_(RS_SONUC_, {}))); } catch (e) {} }
