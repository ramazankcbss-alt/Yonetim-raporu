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

/**
 * Tarım günlük icmali dosyaları: ana dosya (TARIM_ICMAL_ID, bütün yıllar) ve adı "TARIM GÜNLÜK İCMAL <yıl>" olan
 * yeni yıl dosyaları (ör. 2027). Yeni yıl dosyasından yalnızca o yılın satırları alınır; böylece iki dosyada
 * bulunan günler bir kez sayılır. Dosya adıyla bulunur; yeni yıl için kod değişikliği gerekmez.
 */
function icmalDosyalari_() {
  var l = [{ id: TARIM_ICMAL_ID, yil: null }], goruldu = {};
  goruldu[TARIM_ICMAL_ID] = true;
  try {
    var it = DriveApp.searchFiles("title contains 'TARIM GÜNLÜK İCMAL' and mimeType = 'application/vnd.google-apps.spreadsheet' and trashed = false");
    while (it.hasNext()) {
      var f = it.next(), m = f.getName().match(/İCMAL\s+(20\d\d)\s*$/i);
      if (!m || goruldu[f.getId()]) continue;
      goruldu[f.getId()] = true;
      l.push({ id: f.getId(), yil: +m[1] });
    }
  } catch (e) {}
  return l;
}

/** Ana dosyada aynı yıla ait ayrı bir yıl dosyası varsa o yıl ana dosyadan alınmaz (yeni dosya esastır). */
function icmalSatirAlinir_(dosya, dosyalar, tarih) {
  var y = +String(tarih).slice(0, 4);
  if (dosya.yil !== null) return y === dosya.yil;
  return !dosyalar.some(function (d) { return d.yil === y; });
}

function tarimIslemOku_() {
  return onbellekli_('tarimIslem', 3600, function () {
    var m = {}, dosyalar = icmalDosyalari_();
    dosyalar.forEach(function (dosya) {
    var kaynak;
    try { kaynak = SpreadsheetApp.openById(dosya.id); } catch (e) { return; }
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
        if (!t || !icmalSatirAlinir_(dosya, dosyalar, t)) return;
        var is = iIs.map(function (i) { return String(r[i] || '').trim(); }).join(' ').trim();
        if (!is || /FAALİYET YAPILMADI/i.test(is)) return;
        var urun = iUrun >= 0 ? String(r[iUrun] || '').replace(/\s+/g, ' ').trim().toLocaleUpperCase('tr-TR') : '';
        if (/^\d/.test(urun)) urun = ''; // ürün yerine dekar yazılmış satır
        var k = [t.slice(0, 7), sp[1], urun, tiSinif_(is)].join('|');
        m[k] = (m[k] || 0) + 1;
      });
    });
    });
    return Object.keys(m).sort().map(function (k) { return k.split('|').concat([m[k]]); });
  });
}
