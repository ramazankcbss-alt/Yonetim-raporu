/**
 * Tarım günlük icmali › işlem özeti (07.12.2026 kararı: üretim yılı esası).
 * Genel tarım giderleri (işçilik, amortisman, diğer) her ay, icmaldeki işlemlerin ait olduğu hasat yılına göre bölünür.
 * Çıktı aylık toplamdır: [ay 'yyyy-MM', çiftlik, ürün, sınıf, işlem satırı sayısı].
 *   sınıf: 'hasat' (söküm, hasat, biçim, yükleme, silaj basımı…), 'ekim' (ekim, dikim), 'bakim' (diğer bütün işler).
 * KVKK: yalnızca TARİH, ÜRÜN ve UYGULAMA / GÜBRELEME sütunları okunur. OPERATÖR – PERSONEL, ARAÇ – MEVKİ, PARSEL
 * ve AÇIKLAMA sütunları okunmaz; işlem metni saklanmaz, yalnızca sınıfı çıkar. Kaynak dosyaya yazılmaz.
 */
function tiSinif_(s) {
  if (/SÖK|HASAT|BİÇ|YÜKLEME|HARMAN|BALYA|SİLAJ\s*(BAS|ÇEK|KES|YAP)|ÇEKİM İŞİ/i.test(s)) return 'hasat';
  if (/\bEKİM(?!\s*AY)|EKİL|EKİME|DİKİM|DİKİL/i.test(s)) return 'ekim';
  return 'bakim';
}

function tarimIslemOku_() {
  return onbellekli_('tarimIslem', 3600, function () {
    var kaynak = SpreadsheetApp.openById(TARIM_ICMAL_ID), m = {};
    TARIM_SAYFALARI_.forEach(function (sp) {
      var sh = kaynak.getSheetByName(sp[0]);
      if (!sh || sh.getLastRow() < 5) return;
      var gen = sh.getLastColumn(), bas = sh.getRange(4, 1, 1, gen).getDisplayValues()[0];
      var iUrun = -1, iIs = [];
      bas.forEach(function (h, i) {
        h = String(h).replace(/\s+/g, ' ').trim();
        if (/^ÜRÜN$/i.test(h)) iUrun = i;
        else if (/^UYGULAMA|GÜBRELEME/i.test(h)) iIs.push(i);
      });
      if (!iIs.length) return;
      var v = sh.getRange(5, 1, sh.getLastRow() - 4, gen).getValues();
      v.forEach(function (r) {
        var t = tarihCoz_(r[0]);
        if (!t) return;
        var is = iIs.map(function (i) { return String(r[i] || '').trim(); }).join(' ').trim();
        if (!is || /FAALİYET YAPILMADI/i.test(is)) return;
        var urun = iUrun >= 0 ? String(r[iUrun] || '').replace(/\s+/g, ' ').trim().toLocaleUpperCase('tr-TR') : '';
        if (/^\d/.test(urun)) urun = ''; // ürün yerine dekar yazılmış satır
        var k = [t.slice(0, 7), sp[1], urun, tiSinif_(is)].join('|');
        m[k] = (m[k] || 0) + 1;
      });
    });
    return Object.keys(m).sort().map(function (k) { return k.split('|').concat([m[k]]); });
  });
}
