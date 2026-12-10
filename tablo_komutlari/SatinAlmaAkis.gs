/**
 * Satın Alma Talep Takip dosyası – talep akışı.
 * 1) TALEPLER sayfasında malzeme / iş yazılan yeni satıra sıradaki talep numarası verilir.
 * 2) "MUHASEBE İŞLEMİ" sütununda "Muhasebeye aktar" seçilen talep (SAS no ve teslim tarihi girilmişse)
 *    AKTARILANLAR arşivine taşınır, TALEPLER sayfasından çıkar; muhasebe dosyası bu arşivi okur.
 * Üretim, depo ve masraf yeri birime göre formülle gelir ve arşive değer olarak taşınır.
 * Arşiv "AYLIK GÖRÜNÜM" ve "AYLIK ÖZET" sayfalarında ay ay görünür.
 * Yalnızca bu dosyada çalışır; dışarıya veri göndermez.
 */
var SA_AYLAR = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
var SA_SUTUN = 29; // A–AC (X–AA: üretim, depo, süt / et, masraf yeri; AB–AC: onaylayan, onay tarihi)

function onOpen() {
  SpreadsheetApp.getUi().createMenu('Satın Alma')
    .addItem('Talep aç (çiftlik seçerek)', 'saTalepFormu')
    .addItem('Talep güncelle (onay, SAT, SAS, teslim, muhasebeye aktar)', 'saGuncelleFormu')
    .addSeparator()
    .addItem('Şimdi eşitle', 'saEsitle')
    .addItem('Otomatik eşitlemeyi kur (bir kez, dosya sahibi)', 'saOtomatikKur')
    .addToUi();
}

function onEdit(e) {
  if (e.range.getSheet().getName() !== 'TALEPLER' || e.range.getRow() < 2) return;
  saEsitle();
}

function saEsitle() {
  var kilit = LockService.getDocumentLock();
  if (!kilit.tryLock(20000)) return;
  try { saNumaraVer_(); saMuhasebeyeAktar_(); } finally { kilit.releaseLock(); }
}

/** Malzeme / iş yazılmış, numarası olmayan satırlara sıradaki talep numarasını verir. */
function saNumaraVer_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName('TALEPLER');
  var son = sh.getLastRow();
  if (son < 2) return;
  var a = sh.getRange(2, 1, son - 1, 1).getValues(), f = sh.getRange(2, 6, son - 1, 1).getValues();
  var enBuyuk = 0;
  a.concat(saSutunA_(ss.getSheetByName('AKTARILANLAR'))).forEach(function (r) {
    var m = /^T-(\d+)$/.exec(String(r[0]).trim());
    if (m) enBuyuk = Math.max(enBuyuk, +m[1]);
  });
  var degisti = false;
  a.forEach(function (r, i) {
    if (String(r[0]).trim() === '' && String(f[i][0]).trim() !== '') {
      enBuyuk++; r[0] = 'T-' + ('000' + enBuyuk).slice(-4); degisti = true;
    }
  });
  if (degisti) sh.getRange(2, 1, a.length, 1).setValues(a);
}

/** "Muhasebeye aktar" seçilen talepleri arşive taşır; SAS no veya teslim tarihi eksikse seçimi geri alır. */
function saMuhasebeyeAktar_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName('TALEPLER');
  var ars = ss.getSheetByName('AKTARILANLAR');
  var son = sh.getLastRow();
  if (son < 2) return;
  var v = sh.getRange(2, 1, son - 1, SA_SUTUN).getValues();
  var bugun = new Date(), ay = bugun.getFullYear() + '-' + ('0' + (bugun.getMonth() + 1)).slice(-2) + ' ' + SA_AYLAR[bugun.getMonth()];
  var tasinan = [], silinecek = [], eksik = [];
  v.forEach(function (r, i) {
    if (r[19] !== 'Muhasebeye aktar') return;
    var tamam = /^T-\d+$/.test(String(r[0]).trim()) && String(r[16]).trim() !== '' && r[18] instanceof Date
      && r[26] !== 'Süt / et seçin';
    if (tamam) { tasinan.push(r); silinecek.push(i + 2); } else eksik.push(i + 2);
  });
  eksik.forEach(function (satir) { sh.getRange(satir, 20).setValue(''); });
  if (eksik.length) ss.toast('Muhasebeye aktarmak için önce SAS no, teslim tarihi ve (Şekersüt / Pan-Gev için) süt / et seçimi girilmeli.', 'Satın Alma', 6);
  if (!tasinan.length) return;
  var bas = saSutunA_(ars).filter(function (r) { return String(r[0]).trim() !== ''; }).length + 2;
  // U (fatura no) ve W (takip durumu) arşivde formülle dolar; onlara yazılmaz.
  ars.getRange(bas, 1, tasinan.length, 20).setValues(tasinan.map(function (r) { return r.slice(0, 19).concat([bugun]); }));
  ars.getRange(bas, 22, tasinan.length, 1).setValues(tasinan.map(function (r) { return [r[21]]; }));
  ars.getRange(bas, 24, tasinan.length, 6).setValues(tasinan.map(function (r) { return r.slice(23, 29); }));
  ars.getRange(bas, 30, tasinan.length, 1).setValues(tasinan.map(function () { return [ay]; }));
  silinecek.reverse().forEach(function (satir) { sh.deleteRow(satir); });
  if (sh.getMaxRows() < 600) sh.insertRowsAfter(sh.getMaxRows(), 400);
}

function saSutunA_(sh) {
  return sh.getRange(2, 1, Math.max(sh.getMaxRows() - 1, 1), 1).getValues();
}

function saOtomatikKur() {
  ScriptApp.getProjectTriggers().forEach(function (t) {
    if (t.getHandlerFunction() === 'saEsitle') ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('saEsitle').timeBased().everyMinutes(5).create();
  saEsitle();
  SpreadsheetApp.getUi().alert('Kuruldu: talep numaraları ve muhasebeye aktarımlar 5 dakikada bir de kontrol edilir.');
}
