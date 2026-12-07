// ---- SAP Çiftlik Maliyet Raporu (Drive: Yönetim Raporu › 05 – Mali Raporlar › Çiftlikler Maliyet Raporu SAP) ----
// Her ay sonu dökümü hayvan bazında BİRİKİMLİ (hayvanın girişinden beri) gelir ve giderleri içerir.
// Uygulamaya yalnızca üretim yeri × maliyet tipi × durum toplamları alınır; aylık tutar, ardışık iki ay sonu
// toplamının farkıdır (uygulamada hesaplanır).
// KVKK: kulak küpe numarası sütunu, parti ve belge numaraları HİÇ okunmaz (yalnızca gerekli sütunlar istenir).
// Kaynak dosyalar yalnızca okunur. .xls dökümünün E-Tablo kopyası yoksa uygulamanın kendi klasöründe dönüştürülür.
var SM_KLASOR_ = '1alsAe5W-QJhz-AOj6N3ah-QAGRxXxTS3';
var SM_DOSYA_ = 'sap_maliyet.json';
// Yalnızca bu üretim yerleri alınır (kullanıcı kararı, 07.12.2026); diğer kodların (ör. 1609 Göçü, 2302) kayıtları atılır.
var SM_YERLER_ = { '1604': 1, '1605': 1, '1611': 1, '1613': 1, '1614': 1 };
var SM_SURUM_ = 2;  // 2: SpreadsheetApp ile okuma (Sheets API projede kapalı)
// Okunan sütunlar (başlık adıyla bulunur; küpe, parti, malzeme ve belge sütunları listede yoktur).
var SM_ALAN_ = [
  ['mlyt', /^mlyt\.?\s*tipi$/], ['durum', /^durum$/], ['gelir', /^toplam gelir$/], ['gider', /^toplam gider$/],
  ['kar', /^kar tutar/], ['yer', /^[uü]retim yr/], ['sas', /^sas fiyat/], ['kyr', /^kyr\.?\s*ort/],
  ['rasyonMik', /^t\.?\s*rasyon mik/], ['rasyonTut', /^t\.?\s*rasyon tut/], ['munferit', /^m[uü]nferit/],
  ['sutMik', /^s[uü]t miktar/], ['sutTut', /^s[uü]t tutar/], ['kesimhane', /^kesimhane/], ['kg', /^hayvan kg/],
  ['yavru', /^yavru tutar/], ['dIsc', /^direkt i[sş][cç]il/], ['eIsc', /^endirekt i[sş][cç]il/], ['amort', /^amortisman/],
  ['enerji', /^enerji/], ['genel', /^genel [uü]retim/], ['bakim', /^bak[ıi]m onar/], ['diger', /^di[gğ]er t[uü]ket/],
  ['sure', /^kald[ıi][gğ][ıi] s[uü]re/]
];
var SM_TOPLA_ = ['gelir', 'gider', 'kar', 'sas', 'kyr', 'rasyonMik', 'rasyonTut', 'munferit', 'sutMik', 'sutTut', 'kesimhane', 'kg',
  'yavru', 'dIsc', 'eIsc', 'amort', 'enerji', 'genel', 'bakim', 'diger', 'sure'];

/** Dosya adındaki ay sonu tarihi (gg.aa.yyyy) → { yil, ay }. */
function smTarih_(ad) {
  var m = String(ad).match(/(\d{1,2})\.(\d{1,2})\.(\d{4})/);
  return m ? { yil: +m[3], ay: +m[2], gun: +m[1] } : null;
}

/** Klasördeki dökümler: her tarih için bir dosya (E-Tablo varsa o, yoksa .xls). */
function smDosyalar_() {
  var l = {}, it = DriveApp.getFolderById(SM_KLASOR_).getFiles();
  while (it.hasNext()) {
    var f = it.next(), t = smTarih_(f.getName());
    if (!t || !/ciftlik maliyet raporu/.test(rsAscii_(f.getName()))) continue;
    var k = t.yil * 100 + t.ay, es = f.getMimeType() === MimeType.GOOGLE_SHEETS;
    if (!l[k] || (es && !l[k].es)) l[k] = { f: f, es: es, t: t };
  }
  return Object.keys(l).sort().map(function (k) { return l[k]; });
}

