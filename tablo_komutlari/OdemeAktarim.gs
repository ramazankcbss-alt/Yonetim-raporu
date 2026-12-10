/**
 * Operasyon takip dosyası – muhasebede onaylanan faturaları ödeme takibine ekler.
 * "SATIN ALMA" sayfasında fatura numarası gelmiş (muhasebe onaylı) talepler,
 * "ÖDEME TAKİP" sayfasında yoksa sona eklenir; diğer bilgiler formüllerle dolar.
 * Yalnızca bu dosyada çalışır; dışarıya veri göndermez.
 */
function odemeleriAktar() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var sa = ss.getSheetByName('SATIN ALMA'), od = ss.getSheetByName('ÖDEME TAKİP');
  if (!sa || !od || sa.getLastRow() < 2) return;
  var v = sa.getRange(1, 1, sa.getLastRow(), sa.getLastColumn()).getValues();
  var bas = v[0].map(String), no = bas.indexOf('TALEP NO'), fat = -1;
  bas.forEach(function (b, i) { if (b.indexOf('FATURA NO') === 0) fat = i; });
  if (no < 0 || fat < 0) return;
  var onayli = v.slice(1)
    .filter(function (r) { return /^T-\d+$/.test(String(r[no])) && String(r[fat]).trim() !== ''; })
    .map(function (r) { return String(r[no]); });
  var mevcut = od.getRange(2, 1, Math.max(od.getMaxRows() - 1, 1), 1).getValues()
    .map(function (r) { return String(r[0]).trim(); }).filter(String);
  var yeni = onayli.filter(function (x) { return mevcut.indexOf(x) < 0; });
  if (!yeni.length) return;
  od.getRange(mevcut.length + 2, 1, yeni.length, 1).setValues(yeni.map(function (x) { return [x]; }));
}

function odemeAktarimiKur() {
  ScriptApp.getProjectTriggers().forEach(function (t) {
    if (t.getHandlerFunction() === 'odemeleriAktar') ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('odemeleriAktar').timeBased().everyMinutes(5).create();
  PropertiesService.getDocumentProperties().setProperty('ODEME_AKTARIM', '1');
  odemeleriAktar();
  SpreadsheetApp.getUi().alert('Kuruldu: muhasebede onaylanan faturalar 5 dakikada bir ÖDEME TAKİP sayfasına eklenir.');
}
