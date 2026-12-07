// KaynakMerkezi.gs — Kaynak Merkezi: Drive'daki bütün dosyaların (sizinle paylaşılanlar dahil) dizini, uygulamadaki
// kullanım durumu ve "Sisteme dahil et" ile dosyanın tamamının okunması.
// • Dizin: erişilebilen bütün dosyalar (uygulamanın kendi veri klasörü hariç). Uzun sürerse kaldığı yerden devam eder;
//   her gün 05:30'da kendiliğinden yenilenir.
// • Dahil etme: E-Tablo / Excel'in her sayfası ve her hücresi (satır/sütun sınırı yok); PDF, görsel ve belgelerin
//   tamamı yazı tanıma (OCR) ile metne çevrilerek okunur. Sonuç uygulama veri klasöründe saklanır.
// KVKK: kişi bilgisi sayfaları okunmaz; kişi bilgisi sütunları (ad soyad, TC, telefon, IBAN, plaka, adres, e-posta…),
//   küpe / hayvan / numune numaraları ve kişi bazında ücret satırları maskelenir. Adı kişisel dosya olduğunu
//   gösteren dosyalar (personel, bordro, özlük…) dahil edilemez.

var KM_DIZIN_DOSYA_ = 'kaynak_merkezi_dizin.json';
var KM_DAHIL_DOSYA_ = 'kaynak_merkezi_dahil.json';
var KM_KLASOR_ADI_ = 'Kaynak Merkezi (dahil edilenler)';
var KM_KVKK_DOSYA_ = trDesen_(/personel|bordro|özlük|ozluk|maaş|maas|sgk|izin formu|kimlik|nüfus|nufus|sağlık raporu|saglik raporu|cv\b|özgeçmiş|ozgecmis|organizasyon şeması|iletişim listesi|telefon listesi/i);
var KM_KUPE_SUTUN_ = trDesen_(/küpe|kupe|kulak no|hayvan no|hayvan kimlik|numune no|sample id|ear tag|tag no/i);

function kmVeriDosyasi_(ad) {
  var it = DriveApp.getFolderById(UYGULAMA_VERI_KLASOR_).getFilesByName(ad);
  return it.hasNext() ? it.next() : null;
}
function kmJsonOku_(ad, varsayilan) {
  var f = kmVeriDosyasi_(ad);
  if (!f) return varsayilan;
  try { return JSON.parse(f.getBlob().getDataAsString()); } catch (e) { return varsayilan; }
}
function kmJsonYaz_(ad, o) {
  var f = kmVeriDosyasi_(ad), m = JSON.stringify(o);
  if (f) f.setContent(m); else DriveApp.getFolderById(UYGULAMA_VERI_KLASOR_).createFile(ad, m, 'application/json');
}
function kmIcerikKlasoru_() {
  var k = DriveApp.getFolderById(UYGULAMA_VERI_KLASOR_), it = k.getFoldersByName(KM_KLASOR_ADI_);
  return it.hasNext() ? it.next() : k.createFolder(KM_KLASOR_ADI_);
}

/** KVKK maskesi: hücre içi kişi bilgisi kalıpları + küpe / hayvan numaraları. */
function kmMaske_(x) {
  var t = kvkkHucre_(x);
  if (!t) return t;
  return String(t)
    .replace(/\bTR\s?\d{10,12}\b/gi, '••• (küpe)')
    .replace(/\b[ŞSTFAP]\s?-\s?\d{3,6}(\s?-?\s?[A-ZÇĞİÖŞÜ])?\b/g, '••• (hayvan no)');
}

