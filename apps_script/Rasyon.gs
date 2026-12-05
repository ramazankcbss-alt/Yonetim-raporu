// Rasyon.gs — çiftliklerin aylık rasyon dosyaları (RASYON klasörü: "ŞEKER SÜT KASIM AYI RASYON 2026", "Pangev Rasyon KASIM 2026",
// "ASLIM … RASYON 2026" …). Her dosyanın grup sayfalarındaki rasyon blokları okunur:
//   "Hammaddeler | Miktar | O.S. | Toplam | … | (MADDE / BİRİM) FİYAT …" satırı, altında hammaddeler, "Toplam" satırı ve
//   "Hay. Say." bloğu (ahır bazında hayvan sayısı, TOPLAM).
// Vardiya yükleme listeleri, yemci çıktıları, tüketim ve ahır yerleşke sayfaları aynı bloğun kopyası ya da türevi olduğu için
// sayılmaz (çift sayım olmaz). Dosyalara hiçbir şey yazılmaz.
// KVKK: dosyalarda kişisel veri beklenmez; yine de yalnızca hammadde, grup ve sayısal alanlar alınır, metinler maskelenir.

var RS_DOSYA_ = 'rasyon_ozeti.json';
var RS_SURUM_ = 7;  // 3: vardiya yükleme ve ahır dağıtımı; 5: ahır yerleşke haritası; 6: yem tüketimi dosyaları; 7: yerleşke çizimi (kenarlık, renk, yazı yönü)
var RS_HARIC_SAYFA_ = /vardiya|yemci|tüketim|tuketim|fiyat|ahır yerle|ahir yerle|yerleşke/;
// Not: JS'de /i bayrağı Türkçe "İ" harfini "i" saymaz ("VARDİYA" ≠ /vardiya/i); bu yüzden adlar önce kmKucuk_ ile küçültülür.
var RS_AYLAR_ = ['ocak', 'şubat', 'mart', 'nisan', 'mayıs', 'haziran', 'temmuz', 'ağustos', 'eylül', 'ekim', 'kasım', 'aralık'];

/** Hammadde adının karşılaştırma anahtarı (çiftlikler arası aynı ürünün farklı yazımları). */
function rsAscii_(t) {
  return kmKucuk_(t).replace(/ı/g, 'i').replace(/ş/g, 's').replace(/ğ/g, 'g').replace(/ü/g, 'u').replace(/ö/g, 'o').replace(/ç/g, 'c')
    .replace(/[().,+\-_/]/g, ' ').replace(/\s+/g, ' ').trim();
}
function rsAnahtar_(ad) {
  var a = rsAscii_(ad);
  var es = [
    [/^yonca/, 'yonca'], [/misir sap/, 'mısır sapı'], [/^(sap|saman)( |$)|sap balya/, 'saman'], [/4 ?lu karisim/, '4lü karışım'],
    [/karisim silaj/, 'karışım silajı'], [/misir sila/, 'mısır silajı'], [/^arpa/, 'arpa'],
    [/^misir$|dane misir|kirma misir/, 'mısır (dane)'], [/pancar (posa|kuspe)|^p ?posa/, 'pancar posası'],
    [/enerji/, 'enerji plus'], [/^soya/, 'soya küspesi'], [/close ?up/, 'close up premiksi'], [/sut ?19/, 'süt yemi 19/80'],
    [/b(esi)? ?gelistirme/, 'besi geliştirme yemi'], [/b(esi)? ?bitirme/, 'besi bitirme yemi'],
    [/buzagi baslangic|^b ?baslangic|yem buzagi/, 'buzağı başlangıç yemi'], [/mama/, 'buzağı maması'],
    [/sut (yemi )?premi/, 'süt premiksi'], [/besi premi|premi\w* besi/, 'besi premiksi'],
    [/tamponlayici|soda/, 'tamponlayıcı'], [/mermer tozu|^m ?tozu/, 'mermer tozu'], [/(by|bay) ?pass/, 'by-pass yağ'],
    [/toksin/, 'toksin bağlayıcı'], [/tirnak/, 'tırnak güçlendirici'], [/karaciger/, 'karaciğer koruyucu'],
    [/rumen|stop ?go/, 'rumen düzenleyici'], [/sedatif/, 'sedatif'], [/magnezyum|mgcl/, 'magnezyum klorür'], [/melas/, 'melas'],
    [/kepek/, 'buğday kepeği'], [/(^| )tuz( |$)/, 'tuz'], [/biocehm|biochem/, 'biochem'], [/nutri ?lab/, 'nutri lab'], [/^premi/, 'premiks']
  ];
  for (var i = 0; i < es.length; i++) if (es[i][0].test(a)) return es[i][1];
  return kmKucuk_(ad).replace(/\s+/g, ' ').trim();
}

function rsCiftlik_(ad) {
  var a = rsAscii_(ad);
  if (/seker ?sut/.test(a)) return 'Şekersüt';
  if (/pan ?ge[vn]\b|pangev/.test(a)) return 'Pan-Gev';   // "PAN-GEN" yazım hatası da Pan-Gev'dir
  if (/aslim/.test(a)) return 'Aslım';
  if (/tasagil/.test(a)) return 'Taşağıl';
  if (/pankent/.test(a)) return 'Pankent';
  return '';
}
var RS_AY_KOK_ = ['ocak', 'subat', 'mart', 'nisan', 'mayis', 'haziran', 'temmuz', 'agustos', 'eylul', 'ekim', 'kasim', 'aralik'];
function rsDonem_(ad) {
  var a = rsAscii_(ad), y = a.match(/(20\d\d)/), ay = 0;
  RS_AY_KOK_.forEach(function (m, i) { if (!ay && new RegExp('(^|[^a-z])' + m).test(a)) ay = i + 1; });
  return { yil: y ? +y[1] : 0, ay: ay };
}
/** Dosyanın üst klasör adları (3 düzey): çiftlik ya da yıl yalnızca klasör adında yazıyorsa. */
function rsKlasorAdlari_(f) {
  var l = [], kuyruk = [f], gorulen = {};
  for (var d = 0; d < 3 && kuyruk.length; d++) {
    var yeni = [];
    kuyruk.forEach(function (x) {
      try {
        var it = x.getParents();
        while (it.hasNext()) { var p = it.next(); if (gorulen[p.getId()]) continue; gorulen[p.getId()] = true; l.push(p.getName()); yeni.push(p); }
      } catch (e) {}
    });
    kuyruk = yeni;
  }
  return l;
}

function rsRasyonDosyasi_(ad, tur) {
  return /rasyon/i.test(String(ad)) && /google-apps\.spreadsheet|spreadsheetml|ms-excel/.test(String(tur || 'google-apps.spreadsheet'));
}

/** Fiyat listesi sayfası: [hammadde, fiyat] satırları. */
function rsFiyatListesi_(ss) {
  var m = {};
  ss.getSheets().forEach(function (sh) {
    if (!/fiyat/.test(kmKucuk_(sh.getName()))) return;
    var r = sh.getLastRow(), c = Math.min(3, sh.getLastColumn());
    if (!r || !c) return;
    sh.getRange(1, 1, r, c).getDisplayValues().forEach(function (s) {
      var ad = String(s[0] || '').trim(), f = seSayi_(s[1]);
      if (ad && f > 0) m[rsAnahtar_(ad)] = f;
    });
  });
  return m;
}

/** Bir sayfadaki rasyon blokları. */
function rsBloklar_(d) {
  var l = [];
  function hucre(r, c) { return r >= 0 && r < d.length && c >= 0 ? String(d[r][c] || '').trim() : ''; }
  for (var r = 0; r < d.length; r++) {
    for (var c = 0; c < d[r].length; c++) {
      if (!/^hammaddeler$/i.test(hucre(r, c))) continue;
      var h = d[r].map(function (x) { return kmKucuk_(x).trim(); });
      function kol(desen) { for (var j = c + 1; j < h.length; j++) if (desen.test(h[j])) return j; return -1; }
      var kMiktar = kol(/^miktar/), kOs = kol(/^o\.?s\.?$/), kToplam = kol(/^toplam/), kFiyat = kol(/madde fiyat|birim fiyat/),
        kKm = kol(/^km$/), kTl = kol(/yeni rasyon fiyat|^maliyet$/);
      if (kMiktar < 0) continue;
      // Başlık: üst satırdaki ilk metin; öğün sayısı aynı satırda.
      var baslik = '', ogun = 0;
      for (var j0 = c; j0 < (d[r - 1] || []).length; j0++) {
        var x0 = hucre(r - 1, j0);
        if (/öğün sayısı|ogun sayisi/i.test(x0)) { ogun = seSayi_(hucre(r - 1, j0 + 1)); break; }
        if (!baslik && x0 && !/^[\d.,\s]+$/.test(x0)) baslik = x0;
      }
      var b = { ad: kmMaske_(baslik || 'Grup'), ogun: ogun, kalemler: [], hayvan: 0, yemlenen: 0, km: 0 }, os = 0, i = r + 1;
      for (; i < d.length && i < r + 60; i++) {
        var ad = hucre(i, c);
        if (/^toplam$/i.test(ad)) {
          b.km = kKm >= 0 ? seSayi_(hucre(i, kKm)) : 0;
          if (kTl >= 0) b.sayfaBasTl = seSayi_(hucre(i, kTl)) || seSayi_(hucre(i + 1, kTl));
          var kCp = kol(/^cp$/);
          if (kCp >= 0) for (var q2 = i; q2 < Math.min(d.length, i + 4); q2++) { var cpv = hucre(q2, kCp); if (/%/.test(cpv)) { b.hpOrani = seSayi_(cpv); break; } }
          break;
        }
        if (!ad) continue;
        var mik = seSayi_(hucre(i, kMiktar));
        var o2 = kOs >= 0 ? seSayi_(hucre(i, kOs)) : 0;
        if (o2 > 0) os = o2;
        if (mik <= 0) continue;
        b.kalemler.push({ ad: kmMaske_(ad), anahtar: rsAnahtar_(ad), miktar: mik,
          gunlukKg: kToplam >= 0 && seSayi_(hucre(i, kToplam)) > 0 ? seSayi_(hucre(i, kToplam)) : mik * o2,
          fiyat: kFiyat >= 0 ? seSayi_(hucre(i, kFiyat)) : 0 });
      }
      // Hay. Say. bloğu: toplam satırından sonraki birkaç satırda.
      for (var k = i + 1; k < Math.min(d.length, i + 5); k++) {
        var hs = -1;
        for (var j1 = c; j1 < Math.min(d[k].length, c + 4); j1++) if (/^hay\.? ?say/i.test(hucre(k, j1))) hs = j1;
        if (hs < 0) continue;
        // Ahır sütunları: Hay. Say. | Yüzde (yemlenen) | Grup Başı (günlük kg) | Öğünde (kg) | Yüzde (oran) | Dağıtım (mikserde kalan)
        var hk = d[k].map(function (x) { return kmKucuk_(x).trim(); }), kGb = -1, kOg = -1, kOr = -1, kDg = -1;
        for (var j3 = hs + 1; j3 < Math.min(hk.length, hs + 8); j3++) {
          if (/^grup ba/.test(hk[j3])) kGb = j3;
          else if (/^öğünde$|^ogunde$/.test(hk[j3])) kOg = j3;
          else if (/^yüzde$|^yuzde$/.test(hk[j3]) && kOg >= 0) kOr = j3;
          else if (/^dağıtım$|^dagitim$/.test(hk[j3])) kDg = j3;
        }
        b.ahirlar = [];
        var top = 0, topOs = 0, bulundu = false;
        for (var m = k + 1; m < Math.min(d.length, k + 30); m++) {
          var et = hucre(m, c);
          if (/^toplam$/i.test(et)) { b.hayvan = seSayi_(hucre(m, hs)); b.yemlenen = seSayi_(hucre(m, hs + 1)); bulundu = true; break; }
          if (/^hammaddeler$/i.test(et)) break;
          if (d[m].some(function (x) { return /öğün sayısı|ogun sayisi/i.test(String(x)); })) break;
          top += seSayi_(hucre(m, hs)); topOs += seSayi_(hucre(m, hs + 1));
          if (et && (seSayi_(hucre(m, hs)) > 0 || (kGb >= 0 && seSayi_(hucre(m, kGb)) > 0)))
            b.ahirlar.push({ ad: kmMaske_(et), hayvan: seSayi_(hucre(m, hs)), yemlenen: seSayi_(hucre(m, hs + 1)),
              gunlukKg: kGb >= 0 ? seSayi_(hucre(m, kGb)) : 0, ogundeKg: kOg >= 0 ? seSayi_(hucre(m, kOg)) : 0,
              oran: kOr >= 0 ? seSayi_(hucre(m, kOr)) : 0, kalan: kDg >= 0 ? seSayi_(hucre(m, kDg)) : 0 });
        }
        if (!bulundu) { b.hayvan = top; b.yemlenen = topOs; }
        break;
      }
      if (!b.yemlenen) b.yemlenen = os;
      if (!b.hayvan) b.hayvan = b.yemlenen;
      if (b.kalemler.length) l.push(b);
    }
  }
  return l;
}

