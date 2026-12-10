/**
 * Muhasebe Fatura Takip dosyası – talep akışı.
 * 1) Satın almadan aktarılan talepler (gizli KAYNAK sayfası) "AKTARILAN TALEPLER" sayfasına eklenir.
 * 2) "FATURA İŞLEMİ" sütununda "Faturalandır" seçilen talep "FATURA GİRİŞİ" sayfasına düşer.
 * 3) "ONAY" sütununda "Onaylandı" (son fatura) ya da "Onaylandı – devamı var" (kısmi fatura) seçilen
 *    fatura "ONAYLANAN FATURALAR" arşivine taşınır; kısmi faturada talep sonraki fatura için geri gelir.
 *    Arşiv "AYLIK GÖRÜNÜM" ve "AYLIK ÖZET" sayfalarında ay ay görünür.
 * Diğer bilgiler sayfalardaki formüllerle kendiliğinden dolar.
 * Yalnızca bu dosyada çalışır; dışarıya veri göndermez.
 */
var MH_AYLAR = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

function onOpen() {
  SpreadsheetApp.getUi().createMenu('Muhasebe')
    .addItem('Fatura gir (birden çok SAT / SAS)', 'mhFaturaFormu')
    .addSeparator()
    .addItem('Talepleri şimdi eşitle', 'muhasebeEsitle')
    .addItem('Otomatik aktarımı kur (bir kez, dosya sahibi)', 'otomatikAktarimiKur')
    .addToUi();
}

function onEdit(e) {
  var ad = e.range.getSheet().getName(), c1 = e.range.getColumn(), c2 = e.range.getLastColumn();
  var gonder = ad === 'AKTARILAN TALEPLER' && c1 <= 13 && c2 >= 13, tasi = ad === 'FATURA GİRİŞİ' && c1 <= 11 && c2 >= 11;
  if (!gonder && !tasi) return;
  mhKilitli_(function () { if (gonder) faturayaGonder_(); if (tasi) onaylananlariTasi_(); });
}

/** Otomatik eşitleme, form ve elle seçim aynı anda çalışırsa kayıt çift aktarılmasın diye tek sırayla çalıştırır. */
function mhKilitli_(f) {
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(30000);
  try { f(); } finally { kilit.releaseLock(); }
}

/** Yeni aktarılan talepleri bekleme listesine ekler (fatura girişine ya da arşive geçmiş olanlar hariç). */
function muhasebeEsitle() { mhKilitli_(mhEsitle_); }

function mhEsitle_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var islenmis = mhSutunA_(ss.getSheetByName('FATURA GİRİŞİ'))
    .concat(mhSutunA_(ss.getSheetByName('ONAYLANAN FATURALAR')));
  var gelen = mhSutunA_(ss.getSheetByName('KAYNAK'))
    .filter(function (x) { return mhTalepNo_(x) && islenmis.indexOf(x) < 0; });
  mhEkle_(gelen, ss.getSheetByName('AKTARILAN TALEPLER'));
  faturayaGonder_();
  onaylananlariTasi_();
}

/** "Faturalandır" seçilenleri fatura girişine taşır ve bekleme listesinden çıkarır. */
function faturayaGonder_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName('AKTARILAN TALEPLER');
  var n = Math.max(sh.getMaxRows() - 1, 1);
  var a = sh.getRange(2, 1, n, 1).getValues(), m = sh.getRange(2, 13, n, 1).getValues();
  var secilen = [], kalan = [];
  a.forEach(function (r, i) {
    var x = String(r[0]).trim();
    if (!mhTalepNo_(x)) return;
    if (m[i][0] === 'Faturalandır') secilen.push(x); else kalan.push(x);
  });
  if (!secilen.length) return;
  mhEkle_(secilen, ss.getSheetByName('FATURA GİRİŞİ'));
  var A = [], M = [];
  for (var i = 0; i < n; i++) { A.push([i < kalan.length ? kalan[i] : '']); M.push(['']); }
  sh.getRange(2, 1, n, 1).setValues(A);
  sh.getRange(2, 13, n, 1).setValues(M);
}

/**
 * "Onaylandı" seçilen faturaları arşive taşır ve fatura girişinden çıkarır.
 * Fatura no, fatura tarihi ve tutarı eksikse onayı geri alır.
 */
function onaylananlariTasi_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName('FATURA GİRİŞİ');
  var ars = ss.getSheetByName('ONAYLANAN FATURALAR');
  var n = Math.max(sh.getMaxRows() - 1, 1);
  var v = sh.getRange(2, 1, n, 15).getValues(); // M–O: üretim, depo, masraf yeri (formül)
  var tasinan = [], kalan = [], eksik = false, bugun = new Date();
  // Arşivde aynı talep + fatura no zaten varsa yeniden eklenmez.
  var arsN = Math.max(ars.getMaxRows() - 1, 1), varOlan = {};
  ars.getRange(2, 1, arsN, 8).getValues().forEach(function (a) { if (a[0]) varOlan[a[0] + '|' + String(a[7]).trim()] = true; });
  var devam = [], degisti = false;
  v.forEach(function (r) {
    if (!mhTalepNo_(String(r[0]).trim())) return;
    var tamam = String(r[7]).trim() !== '' && r[8] instanceof Date && r[9] !== '';
    var onay = r[10] === 'Onaylandı' || r[10] === 'Onaylandı – devamı var';
    if (onay && tamam) {
      var t = r[8], ay = t.getFullYear() + '-' + ('0' + (t.getMonth() + 1)).slice(-2) + ' ' + MH_AYLAR[t.getMonth()];
      var kismi = r[10] !== 'Onaylandı';
      degisti = true;
      var anahtar = r[0] + '|' + String(r[7]).trim();
      if (!varOlan[anahtar]) tasinan.push(r.slice(0, 12).concat([ay, bugun, kismi ? 'Kısmi' : 'Tamamlandı'], r.slice(12, 15)));
      // Kısmi faturada talep, sonraki fatura için boş satırla geri gelir.
      varOlan[anahtar] = true;
      if (kismi) devam.push([r[0], '', '', '', '', '']);
    } else {
      if (onay) { eksik = true; r[10] = ''; }
      kalan.push([r[0], r[7], r[8], r[9], r[10], r[11]]);
    }
  });
  kalan = kalan.concat(devam);
  if (eksik) ss.toast('Onay için önce fatura no, fatura tarihi ve tutarı girin.', 'Muhasebe', 6);
  if (!degisti && !eksik) return;
  if (tasinan.length) {
    var son = mhSutunA_(ars).filter(String).length + 2;
    ars.getRange(son, 1, tasinan.length, 18).setValues(tasinan);
  }
  var A = [], H = [];
  for (var i = 0; i < n; i++) {
    var k = kalan[i] || ['', '', '', '', '', ''];
    A.push([k[0]]); H.push(k.slice(1));
  }
  sh.getRange(2, 1, n, 1).setValues(A);
  sh.getRange(2, 8, n, 5).setValues(H);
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