/** Dosyanın konusu: klasör yolu, dosya adı ve (varsa) içerik metnine göre. */
function kmKonu_(ad, klasor, metin) {
  var s = (String(klasor || '') + ' ' + String(ad || '') + ' ' + String(metin || '').slice(0, 3000)).toLowerCase();
  var l = [
    ['Rasyon ve yem', /rasyon|yem |yem\b|silaj|yonca|kaba yem|konsantre|tmr/],
    ['Sürü sağlığı', /metabolik|hastalık|hastalik|mastit|veteriner|aşı|asi\b|tutanak|boynuz|sağlık|saglik|tedavi|kan serumu/],
    ['Üreme', /tohumlama|gebelik|doğum|dogum|sperma|kızgınlık|kizginlik|üreme|ureme/],
    ['Süt', /süt|sut\b|sağım|sagim|somatik/],
    ['Ziraat', /ziraat|tarla|ekim|hasat|pancar|tonaj|polar|tarkop|buğday|bugday|arpa|mısır|misir|sulama|gübre|gubre/],
    ['Stok ve sayım', /stok|sayım|sayim|depo|malzeme/],
    ['Mali', /fatura|mali|gelir|gider|maliyet|bütçe|butce|kâr|kar zarar|cari|ödeme|odeme/],
    ['Makine ve bakım', /araç|arac|makine|bakım|bakim|onarım|onarim|traktör|traktor|yakıt|yakit/],
    ['Sürü hareketleri', /sevk|nakil|giriş çıkış|kesim|satış hayvan|canlı hayvan|canli hayvan/]
  ];
  for (var i = 0; i < l.length; i++) if (l[i][1].test(s)) return l[i][0];
  return 'Genel';
}

// ---------------------------------------------------------------------------------------------------------------
// DİZİN
function kmKlasorYolu_(f, onbellek) {
  var p = f.getParents();
  if (!p.hasNext()) return { yol: 'Benimle paylaşılanlar', idler: [] };
  var d = p.next(), id = d.getId();
  if (onbellek[id]) return onbellek[id];
  var adlar = [], idler = [], x = d;
  for (var i = 0; i < 8 && x; i++) {
    adlar.unshift(x.getName()); idler.push(x.getId());
    var u = x.getParents();
    x = u.hasNext() ? u.next() : null;
  }
  var o = { yol: adlar.join(' › '), idler: idler };
  onbellek[id] = o;
  return o;
}

/** Dizini hazırlar ya da kaldığı yerden sürdürür. Süre dolarsa 1 dakika sonra kendiliğinden devam eder. */
function kmTara_(yeniden) {
  var pr = PropertiesService.getScriptProperties(), bas = Date.now();
  var token = yeniden ? null : pr.getProperty('KM_TOKEN');
  var dizin = token ? kmJsonOku_(KM_DIZIN_DOSYA_ + '.yarim', null) : null;
  if (!dizin) { dizin = { olusturma: new Date().toISOString(), tamam: false, dosyalar: [] }; token = null; }
  var it = token ? DriveApp.continueFileIterator(token) : DriveApp.searchFiles('trashed = false and mimeType != "application/vnd.google-apps.folder"');
  var onbellek = {}, bitmedi = false, gorulen = {};
  dizin.dosyalar.forEach(function (d) { gorulen[d.id] = true; });
  while (it.hasNext()) {
    if (Date.now() - bas > 240000) { bitmedi = true; break; }
    var f;
    try { f = it.next(); } catch (e) { continue; }
    if (gorulen[f.getId()]) continue;  // aynı dosya iki kez yazılmaz
    gorulen[f.getId()] = true;
    try {
      var k = kmKlasorYolu_(f, onbellek);
      if (k.idler.indexOf(UYGULAMA_VERI_KLASOR_) >= 0) continue;  // uygulamanın kendi dosyaları
      if (/\(yapıştırdıktan sonra silinecek\)$/.test(f.getName())) continue;
      dizin.dosyalar.push({ id: f.getId(), ad: f.getName(), tur: f.getMimeType(), klasor: k.yol,
        guncelleme: Utilities.formatDate(f.getLastUpdated(), 'Europe/Istanbul', "yyyy-MM-dd'T'HH:mm:ss"), boyut: f.getSize() });
    } catch (e2) {}
  }
  var tetik = ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'kmTaraDevam_'; });
  tetik.forEach(function (t) { ScriptApp.deleteTrigger(t); });
  if (bitmedi) {
    pr.setProperty('KM_TOKEN', it.getContinuationToken());
    kmJsonYaz_(KM_DIZIN_DOSYA_ + '.yarim', dizin);
    ScriptApp.newTrigger('kmTaraDevam_').timeBased().after(60 * 1000).create();
  } else {
    pr.deleteProperty('KM_TOKEN');
    dizin.tamam = true;
    // Tarama bitince yeni ve güncellenen dosyalar arka planda otomatik dahil edilir.
    if (pr.getProperty('KM_OTO') !== '0') kmOtoKur_(1);
    dizin.bitis = new Date().toISOString();
    kmJsonYaz_(KM_DIZIN_DOSYA_, dizin);
    var y = kmVeriDosyasi_(KM_DIZIN_DOSYA_ + '.yarim');
    if (y) y.setTrashed(true);
  }
  if (!ScriptApp.getProjectTriggers().some(function (t) { return t.getHandlerFunction() === 'kmGunluk_'; })) {
    ScriptApp.newTrigger('kmGunluk_').timeBased().everyDays(1).atHour(5).nearMinute(30).create();
  }
  return { ok: true, tamam: !bitmedi, taranan: dizin.dosyalar.length,
    mesaj: bitmedi ? dizin.dosyalar.length + ' dosya tarandı; tarama arka planda sürüyor, birkaç dakika sonra yenileyin.' : 'Tarama tamamlandı: ' + dizin.dosyalar.length + ' dosya.' };
}
function kmTaraDevam_() { kmTara_(false); }

