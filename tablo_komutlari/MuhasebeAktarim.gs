/**
 * Muhasebe Fatura Takip dosyası – talep akışı.
 * 1) Satın almadan aktarılan talepler (gizli KAYNAK sayfası) "AKTARILAN TALEPLER" sayfasına eklenir.
 * 2) "FATURA İŞLEMİ" sütununda "Faturalandır" seçilen talep "FATURA GİRİŞİ" sayfasına düşer.
 * Diğer bilgiler sayfalardaki formüllerle kendiliğinden dolar.
 * Yalnızca bu dosyada çalışır; dışarıya veri göndermez.
 */
function onOpen() {
  SpreadsheetApp.getUi().createMenu('Muhasebe')
    .addItem('Talepleri şimdi eşitle', 'muhasebeEsitle')
    .addItem('Otomatik aktarımı kur (bir kez, dosya sahibi)', 'otomatikAktarimiKur')
    .addToUi();
}

/** "Faturalandır" seçilince talebi hemen fatura giriş sayfasına gönderir. */
function onEdit(e) {
  var sh = e.range.getSheet();
  if (sh.getName() !== 'AKTARILAN TALEPLER' || e.range.getColumn() > 13 || e.range.getLastColumn() < 13) return;
  faturayaGonder_();
}

function muhasebeEsitle() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  try {
    mhEkle_(mhSutunA_(ss.getSheetByName('KAYNAK')).filter(mhTalepNo_), ss.getSheetByName('AKTARILAN TALEPLER'));
  } catch (err) { /* Aktarılan talepler sayfasına yalnızca dosya sahibi yazabilir; zamanlayıcı onun adına çalışır. */ }
  faturayaGonder_();
}

function faturayaGonder_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName('AKTARILAN TALEPLER');
  var n = Math.max(sh.getMaxRows() - 1, 1);
  var a = sh.getRange(2, 1, n, 1).getValues(), m = sh.getRange(2, 13, n, 1).getValues();
  var secilen = a.map(function (r) { return String(r[0]).trim(); })
    .filter(function (x, i) { return mhTalepNo_(x) && m[i][0] === 'Faturalandır'; });
  mhEkle_(secilen, ss.getSheetByName('FATURA GİRİŞİ'));
}

function mhTalepNo_(x) { return /^T-\d+$/.test(x); }

function mhSutunA_(sh) {
  return sh.getRange(2, 1, Math.max(sh.getMaxRows() - 1, 1), 1).getValues()
    .map(function (r) { return String(r[0]).trim(); });
}

/** Hedef sayfada A sütununda bulunmayan talep numaralarını sona ekler. */
function mhEkle_(liste, hedef) {
  var mevcut = mhSutunA_(hedef).filter(String);
  var yeni = liste.filter(function (x, i) { return mevcut.indexOf(x) < 0 && liste.indexOf(x) === i; });
  if (!yeni.length) return;
  hedef.getRange(mevcut.length + 2, 1, yeni.length, 1).setValues(yeni.map(function (x) { return [x]; }));
}

/** Önceki sürümün zamanlayıcısı kaldıysa doğru akışı çalıştırır. */
function talepleriAktar() { muhasebeEsitle(); }

function otomatikAktarimiKur() {
  ScriptApp.getProjectTriggers().forEach(function (t) {
    var f = t.getHandlerFunction();
    if (f === 'muhasebeEsitle' || f === 'talepleriAktar') ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('muhasebeEsitle').timeBased().everyMinutes(5).create();
  muhasebeEsitle();
  SpreadsheetApp.getUi().alert('Otomatik aktarım kuruldu: aktarılan talepler 5 dakikada bir listeye eklenir.');
}
