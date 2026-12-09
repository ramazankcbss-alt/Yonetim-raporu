/**
 * Formül koruması: yıl klasöründeki (2027 › tüm alt klasörler) Google tablolarında formül hücrelerini,
 * başlık satırlarını ve Açıklama / Listeler sayfalarını yalnızca dosya sahibinin değiştirebileceği şekilde korur.
 * Veri giriş hücreleri açık kalır. Daha önce korunan dosya atlanır (yeniden çalıştırmak güvenlidir).
 * Uygulama: Apps Script düzenleyicisinde formulKorumasiKur seçilip bir kez Çalıştır'a basılır.
 * KVKK: hücre içerikleri okunmaz, yalnızca formül olup olmadığına bakılır; dışarıya veri gönderilmez.
 */
var KORUMA_KLASOR_ = '1UZ-74K029H3NVcoZnaHe6677kSYo5mTe';
var KORUMA_ACIKLAMA_ = /^(Formül|Başlık|Tamamı formül|Yalnızca dosya sahibi)/;
var KORUMA_DIZI_ = /^=\s*(ARRAYFORMULA|QUERY|FILTER|SORT|SORTN|UNIQUE|MAP|BYROW|BYCOL|SEQUENCE|FLATTEN|SPLIT|IMPORTRANGE|TRANSPOSE)\s*\(/i;

function formulKorumasiKur() {
  var rapor = [], bas = Date.now();
  korumaDosyalari_(DriveApp.getFolderById(KORUMA_KLASOR_)).forEach(function (f) {
    // 6 dakika sınırı: kalan dosyalar bir sonraki çalıştırmada yapılır (korunanlar atlanır).
    if (Date.now() - bas > 4.5 * 60 * 1000) { rapor.push(f.getName() + ': süre doldu – formulKorumasiKur yeniden çalıştırılacak'); return; }
    try { rapor.push(f.getName() + ': ' + korumaDosya_(f.getId())); }
    catch (e) { rapor.push(f.getName() + ': HATA ' + e.message); }
  });
  Logger.log(rapor.join('\n'));
  return rapor;
}

function korumaDosyalari_(klasor) {
  var l = [], it = klasor.getFilesByType(MimeType.GOOGLE_SHEETS);
  while (it.hasNext()) l.push(it.next());
  var alt = klasor.getFolders();
  while (alt.hasNext()) l = l.concat(korumaDosyalari_(alt.next()));
  return l;
}

/** Tek dosya: korunacak aralıkları toplar ve korumaları ekler (yalnızca dosya sahibi düzenler). Dönen: özet metni. */
function korumaDosya_(id) {
  var ss = SpreadsheetApp.openById(id), sayfalar = ss.getSheets();
  var onceden = sayfalar.some(function (sh) {
    return sh.getProtections(SpreadsheetApp.ProtectionType.RANGE).concat(sh.getProtections(SpreadsheetApp.ProtectionType.SHEET))
      .some(function (p) { return KORUMA_ACIKLAMA_.test(p.getDescription() || ''); });
  });
  if (onceden) return 'zaten korunuyor, atlandı';
  var istek = [];
  function ekle(aralik, aciklama) { istek.push({ a: aralik, d: aciklama }); }
  sayfalar.forEach(function (sh) {
    var sid = sh.getSheetId(), ad = sh.getName().trim();
    if (/^(Açıklama|Listeler)$/i.test(ad)) { ekle({ sheetId: sid }, 'Yalnızca dosya sahibi değiştirir'); return; }
    var son = sh.getLastRow(), sut = sh.getLastColumn();
    if (!son || !sut) return;
    var h = Math.max(sh.getFrozenRows(), 1), enAlt = sh.getMaxRows();
    ekle({ sheetId: sid, startRowIndex: 0, endRowIndex: h }, 'Başlık satırı – uygulama başlık adından okur');
    var parca = [];   // [satır başı, satır sonu (hariç), sütun başı, sütun sonu (hariç)] – 0 tabanlı, sayfa satırı
    // Başlık satırındaki dizi formülü (ör. ={"BAŞLIK"; ARRAYFORMULA(...)}) altındaki sütunu doldurur.
    sh.getRange(1, 1, h, sut).getFormulas().forEach(function (satir, r) {
      satir.forEach(function (f, c) { if (/ARRAYFORMULA|QUERY|FILTER|SORT|UNIQUE|MAP\(/i.test(f)) parca.push([r, enAlt, c, c + 1]); });
    });
    if (son > h) {
    var F = sh.getRange(h + 1, 1, son - h, sut).getFormulas(), V = sh.getRange(h + 1, 1, son - h, sut).getValues();
    for (var c = 0; c < sut; c++) {
      var bas = -1;
      for (var r = 0; r <= F.length; r++) {
        var f = r < F.length ? F[r][c] : '';
        if (f && bas < 0) bas = r;
        if (!f && bas >= 0) { parca.push([h + bas, h + r, c, c + 1]); bas = -1; }
        if (f && KORUMA_DIZI_.test(f)) {
          // Dizi formülünün döktüğü alan: sağdaki dolu (formülsüz) hücreler ve sütunun sonuna kadar.
          var g = c + 1;
          while (g < sut && F[r][g] === '' && V[r][g] !== '') g++;
          parca.push([h + r, enAlt, c, g]);
        }
      }
    }
    }
    // Aynı satır aralığındaki komşu sütunlar tek dikdörtgen olur.
    parca.sort(function (a, b) { return a[0] - b[0] || a[1] - b[1] || a[2] - b[2]; });
    var birlesik = [];
    parca.forEach(function (p) {
      var o = birlesik[birlesik.length - 1];
      if (o && o[0] === p[0] && o[1] === p[1] && p[2] <= o[3]) o[3] = Math.max(o[3], p[3]);
      else birlesik.push(p.slice());
    });
    birlesik.forEach(function (p) {
      ekle({ sheetId: sid, startRowIndex: p[0], endRowIndex: p[1], startColumnIndex: p[2], endColumnIndex: p[3] },
        'Formül – yalnızca dosya sahibi değiştirir');
    });
  });
  var sayfaById = {};
  sayfalar.forEach(function (sh) { sayfaById[sh.getSheetId()] = sh; });
  istek.forEach(function (x) {
    var sh = sayfaById[x.a.sheetId], k;
    if (x.a.startRowIndex === undefined) k = sh.protect();
    else {
      var r0 = x.a.startRowIndex, r1 = x.a.endRowIndex || sh.getMaxRows();
      var c0 = x.a.startColumnIndex || 0, c1 = x.a.endColumnIndex || sh.getMaxColumns();
      k = sh.getRange(r0 + 1, c0 + 1, Math.max(r1 - r0, 1), Math.max(c1 - c0, 1)).protect();
    }
    k.setDescription(x.d);
    k.removeEditors(k.getEditors());
    if (k.canDomainEdit()) k.setDomainEdit(false);
  });
  return istek.length + ' koruma eklendi';
}
