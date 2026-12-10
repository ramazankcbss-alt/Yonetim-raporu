/**
 * Satın Alma Talep Takip dosyası – talep akışı (SAP işleyişine göre iki akış).
 * 1. Akış – SAT açarak: çiftlik SAT açar → satın alma teklif toplar, mail onayıyla SAS yapar → çiftlik teslim alır, MIGO yapar.
 * 2. Akış – Talep ederek (SAT sonradan): satın alma malzemeyi alır → fatura çiftliğe ulaşır, çiftlik fatura no ve
 *    faturaya istinaden SAT no girer → satın alma SAS yapar → çiftlik MIGO yapar.
 * Sayfalar: ÇİFTLİK TALEPLERİ (çiftlik açar, satın almaya aktarır) → SATIN ALMA İŞLEMLERİ (satın alma ve çiftlik
 * kendi alanlarını formlarla doldurur) → MIGO girilince AKTARILANLAR arşivine taşınır ve muhasebe dosyasına düşer.
 * Numara biçimi: SAT 2000……, SAS 3000……, MIGO 5000…… (10 hane).
 * Yalnızca bu dosyada çalışır; dışarıya veri göndermez.
 */
var SA_AYLAR = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
var SA_CIFTLIK = 'ÇİFTLİK TALEPLERİ', SA_ISLEM = 'SATIN ALMA İŞLEMLERİ', SA_ARSIV = 'AKTARILANLAR';
var SA_AKIS1 = '1. Akış – SAT açarak', SA_AKIS2 = '2. Akış – Talep ederek (SAT sonradan)', SA_IPTAL = 'İptal';
// ÇİFTLİK TALEPLERİ: A no, B durum (formül), C akış, D birim, E malzeme, F miktar, G ölçü, H öncelik, I istenen,
//   J talep eden, K tür, L açıklama, M tarih, N SAT açan, O SAT no, P süt / et, Q–S üretim / depo / masraf (formül)
var SA_C_SUTUN = 16;
// SATIN ALMA İŞLEMLERİ: A–N çiftlik talebi (B formül), O sorumlu, P teklif tarihi, Q tedarikçi, R SAS, S vade
//   (satın alma) · T SAT, U fatura no, V teslim, W MIGO (çiftlik) · X not, Y süt / et, Z–AB kodlar (formül), AC aktarım tarihi
var SA_I_SUTUN = 29;

function onOpen() {
  SpreadsheetApp.getUi().createMenu('Talep İşlemleri')
    .addItem('1. Akış – SAT açarak talep (çiftlik)', 'saTalepFormu1')
    .addItem('2. Akış – Talep ederek alım, SAT sonradan (çiftlik)', 'saTalepFormu2')
    .addItem('Çiftlik talebini düzelt / satın almaya aktar (çiftlik)', 'saCiftlikTalepFormu')
    .addSeparator()
    .addItem('Satın alma işlemi gir: teklif, tedarikçi, SAS, vade (satın alma)', 'saSatinAlmaFormu')
    .addItem('Çiftlik işlemi gir: fatura no, SAT, teslim, MIGO (çiftlik)', 'saCiftlikIslemFormu')
    .addSeparator()
    .addItem('Şimdi eşitle', 'saEsitle')
    .addItem('Otomatik eşitlemeyi kur (bir kez, dosya sahibi)', 'saOtomatikKur')
    .addToUi();
}

function onEdit(e) {
  var ad = e.range.getSheet().getName();
  if ((ad === SA_CIFTLIK || ad === SA_ISLEM) && e.range.getRow() >= 2) saEsitle();
}

function saEsitle() {
  var kilit = LockService.getDocumentLock();
  if (!kilit.tryLock(20000)) return;
  try { saNumaraVer_(); saMuhasebeyeAktar_(); } finally { kilit.releaseLock(); }
}

/** SAP belge numarası: 10 hane, verilen önekle başlar (SAT 2000, SAS 3000, MIGO 5000). */
function saNoGecerli_(x, onek) { return new RegExp('^' + onek + '\\d{6}$').test(String(x).trim()); }
function saTalepNo_(x) { return /^T-\d+$/.test(String(x).trim()); }
function saSayfa_(ad) { return SpreadsheetApp.getActiveSpreadsheet().getSheetByName(ad); }
function saSutunA_(sh) { return sh.getRange(2, 1, Math.max(sh.getMaxRows() - 1, 1), 1).getValues(); }

/** Talep no'su olan satırları {no: satır} olarak döndürür. */
function saSatirBul_(sh, no) {
  var a = saSutunA_(sh);
  for (var i = 0; i < a.length; i++) if (String(a[i][0]).trim() === no) return i + 2;
  return 0;
}

/** İlk boş satır (A ve E sütunlarına göre). */
function saBosSatir_(sh) {
  var n = Math.max(sh.getMaxRows() - 1, 1), v = sh.getRange(2, 1, n, 5).getValues(), son = 0;
  v.forEach(function (r, i) { if (String(r[0]).trim() !== '' || String(r[4]).trim() !== '') son = i + 1; });
  if (son + 2 > sh.getMaxRows() - 50) sh.insertRowsAfter(sh.getMaxRows(), 400);
  return son + 2;
}

