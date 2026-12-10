/**
 * Tarım ve Hayvancılık Operasyon Takip – alt konu seçimi.
 * Başlığında "KONU" ve hemen sağında "ALT KONU" olan her sayfada çalışır:
 * KONU seçilince ALT KONU hücresinde yalnızca o konunun alt konuları listelenir.
 * Alt konular Listeler sayfasının H (KONU) ve I (ALT KONU) sütunlarından okunur.
 * Yalnızca bu tabloya yazar; dışarıya veri göndermez.
 * @OnlyCurrentDoc
 */
function onOpen() {
  SpreadsheetApp.getUi().createMenu('Operasyon Raporu')
    .addItem('Alt konu listelerini yenile', 'akTumunuYenile')
    .addToUi();
}

/** KONU sütununun numarası (1'den); yanında ALT KONU yoksa 0. */
function akKonuSutunu_(sh) {
  if (sh.getName() === 'Listeler' || sh.getLastColumn() < 2) return 0;
  var b = sh.getRange(1, 1, 1, sh.getLastColumn()).getValues()[0], i = b.indexOf('KONU');
  return i >= 0 && b[i + 1] === 'ALT KONU' ? i + 1 : 0;
}

function onEdit(e) {
  var sh = e.range.getSheet(), r0 = e.range.getRow(), n = e.range.getNumRows();
  if (r0 + n - 1 < 2) return;
  var kc = akKonuSutunu_(sh), c0 = e.range.getColumn();
  if (!kc || c0 > kc || c0 + e.range.getNumColumns() - 1 < kc) return;
  var h = akHarita_(e.source), bas = Math.max(r0, 2), son = r0 + n - 1;
  sh.getRange(bas, kc, son - bas + 1, 1).getValues().forEach(function (k, i) {
    akUygula_(e.source, sh.getRange(bas + i, kc + 1), h[String(k[0]).trim()]);
  });
}

/** Listeler!H:I → { konu: [alt konular] } */
function akHarita_(ss) {
  var v = ss.getSheetByName('Listeler').getRange('H2:I300').getValues(), h = {};
  v.forEach(function (x) { if (x[0] && x[1]) (h[x[0]] = h[x[0]] || []).push(x[1]); });
  return h;
}

/** Konu varsa yalnızca onun alt konuları; yoksa tüm alt konu listesi. Listede olmayan eski seçim silinir. */
function akUygula_(ss, hucre, liste) {
  var kural = liste
    ? SpreadsheetApp.newDataValidation().requireValueInList(liste, true)
    : SpreadsheetApp.newDataValidation().requireValueInRange(ss.getRange('Listeler!$I$2:$I$200'), true);
  hucre.setDataValidation(kural.setAllowInvalid(false).setHelpText('Önce KONU seçilir; burada yalnızca o konunun alt konuları çıkar.').build());
  var deger = hucre.getValue();
  if (deger !== '' && (!liste || liste.indexOf(deger) < 0)) hucre.clearContent();
}

/** Listeler'de alt konu değişince mevcut tüm satırların listesini yeniler. */
function akTumunuYenile() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), h = akHarita_(ss);
  ss.getSheets().forEach(function (sh) {
    var kc = akKonuSutunu_(sh);
    if (!kc || sh.getLastRow() < 2) return;
    sh.getRange(2, kc, sh.getLastRow() - 1, 1).getValues().forEach(function (k, i) {
      if (k[0] !== '') akUygula_(ss, sh.getRange(i + 2, kc + 1), h[String(k[0]).trim()]);
    });
  });
  SpreadsheetApp.getUi().alert('Alt konu listeleri yenilendi.');
}