// ---------------------------------------------------------------------------------------------------------------
// OTOMATİK DAHİL ETME: dizindeki işlenmemiş, okunup kullanılmayan ve güncellenmiş bütün dosyalar (en yeniden eskiye).
// Uygulamanın kendi dosyaları, kopyalar, zaten kullanılanlar ve KVKK dosyaları hariç. Süre dolarsa kaldığı yerden sürer.
var KM_OKUNABILIR_ = /spreadsheet|ms-excel|csv|pdf|image\/|document|msword|wordprocessing|presentation|text\/plain|rtf/;
/** Kapsam (kurum kararı 01.12.2026): yalnızca Excel, E-Tablo ve CSV işlenir; PDF, fotoğraf ve belgeler ile
 *  teklif / sipariş dosyaları sisteme alınmaz. */
var KM_TABLO_TUR_ = /google-apps\.spreadsheet|spreadsheetml|ms-excel|text\/csv/;
var KM_HARIC_AD_ = /tekl[iı]f|sipar[iı][şs]|proforma/;
/** Türkçe küçük harf (İ → i, I → ı): "TEKLİF" ve "TEKLIF" aynı yakalanır. */
function kmKucuk_(t) { return String(t || '').replace(/İ/g, 'i').replace(/I/g, 'ı').toLowerCase(); }
function kmHaricAd_(ad) { return KM_HARIC_AD_.test(kmKucuk_(ad)); }
function kmKapsamda_(d) { return KM_TABLO_TUR_.test(String(d.tur)) && !kmHaricAd_(d.ad); }
function kmKapsamNedeni_(d) {
  if (kmHaricAd_(d.ad)) return 'Teklif / sipariş dosyası; sisteme alınmaz';
  return 'Yalnızca Excel ve E-Tablolar işlenir (PDF, fotoğraf ve belgeler kapsam dışı)';
}
function kmOkunabilir_(tur) { return KM_TABLO_TUR_.test(String(tur)); }
var KM_HATA_DOSYA_ = 'kaynak_merkezi_hata.json';
var KM_HARIC_DOSYA_ = 'kaynak_merkezi_haric.json';  // sistemden çıkarılan dosyalar: otomatik olarak yeniden alınmaz
function kmOtoKur_(dakika) {
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'kmOtoDahil_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  ScriptApp.newTrigger('kmOtoDahil_').timeBased().after(dakika * 60 * 1000).create();
}
function kmOtoDahil_() {
  var pr = PropertiesService.getScriptProperties();
  if (pr.getProperty('KM_OTO') === '0') return;
  var bas = Date.now(), v = kmListe_(), hatalar = kmJsonOku_(KM_HATA_DOSYA_, {});
  var l = (v.dosyalar || []).filter(function (d) {
    var izinHatasi = d.durum === 'okunamadi' && /izin|permission|yetki|scope/i.test(d.hata || '');
    if (['islenmedi', 'envanterde', 'guncellenmis'].indexOf(d.durum) < 0 && !izinHatasi) return false;
    if (!kmKapsamda_(d) || seEnvDosyasi_(d.ad)) return false;
    var h = hatalar[d.id];
    // Aynı sürümde hata verdiyse yeniden denenmez; izin hataları (izin verildikten sonra) yeniden denenir.
    return !(h && h.guncelleme === d.guncelleme && !/izin|permission|yetki|scope/i.test(h.hata));
  }).sort(function (a, b) { return String(b.guncelleme).localeCompare(String(a.guncelleme)); });
  var alinan = 0, hatali = 0, kalan = 0;
  for (var i = 0; i < l.length; i++) {
    if (Date.now() - bas > 270000) { kalan = l.length - i; break; }
    var r;
    try { r = kmDahilEt_(l[i].id); } catch (e) { r = { ok: false, hata: String(e) }; }
    if (r.ok) { alinan++; delete hatalar[l[i].id]; }
    else { hatali++; hatalar[l[i].id] = { guncelleme: l[i].guncelleme, hata: String(r.hata || '').slice(0, 300) }; }
  }
  // Hata kayıtları kmDahilEt_ içinde dosya dosya yazılır.
  var onceki = {};
  try { onceki = JSON.parse(pr.getProperty('KM_OTO_SON') || '{}'); } catch (e) {}
  var devam = kalan > 0 && onceki.devam ? onceki : { alinan: 0, hatali: 0 };
  pr.setProperty('KM_OTO_SON', JSON.stringify({ tarih: new Date().toISOString(), alinan: (devam.alinan || 0) + alinan,
    hatali: (devam.hatali || 0) + hatali, kalan: kalan, devam: kalan > 0 }));
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'kmOtoDahil_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  if (kalan > 0) kmOtoKur_(1);
}
function kmOto_(acik) {
  var pr = PropertiesService.getScriptProperties();
  pr.setProperty('KM_OTO', acik ? '1' : '0');
  if (acik) kmOtoKur_(1);
  else ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'kmOtoDahil_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  return { ok: true, mesaj: acik ? 'Otomatik dahil etme açıldı; bir dakika içinde başlar.' : 'Otomatik dahil etme kapatıldı.' };
}
function kmGunluk_() { kmTara_(true); }

