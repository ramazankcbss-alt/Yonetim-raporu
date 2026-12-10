/**
 * Tarım ve Hayvancılık Haftalık Operasyon Raporu – alt konu seçimi.
 * KONU seçilince yanındaki ALT KONU hücresinde yalnızca o konunun alt konuları listelenir.
 * Alt konular Listeler sayfasının H (KONU) ve I (ALT KONU) sütunlarından okunur.
 * Yalnızca bu tabloya yazar; dışarıya veri göndermez.
 * @OnlyCurrentDoc
 */
var AK_SAYFA_ = { 'HAFTALIK RAPOR': 3, 'AKSİYONLAR': 4, 'TALEPLER': 4 }; // KONU sütunu; ALT KONU hemen sağında

function onOpen() {
  SpreadsheetApp.getUi().createMenu('Operasyon Raporu')
    .addItem('Alt konu listelerini yenile', 'akTumunuYenile')
    .addToUi();
}

function onEdit(e) {
  var sh = e.range.getSheet(), kc = AK_SAYFA_[sh.getName()];
  if (!kc) return;
  var r0 = e.range.getRow(), c0 = e.range.getColumn(), n = e.range.getNumRows();
  if (c0 > kc || c0 + e.range.getNumColumns() - 1 < kc || r0 + n - 1 < 2) return;
  var h = akHarita_(e.source), bas = Math.max(r0, 2), son = r0 + n - 1;
  var konular = sh.getRange(bas, kc, son - bas + 1, 1).getValues();
  konular.forEach(function (k, i) { akUygula_(e.source, sh.getRange(bas + i, kc + 1), h[String(k[0]).trim()]); });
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
  Object.keys(AK_SAYFA_).forEach(function (ad) {
    var sh = ss.getSheetByName(ad), kc = AK_SAYFA_[ad];
    if (!sh || sh.getLastRow() < 2) return;
    var son = sh.getLastRow();
    sh.getRange(2, kc, son - 1, 1).getValues().forEach(function (k, i) {
      if (k[0] !== '') akUygula_(ss, sh.getRange(i + 2, kc + 1), h[String(k[0]).trim()]);
    });
  });
  SpreadsheetApp.getUi().alert('Alt konu listeleri yenilendi.');
}
