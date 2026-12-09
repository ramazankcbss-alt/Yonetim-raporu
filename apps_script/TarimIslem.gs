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
    // 2027'den itibaren dosya adı "TARIM YÖNETİM DOSYASI <yıl>"; eski ad da tanınır.
    var it = DriveApp.searchFiles("(title contains 'TARIM GÜNLÜK İCMAL' or title contains 'TARIM YÖNETİM DOSYASI') and mimeType = 'application/vnd.google-apps.spreadsheet' and trashed = false");
    while (it.hasNext()) {
      var f = it.next(), m = f.getName().match(/(?:İCMAL|DOSYASI)\s+(20\d\d)\s*$/i);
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

// ---------------------------------------------------------------------------
// 2027 VE SONRASI: Tarımsal Faaliyet ve Ekim Planı düzeni yıllık icmal dosyasına
// taşındı ("TARIM GÜNLÜK İCMAL <yıl>" › ÖZET <yıl>, ÜRETİM SONUÇ, EK GELİRLER, PARSEL).
// Uygulama seçili yıl için bu kaynakları eski dosyaların yerine kullanır.
// KVKK: bu sayfalarda kişi sütunu yoktur; yalnızca çiftlik, ürün, alan ve tutarlar okunur.
var ICMAL_YENI_DUZEN_YILI_ = 2027;

function icmalYillikOku_() {
  return onbellekli_('icmalYillik_v4', 1800, function () {
    var o = { ekimPlani: [], tarimsalUretim: {}, resmiParsel: {} };
    icmalDosyalari_().forEach(function (d) {
      if (d.yil === null || d.yil < ICMAL_YENI_DUZEN_YILI_) return;
      var ss = SpreadsheetApp.openById(d.id), y = String(d.yil);
      function sayfa(ad) { var sh = ss.getSheetByName(ad); return sh && sh.getLastRow() > 1 ? sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getValues() : []; }
      // Ekim planı: ÖZET <yıl> › ÇİFTLİK, ÜRÜN, PLAN DEKAR
      sayfa('ÖZET ' + y).slice(1).forEach(function (r) {
        var p = sayi_(r[2]);
        if (String(r[0]).trim() && String(r[1]).trim() && p !== '' && p > 0) o.ekimPlani.push([y, ciftlikAdi_(r[0]), String(r[1]).trim(), p]);
      });
      // Üretim sonucu (tarla bazında): başlık adıyla okunur; Tarımsal Faaliyet › ÇİFTLİK BAZINDA düzenine (A:M) çevrilir.
      var us = sayfa('ÜRETİM SONUÇ');
      if (us.length) {
        var h = us[0].map(function (x) { return String(x).trim(); });
        function s_(re) { for (var i = 0; i < h.length; i++) if (re.test(h[i])) return i; return -1; }
        var ix = [s_(/^ÇİFTLİK$/), s_(/^ÜRÜN( ADI)?$/), s_(/ÇEŞİT/), s_(/EKİLEN DEKAR/), s_(/DEKARA VERİM/), s_(/TONAJ/), s_(/BİRİM SATIŞ/),
          s_(/TOPLAM SATIŞ/), s_(/DEKAR MALİYETİ/), s_(/KG MALİYETİ/), s_(/TOPLAM MALİYET/), s_(/NET KAZANÇ/), s_(/AÇIKLAMA/), s_(/STOK \/ KULLANIM/)];
        var ip = s_(/^PARSEL/);
        var satirlar = [['İŞLETMELER'].concat(ix.slice(1).map(function (i) { return i < 0 ? '' : h[i]; }))];
        us.slice(1).forEach(function (r) {
          if (ix[0] < 0 || !String(r[ix[0]]).trim() || !String(r[ix[1]]).trim()) return;
          var x = ix.map(function (i) { var v = i < 0 ? '' : r[i]; return v instanceof Date ? '' : v; });
          // Tarla adı çeşit bilgisinin başına yazılır (ör. "8. pivot · Altındane").
          var tarla = ip >= 0 ? String(r[ip]).trim() : '';
          if (tarla) x[2] = tarla + (String(x[2]).trim() ? ' · ' + String(x[2]).trim() : '');
          satirlar.push(x);
        });
        // Ek gelirler: gelir kalemi toplamları (B etiket, C tutar)
        var eg = sayfa('EK GELİRLER'), eh = eg.length ? eg[0].map(function (x) { return String(x).trim(); }) : [];
        var ik = eh.indexOf('GELİR KALEMİ'), it = eh.indexOf('TUTAR (₺)'), ek = {};
        eg.slice(1).forEach(function (r) {
          if (ik < 0 || it < 0) return;
          var t = sayi_(r[it]), k = String(r[ik]).trim();
          if (k && t !== '' && t !== 0) ek[k] = (ek[k] || 0) + t;
        });
        Object.keys(ek).forEach(function (k) { satirlar.push(['', k, ek[k], '']); });
        o.tarimsalUretim[y] = { dosya: ss.getName(), urunBasligi: y + ' YILI ÇİFTLİKLER ÜRETİM SONUÇ', satirlar: satirlar };
      }
      // Parseller (başlık adıyla): yalnızca tapu parseli yazılı satırlar; tarla adı ürünün başına yazılır.
      var ps = sayfa('PARSEL'), ph = ps.length ? ps[0].map(function (x) { return String(x).trim(); }) : [];
      function p_(re) { for (var i = 0; i < ph.length; i++) if (re.test(ph[i])) return i; return -1; }
      var pi = { cf: p_(/^ÇİFTLİK$/), tr: p_(/^PARSEL \/ TARLA$/), il: p_(/^İLÇE/), ky: p_(/^KÖY/), ada: p_(/^ADA$/), pa: p_(/^PARSEL$/), al: p_(/^ALAN/), ur: p_(/^ÜRÜN/) };
      o.resmiParsel[y] = ps.slice(1).filter(function (r) { return pi.cf >= 0 && pi.pa >= 0 && String(r[pi.cf]).trim() && String(r[pi.pa]).trim(); })
        .map(function (r) {
          function g(i) { return i < 0 ? '' : String(r[i]).trim(); }
          var alan = pi.al < 0 ? '' : sayi_(r[pi.al]), tarla = g(pi.tr), ur = g(pi.ur);
          return [ciftlikAdi_(r[pi.cf]), g(pi.il), g(pi.ky), g(pi.ada), g(pi.pa), alan === '' ? '' : alan, tarla ? tarla + (ur ? ' · ' + ur : '') : ur];
        });
    });
    return o;
  });
}