/** Uygulamanın kendi ürettiği dosyalar (raporlar, veri dosyaları, kurulum kodları, formlar): sisteme yeniden alınmaz. */
function kmUygulamaDosyasi_(d) {
  if (/\.json$/i.test(d.ad) || /^(Haftalik|Gunluk|Günlük)_?(Rapor|Yonetim_Raporu)/i.test(d.ad)) return true;
  if (!/(^|› )Yönetim Raporu( ›|$)/.test(d.klasor || '')) return false;
  // Yönetim Raporu klasörlerinde: belgeler, formlar, metin / kod dosyaları ve komut dosyaları uygulamanın kendi dosyalarıdır.
  return /google-apps\.(document|form|script)|text\/plain|javascript|json/.test(d.tur) || /(kod|kurulum)/i.test(d.ad) && !/\.(xlsx|xls|csv)$/i.test(d.ad);
}

/** Dizin + kullanım durumu (Kaynak Envanteri ve dahil edilenlerle karşılaştırılarak). */
function kmListe_() {
  var dizin = kmJsonOku_(KM_DIZIN_DOSYA_, null);
  var yarim = !!PropertiesService.getScriptProperties().getProperty('KM_TOKEN');
  var pr0 = PropertiesService.getScriptProperties(), oto = { acik: pr0.getProperty('KM_OTO') !== '0' };
  try { oto.son = JSON.parse(pr0.getProperty('KM_OTO_SON') || 'null'); } catch (e) {}
  if (!dizin) return { ok: true, hazir: false, taraniyor: yarim, oto: oto, dosyalar: [] };
  var hatalar = kmJsonOku_(KM_HATA_DOSYA_, {});
  var env = kmJsonOku_(KAYNAK_ENVANTER_DOSYA_, { kaynaklar: [] }), kul = {};
  (env.kaynaklar || []).forEach(function (k) {
    (k.dosyalar || []).forEach(function (d) {
      var x = kul[d.id] || (kul[d.id] = { kullanim: [], kaynak: k.ad, kullanilmayan: 0 });
      (d.sayfalar || []).forEach(function (s) {
        if (s.durum === 'kullaniliyor' && s.kullanim && x.kullanim.indexOf(s.kullanim) < 0) x.kullanim.push(s.kullanim);
        if (s.durum === 'kullanilmiyor') x.kullanilmayan++;
      });
    });
  });
  var dahil = kmJsonOku_(KM_DAHIL_DOSYA_, {}), haric = kmJsonOku_(KM_HARIC_DOSYA_, {});
  // Kapsam dışına çıkan ve daha önce alınmış dosyalar (PDF, fotoğraf, belge, teklif / sipariş) sistemden kaldırılır;
  // hayvan envanterleri (… env) ham olarak tutulmaz, yalnızca Sürü Envanteri'nin toplu sayıları kalır.
  var temizle = dizin.dosyalar.filter(function (d) { return dahil[d.id] && (!kmKapsamda_(d) || seEnvDosyasi_(d.ad)); });
  if (temizle.length) {
    var kl = kmIcerikKlasoru_();
    temizle.forEach(function (d) {
      var it = kl.getFilesByName('km_' + d.id + '.json');
      while (it.hasNext()) it.next().setTrashed(true);
      delete dahil[d.id];
    });
    kmJsonYaz_(KM_DAHIL_DOSYA_, dahil);
  }
  // Kodun doğrudan okuduğu dosyalar (kimlik ya da ad kuralı): envanterin güncelliğinden bağımsız "kullanılıyor".
  var kurallar = kaynakKullanim_();
  function kuralYeri(d) {
    if (SE_HARIC_[d.id]) return '';
    if (rsRasyonDosyasi_(d.ad, d.tur)) return 'Hayvancılık › Rasyon ve Yem Tüketimi';
    if (/sap ciftlik maliyet raporu/.test(rsAscii_(d.ad))) return 'Mali Raporlar › SAP maliyet (yalnızca toplu tutarlar)';
    if (seEnvDosyasi_(d.ad)) return 'Hayvancılık › Sürü Envanteri (SAP, yalnızca toplu sayılar)';
    for (var i = 0; i < kurallar.length; i++) {
      var k = kurallar[i];
      if (typeof k[0] === 'string' ? k[0] === d.id : k[0].test(d.ad)) return k[2];
    }
    return '';
  }
  // Aynı klasörde aynı adlı Excel varsa E-Tablo bir kopyadır (uygulama asıl Excel'i okur).
  var excel = {}, tekil = {}, ayni = {};
  dizin.dosyalar = dizin.dosyalar.filter(function (d) { if (tekil[d.id]) return false; tekil[d.id] = true; return true; });
  dizin.dosyalar.forEach(function (d) { if (/\.(xlsx|xlsm|xls)$/i.test(d.ad)) excel[d.klasor + '|' + d.ad.replace(/\.(xlsx|xlsm|xls)$/i, '').trim()] = true; });
  var l = dizin.dosyalar.map(function (d) {
    var o = { id: d.id, ad: d.ad, tur: d.tur, klasor: d.klasor, guncelleme: d.guncelleme, boyut: d.boyut, konu: kmKonu_(d.ad, d.klasor) };
    var x = kul[d.id], dh = dahil[d.id];
    var yer = kuralYeri(d), anahtar = d.klasor + '|' + d.ad + '|' + d.boyut, ikinci = !!ayni[anahtar];
    ayni[anahtar] = true;
    if (KM_KVKK_DOSYA_.test(d.ad)) { o.durum = 'kvkk'; }
    else if (!kmKapsamda_(d) && !yer && !(x && x.kullanim.length) && !kmUygulamaDosyasi_(d) && d.tur !== 'application/vnd.google-apps.shortcut') {
      o.durum = 'kapsamdisi'; o.kullanim = kmKapsamNedeni_(d);
    }
    else if (ikinci) { o.durum = 'kopya'; o.kullanim = 'Aynı klasörde aynı ad ve boyutta ikinci dosya (mükerrer); yalnızca ilki işlenir'; }
    else if (d.tur === 'application/vnd.google-apps.shortcut') {
      o.durum = 'kopya'; o.kullanim = 'Kısayol: asıl dosyayı gösterir, uygulama asıl dosyayı okuyor';
    }
    else if (d.tur === MimeType.GOOGLE_SHEETS && excel[d.klasor + '|' + d.ad.trim()]) {
      o.durum = 'kopya'; o.kullanim = 'Aynı adlı Excel dosyasının E-Tablo kopyası; uygulama asıl Excel dosyasını okuyor';
    }
    else if (kmUygulamaDosyasi_(d)) {
      o.durum = 'uretilen'; o.kullanim = 'Uygulamanın ürettiği ya da kendi okuduğu dosya';
    }
    else if (yer) { o.durum = 'kullaniliyor'; o.kullanim = (x && x.kullanim.length ? x.kullanim.join(' · ') : yer); }
    else if (x && x.kullanim.length) { o.durum = 'kullaniliyor'; o.kullanim = x.kullanim.join(' · '); o.kullanilmayanSayfa = x.kullanilmayan; }
    else if (dh) {
      o.durum = dh.guncelleme && d.guncelleme > dh.guncelleme ? 'guncellenmis' : 'dahil';
      o.dahilTarih = dh.tarih; o.konu = dh.konu || o.konu;
    } else if (x) { o.durum = 'envanterde'; o.kaynak = x.kaynak; }
    else o.durum = 'islenmedi';
    if (SE_HARIC_[d.id]) { o.durum = 'haric'; o.kullanim = SE_HARIC_[d.id]; }
    if (haric[d.id] && (o.durum === 'islenmedi' || o.durum === 'envanterde')) {
      o.durum = 'haric'; o.kullanim = 'Sistemden çıkarıldı (' + String(haric[d.id]).slice(0, 10) + '); otomatik dahil edilmez';
    }
    if (o.durum === 'islenmedi' || o.durum === 'envanterde' || o.durum === 'guncellenmis') {
      if (!kmOkunabilir_(d.tur)) o.durum = 'desteklenmiyor';
      else if (hatalar[d.id] && hatalar[d.id].guncelleme === d.guncelleme) { o.durum = 'okunamadi'; o.hata = hatalar[d.id].hata; }
    }
    return o;
  });
  return { ok: true, hazir: true, taraniyor: yarim, oto: oto, olusturma: dizin.bitis || dizin.olusturma, dosyalar: l };
}

