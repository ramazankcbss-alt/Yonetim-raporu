/**
 * Satın Alma Talep Takip dosyası – talep akışı (SAP işleyişine göre iki akış).
 * Normal (önce SAT): çiftlik SAT açar → satın alma teklif toplar, mail onayıyla SAS yapar → çiftlik teslim alır, MIGO yapar.
 * Sonradan SAT (mail talebi): satın alma alır → fatura gelir → çiftlik faturaya istinaden SAT açar → satın alma SAS yapar → çiftlik MIGO yapar.
 * Her iki akışta MIGO no girilen talep (SAT, SAS ve MIGO geçerliyse) AKTARILANLAR arşivine taşınır ve muhasebe dosyasına düşer.
 * Numara biçimi: SAT 2000……, SAS 3000……, MIGO 5000…… (10 hane).
 * Yalnızca bu dosyada çalışır; dışarıya veri göndermez.
 */
var SA_AYLAR = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
var SA_SUTUN = 28; // A–AB (T: MIGO no, U: fatura no, X–AA: üretim, depo, süt / et, masraf yeri; AB: SAT açan)

function onOpen() {
  SpreadsheetApp.getUi().createMenu('Satın Alma')
    .addItem('Talep aç (çiftlik seçerek)', 'saTalepFormu')
    .addItem('Talep güncelle (SAT, teklif, SAS, fatura, MIGO)', 'saGuncelleFormu')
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

/** SAP belge numarası: 10 hane, verilen önekle başlar (SAT 2000, SAS 3000, MIGO 5000). */
function saNoGecerli_(x, onek) { return new RegExp('^' + onek + '\\d{6}$').test(String(x).trim()); }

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

/**
 * MIGO no girilen talepleri arşive taşır. SAT, SAS veya MIGO biçimi hatalıysa ya da (Şekersüt / Pan-Gev için)
 * süt / et seçilmemişse talep yerinde kalır ve uyarı verilir. Teslim tarihi boşsa aktarım günü yazılır.
 */
function saMuhasebeyeAktar_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName('TALEPLER');
  var ars = ss.getSheetByName('AKTARILANLAR');
  var son = sh.getLastRow();
  if (son < 2) return;
  var v = sh.getRange(2, 1, son - 1, SA_SUTUN).getValues();
  var bugun = new Date(), ay = bugun.getFullYear() + '-' + ('0' + (bugun.getMonth() + 1)).slice(-2) + ' ' + SA_AYLAR[bugun.getMonth()];
  var tasinan = [], silinecek = [], eksik = 0;
  v.forEach(function (r, i) {
    if (String(r[19]).trim() === '' || r[12] === 'İptal') return;
    var tamam = /^T-\d+$/.test(String(r[0]).trim()) && saNoGecerli_(r[13], '2000') && saNoGecerli_(r[16], '3000')
      && saNoGecerli_(r[19], '5000') && r[26] !== 'Süt / et seçin';
    if (!tamam) { eksik++; return; }
    if (!(r[18] instanceof Date)) r[18] = bugun;
    tasinan.push(r); silinecek.push(i + 2);
  });
  if (eksik) ss.toast(eksik + ' talepte MIGO girilmiş ama SAT (2000……), SAS (3000……), MIGO (5000……) ya da süt / et eksik veya hatalı; muhasebeye aktarılmadı.', 'Satın Alma', 8);
  if (!tasinan.length) return;
  var bas = saSutunA_(ars).filter(function (r) { return String(r[0]).trim() !== ''; }).length + 2;
  // Arşivde U (muhasebe onaylı fatura no) ve W (takip durumu) formülle dolar; onlara yazılmaz.
  ars.getRange(bas, 1, tasinan.length, 20).setValues(tasinan.map(function (r) { return r.slice(0, 20); }));   // A–T
  ars.getRange(bas, 22, tasinan.length, 1).setValues(tasinan.map(function (r) { return [r[21]]; }));          // V
  ars.getRange(bas, 24, tasinan.length, 8).setValues(tasinan.map(function (r) {                                // X–AE
    return r.slice(23, 28).concat([r[20], bugun, ay]);  // X–AB, AC: girilen fatura no, AD: aktarım tarihi, AE: ay
  }));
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
  SpreadsheetApp.getUi().alert('Kuruldu: talep numaraları ve MIGO girilen taleplerin muhasebeye aktarımı 5 dakikada bir de kontrol edilir.');
}
