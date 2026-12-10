/**
 * Muhasebe Fatura Takip dosyası – aktarılan talepleri fatura giriş sayfasına ekler.
 * "AKTARILAN TALEPLER" sayfasında olup "FATURA GİRİŞİ" sayfasında henüz bulunmayan
 * talep numaralarını sona ekler; diğer bilgiler sayfadaki formüllerle kendiliğinden dolar.
 * Yalnızca bu dosyada çalışır; dışarıya veri göndermez.
 */
function onOpen() {
  SpreadsheetApp.getUi().createMenu('Muhasebe')
    .addItem('Aktarılan talepleri şimdi getir', 'talepleriAktar')
    .addItem('Otomatik aktarımı kur (bir kez, dosya sahibi)', 'otomatikAktarimiKur')
    .addToUi();
}

function talepleriAktar() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var kaynak = ss.getSheetByName('AKTARILAN TALEPLER'), hedef = ss.getSheetByName('FATURA GİRİŞİ');
  var ilk = function (sh) {
    return sh.getRange(2, 1, Math.max(sh.getMaxRows() - 1, 1), 1).getValues()
      .map(function (r) { return String(r[0]).trim(); });
  };
  var gelen = ilk(kaynak).filter(function (x) { return /^T-\d+$/.test(x); });
  var mevcut = ilk(hedef).filter(String);
  var yeni = gelen.filter(function (x) { return mevcut.indexOf(x) < 0; });
  if (!yeni.length) return;
  hedef.getRange(mevcut.length + 2, 1, yeni.length, 1).setValues(yeni.map(function (x) { return [x]; }));
}

function otomatikAktarimiKur() {
  ScriptApp.getProjectTriggers().forEach(function (t) {
    if (t.getHandlerFunction() === 'talepleriAktar') ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('talepleriAktar').timeBased().everyMinutes(5).create();
  talepleriAktar();
  SpreadsheetApp.getUi().alert('Otomatik aktarım kuruldu: aktarılan talepler 5 dakikada bir fatura giriş sayfasına eklenir.');
}