// ---------------------------------------------------------------------------------------------------------------
// DAHİL ETME
function kmTabloOku_(f) {
  var dn = kaynakDonustur_(f);
  if (!dn) return null;
  if (dn.hata) throw new Error(dn.hata);
  var ss = SpreadsheetApp.openById(dn.id), sayfalar = [];
  ss.getSheets().forEach(function (sh) {
    var ad = sh.getName();
    if (KVKK_SAYFA_.test(ad)) { sayfalar.push({ ad: ad, kvkk: true, satirlar: [] }); return; }
    var r = sh.getLastRow(), c = sh.getLastColumn();
    if (!r || !c) { sayfalar.push({ ad: ad, satirlar: [] }); return; }
    var d = sh.getRange(1, 1, r, c).getDisplayValues();
    // Başlık satırı: ilk 10 satırda en az iki metin hücresi olan ilk satır.
    var bas = -1;
    for (var i = 0; i < Math.min(10, d.length) && bas < 0; i++) {
      var metin = d[i].filter(function (x) { return x && !/^[\d.,\s%₺-]+$/.test(x); }).length;
      if (metin >= 2) bas = i;
    }
    var maskeSutun = {};
    if (bas >= 0) d[bas].forEach(function (h, j) { if (kvkkSutunMu_(f.getName(), h) || KM_KUPE_SUTUN_.test(String(h))) maskeSutun[j] = true; });
    var ucret = kvkkUcretSatirlari_(d);
    var satirlar = d.map(function (satir, i) {
      return satir.map(function (x, j) {
        if (!x) return '';
        if (i > bas && maskeSutun[j]) return '•••';
        if (ucret[i]) return kvkkSayisalMaske_(x);
        return kmMaske_(x);
      });
    });
    // Sondaki tamamen boş sütunlar atılır (veri kaybı yok).
    var son = 0;
    satirlar.forEach(function (s) { for (var j = s.length - 1; j >= son; j--) if (s[j]) { son = j + 1; break; } });
    sayfalar.push({ ad: ad, baslikSatiri: bas, satirlar: satirlar.map(function (s) { return s.slice(0, son); }),
      maskeliSutun: Object.keys(maskeSutun).length, notlar: sh.getRange(1, 1, r, c).getNotes().reduce(function (a, s, i) {
        s.forEach(function (n, j) { if (n) a.push([sutunHarf_(j + 1) + (i + 1), kmMaske_(n)]); }); return a; }, []) });
  });
  return sayfalar;
}