/** Bir dökümün toplamları. Sütunlar tek tek okunur; küpe, parti ve belge sütunları hiç okunmaz. */
function smOku_(id) {
  var sh = SpreadsheetApp.openById(id).getSheets()[0], son = sh.getLastRow(), genis = Math.min(sh.getLastColumn(), 80);
  var bas = sh.getRange(1, 1, Math.min(12, son), genis).getDisplayValues();
  var hs = -1, kol = {};
  for (var i = 0; i < bas.length && hs < 0; i++) {
    var a = bas[i].map(function (x) { return kmKucuk_(String(x).trim()); });
    if (a.some(function (x) { return /^mlyt/.test(x); })) {
      hs = i;
      a.forEach(function (x, j) { SM_ALAN_.forEach(function (al) { if (kol[al[0]] == null && al[1].test(x)) kol[al[0]] = j; }); });
    }
  }
  if (hs < 0) throw new Error('Başlık satırı (Mlyt.tipi) bulunamadı');
  ['mlyt', 'durum', 'gider', 'yer'].forEach(function (k) { if (kol[k] == null) throw new Error('Sütun yok: ' + k); });
  var ilk = hs + 2, adet = son - ilk + 1, s = {};
  if (adet <= 0) return { satir: 0, gruplar: [], eksikSutun: [] };
  Object.keys(kol).forEach(function (k) {
    s[k] = sh.getRange(ilk, kol[k] + 1, adet, 1).getValues().map(function (r) { return r[0]; });
  });
  var n = 0, g = {};
  for (var r = 0; r < adet; r++) {
    var yer = String(s.yer[r] == null ? '' : s.yer[r]).trim(), mlyt = String(s.mlyt[r] == null ? '' : s.mlyt[r]).trim();
    var durum = String(s.durum[r] == null ? '' : s.durum[r]).trim().toUpperCase();
    if (!SM_YERLER_[yer]) continue;
    n++;
    var anahtar = yer + '|' + mlyt + '|' + durum, o = g[anahtar];
    if (!o) { o = g[anahtar] = { yer: yer, mlyt: mlyt, durum: durum, n: 0 }; SM_TOPLA_.forEach(function (k) { o[k] = 0; }); }
    o.n++;
    SM_TOPLA_.forEach(function (k) {
      if (!s[k]) return;
      var x = s[k][r];
      o[k] += typeof x === 'number' ? x : seSayi_(x);
    });
  }
  var gruplar = Object.keys(g).map(function (k) {
    var o = g[k];
    SM_TOPLA_.forEach(function (x) { o[x] = Math.round(o[x] * 100) / 100; });
    return o;
  });
  return { satir: n, gruplar: gruplar, eksikSutun: SM_TOPLA_.filter(function (k) { return kol[k] == null; }) };
}

/** Önceden okunmuş aydan kapsam dışı üretim yerlerini çıkarır. */
function smSuz_(o) {
  if (!o.gruplar) return o;
  o.gruplar = o.gruplar.filter(function (g) { return SM_YERLER_[g.yer]; });
  o.satir = o.gruplar.reduce(function (t, g) { return t + g.n; }, 0);
  return o;
}

/** Dökümleri okur (değişmeyen dosya yeniden okunmaz); süre dolarsa kalanını bir sonraki çalışmaya bırakır. */
function smListe_(sinirMs) {
  var t0 = Date.now(), onb = kmJsonOku_(SM_DOSYA_, null) || {}, eski = onb.surum === SM_SURUM_ ? onb.aylar || {} : {};
  var aylar = {}, kalan = 0, hatalar = [];
  smDosyalar_().forEach(function (d) {
    var k = d.t.yil + '-' + ('0' + d.t.ay).slice(-2), imza = d.f.getId() + ':' + d.f.getLastUpdated().getTime();
    if (eski[k] && eski[k].imza === imza && !eski[k].hata) { aylar[k] = smSuz_(eski[k]); return; }
    if (Date.now() - t0 > sinirMs) { kalan++; if (eski[k]) aylar[k] = smSuz_(eski[k]); return; }
    var o;
    try {
      var cv = kaynakDonustur_(d.f);
      if (!cv || !cv.id) throw new Error((cv && cv.hata) || 'E-Tabloya dönüştürülemedi');
      o = smOku_(cv.id);
    } catch (e) { o = { hata: String(e && e.message || e).slice(0, 300) }; hatalar.push(d.f.getName() + ': ' + o.hata); }
    o.imza = imza; o.yil = d.t.yil; o.ay = d.t.ay; o.tarih = ('0' + d.t.gun).slice(-2) + '.' + ('0' + d.t.ay).slice(-2) + '.' + d.t.yil;
    o.kaynak = d.f.getName();
    aylar[k] = o;
  });
  var sonuc = { surum: SM_SURUM_, aylar: aylar, kalan: kalan, hatalar: hatalar,
    zaman: Utilities.formatDate(new Date(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm') };
  kmJsonYaz_(SM_DOSYA_, sonuc);
  return sonuc;
}

/** Uygulama için önbellekteki toplamlar (imza alanları hariç). */
function smOnb_() {
  var o = kmJsonOku_(SM_DOSYA_, null);
  if (!o) return { ok: true, aylar: [], bos: true };
  return { ok: true, zaman: o.zaman, kalan: o.kalan || 0, hatalar: o.hatalar || [], uretimYeri: MALI_URETIM_YERI_,
    aylar: Object.keys(o.aylar || {}).sort().map(function (k) { var x = smSuz_(JSON.parse(JSON.stringify(o.aylar[k]))); delete x.imza; return x; }) };
}

function smBaslat_(dk) {
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'smArka_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  ScriptApp.newTrigger('smArka_').timeBased().after(dk * 60 * 1000).create();
}

function smArka_() {
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'smArka_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  var kilit = LockService.getUserLock();
  if (!kilit.tryLock(30000)) { smBaslat_(3); return; }
  try { var o = smListe_(240000); if (o.kalan > 0) smBaslat_(1); }
  finally { kilit.releaseLock(); }
}

/** Uygulamadan: önbellek; "tara" ile arka planda yeniden okuma başlatılır. */
function smOzet_(mod) {
  if (mod === 'tara') { try { smBaslat_(1); } catch (e) {} }
  var o = smOnb_();
  var bekleyen = ScriptApp.getProjectTriggers().some(function (t) { return t.getHandlerFunction() === 'smArka_'; });
  if ((o.bos || o.kalan > 0) && mod !== 'tara' && !bekleyen) { try { smBaslat_(1); } catch (e) {} }
  return o;
}

/** Editörden elle çalıştırmak için (adı "_" ile biten işlevler listede görünmez). */
function sapMaliyetOku() { var o = smListe_(300000); if (o.kalan > 0) smBaslat_(1); }