function rsOzetle_(f) {
  var dn = kaynakDonustur_(f);
  if (!dn) return { hata: 'tablo değil' };
  if (dn.hata) return { hata: dn.hata };
  var ss = SpreadsheetApp.openById(dn.id), fiyatlar = rsFiyatListesi_(ss), gruplar = [], uyarilar = [], gorulen = {}, sayfalar = [], vardiyalar = [], yerleske = null;
  ss.getSheets().forEach(function (sh) {
    var ad = sh.getName(), r = sh.getLastRow(), c = sh.getLastColumn();
    sayfalar.push(ad);
    if (!r || !c) return;
    var d = sh.getRange(1, 1, r, c).getDisplayValues();
    var ref = 0;
    d.forEach(function (s) { s.forEach(function (x) { if (/^#(REF|DIV\/0|VALUE|N\/A|NAME)/.test(String(x))) ref++; }); });
    if (ref) uyarilar.push('"' + ad + '" sayfasında ' + ref + ' formül hatası (#REF! vb.) var; bu sayfa hesaba alınmadı ya da hatalı hücreler atlandı.');
    if (/toplam tüketim|toplam tuketim/.test(kmKucuk_(ad))) {
      var yillar = {};
      d.forEach(function (s) { s.forEach(function (x) { var m = String(x).match(/^\d{2}\.\d{2}\.(20\d\d)$/); if (m) yillar[m[1]] = true; }); });
      var ys = Object.keys(yillar);
      if (ys.length) uyarilar.push('"' + ad + '" sayfasındaki tarihler ' + ys.join(', ') + ' yılına ait; sayfa güncel ay için doldurulmamış görünüyor.');
    }
    // Vardiya yükleme listeleri: maliyet ve toplamlara katılmaz (grup sayfalarının kopyası), ayrı gösterilir.
    var vn = kmKucuk_(ad).match(/(\d+)\s*\.?\s*vardiya/);
    if (/vardiya/.test(kmKucuk_(ad))) {
      var vb = rsVardiyaBloklari_(d);
      if (vb.length) vardiyalar.push({ sayfa: ad, no: vn ? +vn[1] : vardiyalar.length + 1, tarih: rsSayfaTarihi_(d), gruplar: vb });
      return;
    }
    // Ahır yerleşke sayfası: bölmeler birleştirilmiş hücrelerle çizilmiş; harita olarak aktarılır (maliyete katılmaz).
    if (/yerle[şs]ke/.test(kmKucuk_(ad))) {
      var bir = sh.getRange(1, 1, sh.getMaxRows(), sh.getMaxColumns()).getMergedRanges().map(function (m) {
        return { r: m.getRow() - 1, c: m.getColumn() - 1, rs: m.getNumRows(), cs: m.getNumColumns() };
      });
      var y = rsYerleske_(d, bir);
      if (y.kutular.length) {
        y.sayfa = ad;
        try { y.cizim = rsYerleskeCizim_(dn.id, ad); } catch (e) { y.cizim = { hata: String(e).slice(0, 150) }; }
        yerleske = y;
      }
      return;
    }
    if (RS_HARIC_SAYFA_.test(kmKucuk_(ad))) return;
    rsBloklar_(d).forEach(function (b) {
      var imza = kmKucuk_(b.ad) + '|' + b.kalemler.map(function (k) { return k.anahtar + ':' + k.miktar; }).join(',');
      if (gorulen[imza]) return;
      gorulen[imza] = true;
      b.sayfa = ad;
      gruplar.push(b);
    });
  });
  // Fiyat: dosyadaki fiyat listesi (varsa) esas; yoksa grup satırındaki birim fiyat. Tutarsızlıklar uyarı olarak bildirilir.
  var fiyatGrup = {};
  gruplar.forEach(function (g) {
    g.kalemler.forEach(function (k) {
      var liste = fiyatlar[k.anahtar];
      if (k.fiyat > 0) (fiyatGrup[k.anahtar] = fiyatGrup[k.anahtar] || []).push([g.ad, k.fiyat, k.ad]);
      if (liste > 0) {
        if (k.fiyat > 0 && Math.abs(k.fiyat - liste) / liste > 0.01)
          uyarilar.push(g.ad + ': ' + k.ad + ' birim fiyatı grup sayfasında ' + k.fiyat + ' TL, fiyat listesinde ' + liste + ' TL (fiyat listesi esas alındı).');
        k.fiyat = liste; k.fiyatKaynak = 'liste';
      } else k.fiyatKaynak = k.fiyat > 0 ? 'grup' : 'yok';
      k.gunlukTl = Math.round(k.gunlukKg * k.fiyat * 100) / 100;
      k.basTl = Math.round(k.miktar * k.fiyat * 100) / 100;
    });
    g.gunlukKg = g.kalemler.reduce(function (t, k) { return t + k.gunlukKg; }, 0);
    g.gunlukTl = Math.round(g.kalemler.reduce(function (t, k) { return t + k.gunlukTl; }, 0) * 100) / 100;
    g.basKg = Math.round(g.kalemler.reduce(function (t, k) { return t + k.miktar; }, 0) * 1000) / 1000;
    g.basTl = Math.round(g.kalemler.reduce(function (t, k) { return t + k.basTl; }, 0) * 100) / 100;
    if (g.sayfaBasTl > 0 && g.basTl > 0 && Math.abs(g.sayfaBasTl - g.basTl) / g.basTl > 0.02)
      uyarilar.push(g.ad + ': sayfadaki baş başı rasyon maliyeti ' + g.sayfaBasTl + ' TL, kalemlerden (miktar × birim fiyat) hesaplanan ' + g.basTl +
        ' TL. Sayfadaki toplam formülü bazı satırları kapsamıyor olabilir.');
    g.fiyatsiz = g.kalemler.filter(function (k) { return k.fiyatKaynak === 'yok'; }).map(function (k) { return k.ad; });
    if (g.fiyatsiz.length) uyarilar.push(g.ad + ': ' + g.fiyatsiz.join(', ') + ' için birim fiyat yok; maliyete katılmadı.');
  });
  Object.keys(fiyatGrup).forEach(function (a) {
    if (fiyatlar[a] > 0) return;
    var l = fiyatGrup[a], f = l.map(function (x) { return x[1]; }), mn = Math.min.apply(null, f), mx = Math.max.apply(null, f);
    if (mn > 0 && mx / mn > 1.05)
      uyarilar.push(l[0][2] + ' birim fiyatı gruplar arasında farklı: ' + l.map(function (x) { return x[0] + ' ' + x[1] + ' TL'; }).join(', ') + '. Satır kayması olabilir; kontrol edilmeli.');
  });
  vardiyalar.sort(function (a, b) { return a.no - b.no; });
  return { gruplar: gruplar, vardiyalar: vardiyalar, yerleske: yerleske, uyarilar: uyarilar, fiyatListesi: Object.keys(fiyatlar).length > 0, sayfaSayisi: sayfalar.length };
}

function rsDosyalar_() {
  var l = [], gorulen = {};
  function ekle(f) {
    if (gorulen[f.getId()]) return;
    gorulen[f.getId()] = true;
    if (!rsRasyonDosyasi_(f.getName(), f.getMimeType()) && !ytDosyasi_(f.getName(), f.getMimeType())) return;
    if (/\(kopya\)\s*$/i.test(f.getName())) return;
    l.push(f);
  }
  // Drive araması Türkçe ekli kelimelerde önek eşleştirmesi yapmıyor: "TÜKETİM" araması "YEM TÜKETİMİ" dosyalarını bulmuyor,
  // "TÜKETİMİ" buluyor. Bu yüzden ekli biçimler de ayrıca aranır.
  ['rasyon', 'tüketim', 'TÜKETİM', 'tuketim', 'TÜKETİMİ', 'tüketimi', 'TUKETIMI', 'YEM TÜKETİM'].forEach(function (a) {
    var it = DriveApp.searchFiles("title contains '" + a + "' and trashed = false");
    while (it.hasNext()) ekle(it.next());
    // Ortak Drive'lardaki dosyalar (ör. yem tüketimi dosyaları); adı uymayan ya da zaten bulunan dosya açılmaz.
    rsDriveAra_(a, function (ad, tur) { return rsRasyonDosyasi_(ad, tur) || ytDosyasi_(ad, tur); }, gorulen).forEach(ekle);
  });
  return l;
}

/** Ortak Drive'lar dahil ada göre arama (DriveApp.searchFiles ortak Drive'ları kapsamaz). Drive API v3 ya da v2.
 *  uygun(ad, tur): yalnızca adı ve türü uyan dosyalar açılır (kurumdaki tüm ortak Drive'larda çok sayıda sonuç olabilir).
 *  "Tüm Drive'lar" araması eksik dönebildiği için (incompleteSearch) üyesi olunan her ortak Drive ayrıca aranır. */
function rsDriveAra_(ifade, uygun, haric) {
  var l = [], gorulen = {}, t = rsDriveAra_.tani = rsDriveAra_.tani || { sorgu: {}, hata: '' };
  if (typeof Drive === 'undefined') { t.hata = 'Drive API hizmeti ekli değil'; return l; }
  // Not: Drive sorgusunda mimeType için yalnızca = kullanılabilir ("contains" sorguyu geçersiz kılar).
  var tur = " and (mimeType = 'application/vnd.google-apps.spreadsheet'" +
    " or mimeType = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'" +
    " or mimeType = 'application/vnd.ms-excel' or mimeType = 'application/vnd.ms-excel.sheet.macroEnabled.12')";
  function ara(kapsam) {
    var tok = null, n = 0, eksik = false, ham = 0;
    do {
      var r, fl, p = { corpora: kapsam.corpora, includeItemsFromAllDrives: true, supportsAllDrives: true, pageToken: tok };
      if (kapsam.driveId) p.driveId = kapsam.driveId;
      try {
        p.q = "name contains '" + ifade + "' and trashed = false" + tur; p.pageSize = 500; p.fields = 'nextPageToken,incompleteSearch,files(id,name,mimeType)';
        r = Drive.Files.list(p);
        if (!r.files) throw new Error('v2');
        fl = r.files.map(function (x) { return [x.id, x.name, x.mimeType]; });
      } catch (e) {
        delete p.pageSize; delete p.fields;
        p.q = "title contains '" + ifade + "' and trashed = false" + tur; p.maxResults = 500;
        r = Drive.Files.list(p);
        fl = (r.items || []).map(function (x) { return [x.id, x.title, x.mimeType]; });
      }
      if (r.incompleteSearch) eksik = true;
      ham += fl.length;
      fl.forEach(function (x) {
        if (gorulen[x[0]] || (haric && haric[x[0]])) return;
        gorulen[x[0]] = true;
        if (uygun && !uygun(x[1], x[2])) return;
        try { l.push(DriveApp.getFileById(x[0])); } catch (e2) {}
      });
      tok = r.nextPageToken;
    } while (tok && ++n < 20);
    return { eksik: eksik, ham: ham };
  }
  try {
    var a = ara({ corpora: 'allDrives' }), ortak = 0;
    // Her ortak Drive ayrıca (tüm Drive'lar araması eksik ya da kısıtlı dönebiliyor).
    rsOrtakDriveler_().forEach(function (id) { try { ara({ corpora: 'drive', driveId: id }); ortak++; } catch (e4) {} });
    t.sorgu[ifade] = { tum: a.ham, eksikArama: a.eksik, ortakDrive: ortak, uygun: l.length };
  } catch (e3) { t.hata = String(e3).slice(0, 300); }
  return l;
}

/** Üyesi olunan ortak Drive kimlikleri (çalışma boyunca bir kez). */
function rsOrtakDriveler_() {
  if (rsOrtakDriveler_.l) return rsOrtakDriveler_.l;
  var l = [], tok = null, n = 0;
  try {
    do {
      var r;
      try { r = Drive.Drives.list({ pageSize: 100, pageToken: tok }); (r.drives || r.items || []).forEach(function (d) { l.push(d.id); }); }
      catch (e) { r = Drive.Drives.list({ maxResults: 100, pageToken: tok }); (r.items || []).forEach(function (d) { l.push(d.id); }); }
      tok = r.nextPageToken;
    } while (tok && ++n < 20);
  } catch (e2) { (rsDriveAra_.tani = rsDriveAra_.tani || { sorgu: {}, hata: '' }).hata = 'Ortak Drive listesi: ' + String(e2).slice(0, 200); }
  rsOrtakDriveler_.l = l;
  return l;
}

var RS_BAS_ = 0;  // bu çalışmanın başlangıcı (6 dakikalık Apps Script sınırı için süre denetimi)
function rsListe_(yeniden) {
  RS_BAS_ = Date.now();
  var bas = RS_BAS_, onb = kmJsonOku_(RS_DOSYA_, {}), yeni = {}, eksik = 0, hatalar = [], atlanan = [];
  if (onb.surum !== RS_SURUM_ || yeniden) onb = { surum: RS_SURUM_, dosyalar: {} };
  var dosyalar = rsDosyalar_();
  dosyalar.forEach(function (f) {
    var id = f.getId(), imza = String(f.getLastUpdated().getTime()), k = onb.dosyalar[id];
    if (k && k.imza === imza) {
      // Grup küpe listesi × SAP: dosya değişmese de ay sonu SAP dökümü sonradan gelirse eşleştirme yenilenir.
      yeni[id] = k; return;
    }
    if (Date.now() - bas > 240000) { eksik++; return; }
    var dn = rsDonem_(f.getName()), cf = rsCiftlik_(f.getName()), kaynak = 'ad';
    if (!cf || !dn.yil) {
      var kl = rsKlasorAdlari_(f);
      for (var q = 0; q < kl.length && (!cf || !dn.yil || !dn.ay); q++) {
        if (!cf) { cf = rsCiftlik_(kl[q]); if (cf) kaynak = 'klasör'; }
        var dk = rsDonem_(kl[q]);
        if (!dn.yil && dk.yil) dn.yil = dk.yil;
        if (!dn.ay && dk.ay) dn.ay = dk.ay;
      }
    }
    // Yıl hiçbir yerde yazmıyorsa: dosyanın oluşturulduğu yıl (ay, oluşturma ayından en fazla bir ay ilerideyse).
    if (!dn.yil && dn.ay) {
      var od = f.getDateCreated(), oy = od.getFullYear(), oa = od.getMonth() + 1;
      dn.yil = dn.ay <= oa + 1 ? oy : oy - 1;
      dn.yilTahmin = true;
    }
    var oz, oneri = /cozum|oneri|taslak|deneme|ornek/.test(rsAscii_(f.getName())), tuk = ytDosyasi_(f.getName(), f.getMimeType());
    if (oneri) oz = { atlandi: true, neden: 'öneri / taslak dosyası (uygulanan aylık rasyon değil)' };
    else if (cf && dn.yil && dn.ay) { try { oz = tuk ? ytOzetle_(f) : rsOzetle_(f); } catch (e) { oz = { hata: String(e).slice(0, 200) }; } }
    else oz = { atlandi: true };
    oz.tur = tuk ? 'tuketim' : 'rasyon';

    oz.imza = imza; oz.id = id; oz.ad = f.getName(); oz.ciftlik = cf; oz.yil = dn.yil; oz.ay = dn.ay;
    if (dn.yilTahmin && !oz.atlandi) oz.uyarilar = (oz.uyarilar || []).concat(['Dosya adında yıl yok; yıl dosyanın oluşturulma tarihinden alındı (' + dn.yil + ').']);
    if (kaynak === 'klasör' && !oz.atlandi) oz.uyarilar = (oz.uyarilar || []).concat(['Çiftlik dosya adında yok; klasör adından alındı (' + cf + ').']);
    oz.olusturma = Utilities.formatDate(f.getDateCreated(), 'Europe/Istanbul', 'yyyy-MM-dd');
    oz.guncelleme = Utilities.formatDate(f.getLastUpdated(), 'Europe/Istanbul', 'yyyy-MM-dd');
    yeni[id] = oz;
  });
  kmJsonYaz_(RS_DOSYA_, { surum: RS_SURUM_, dosyalar: yeni });
  // Aynı çiftlik ve ay için birden çok dosya: o ay (ya da bir önceki ay) oluşturulan esas alınır, yoksa en son güncellenen.
  var grup = {};
  Object.keys(yeni).forEach(function (id) {
    var x = yeni[id];
    if (x.hata) { hatalar.push({ ad: x.ad, hata: x.hata }); return; }
    if (x.atlandi || !x.ciftlik || !x.yil || !x.ay) {
      atlanan.push({ ad: x.ad, neden: x.neden ? x.neden : !x.ciftlik ? 'çiftlik adı dosyada ya da klasöründe yok' : 'ay adı yok (aylık rasyon dosyası değil)' });
      return;
    }
    var ak = (x.tur || 'rasyon') + '|' + x.ciftlik + '|' + x.yil + '|' + x.ay;
    (grup[ak] = grup[ak] || []).push(x);
  });
  var aylar = Object.keys(grup).map(function (a) {
    var l = grup[a];
    function yakin(x) {
      var o = x.olusturma.split('-'), fark = (x.yil - +o[0]) * 12 + (x.ay - +o[1]);
      return fark === 0 || fark === 1 ? 0 : 1;
    }
    l.sort(function (p, q) { return yakin(p) - yakin(q) || String(q.guncelleme).localeCompare(String(p.guncelleme)); });
    var x = JSON.parse(JSON.stringify(l[0]));
    delete x.imza;
    if (l.length > 1) x.uyarilar = (x.uyarilar || []).concat(['Bu ay için ' + l.length + ' dosya var; "' + x.ad + '" esas alındı (diğerleri: ' +
      l.slice(1).map(function (y) { return '"' + y.ad + '"'; }).join(', ') + ').']);
    return x;
  }).sort(function (p, q) { return p.ciftlik.localeCompare(q.ciftlik) || (q.yil * 12 + q.ay) - (p.yil * 12 + p.ay); });
  var sonuc = { ok: true, surum: RS_SURUM_, aylar: aylar, hatalar: hatalar, atlanan: atlanan, eksik: eksik, dosyaSayisi: dosyalar.length,
    ortakDrive: rsDriveAra_.tani || null,
    zaman: Utilities.formatDate(new Date(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm') };
  // Satın alma şartnameleri (ürünün 1 kg'ındaki asgari içerik): değişmeyen belge yeniden okunmaz.
  try { srListe_(); } catch (e) {}
  rsSonucYaz_(sonuc);
  return sonuc;
}

// ---- Hızlı açılış: gece hazırlanan sonuç + ay bazında ayrıntı ----
var RS_SONUC_ = 'rasyon_sonuc.json';
var RS_HAFIF_ = 'rasyon_hafif.json';  // uygulamanın açılışta okuduğu küçük özet (tam sonuç her istekte okunmaz)

function rsSonucYaz_(h) {
  kmJsonYaz_(RS_SONUC_, h);
  try { kmJsonYaz_(RS_HAFIF_, rsHafif_(h)); } catch (e) {}
}

/** Ekran listesi için hafif özet: ay toplamları ve hammadde birim fiyatları (çiftlikler arası fiyat karşılaştırması için). */
function rsHafif_(x) {
  return {
    ok: true, zaman: x.zaman || '', hatalar: x.hatalar || [], metabolik: ssMetabolikOnb_(), performans: ssPerformansOnb_(), sartname: srOnb_(), atlanan: x.atlanan || [], eksik: x.eksik || 0, dosyaSayisi: x.dosyaSayisi || 0,
    aylar: (x.aylar || []).map(function (a) {
      if (a.tur === 'tuketim') {
        var t = { tur: 'tuketim', ad: a.ad, ciftlik: a.ciftlik, yil: a.yil, ay: a.ay, uyariSayisi: (a.uyarilar || []).length,
          saglik: !!(a.kupe && a.kupe.saglik && !a.kupe.saglik.hata) };
        // Sağlık ve Beslenme ekranı (günlük / haftalık / aylık / yıllık): yalnızca sayılar.
        if (t.saglik) {
          var sg = a.kupe.saglik;
          t.saglikGun = sg.gunluk || {};
          t.donemler = sg.donem || [];
          t.saglikOzet = { tarih: sg.tarih, kayitli: sg.kayitli, kayitsiz: sg.kayitsiz, gebelikSuresi: sg.gebelikSuresi };
          t.kupeGruplar = (a.kupe.gruplar || []).map(function (g) {
            var en = Object.keys(g.sinif || {}).sort(function (x, y) { return g.sinif[y] - g.sinif[x]; }).slice(0, 5), sinif = {};
            en.forEach(function (k) { sinif[k] = g.sinif[k]; });
            return { ad: g.ad, liste: g.liste, bulunan: g.bulunan, cikmis: g.cikmis, bulunamayan: g.bulunamayan, mukerrer: g.mukerrer, sinif: sinif };
          });
          t.sapTarih = a.kupe.sapTarih || '';
        }
        // Süt – yem karşılaştırması: laktasyondaki (yüksek / orta verim, sağmal, taze) grupların aylık hammadde kg'ı ve baş sayısı.
        // Maliyete esas tablo: sistem tüketimi varsa o, yoksa rasyona göre tüketim.
        var esas = (a.bloklar || []).filter(function (b) { return b.tur === 'sistem'; })[0] || (a.bloklar || []).filter(function (b) { return b.tur === 'rasyon'; })[0];
        if (esas) {
          var skg = {}, sbas = 0;
          esas.gruplar.forEach(function (g) {
            var ad = rsAscii_(g.ad);
            if (!/yuksek|orta|sagmal|verim|fresh|taze/.test(ad) || /close|kuru/.test(ad)) return;
            sbas += g.hayvan || 0;
            g.kalemler.forEach(function (k) { if (k.anahtar) skg[k.anahtar] = (skg[k.anahtar] || 0) + (k.aylikKg || 0); });
          });
          if (sbas > 0) { t.sagmalKg = skg; t.sagmalBas = sbas; t.gun = esas.hesapGun || esas.gun || 0; }
        }
        (a.bloklar || []).forEach(function (b) {
          var kg = 0, hy = 0;
          b.gruplar.forEach(function (g) { hy += g.hayvan || 0; g.kalemler.forEach(function (k) { kg += k.aylikKg || 0; }); });
          t[b.tur + 'Kg'] = (t[b.tur + 'Kg'] || 0) + kg;
          if (b.tur === 'rasyon' || !t.hayvan) t.hayvan = hy;
          t.gun = b.gun || t.gun;
        });
        return t;
      }
      var o = { tur: 'rasyon', ad: a.ad, ciftlik: a.ciftlik, yil: a.yil, ay: a.ay, fiyatListesi: a.fiyatListesi, hayvan: 0, gunlukKg: 0, gunlukTl: 0,
        grupSayisi: (a.gruplar || []).length, uyariSayisi: (a.uyarilar || []).length, fiyatlar: {} };
      (a.gruplar || []).forEach(function (g) {
        o.hayvan += g.hayvan || 0; o.gunlukKg += g.gunlukKg || 0; o.gunlukTl += g.gunlukTl || 0;
        (g.kalemler || []).forEach(function (k) { if (k.fiyat > 0 && !o.fiyatlar[k.anahtar]) o.fiyatlar[k.anahtar] = [k.ad, k.fiyat]; });
      });
      o.gunlukTl = Math.round(o.gunlukTl * 100) / 100;
      return o;
    })
  };
}

/** mod: hizli (hazır sonuç) · tara (yeni / değişen dosyalar) · yeniden (hepsi baştan).
 *  Dosya okuma hiçbir zaman isteğin içinde yapılmaz (telefonun bağlantısı uzun işlemde kopuyordu): arka plan işi başlatılır,
 *  hazır sonuç (varsa) hemen döner, "hazirlaniyor" işaretiyle uygulama kısa aralıklarla tekrar sorar. */
function rsOzetListe_(mod) {
  // Tetik denetimi 6 saatte bir (her istekte tetik listesi okumak açılışı yavaşlatıyordu).
  var ck = CacheService.getScriptCache();
  if (!ck.get('RS_TETIK')) { rsGunlukKur_(); ck.put('RS_TETIK', '1', 21600); }
  var o0 = kmJsonOku_(RS_HAFIF_, null), h = o0 ? null : kmJsonOku_(RS_SONUC_, null), p = PropertiesService.getScriptProperties();
  if (!o0 && h) { o0 = rsHafif_(h); try { kmJsonYaz_(RS_HAFIF_, o0); } catch (e) {} }
  // 20 dakikadan eski "çalışıyor" işareti takılı kalmış sayılır (iş yarıda kesildiyse).
  var calisiyor = !!p.getProperty('RS_ARKA') && Date.now() - Number(p.getProperty('RS_ARKA_ZAMAN') || 0) < 20 * 60 * 1000;
  if (mod === 'tara' || mod === 'yeniden' || !o0 || o0.eksik) {
    if (!calisiyor || mod === 'yeniden') rsArkaBaslat_(mod === 'yeniden');
    calisiyor = true;
  }
  var o = o0 || { ok: true, aylar: [], hatalar: [], atlanan: [], eksik: 0, dosyaSayisi: 0, zaman: '' };
  o.hazirlaniyor = calisiyor;
  return o;
}
function rsArkaBaslat_(yeniden) {
  var p = PropertiesService.getScriptProperties();
  p.setProperty('RS_ARKA', yeniden ? 'yeniden' : 'tara');
  p.setProperty('RS_ARKA_ZAMAN', String(Date.now()));
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'rsArka_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  ScriptApp.newTrigger('rsArka_').timeBased().after(1000).create();
}
/** Arka plan işi: okur, bitmediyse 1 dakika sonra kaldığı yerden sürer. */
function rsArka_() {
  // Rasyon okuması kendi kilidini kullanır (kullanıcı kilidi): uygulamanın Eşitle düğmesi ve dakikalık özet takibi betik kilidini
  // kullandığından uzun süren rasyon okuması onları bekletmez (uygulamanın yavaşlamasının nedeni buydu).
  var kilit = LockService.getUserLock();
  // Başka bir eşitleme kilidi tutuyorsa okuma bırakılmaz: 2 dakika sonra yeniden denenir (önceden zincir burada kopuyordu).
  if (!kilit.tryLock(30000)) {
    ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'rsArka_'; })
      .forEach(function (t) { ScriptApp.deleteTrigger(t); });
    PropertiesService.getScriptProperties().setProperty('RS_ARKA_ZAMAN', String(Date.now()));
    ScriptApp.newTrigger('rsArka_').timeBased().after(2 * 60 * 1000).create();
    return;
  }
  function temizle() {
    ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'rsArka_'; })
      .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  }
  try {
    temizle();
    var p = PropertiesService.getScriptProperties(), mod = p.getProperty('RS_ARKA');
    if (!mod) return;
    // Güvenlik ağı: çalışma 6 dakika sınırında kesilirse zincir kopmasın diye 8 dakika sonrası için yedek tetik kurulur.
    ScriptApp.newTrigger('rsArka_').timeBased().after(8 * 60 * 1000).create();
    var r = rsListe_(mod === 'yeniden');
    temizle();
    // Dosyalar okunduktan sonra küpe ve sağlık eşleştirmesi ayrı bir çalışmada (kendi 6 dakikalık süresiyle) yapılır.
    if (!r.eksik) rsKupeBaslat_(1);
    if (r.eksik) { p.setProperty('RS_ARKA', 'tara'); p.setProperty('RS_ARKA_ZAMAN', String(Date.now())); ScriptApp.newTrigger('rsArka_').timeBased().after(60 * 1000).create(); }
    else p.deleteProperty('RS_ARKA');
  } finally { kilit.releaseLock(); }
}

/** Seçilen çiftlik / ayın grup ve hammadde ayrıntısı (hazır sonuçtan). */
function rsAyDetay_(ciftlik, yil, ay, tur) {
  var h = kmJsonOku_(RS_SONUC_, null) || rsListe_(false);
  tur = tur || 'rasyon';
  var a = (h.aylar || []).filter(function (x) { return x.ciftlik === ciftlik && +x.yil === +yil && +x.ay === +ay && (x.tur || 'rasyon') === tur; })[0];
  return a ? { ok: true, ay: a } : { ok: false, hata: 'Bu ay için rasyon bulunamadı; listeyi yenileyin.' };
}

/** Her sabah 05:00 rasyon, 05:15 sürü envanteri özetleri hazırlanır (ekran açılışta dosya okumaz). */
function rsGunlukKur_() {
  var t = ScriptApp.getProjectTriggers().map(function (x) { return x.getHandlerFunction(); });
  // Rasyon ve yem tüketimi dosyaları günde üç kez okunur (05:00, 12:00, 17:00); yalnızca değişen dosyalar yeniden okunur.
  var rsSay = t.filter(function (h) { return h === 'rsGunluk_'; }).length;
  if (rsSay !== 3) {
    ScriptApp.getProjectTriggers().forEach(function (x) { if (x.getHandlerFunction() === 'rsGunluk_') ScriptApp.deleteTrigger(x); });
    [5, 12, 17].forEach(function (h) { ScriptApp.newTrigger('rsGunluk_').timeBased().everyDays(1).atHour(h).nearMinute(0).create(); });
  }
  if (t.indexOf('seGunluk_') < 0) ScriptApp.newTrigger('seGunluk_').timeBased().everyDays(1).atHour(5).nearMinute(15).create();
}
function rsGunluk_() { var r = rsListe_(false); if (r.eksik) rsArkaBaslat_(false); }
function seGunluk_() { seListe_(false); }


// ---- Vardiya yükleme listeleri (YEM RASYONLAR 1. / 2. VARDİYA) ----
/** Sayfanın ilk satırlarındaki tarih (gg.aa.yyyy). */
function rsSayfaTarihi_(d) {
  for (var r = 0; r < Math.min(3, d.length); r++)
    for (var c = 0; c < d[r].length; c++) { var m = String(d[r][c]).match(/(\d{2})\.(\d{2})\.(\d{4})/); if (m) return m[0]; }
  return '';
}

/** Vardiya bloğu: grup adı, öğün sayısı; hammadde satırları (baş/gün miktar, öğün oranı, vardiyadaki kg, kümülatif yükleme);
 *  ahır satırları (hayvan sayısı, öğünde verilen kg, yüzde, mikserde kalan). */
function rsVardiyaBloklari_(d) {
  var l = [];
  function hucre(r, c) { return r >= 0 && r < d.length && c >= 0 ? String(d[r][c] == null ? '' : d[r][c]).trim() : ''; }
  for (var r = 0; r < d.length; r++) {
    for (var c = 0; c < d[r].length; c++) {
      if (!/^hammaddeler$/i.test(hucre(r, c))) continue;
      var h = d[r].map(function (x) { return kmKucuk_(x).trim(); });
      function kol(desen) { for (var j = c + 1; j < Math.min(h.length, c + 12); j++) if (desen.test(h[j])) return j; return -1; }
      var kMik = kol(/^miktar/), kOgun = kol(/^öğün$|^ogun$/), kKg = kol(/^hammadde$/), kYuk = kol(/^yükleme$|^yukleme$/);
      if (kKg < 0) continue;
      var baslik = '', ogun = 0;
      for (var j0 = c; j0 < (d[r - 1] || []).length && j0 < c + 10; j0++) {
        var x0 = hucre(r - 1, j0);
        if (/öğün sayısı|ogun sayisi/i.test(x0)) { for (var j1 = j0 + 1; j1 < j0 + 4; j1++) if (seSayi_(hucre(r - 1, j1)) > 0) { ogun = seSayi_(hucre(r - 1, j1)); break; } break; }
        if (!baslik && x0 && !/^[\d.,\s]+$/.test(x0)) baslik = x0;
      }
      var b = { ad: kmMaske_(baslik || 'Grup'), ogun: ogun, kalemler: [], ahirlar: [], toplamKg: 0 }, i = r + 1;
      for (; i < d.length && i < r + 40; i++) {
        var ad = hucre(i, c);
        if (/^toplam$/i.test(ad)) { b.toplamKg = seSayi_(hucre(i, kKg)); break; }
        if (!ad) continue;
        var kg = seSayi_(hucre(i, kKg));
        if (kg <= 0) continue;
        b.kalemler.push({ ad: kmMaske_(ad), anahtar: rsAnahtar_(ad), miktar: kMik >= 0 ? seSayi_(hucre(i, kMik)) : 0,
          ogunOrani: kOgun >= 0 ? seSayi_(hucre(i, kOgun)) : 0, kg: kg, yukleme: kYuk >= 0 ? seSayi_(hucre(i, kYuk)) : 0 });
      }
      if (!b.toplamKg) b.toplamKg = b.kalemler.reduce(function (t, k) { return t + k.kg; }, 0);
      // Ahır dağıtımı: "Öğünde" başlıklı satır
      for (var k = i + 1; k < Math.min(d.length, i + 4); k++) {
        var hh = d[k].map(function (x) { return kmKucuk_(x).trim(); }), kOg = -1, kHs = -1, kYz = -1, kDg = -1;
        for (var j2 = c; j2 < Math.min(hh.length, c + 12); j2++) {
          if (/^öğünde$|^ogunde$/.test(hh[j2])) kOg = j2;
          else if (/^hay\.? ?sa/.test(hh[j2])) kHs = j2;
          else if (/^yüzde$|^yuzde$/.test(hh[j2]) && kYz < 0) kYz = j2;
          else if (/^dağıtım$|^dagitim$/.test(hh[j2])) kDg = j2;
        }
        if (kOg < 0) continue;
        for (var m = k + 1; m < Math.min(d.length, k + 20); m++) {
          var ah = hucre(m, c);
          if (!ah || /^hammaddeler$|^toplam$/i.test(ah) || d[m].some(function (x) { return /öğün sayısı/i.test(String(x)); })) break;
          var og = seSayi_(hucre(m, kOg));
          if (og <= 0 && (kHs < 0 || seSayi_(hucre(m, kHs)) <= 0)) continue;
          b.ahirlar.push({ ad: kmMaske_(ah), hayvan: kHs >= 0 ? seSayi_(hucre(m, kHs)) : 0, kg: og,
            yuzde: kYz >= 0 ? seSayi_(hucre(m, kYz)) : 0, kalan: kDg >= 0 ? seSayi_(hucre(m, kDg)) : 0 });
        }
        break;
      }
      if (b.kalemler.length) l.push(b);
    }
  }
  return l;
}

/**
 * Ahır yerleşke sayfası → harita. d: görünen değerler, bir: birleştirilmiş aralıklar ({r, c, rs, cs}, 0 tabanlı).
 * Bölmeler: birleştirilmiş hücreler (adı sol üst hücrede). Tek hücredeki metinler not (ör. YÜKSEK / ORTA).
 * "Silaj çukuru" satırları ayrı listelenir: yanındaki ilk sayı miktar, sonraki metin içerik türü.
 */
function rsYerleske_(d, bir) {
  function hucre(r, c) { return r >= 0 && r < d.length && c >= 0 ? String((d[r] || [])[c] || '').trim() : ''; }
  var kapli = {}, kutular = [], silaj = [], notlar = [], satir = 0, sutun = 0;
  function silajMi(t) { return /silaj|çukur|cukur/.test(kmKucuk_(t)); }
  function silajEkle(ad, r, c) {
    var ton = 0, tur = '';
    for (var j = c; j < c + 6; j++) {
      var x = hucre(r, j);
      if (!x) continue;
      if (!ton && /^[\d.,]+$/.test(x)) ton = seSayi_(x);
      else if (ton && !tur && !/^[\d.,]+$/.test(x)) { tur = x; break; }
    }
    silaj.push({ ad: ad, miktar: ton, tur: tur });
  }
  bir.slice().sort(function (a, b) { return a.r - b.r || a.c - b.c; }).forEach(function (m) {
    for (var i = m.r; i < m.r + m.rs; i++) for (var j = m.c; j < m.c + m.cs; j++) kapli[i + ':' + j] = true;
    var ad = '';
    for (var i2 = m.r; i2 < m.r + m.rs && !ad; i2++) for (var j2 = m.c; j2 < m.c + m.cs && !ad; j2++) ad = hucre(i2, j2);
    if (ad && silajMi(ad)) { silajEkle(ad, m.r, m.c + m.cs); return; }
    kutular.push({ ad: ad, r: m.r, c: m.c, rs: m.rs, cs: m.cs });
    satir = Math.max(satir, m.r + m.rs); sutun = Math.max(sutun, m.c + m.cs);
  });
  for (var r = 0; r < d.length; r++) for (var c = 0; c < (d[r] || []).length; c++) {
    var x = hucre(r, c);
    if (!x || kapli[r + ':' + c]) continue;
    if (silajMi(x)) { silajEkle(x, r, c + 1); continue; }
    if (/^[\d.,\s]+$/.test(x)) continue;
    // Silaj satırının yanındaki tür metni (MISIR / POSA / OT) not sayılmaz.
    if (silaj.some(function (s) { return s.tur === x; }) && /silaj|çukur|cukur/.test(kmKucuk_(d[r].join(' ')))) continue;
    notlar.push({ ad: x, r: r, c: c });
    satir = Math.max(satir, r + 1); sutun = Math.max(sutun, c + 1);
  }
  return { kutular: kutular, notlar: notlar, silaj: silaj, satir: satir, sutun: sutun };
}

// ---- Yem tüketimi dosyaları ("ŞEKER SÜT EYLÜL AYI YEM TÜKETİMİ", "PAN-GEV EKİM AYI YEM TÜKETİMİ" …) ----
// Maliyet hesabının miktar kaynağı. "RASYON TÜKETİM" sayfasında iki tablo vardır: "Çiftlik Tüketim (rasyona göre)" ve
// "SİSTEM Tüketim (rasyona ilaveten fireler ve sayım farkları dahil)". Her grup: GRUP | HAYVAN SAYISI | 1 günlük | N günlük;
// altında hammadde, baş başı kg, günlük kg, aylık kg ve TOPLAM satırı.
// KVKK: tüketim tabloları yalnızca adında "tüketim" geçen sayfalardan okunur. "GRUPLAR VE KÜPELER" sayfası yalnızca SAP envanteriyle
// küpe eşleştirmesi (ytKupeEsle_) için bellekte okunur; küpe numaraları hiçbir yere yazılmaz. Sayfa4, Sayfa8 vb. okunmaz.

function ytDosyasi_(ad, tur) {
  return /yem\s*t[üu]ket[iı]m/.test(kmKucuk_(ad)) && /google-apps\.spreadsheet|spreadsheetml|ms-excel/.test(String(tur || 'google-apps.spreadsheet'));
}

function ytOzetle_(f) {
  var dn = kaynakDonustur_(f);
  if (!dn) return { hata: 'tablo değil' };
  if (dn.hata) return { hata: dn.hata };
  var ss = SpreadsheetApp.openById(dn.id), bloklar = [], uyarilar = [], okunan = [];
  ss.getSheets().forEach(function (sh) {
    var ad = kmKucuk_(sh.getName());
    if (!/t[üu]ketim/.test(ad) || /k[üu]pe/.test(ad)) return;
    var r = sh.getLastRow(), c = sh.getLastColumn();
    if (!r || !c) return;
    okunan.push(sh.getName());
    ytBloklar_(sh.getRange(1, 1, r, c).getDisplayValues(), uyarilar).forEach(function (b) { b.sayfa = sh.getName(); bloklar.push(b); });
  });
  if (!bloklar.length) uyarilar.push('Dosyada "RASYON TÜKETİM" tablosu bulunamadı.');
  return { bloklar: bloklar, uyarilar: uyarilar.filter(function (x, i, l) { return l.indexOf(x) === i; }).slice(0, 60), sayfalar: okunan };
}

function ytBloklar_(d, uyarilar) {
  function hucre(r, c) { return r >= 0 && r < d.length && c >= 0 ? String((d[r] || [])[c] || '').trim() : ''; }
  function harf(c) { var s = ''; c++; while (c > 0) { var m = (c - 1) % 26; s = String.fromCharCode(65 + m) + s; c = Math.floor((c - 1) / 26); } return s; }
  var l = [];
  for (var r = 0; r < d.length; r++) {
    var kol = [];
    for (var c = 0; c < (d[r] || []).length; c++) if (kmKucuk_(hucre(r, c)) === 'grup') kol.push(c);
    if (!kol.length) continue;
    var tur = 'rasyon';
    for (var u = r - 1; u >= Math.max(0, r - 4); u--) {
      var t = kmKucuk_((d[u] || []).join(' '));
      if (/sistem/.test(t)) { tur = 'sistem'; break; }
      if (/rasyona g/.test(t)) break;
    }
    var etiket = tur === 'sistem' ? 'Sistem tüketimi' : 'Rasyona göre tüketim';
    var b = { tur: tur, gun: 0, gruplar: [] };
    kol.forEach(function (c) {
      var ad = hucre(r + 1, c), hayvan = seSayi_(hucre(r + 1, c + 1)), gm = kmKucuk_(hucre(r + 1, c + 3)).match(/(\d+)\s*g[üu]n/);
      if (gm && !b.gun) b.gun = +gm[1];
      var g = { ad: kmMaske_(ad || ('Adsız grup (' + harf(c) + ' sütunu)')), hayvan: hayvan, kalemler: [], toplamKg: 0 };
      for (var i = r + 2; i < Math.min(d.length, r + 70); i++) {
        var h = hucre(i, c), hk = kmKucuk_(h);
        if (hk === 'toplam') { g.toplamKg = seSayi_(hucre(i, c + 3)); break; }
        if (hk === 'grup') break;
        if (!h) continue;
        var bas = seSayi_(hucre(i, c + 1)), gunluk = seSayi_(hucre(i, c + 2)), aylik = seSayi_(hucre(i, c + 3));
        if (!(aylik > 0) && !(gunluk > 0)) continue;
        g.kalemler.push({ ad: kmMaske_(h), anahtar: rsAnahtar_(h), basKg: bas, gunlukKg: gunluk, aylikKg: aylik });
        if (hayvan > 0 && bas > 0 && gunluk > 0 && Math.abs(bas * hayvan - gunluk) / gunluk > 0.02)
          uyarilar.push(etiket + ' · ' + g.ad + ' · ' + h + ': baş başı ' + bas + ' kg × ' + hayvan + ' baş = ' + Math.round(bas * hayvan * 100) / 100 +
            ' kg olmalı; dosyada günlük ' + gunluk + ' kg yazıyor (formül ya da giriş hatası olabilir).');
      }
      if (!g.kalemler.length && !hayvan) return;
      if (!ad && g.kalemler.length) uyarilar.push(etiket + ': ' + harf(c) + ' sütunundaki grubun adı yazılmamış (' + hayvan + ' baş).');
      b.gruplar.push(g);
    });
    // Aylık sütunun kaç günle hesaplandığı: satırlardaki aylık / günlük oranının en sık değeri.
    var sayac = {}, satirlar = [];
    b.gruplar.forEach(function (g) { g.kalemler.forEach(function (k) {
      if (k.gunlukKg > 0 && k.aylikKg > 0) { var o = Math.round(k.aylikKg / k.gunlukKg); sayac[o] = (sayac[o] || 0) + 1; satirlar.push([g, k, o]); }
    }); });
    var hesapGun = 0;
    Object.keys(sayac).forEach(function (o) { if (!hesapGun || sayac[o] > sayac[hesapGun]) hesapGun = +o; });
    b.hesapGun = hesapGun;
    if (hesapGun && b.gun && hesapGun !== b.gun)
      uyarilar.push(etiket + ': başlıkta ' + b.gun + ' günlük yazıyor, aylık miktarlar günlük × ' + hesapGun + ' gün ile hesaplanmış. ' +
        'Maliyette dosyadaki aylık miktar esas alındı.');
    satirlar.forEach(function (x) {
      if (hesapGun && Math.abs(x[1].gunlukKg * hesapGun - x[1].aylikKg) / x[1].aylikKg > 0.02)
        uyarilar.push(etiket + ' · ' + x[0].ad + ' · ' + x[1].ad + ': günlük ' + x[1].gunlukKg + ' kg, aylık ' + x[1].aylikKg +
          ' kg (diğer satırlar gibi ' + hesapGun + ' gün olsaydı ' + Math.round(x[1].gunlukKg * hesapGun) + ' kg).');
    });
    if (b.gruplar.length) l.push(b);
  }
  return l;
}

// ---- Grup küpe listeleri × SAP envanteri ----
// Yem tüketimi dosyasındaki "GRUPLAR VE KÜPELER" sayfası (her sütunda bir grubun küpe listesi) ay sonu SAP envanter dökümüyle
// eşleştirilir; her grubun SAP cins × cinsiyet × menşei × ırk dağılımı, SAP'te bulunmayan / çıkışı yapılmış hayvanlar ve hiçbir
// grupta olmayan SAP hayvanları SAYI olarak çıkar.
// KVKK ve kurum kuralı: küpe numaraları yalnızca bu işlev çalışırken bellekte eşleştirme anahtarıdır; önbelleğe, uygulamaya,
// Drive'a yazılmaz, ekranda gösterilmez. Yalnızca adında "küpe" geçen sayfa okunur (Sayfa4, Sayfa8 vb. okunmaz).
var YT_KUPE_SURUM_ = 10;  // 10: konumsuz teşhis / teşhissiz konum ±7 gün içinden tamamlanır; 9:  // 9: bölme × hastalık (sağlık haritası filtresi)  //  // 8: geçmiş envanter raporu (ay sonu mevcudu giriş / çıkış tarihinden)  // 7: günlük sağlık olayları (yeni vaka, doğum, tohumlama, gebelik, ölüm)  // 3: başlık yan sütunda da aranır, kısa listeler ve not konumları alınmaz, SAP tekil küpe sayısı

/** Küpe numarasının ortak biçimi. Aynı küpe dosyalarda farklı yazılır: grup listesi "TR420005901904", veteriner dosyaları
 *  "TR425901904" (il kodu 42 + sıra no, baştaki sıfırlar yok). TR küpelerinde il kodundan sonraki sıfırlar atılır. */
function ytKupeNorm_(x) {
  var s = String(x == null ? '' : x).toLocaleUpperCase('tr-TR').replace(/[\s.\-_\/]/g, '');
  var m = s.match(/^([A-Z]{2})(\d{6,15})$/);
  if (!m) return '';
  if (m[1] === 'TR') return 'TR' + m[2].slice(0, 2) + (m[2].slice(2).replace(/^0+/, '') || '0');
  return m[1] + (m[2].replace(/^0+/, '') || '0');
}

var ytSeOnb_ = null;
/** Ay sonuna (±10 gün) en yakın SAP envanter dökümü (sürü envanteri önbelleğinden; E-Tablo kopyası tercih edilir). */
function ytSapDokumu_(ciftlik, yil, ay) {
  if (!ytSeOnb_) ytSeOnb_ = (kmJsonOku_(SE_DOSYA_, {}) || {}).dosyalar || {};
  var son = new Date(yil, ay, 0), en = null, enFark = 1e9, gec = null;
  Object.keys(ytSeOnb_).forEach(function (id) {
    var x = ytSeOnb_[id];
    if (!x || x.hata || x.ciftlik !== ciftlik || !x.tarih) return;
    var p = String(x.tarih).split('-'), t = new Date(+p[0], +p[1] - 1, +p[2]), fark = Math.abs(t - son) / 864e5;
    // Geçmiş envanter raporu (bütün giriş / çıkış tarihleriyle): rapor tarihinden önceki her ay sonu için kullanılır.
    if (x.gecmis) { if (t >= son && (!gec || t < gec.t)) gec = { x: x, t: t }; return; }
    if (fark > 10) return;
    if (fark < enFark || (fark === enFark && x.tur === MimeType.GOOGLE_SHEETS)) { en = x; enFark = fark; }
  });
  if (en) return { id: en.id, tarih: en.tarih, ad: en.ad, imza: String(en.imza || '') };
  if (gec) return { id: gec.x.id, tarih: seGun_(son), ad: gec.x.ad, imza: String(gec.x.imza || ''), gecmis: true };
  return null;
}

function ytKupeGuncel_(k) {
  var s = ytSapDokumu_(k.ciftlik, k.yil, k.ay);
  return !!k.kupe && k.kupe.s === YT_KUPE_SURUM_ && (k.kupe.sapImza || '') === (s ? s.imza : '') + '|' + ssImza_();
}

function rsKupeBaslat_(dk) {
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'rsKupeArka_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  ScriptApp.newTrigger('rsKupeArka_').timeBased().after(dk * 60 * 1000).create();
}
function rsKupeArka_() {
  var kilit = LockService.getUserLock();
  if (!kilit.tryLock(30000)) { rsKupeBaslat_(2); return; }
  try {
    rsKupeBaslat_(8);  // güvenlik ağı: süre sınırında kesilirse zincir kopmaz
    RS_BAS_ = Date.now();
    try { ssMetabolik_(); } catch (e) {}  // metabolik profil raporları (yalnızca yeni / değişen PDF'ler okunur)
    var kalan = rsKupeTur_();
    if (!kalan && !ssPerformansGuncel_()) ssPerformansBaslat_(1);  // sürü performansı ayrı çalışmada (6 dakikalık sınır)
    ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'rsKupeArka_'; })
      .forEach(function (t) { ScriptApp.deleteTrigger(t); });
    if (kalan > 0) rsKupeBaslat_(1);
  } finally { kilit.releaseLock(); }
}

/** Küpe ve sağlık eşleştirmesi güncel olmayan yem tüketimi dosyaları; süre yettiğince işlenir, her dosyadan sonra kaydedilir.
 *  Dönüş: kalan dosya sayısı. */
function rsKupeTur_() {
  if (!RS_BAS_) RS_BAS_ = Date.now();  // aynı çalışmanın başlangıcı: 6 dakikalık sınır toplam süreye uygulanır
  var onb = kmJsonOku_(RS_DOSYA_, {}), d = onb.dosyalar || {}, kalan = 0;
  var bekleyen = Object.keys(d).filter(function (id) {
    var k = d[id];
    return k.tur === 'tuketim' && !k.atlandi && !k.hata && k.ciftlik && k.yil && k.ay && !ytKupeGuncel_(k);
  });
  // En yeni aylar önce; veteriner indeksi bir kez kurulduğu için aynı çalışmada süre yettiğince çok ay işlenir.
  bekleyen.sort(function (a, b) { return (d[b].yil * 12 + d[b].ay) - (d[a].yil * 12 + d[a].ay); });
  var islenen = 0;
  bekleyen.forEach(function (id) {
    if (Date.now() - RS_BAS_ > 250000) { kalan++; return; }
    islenen++;
    var f;
    try { f = DriveApp.getFileById(id); } catch (e) { return; }
    var ku = ytKupeGuvenli_(f, d[id].ciftlik, d[id].yil, d[id].ay, d[id].bloklar);
    if (!ku) { kalan++; return; }
    d[id].kupe = ku;
    kmJsonYaz_(RS_DOSYA_, onb);
    var h = kmJsonOku_(RS_SONUC_, null);
    if (h && h.aylar) {
      h.aylar.forEach(function (a) { if (a.id === id) a.kupe = ku; });
      rsSonucYaz_(h);
    }
  });
  // İlerleme kaydı (tanı için): kaç ay işlendi, kaç ay kaldı, süre.
  var hs = kmJsonOku_(RS_SONUC_, null);
  if (hs) {
    hs.kupeTur = { zaman: Utilities.formatDate(new Date(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm'), bekleyen: bekleyen.length, islenen: islenen,
      kalan: kalan, sure: Date.now() - RS_BAS_, indeksSure: ssIndeks_.o ? ssIndeks_.o.sure : null };
    rsSonucYaz_(hs);
  }
  return kalan;
}

function ytKupeGuvenli_(f, ciftlik, yil, ay, bloklar) {
  var s = ytSapDokumu_(ciftlik, yil, ay), o, t0 = Date.now();
  try { o = ytKupeEsle_(f, ciftlik, yil, ay, s, bloklar); } catch (e) { o = { hata: String(e).slice(0, 200) }; }
  // Veteriner indeksi süre sınırında yarım kaldıysa sonuç saklanmaz (sonraki çalışmada yeniden denenir).
  if (o && o.saglik && o.saglik.sureDoldu) return null;
  o.sure = Date.now() - t0;
  o.s = YT_KUPE_SURUM_; o.sapImza = (s ? s.imza : '') + '|' + ssImza_();
  return o;
}

/** Küpe listesinin başlığı: listenin hemen üstündeki satırlardan, önce aynı sütunda, sonra yan sütunlarda (başlık bir yana
 *  kaymış ya da birleştirilmiş olabilir: "SAĞMAL" D sütununda, küpeler C sütununda) ilk metin. Not cümleleri başlık sayılmaz. */
function ytGrupBasligi_(d, i, j) {
  function uygun(v) {
    v = String(v || '').trim();
    // Hatalı yazılmış küpeler ("EEE00018773736") ve hammadde / not satırları başlık değildir.
    return v && !ytKupeNorm_(v) && !/\d{5,}/.test(v) && /[a-zçğıöşü]/i.test(v) && v.length <= 30 &&
      !/katk[ıi]|koruyucu|premiks|premix|hammadde|t[ıi]rnak|t[ıi]rmak|(^|\s)yem(\s|$)|^not\b|a[çc][ıi]klama/i.test(kmKucuk_(v)) ? v : '';
  }
  for (var r = i - 1; r >= Math.max(0, i - 6); r--) {
    var row = d[r] || [], v = uygun(row[j]) || uygun(row[j + 1]) || uygun(row[j - 1]);
    if (v) return kmMaske_(v);
  }
  var h = '', c = j + 1;
  while (c > 0) { var m = (c - 1) % 26; h = String.fromCharCode(65 + m) + h; c = Math.floor((c - 1) / 26); }
  return 'Başlıksız liste (' + h + ' sütunu)';
}

/** SAP dökümündeki hayvanın kendi küpe sütunu (ana / baba / eski küpe sütunları hariç). */
function ytSapKupeSutunu_(d, s) {
  var h = d[s.bas].map(function (x) { return kmKucuk_(x).trim(); }), j0 = -1;
  function yasak(x) { return /ana|anne|baba|dam|sire|eski/.test(x); }
  h.forEach(function (x, j) { if (j0 < 0 && /k[üu]pe|kulak/.test(x) && !yasak(x)) j0 = j; });
  if (j0 >= 0) return j0;
  for (var j = 0; j < h.length; j++) {
    if (yasak(h[j])) continue;
    var n = 0, k = 0;
    for (var r = s.bas + 1; r < Math.min(d.length, s.bas + 80); r++) { var v = String(d[r][j] || '').trim(); if (!v) continue; n++; if (ytKupeNorm_(v)) k++; }
    if (n >= 5 && k / n > 0.8) return j;
  }
  return -1;
}

function ytKupeEsle_(f, ciftlik, yil, ay, sap, bloklar) {
  var dn = kaynakDonustur_(f);
  if (!dn || dn.hata) return { hata: dn ? dn.hata : 'tablo değil' };
  var gruplar = [], adIle = {};
  SpreadsheetApp.openById(dn.id).getSheets().forEach(function (sh) {
    if (!/k[üu]pe/.test(kmKucuk_(sh.getName()))) return;
    var r = sh.getLastRow(), c = sh.getLastColumn();
    if (!r || !c) return;
    var d = sh.getRange(1, 1, r, c).getDisplayValues();
    for (var j = 0; j < c; j++) {
      var g = null;
      for (var i = 0; i < r; i++) {
        var v = String(d[i][j] || '').trim(), k = ytKupeNorm_(v);
        if (k) {
          if (!g) {
            var ad = ytGrupBasligi_(d, i, j);
            g = adIle[ad] || (adIle[ad] = { ad: ad, kupeler: [] });
            if (gruplar.indexOf(g) < 0) gruplar.push(g);
          }
          g.kupeler.push(k);
        } else if (v && /[a-zçğıöşü]/i.test(v)) g = null;  // aynı sütunda yeni başlık: sonraki liste ayrı grup
      }
    }
  });
  // 3 küpeden kısa listeler grup değildir (not hücresi, tek tük yazılmış küpe).
  gruplar = gruplar.filter(function (g) { return g.kupeler.length >= 3; });
  // Başlığı okunamayan liste: aynı dosyanın rasyon tüketim tablosunda hayvan sayısı listeyle tutan (±%3) grubun adı verilir
  // (ör. 477 küpelik liste = 477 başlık SAĞMAL grubu). Tutan grup yoksa "Başlıksız liste" kalır.
  var tablo = [];
  (bloklar || []).forEach(function (b) { if (b.tur === 'rasyon') b.gruplar.forEach(function (g) { if (g.hayvan > 0) tablo.push(g); }); });
  gruplar.forEach(function (g) {
    if (!/^Başlıksız liste/.test(g.ad)) return;
    var n = g.kupeler.length, en = null;
    tablo.forEach(function (t) {
      if (gruplar.some(function (x) { return x.ad === t.ad; })) return;
      if (Math.abs(t.hayvan - n) <= Math.max(2, n * 0.03) && (!en || Math.abs(t.hayvan - n) < Math.abs(en.hayvan - n))) en = t;
    });
    if (en) { g.ad = en.ad; g.adKaynak = 'tablo'; return; }
    // Grup listesinde sağmal tek liste, tüketim tablosunda yüksek / orta verim ve close-up ayrı olabilir: toplamı tutuyorsa SAĞMAL.
    var sg = tablo.filter(function (t) { return /yuksek|orta|sagmal|verim|close|fresh|kuru/.test(rsAscii_(t.ad)); })
      .reduce(function (a, t) { return a + t.hayvan; }, 0);
    if (sg > 0 && Math.abs(sg - n) <= Math.max(2, n * 0.03) && !gruplar.some(function (x) { return x.ad === 'SAĞMAL'; })) { g.ad = 'SAĞMAL'; g.adKaynak = 'tablo toplamı'; }
  });
  if (!gruplar.length) return { yok: 'Dosyada grup küpe listesi bulunamadı.' };
  // Veteriner kayıtları: dönem–grup uyumu, hastalık / doğum / tohumlama / gebelik dağılımı (SuruSaglik.gs). Grup adları kesinleştikten
  // sonra (SAP sınıfına göre adlandırma dahil) hesaplanır.
  function saglik() { try { return ssAnaliz_(gruplar, yil, ay); } catch (e) { return { hata: String(e).slice(0, 200) }; } }
  var o = { gruplar: [] };
  function liste() { return gruplar.map(function (g) { return { ad: g.ad, liste: g.kupeler.length }; }); }
  if (!sap) { o.sapYok = true; o.gruplar = liste(); o.saglik = saglik(); return o; }
  var stb = seTablo_(DriveApp.getFileById(sap.id));
  if (stb.hata) return { hata: 'SAP dökümü açılamadı: ' + stb.hata, sapYok: true, gruplar: liste(), saglik: saglik() };
  var sd = stb.d, s = seSutunlar_(sd);
  if (!s || s.cins < 0) return { hata: 'SAP dökümünde başlık bulunamadı', sapYok: true, gruplar: liste(), saglik: saglik() };
  var kj = ytSapKupeSutunu_(sd, s);
  if (kj < 0) return { hata: 'SAP dökümünde küpe sütunu bulunamadı', sapYok: true, gruplar: liste(), saglik: saglik() };
  var p = sap.tarih.split('-'), tarih = new Date(+p[0], +p[1] - 1, +p[2]);
  var aktif = {}, cikan = {}, rakam = {}, sapToplam = 0;
  function v(satir, j) { return j >= 0 ? String(satir[j] || '').trim().toLocaleUpperCase('tr-TR') : ''; }
  for (var i = s.bas + 1; i < sd.length; i++) {
    var satir = sd[i], cins = v(satir, s.cins), k = ytKupeNorm_(satir[kj]);
    if (!k || !cins || !/[A-ZÇĞİÖŞÜ]/.test(cins)) continue;
    var cik = seTarih_(satir[s.cikis] || '');
    if (cik && cik <= tarih) { cikan[k] = true; rakam[k.slice(2)] = k; continue; }
    if (sap.gecmis) {  // geçmiş raporda ay sonundan sonra giren / doğan hayvan o ay mevcut değildir
      var gir = seTarih_(satir[s.giris] || '') || seTarih_(satir[s.dogum] || '');
      if (gir && gir > tarih) continue;
    }
    aktif[k] = [cins, v(satir, s.cinsiyet) || '—', v(satir, s.mensei) || '—', v(satir, s.irk) || '—'].join('|');
    rakam[k.slice(2)] = k;
    sapToplam++;
  }
  var gorulen = {};
  gruplar.forEach(function (g) {
    var x = { ad: g.ad, liste: g.kupeler.length, bulunan: 0, cikmis: 0, bulunamayan: 0, mukerrer: 0, sinif: {} };
    g.kupeler.forEach(function (k) {
      if (!aktif[k] && !cikan[k] && rakam[k.slice(2)]) k = rakam[k.slice(2)];  // ülke kodu farklı yazılmış (ör. BR / TR)
      if (gorulen[k]) { x.mukerrer++; return; }
      gorulen[k] = true;
      if (aktif[k]) { x.bulunan++; seEkle_(x.sinif, aktif[k]); }
      else if (cikan[k]) x.cikmis++;
      else x.bulunamayan++;
    });
    // Başlığı hâlâ okunamayan listede SAP'e göre hayvanların en az %80'i inekse liste sağmal listesidir.
    if (/^Başlıksız liste/.test(g.ad) && x.bulunan > 0 && !gruplar.some(function (y) { return y.ad === 'SAĞMAL'; })) {
      var inek = Object.keys(x.sinif).filter(function (k) { return /^İNEK\|/.test(k); }).reduce(function (a, k) { return a + x.sinif[k]; }, 0);
      if (inek / x.bulunan >= 0.8) { g.ad = x.ad = 'SAĞMAL'; g.adKaynak = x.adKaynak = 'SAP (inek)'; }
    }
    o.gruplar.push(x);
  });
  o.saglik = saglik();
  o.grupsuz = {}; o.grupsuzToplam = 0;
  Object.keys(aktif).forEach(function (k) { if (!gorulen[k]) { seEkle_(o.grupsuz, aktif[k]); o.grupsuzToplam++; } });
  // SAP dökümünde aynı küpe birden çok satırda olabilir: hayvan sayısı tekil küpe sayısıdır.
  o.sapToplam = Object.keys(aktif).length; o.sapSatir = sapToplam; o.sapTarih = sap.tarih; o.sapAd = kmMaske_(sap.ad);
  return o;
}

/**
 * Ahır yerleşke sayfasının birebir çizimi: hücre kenarlıkları (kalınlıklarıyla), sütun genişlikleri, satır yükseklikleri,
 * dolgu renkleri ve yazılar (döndürme açısıyla). SpreadsheetApp kenarlık okuyamadığı için Sheets API (salt okunur) kullanılır.
 * Koordinatlar piksel; A1'in sol üst köşesi (0, 0).
 */
function rsYerleskeCizim_(id, sayfa) {
  var alanlar = 'sheets(merges,data(rowMetadata/pixelSize,columnMetadata/pixelSize,rowData/values(formattedValue,' +
    'effectiveFormat(borders,backgroundColor,textRotation,textFormat(fontSize,bold),horizontalAlignment,verticalAlignment))))';
  var url = 'https://sheets.googleapis.com/v4/spreadsheets/' + id + '?includeGridData=true&ranges=' +
    encodeURIComponent("'" + sayfa.replace(/'/g, "''") + "'") + '&fields=' + encodeURIComponent(alanlar);
  var r = UrlFetchApp.fetch(url, { headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() }, muteHttpExceptions: true });
  if (r.getResponseCode() !== 200) return { hata: 'Sheets API ' + r.getResponseCode() };
  var sh = JSON.parse(r.getContentText()).sheets[0], d = (sh.data || [])[0] || {}, satirlar = d.rowData || [];
  function beyaz(c) { return !c || ((c.red === undefined ? 0 : c.red) > 0.97 && (c.green === undefined ? 0 : c.green) > 0.97 && (c.blue === undefined ? 0 : c.blue) > 0.97); }
  function hex(c) {
    return [c.red || 0, c.green || 0, c.blue || 0].map(function (v) { var h = Math.round(v * 255).toString(16); return h.length < 2 ? '0' + h : h; }).join('');
  }
  // Kullanılan alan: kenarlık, renk ya da yazı olan son satır / sütun.
  var maxR = 0, maxC = 0;
  satirlar.forEach(function (row, i) {
    (row.values || []).forEach(function (v, j) {
      var f = v.effectiveFormat || {};
      if (v.formattedValue || f.borders || (f.backgroundColor && !beyaz(f.backgroundColor))) { maxR = Math.max(maxR, i + 1); maxC = Math.max(maxC, j + 1); }
    });
  });
  var bir = {}, kapli = {};
  (sh.merges || []).forEach(function (m) {
    if (m.startRowIndex >= maxR + 5 || m.startColumnIndex >= maxC + 5) return;
    bir[m.startRowIndex + ':' + m.startColumnIndex] = m;
    for (var i = m.startRowIndex; i < m.endRowIndex; i++) for (var j = m.startColumnIndex; j < m.endColumnIndex; j++) kapli[i + ':' + j] = true;
    maxR = Math.max(maxR, m.endRowIndex); maxC = Math.max(maxC, m.endColumnIndex);
  });
  var sut = [], sat = [], X = [0], Y = [0];
  for (var c = 0; c < maxC; c++) { sut.push(((d.columnMetadata || [])[c] || {}).pixelSize || 100); X.push(X[c] + sut[c]); }
  for (var q = 0; q < maxR; q++) { sat.push(((d.rowMetadata || [])[q] || {}).pixelSize || 21); Y.push(Y[q] + sat[q]); }
  var cizgi = {}, dolgu = [], yazi = [];
  function ekle(x1, y1, x2, y2, b) {
    if (!b || !b.style || b.style === 'NONE') return;
    var k = x1 + ',' + y1 + ',' + x2 + ',' + y2, w = b.width || (b.style === 'SOLID_THICK' ? 3 : b.style === 'SOLID_MEDIUM' ? 2 : 1);
    if (!cizgi[k] || cizgi[k][4] < w) cizgi[k] = [x1, y1, x2, y2, w];
  }
  for (var i = 0; i < Math.min(maxR, satirlar.length); i++) {
    var vals = satirlar[i].values || [];
    for (var j = 0; j < Math.min(maxC, vals.length); j++) {
      var v = vals[j], f = v.effectiveFormat || {}, b = f.borders || {};
      ekle(X[j], Y[i], X[j + 1], Y[i], b.top); ekle(X[j], Y[i + 1], X[j + 1], Y[i + 1], b.bottom);
      ekle(X[j], Y[i], X[j], Y[i + 1], b.left); ekle(X[j + 1], Y[i], X[j + 1], Y[i + 1], b.right);
      var m = bir[i + ':' + j], x0 = X[j], y0 = Y[i], w0 = X[j + 1] - X[j], h0 = Y[i + 1] - Y[i];
      if (m) { w0 = X[Math.min(m.endColumnIndex, maxC)] - x0; h0 = Y[Math.min(m.endRowIndex, maxR)] - y0; }
      if (f.backgroundColor && !beyaz(f.backgroundColor) && (m || !kapli[i + ':' + j])) dolgu.push([x0, y0, w0, h0, hex(f.backgroundColor)]);
      var t = String(v.formattedValue || '').trim();
      if (t && (m || !kapli[i + ':' + j])) {
        var tr = f.textRotation || {}, tf = f.textFormat || {};
        yazi.push([x0, y0, w0, h0, kmMaske_(t), tr.angle || 0, tr.vertical ? 1 : 0, tf.fontSize || 10, tf.bold ? 1 : 0,
          f.horizontalAlignment || '', f.verticalAlignment || '']);
      }
    }
  }
  return { sut: sut, sat: sat, cizgi: Object.keys(cizgi).map(function (k) { return cizgi[k]; }), dolgu: dolgu, yazi: yazi };
}