/** PDF, görsel, Word ve Google belgeleri: yazı tanıma ile metin. */
function kmMetinOku_(f) {
  var mt = f.getMimeType(), id = f.getId(), gecici = null;
  try {
    if (mt !== MimeType.GOOGLE_DOCS && mt !== MimeType.GOOGLE_SLIDES) {
      if (typeof Drive === 'undefined') throw new Error('Drive API hizmeti ekli değil');
      var ad = f.getName() + ' (metin – geçici)', kl = kmIcerikKlasoru_().getId();
      try { gecici = Drive.Files.copy({ name: ad, mimeType: MimeType.GOOGLE_DOCS, parents: [kl] }, id, { ocrLanguage: 'tr' }); }
      catch (e) { gecici = Drive.Files.copy({ title: ad, mimeType: MimeType.GOOGLE_DOCS, parents: [{ id: kl }] }, id, { ocr: true, ocrLanguage: 'tr', convert: true }); }
      id = gecici.id;
    }
    var r = UrlFetchApp.fetch('https://www.googleapis.com/drive/v3/files/' + id + '/export?mimeType=text%2Fplain',
      { headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() }, muteHttpExceptions: true });
    if (r.getResponseCode() !== 200) throw new Error('metne çevrilemedi (HTTP ' + r.getResponseCode() + ')');
    return r.getContentText('UTF-8').split(/\r?\n/).map(kmMaske_).join('\n');
  } finally {
    if (gecici) { try { DriveApp.getFileById(gecici.id).setTrashed(true); } catch (e) {} }
  }
}

