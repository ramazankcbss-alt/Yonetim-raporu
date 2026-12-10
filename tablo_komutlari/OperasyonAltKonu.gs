/**
 * Tarım ve Hayvancılık Operasyon Takip – alt konu seçimi ve sorumluluk matrisi.
 * Başlığında "KONU" ve hemen sağında "ALT KONU" olan her sayfada çalışır:
 *  - KONU seçilince ALT KONU hücresinde yalnızca o konunun alt konuları listelenir;
 *  - KONU / ALT KONU seçilince SORUMLU ve BİLGİ ALACAKLAR sütunları (varsa) sorumluluk matrisinden dolar.
 * Matris Listeler sayfasındadır: H KONU, I ALT KONU, M SORUMLU, N BİLGİ.
 * Yalnızca bu tabloya yazar; dışarıya veri göndermez.
 * @OnlyCurrentDoc
 */
function onOpen() {
  SpreadsheetApp.getUi().createMenu('Operasyon Raporu')
    .addItem('Alt konu listelerini yenile', 'akTumunuYenile')
    .addToUi();
}

/** Başlık satırındaki sütun numaraları (1'den). KONU'nun hemen sağında ALT KONU yoksa konu = 0. */
function akSutunlar_(sh) {
  if (sh.getName() === 'Listeler' || sh.getLastColumn() < 2) return { konu: 0 };
  var b = sh.getRange(1, 1, 1, sh.getLastColumn()).getValues()[0], i = b.indexOf('KONU');
  return {
    konu: i >= 0 && b[i + 1] === 'ALT KONU' ? i + 1 : 0,
    sorumlu: b.indexOf('SORUMLU') + 1,
    bilgi: b.indexOf('BİLGİ ALACAKLAR') + 1
  };
}

function onEdit(e) {
  var sh = e.range.getSheet(), r0 = e.range.getRow(), n = e.range.getNumRows();
  if (r0 + n - 1 < 2) return;
  var s = akSutunlar_(sh), c0 = e.range.getColumn(), c1 = c0 + e.range.getNumColumns() - 1;
  if (!s.konu || c0 > s.konu + 1 || c1 < s.konu) return;      // KONU ya da ALT KONU değişmediyse çık
  var konuDegisti = c0 <= s.konu && c1 >= s.konu;
  var m = akMatris_(e.source), bas = Math.max(r0, 2), son = r0 + n - 1;
  var v = sh.getRange(bas, s.konu, son - bas + 1, 2).getValues();
  v.forEach(function (x, i) {
    var r = bas + i, konu = String(x[0]).trim();
    if (konuDegisti) akUygula_(e.source, sh.getRange(r, s.konu + 1), m.alt[konu]);
    var alt = String(sh.getRange(r, s.konu + 1).getValue()).trim();
    var kim = m.kisi[konu + '|' + alt] || m.kisi[konu];
    if (kim) akKisiYaz_(sh, r, s, kim);
  });
}

/** Listeler!H:N → alt konular ve sorumluluk matrisi. */
function akMatris_(ss) {
  var v = ss.getSheetByName('Listeler').getRange('H2:N300').getValues(), alt = {}, kisi = {};
  v.forEach(function (x) {
    if (!x[0] || !x[1]) return;
    (alt[x[0]] = alt[x[0]] || []).push(x[1]);
    var k = [x[5], x[6]];
    kisi[x[0] + '|' + x[1]] = k;
    if (!kisi[x[0]]) kisi[x[0]] = k;                          // konu düzeyi varsayılan: ilk alt konunun kişileri
  });
  return { alt: alt, kisi: kisi };
}

function akKisiYaz_(sh, r, s, kim) {
  if (s.sorumlu) sh.getRange(r, s.sorumlu).setValue(kim[0]);
  if (s.bilgi) sh.getRange(r, s.bilgi).setValue(kim[1]);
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

/** Listeler'de alt konu değişince mevcut tüm satırların listesini yeniler (sorumlulara dokunmaz). */
function akTumunuYenile() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), m = akMatris_(ss);
  ss.getSheets().forEach(function (sh) {
    var s = akSutunlar_(sh);
    if (!s.konu || sh.getLastRow() < 2) return;
    sh.getRange(2, s.konu, sh.getLastRow() - 1, 1).getValues().forEach(function (k, i) {
      if (k[0] !== '') akUygula_(ss, sh.getRange(i + 2, s.konu + 1), m.alt[String(k[0]).trim()]);
    });
  });
  SpreadsheetApp.getUi().alert('Alt konu listeleri yenilendi.');
}