/** Malzeme / iş yazılmış, numarası olmayan çiftlik taleplerine sıradaki talep numarasını verir. */
function saNumaraVer_() {
  var sh = saSayfa_(SA_CIFTLIK), son = sh.getLastRow();
  if (son < 2) return;
  var a = sh.getRange(2, 1, son - 1, 1).getValues(), e = sh.getRange(2, 5, son - 1, 1).getValues();
  var enBuyuk = 0;
  a.concat(saSutunA_(saSayfa_(SA_ISLEM)), saSutunA_(saSayfa_(SA_ARSIV))).forEach(function (r) {
    var m = /^T-(\d+)$/.exec(String(r[0]).trim());
    if (m) enBuyuk = Math.max(enBuyuk, +m[1]);
  });
  var degisti = false;
  a.forEach(function (r, i) {
    if (String(r[0]).trim() === '' && String(e[i][0]).trim() !== '') { enBuyuk++; r[0] = 'T-' + ('000' + enBuyuk).slice(-4); degisti = true; }
  });
  if (degisti) sh.getRange(2, 1, a.length, 1).setValues(a);
}

/**
 * Çiftlik taleplerini SATIN ALMA İŞLEMLERİ sayfasına aktarır. 1. akışta geçerli SAT no zorunludur.
 * Döndürür: aktarılamayanların açıklaması (boşsa hepsi aktarıldı).
 */
function saSatinAlmayaAktar_(nolar) {
  var c = saSayfa_(SA_CIFTLIK), is = saSayfa_(SA_ISLEM), bugun = new Date(), hata = [], silinecek = [];
  nolar.forEach(function (no) {
    var s = saSatirBul_(c, no);
    if (!s) return;
    var r = c.getRange(s, 1, 1, SA_C_SUTUN).getValues()[0];
    if (r[2] === SA_AKIS1 && !saNoGecerli_(r[14], '2000')) { hata.push(no + ': 1. akışta SAT no (2000……, 10 hane) girilmeden aktarılamaz'); return; }
    var h = saBosSatir_(is);
    is.getRange(h, 1).setValue(r[0]);
    is.getRange(h, 3, 1, 12).setValues([r.slice(2, 14)]);   // C–N
    is.getRange(h, 20).setValue(r[14]);                       // T: SAT no
    is.getRange(h, 25).setValue(r[15]);                       // Y: süt / et
    is.getRange(h, 29).setValue(bugun);                       // AC: satın almaya aktarım tarihi
    silinecek.push(s);
  });
  silinecek.sort(function (a, b) { return b - a; }).forEach(function (s) { c.deleteRow(s); });
  if (c.getMaxRows() < 300) c.insertRowsAfter(c.getMaxRows(), 300);
  return hata.join('; ');
}

/**
 * MIGO no girilen talepleri arşive taşır (SAT, SAS ve MIGO geçerli; Şekersüt / Pan-Gev için süt / et seçili olmalı).
 * Teslim tarihi boşsa aktarım günü yazılır.
 */
function saMuhasebeyeAktar_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = saSayfa_(SA_ISLEM), ars = saSayfa_(SA_ARSIV);
  var son = sh.getLastRow();
  if (son < 2) return;
  var v = sh.getRange(2, 1, son - 1, SA_I_SUTUN).getValues();
  var bugun = new Date(), ay = bugun.getFullYear() + '-' + ('0' + (bugun.getMonth() + 1)).slice(-2) + ' ' + SA_AYLAR[bugun.getMonth()];
  var tasinan = [], silinecek = [], eksik = 0;
  v.forEach(function (r, i) {
    if (String(r[22]).trim() === '' || r[2] === SA_IPTAL || !saTalepNo_(r[0])) return;
    var tamam = saNoGecerli_(r[19], '2000') && saNoGecerli_(r[17], '3000') && saNoGecerli_(r[22], '5000') && r[27] !== 'Süt / et seçin';
    if (!tamam) { eksik++; return; }
    if (!(r[21] instanceof Date)) r[21] = bugun;
    tasinan.push(r); silinecek.push(i + 2);
  });
  if (eksik) ss.toast(eksik + ' talepte MIGO girilmiş ama SAT (2000……), SAS (3000……), MIGO (5000……) ya da süt / et eksik veya hatalı; muhasebeye aktarılmadı.', 'Talep İşlemleri', 8);
  if (!tasinan.length) return;
  var bas = saSutunA_(ars).filter(function (r) { return String(r[0]).trim() !== ''; }).length + 2;
  if (bas + tasinan.length > ars.getMaxRows()) ars.insertRowsAfter(ars.getMaxRows(), 500);
  // Arşivde B (muhasebe durumu) ve U (fatura no: muhasebe onaylı, yoksa girilen) formülle dolar; onlara yazılmaz.
  ars.getRange(bas, 1, tasinan.length, 1).setValues(tasinan.map(function (r) { return [r[0]]; }));                   // A
  ars.getRange(bas, 3, tasinan.length, 18).setValues(tasinan.map(function (r) { return r.slice(2, 20); }));          // C–T
  ars.getRange(bas, 22, tasinan.length, 11).setValues(tasinan.map(function (r) {                                    // V–AF
    return r.slice(21, 29).concat([bugun, ay, r[20]]);  // V–AC, AD: muhasebeye aktarım, AE: ay, AF: girilen fatura no
  }));
  silinecek.reverse().forEach(function (s) { sh.deleteRow(s); });
  if (sh.getMaxRows() < 300) sh.insertRowsAfter(sh.getMaxRows(), 300);
}

function saOtomatikKur() {
  ScriptApp.getProjectTriggers().forEach(function (t) {
    if (t.getHandlerFunction() === 'saEsitle') ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('saEsitle').timeBased().everyMinutes(5).create();
  saEsitle();
  SpreadsheetApp.getUi().alert('Kuruldu: talep numaraları ve MIGO girilen taleplerin muhasebeye aktarımı 5 dakikada bir de kontrol edilir.');
}