function kmDahilEt_(id) {
  var r = kmDahilEtIc_(id), hatalar = kmJsonOku_(KM_HATA_DOSYA_, {});
  if (r.ok) {
    if (hatalar[id]) { delete hatalar[id]; kmJsonYaz_(KM_HATA_DOSYA_, hatalar); }
    var haric = kmJsonOku_(KM_HARIC_DOSYA_, {});
    if (haric[id]) { delete haric[id]; kmJsonYaz_(KM_HARIC_DOSYA_, haric); }
  }
  else {
    try {
      hatalar[id] = { guncelleme: Utilities.formatDate(DriveApp.getFileById(String(id)).getLastUpdated(), 'Europe/Istanbul', "yyyy-MM-dd'T'HH:mm:ss"),
        hata: String(r.hata || '').slice(0, 300) };
      kmJsonYaz_(KM_HATA_DOSYA_, hatalar);
    } catch (e) {}
  }
  return r;
}
function kmDahilEtIc_(id) {
  var f;
  try { f = DriveApp.getFileById(String(id)); } catch (e) { return { ok: false, hata: 'Dosya bulunamadı ya da erişim yok.' }; }
  if (KM_KVKK_DOSYA_.test(f.getName())) return { ok: false, hata: 'Bu dosya kişisel veri içerdiği için (KVKK) sisteme dahil edilemez.' };
  if (SE_HARIC_[f.getId()]) return { ok: false, hata: SE_HARIC_[f.getId()] };
  if (seEnvDosyasi_(f.getName())) return { ok: false, hata: 'Hayvan envanteri dökümü: ham olarak alınmaz, Sürü Envanteri toplu sayıları kullanır (KVKK).' };
  if (!kmKapsamda_({ ad: f.getName(), tur: f.getMimeType() })) return { ok: false, hata: kmKapsamNedeni_({ ad: f.getName(), tur: f.getMimeType() }) };
  var mt = f.getMimeType(), o = { id: f.getId(), ad: f.getName(), tur: mt, tarih: new Date().toISOString(),
    guncelleme: Utilities.formatDate(f.getLastUpdated(), 'Europe/Istanbul', "yyyy-MM-dd'T'HH:mm:ss") };
  try {
    var tablo = kmTabloOku_(f);
    if (tablo) o.sayfalar = tablo;
    else if (/pdf|image\/|document|msword|officedocument\.wordprocessing|presentation|text\/plain|rtf/.test(mt)) o.metin = kmMetinOku_(f);
    else return { ok: false, hata: 'Bu dosya türü okunamıyor (' + mt + ').' };
  } catch (e) { return { ok: false, hata: 'Okunamadı: ' + e }; }
  var klasor = '';
  try { klasor = kmKlasorYolu_(f, {}).yol; } catch (e) {}
  o.konu = kmKonu_(f.getName(), klasor, o.metin || (o.sayfalar || []).map(function (s) { return s.ad + ' ' + (s.satirlar[0] || []).join(' '); }).join(' '));
  var kl = kmIcerikKlasoru_(), ad = 'km_' + o.id + '.json', it = kl.getFilesByName(ad), m = JSON.stringify(o);
  if (it.hasNext()) it.next().setContent(m); else kl.createFile(ad, m, 'application/json');
  var dahil = kmJsonOku_(KM_DAHIL_DOSYA_, {});
  dahil[o.id] = { tarih: o.tarih, guncelleme: o.guncelleme, konu: o.konu };
  kmJsonYaz_(KM_DAHIL_DOSYA_, dahil);
  var hucre = (o.sayfalar || []).reduce(function (a, s) { return a + s.satirlar.reduce(function (b, r) { return b + r.filter(String).length; }, 0); }, 0);
  return { ok: true, konu: o.konu, mesaj: o.sayfalar ? o.sayfalar.length + ' sayfa, ' + hucre + ' dolu hücre sisteme alındı.' : (o.metin || '').length + ' karakter metin sisteme alındı.' };
}

function kmIcerik_(id) {
  var it = kmIcerikKlasoru_().getFilesByName('km_' + String(id) + '.json');
  if (!it.hasNext()) return { ok: false, hata: 'Bu dosya henüz sisteme dahil edilmedi.' };
  var o = JSON.parse(it.next().getBlob().getDataAsString());
  o.ok = true;
  return o;
}

function kmCikar_(id) {
  var it = kmIcerikKlasoru_().getFilesByName('km_' + String(id) + '.json');
  while (it.hasNext()) it.next().setTrashed(true);
  var dahil = kmJsonOku_(KM_DAHIL_DOSYA_, {});
  delete dahil[String(id)];
  kmJsonYaz_(KM_DAHIL_DOSYA_, dahil);
  var haric = kmJsonOku_(KM_HARIC_DOSYA_, {});
  haric[String(id)] = new Date().toISOString();
  kmJsonYaz_(KM_HARIC_DOSYA_, haric);
  return { ok: true, mesaj: 'Dosyadan alınan bütün bilgiler sistemden kaldırıldı; dosya otomatik olarak yeniden alınmayacak (Drive\'daki asıl dosyaya dokunulmadı).' };
}
