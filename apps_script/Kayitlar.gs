// Kayitlar.gs — Kişiler, formen bildirim formu, bakım onarım kayıtları, ürün takibi
// Bu proje birden çok .gs dosyasından oluşur; hepsi birlikte çalışır (Kod.gs, Kayitlar.gs, Paylasim.gs,
// Isletme.gs, Kaynaklar.gs, Muhasebe.gs, Envanter.gs, TarlaPaneli.gs).

// ---------------------------------------------------------------------------
// KİŞİLER: uygulamadan e-posta gönderimi ve kişi bilgisi güncelleme.
// Yalnızca 'Kişiler' sayfasında kayıtlı adreslere gönderilir.
// ---------------------------------------------------------------------------

function kisilerOku_() {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(SAYFALAR.kisiler);
  if (!sh) throw new Error("'Kişiler' sayfası bulunamadı.");
  var son = sh.getLastRow();
  return { sh: sh, satirlar: son < 2 ? [] : sh.getRange(2, 1, son - 1, 6).getValues() };
}

function mesajGonder_(g) {
  var ad = String(g.ad || '').trim();
  var konu = String(g.konu || '').trim();
  var metin = String(g.metin || '').trim();
  if (!ad || !konu || !metin) return { ok: false, hata: 'Kişi, konu ve mesaj gerekli.' };
  var k = kisilerOku_(), kisi = null;
  k.satirlar.forEach(function (r) { if (String(r[0]).trim() === ad) kisi = r; });
  if (!kisi) return { ok: false, hata: ad + " 'Kişiler' listesinde yok." };
  var eposta = String(kisi[3]).trim();
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(eposta)) {
    return { ok: false, hata: ad + ' için geçerli e-posta adresi yok.' };
  }
  if (MailApp.getRemainingDailyQuota() < 1) {
    return { ok: false, hata: 'Günlük e-posta gönderim kotası doldu.' };
  }
  MailApp.sendEmail({ to: eposta, subject: konu, body: metin, name: 'Ramazan Kocabaş' });
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var log = ss.getSheetByName(SAYFALAR.mesajKaydi);
  if (!log) {
    log = ss.insertSheet(SAYFALAR.mesajKaydi);
    log.appendRow(['Zaman', 'Kanal', 'Kime', 'Adres', 'Konu', 'Mesaj']);
  }
  log.appendRow([new Date(), 'E-posta', ad, eposta, konu, metin]);
  return { ok: true };
}

function kisiGuncelle_(g) {
  var ad = String(g.ad || '').trim();
  if (!ad) return { ok: false, hata: 'Kişi adı gerekli.' };
  var k = kisilerOku_();
  for (var i = 0; i < k.satirlar.length; i++) {
    if (String(k.satirlar[i][0]).trim() !== ad) continue;
    if (g.telefon !== undefined) {
      k.sh.getRange(i + 2, 3).setNumberFormat('@').setValue(String(g.telefon).trim());
    }
    if (g.eposta !== undefined) k.sh.getRange(i + 2, 4).setValue(String(g.eposta).trim());
    return { ok: true };
  }
  var bas = k.sh.getLastRow() + 1;
  k.sh.getRange(bas, 3).setNumberFormat('@');
  k.sh.getRange(bas, 1, 1, 6).setValues([[ad, String(g.birim || ''),
    String(g.telefon || ''), String(g.eposta || ''), String(g.anahtar || ad), '']]);
  return { ok: true };
}

/** Kişi olayını Olumlu (düzeltildi) / Olumsuz olarak işaretler. */
function olayDurumu_(g) {
  var kimlik = String(g.kimlik || '').trim();
  var durum = g.durum === 'Olumlu' ? 'Olumlu' : 'Olumsuz';
  if (!kimlik) return { ok: false, hata: 'Olay kimliği gerekli.' };
  var sh = SpreadsheetApp.openById(OZEL_DOSYA_ID).getSheetByName(OZEL_SAYFALAR.kisiOlaylari.ad);
  if (!sh) return { ok: false, hata: "'Kişi_Olaylar' sayfası bulunamadı." };
  var son = sh.getLastRow();
  if (son < 2) return { ok: false, hata: 'Olay bulunamadı.' };
  var v = sh.getRange(2, 9, son - 1, 1).getValues();
  for (var i = 0; i < v.length; i++) {
    if (String(v[i][0]).trim() !== kimlik) continue;
    sh.getRange(i + 2, 6).setValue(durum);
    sh.getRange(i + 2, 7).setValue(durum === 'Olumlu'
      ? Utilities.formatDate(new Date(), TZ_, 'dd.MM.yyyy') : '');
    return { ok: true };
  }
  return { ok: false, hata: 'Olay bulunamadı.' };
}

/** Elle deneme: Apps Script editöründe çalıştırıp günlüğe bakın. */
function esitleDene() {
  Logger.log(JSON.stringify(esitle_()));
}


// ---------------------------------------------------------------------------
// FORMEN BİLDİRİM FORMU: yanıtlar tarım kaydına çevrilir (okuma anında; tabloya
// kopyalanmaz). KVKK: formda kişi bilgisi toplanmaz; not alanlarındaki olası
// kişi adları uygulamada raporlanmadan önce ayıklanır.
// ---------------------------------------------------------------------------

function formBildirimleri_() {
  var sh;
  try {
    var t = SpreadsheetApp.openById(FORM_TABLO_ID);
    sh = t.getSheets().filter(function (x) {
      return x.getLastColumn() > 0 &&
        x.getRange(1, 1, 1, x.getLastColumn()).getValues()[0].indexOf('Çiftlik') >= 0;
    })[0];
  } catch (e) {
    return [];
  }
  if (!sh || sh.getLastRow() < 2) return [];
  var v = sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getValues();
  // Formda aynı başlık birden çok kez geçer (1. iş, 2. iş…): her başlığın
  // sütunları sırayla tutulur, n. iş n. sütundan okunur.
  var b = {};
  v[0].forEach(function (h, i) {
    var a = String(h).trim();
    (b[a] = b[a] || []).push(i);
  });
  function deger(x) {
    return x instanceof Date ? x : String(x === null || x === undefined ? '' : x).trim();
  }
  // n verilmezse: aynı başlıklı sütunlardan ilk dolu olan (form yeniden
  // düzenlendiğinde eski sütunlar tabloda kalır).
  function al(r, ad, n) {
    var s = b[ad];
    if (!s) return '';
    if (n !== undefined) return s[n] === undefined ? '' : deger(r[s[n]]);
    for (var i = 0; i < s.length; i++) {
      var x = deger(r[s[i]]);
      if (x !== '') return x;
    }
    return '';
  }
  function sayi(x) {
    var n = parseFloat(String(x).replace(',', '.'));
    return isNaN(n) ? '' : String(Math.round(n * 100) / 100).replace('.', ',');
  }
  var isAdet = (b['İş türü'] || []).length;
  var mAdet = (b['Hareket'] || []).length;
  var sonuc = [];
  for (var k = 1; k < v.length; k++) {
    var r = v[k];
    var tarih = al(r, 'Tarih (bugünden farklıysa)');
    if (!(tarih instanceof Date)) tarih = al(r, 'Tarih');
    if (!(tarih instanceof Date)) tarih = al(r, 'Zaman damgası');
    if (!(tarih instanceof Date)) continue;
    var ciftlik = al(r, 'Çiftlik');
    if (!ciftlik) continue;
    // Sedef Hanım kontrolü: reddedilen kullanılmaz, işaretlenmemiş "bekliyor"
    var kontrol = al(r, 'Kontrol durumu');
    if (kontrol === 'Reddedildi') continue;
    var kaynak = kontrol === 'Onaylandı' ? 'Form' : 'Form-Bekliyor';

    for (var n = 0; n < isAdet; n++) {
      var is = al(r, 'İş türü', n), urun = al(r, 'Ürün', n);
      var dk = sayi(al(r, 'Yapılan alan (dekar)', n));
      if (!is || !dk) continue;
      var etiket = is === 'Ekim' ? (urun && urun !== 'Diğer' ? urun + ' ekimi' : 'Ekim')
        : is + (urun && urun !== 'Diğer' && is !== 'Şeker pancarı sökümü' ? ' – ' + urun : '');
      var metin = etiket + ': ' + dk + ' dekar';
      if (al(r, 'Pivot / parsel', n)) metin += ' (' + al(r, 'Pivot / parsel', n) + ')';
      if (al(r, 'İş durumu', n) === 'Tamamlandı') metin += ', tamamlandı';
      if (al(r, 'Faaliyet notu', n)) metin += '; ' + al(r, 'Faaliyet notu', n);
      sonuc.push([tarih, ciftlik, metin.replace(/[\r\n]+/g, ' '), kaynak]);
    }

    for (var m = 0; m < mAdet; m++) {
      var hareket = al(r, 'Hareket', m);
      var miktar = sayi(al(r, 'Miktar', m));
      if (!hareket || !miktar) continue;
      var giris = hareket.indexOf('Giriş') === 0;
      var yer = al(r, 'Nereden / nereye', m);
      var yerMetin = yer === 'Dış tedarik' ? 'dış tedarik'
        : yer === 'Diğer' || !yer ? 'diğer'
        : yer + (giris ? ' çiftliğinden' : ' çiftliğine');
      var mm = (giris ? 'Malzeme girişi: ' : 'Malzeme çıkışı: ') + miktar + ' ' +
        al(r, 'Birim', m) + ' ' + al(r, 'Malzeme adı / çeşit', m) + ' (' + yerMetin + ')';
      if (al(r, 'Belge no', m)) mm += '; Belge no: ' + al(r, 'Belge no', m);
      if (al(r, 'Malzeme notu', m)) mm += '; ' + al(r, 'Malzeme notu', m);
      sonuc.push([tarih, ciftlik, mm.replace(/[\r\n]+/g, ' '), kaynak]);
    }
  }
  return sonuc;
}

// ---------------------------------------------------------------------------
// Bakım Onarım Kayıtları (ayrı tablo, salt okunur). Sütunlar başlık adına göre
// okunur; tabloya sonradan sütun eklense de sıra bozulmaz. Tabloda kişi adı
// yoktur ("Bildiren" görevdir); başka sütun eklenirse uygulamaya gönderilmez.
// ---------------------------------------------------------------------------

function bakimOnarimOku_(tz) {
  // Ana tablo ve yeni yıl dosyaları ("Bakım Onarım Kayıtları 2027" …); aynı sütun adlarıyla okunur.
  var l = bakimOnarimTablo_(BAKIM_TABLO_ID, tz);
  yilSablonlari_('Bakım Onarım Kayıtları ').forEach(function (d) { l = l.concat(bakimOnarimTablo_(d.id, tz)); });
  return l;
}

function bakimOnarimTablo_(id, tz) {
  var sh;
  try {
    var t = SpreadsheetApp.openById(id);
    sh = t.getSheetByName('Kayıtlar') || t.getSheets()[0];
  } catch (e) {
    return [];
  }
  if (!sh || sh.getLastRow() < 2) return [];
  var v = sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getValues();
  var bas = v[0].map(function (h) { return String(h).trim(); });
  var alanlar = ['Kayıt No', 'Bildirim zamanı', 'Çiftlik', 'Bildiren', 'Makine / ekipman',
    'İşlem türü', 'Çalışma saati / km', 'Yapılan iş', 'Kullanılan malzeme / yedek parça',
    'Tedarik durumu', 'Servis', 'Durum', 'Onay', 'Onay zamanı'];
  var sut = alanlar.map(function (a) { return bas.indexOf(a); });
  function metin(x, zamanli) {
    if (x instanceof Date) return Utilities.formatDate(x, tz, zamanli ? 'dd.MM.yyyy HH:mm' : 'dd.MM.yyyy');
    return String(x === null || x === undefined ? '' : x).replace(/[\r\n]+/g, ' ').trim();
  }
  var sonuc = [];
  for (var k = 1; k < v.length; k++) {
    var r = v[k];
    var satir = sut.map(function (i, n) {
      if (i < 0) return '';
      var x = r[i];
      if (n === 12) return x === true || /^(TRUE|EVET)$/i.test(String(x).trim()) ? 'Evet' : '';  // onay kutusu ya da 2027 listesindeki "Evet"
      return metin(x, n === 1 || n === 13);
    });
    // Çiftlik: eski form sürümünde "Bakım Onarım" seçeneği de yazılıyordu
    satir[2] = satir[2].split(',').map(function (c) { return c.trim(); })
      .filter(function (c) { return c && c !== 'Bakım Onarım'; }).join(', ');
    if (!satir[4] && !satir[7]) continue; // makine ve yapılan iş boşsa kayıt değil
    sonuc.push(satir);
  }
  return sonuc;
}


/**
 * Uygulamada oluşturulan haftalık rapor PDF'ini "Haftalık Faaliyet Raporları"
 * klasörüne kaydeder. Her hafta için tek dosya tutulur: dosya varsa içeriği
 * güncellenir (Drive eski içeriği "Sürümleri yönet" altında saklar), yoksa
 * oluşturulur. İçerik aynıysa hiçbir şey yapılmaz.
 * Gerekli: Hizmetler → Drive API (gelişmiş hizmet).
 * KVKK: PDF'te kişi adı bulunmaz; klasör kimseyle paylaşılmaz.
 */
// ÇKS belgeleri (Tarla Haritası): uygulamadan fotoğraf ya da dosya olarak
// yüklenir; "ÇKS Belgeleri" klasörüne konur. Belgedeki parseller ayrı bir
// görevle okunup 'ÇKS_Parseller' sayfasına yazılır (kişisel bilgi alınmaz).
var CKS_KLASOR_ID = '1ghie0n4Hr8-_ANfo-v-9M0m8qNTr2zkD';

// Ekim planı ve resmî parsel kaynakları (salt okunur; yalnızca alan/ürün/ada-parsel okunur).
var EKIM_PLANI_ID = '1uNlVzsbJOh8n9-8g_0NwBsSioPapVGeBRWlp5niY00c';
var TARIM_FAALIYET_ID = '1jeeLe8VF06l_a_JdcS1eF8n8yDGsgEPlIcjO4Y5T7u8';

/** Tarımsal Faaliyet dosyası › "ÇİFTLİK BAZINDA" sayfası (A:M) ve "ÜRÜN BAZINDA" başlığı.
 * Kişi bilgisi içermez; 30 dakika önbellekte tutulur. */
function tarimsalUretimOku_() {
  return onbellekli_('tarimsalUretim_v1', 1800, function () {
    var ss = SpreadsheetApp.openById(TARIM_FAALIYET_ID);
    var sh = ss.getSheetByName('ÇİFTLİK BAZINDA');
    if (!sh || sh.getLastRow() < 3) return null;
    var v = sh.getRange(1, 1, sh.getLastRow(), 13).getValues().map(function (r) {
      return r.map(function (x) { return x instanceof Date ? '' : x; });
    });
    var ub = ss.getSheetByName('ÜRÜN BAZINDA');
    return { dosya: ss.getName(), urunBasligi: ub ? String(ub.getRange(1, 1).getValue()) : '', satirlar: v };
  });
}

// ---------------------------------------------------------------------------
// ÜRÜN TAKİBİ: ekilen her ürünün teslimat / satış hareketleri.
// Kaynaklar (otomatik):
//   • Drive'da adında "TarKop" geçen .xlsx dosyaları → Şeker Pancarı (Konya Şeker)
//   • Patates fire bilgilendirme tablosu › LİSTE → Patates (bedele esas kg, fiyat, nakliye)
// Kaynak (elle): rapor tablosundaki "Ürün_Teslimatları" sayfası — uygulamadan girilir.
// Çıktı günlük toplamlardır. KVKK: plaka, satıcı no, şoför ve kişi adı okunmaz/gönderilmez.
var PATATES_FIRE_ID = '1JCn4ud7xVIiqotJSyDpm7_QqTN0fo3WfQIwK82cCcXE';
var TESLIMAT_SAYFASI = 'Ürün_Teslimatları';
var TESLIMAT_BASLIK = ['Tarih', 'Çiftlik', 'Ürün', 'Teslim edilen (kg)', 'Kesinti / fire (kg)',
  'Bedele esas (kg)', 'Alıcı / depo', 'Birim fiyat (TL/kg)', 'Açıklama', 'Kayıt tarihi', 'Durum'];

function xmlMetin_(x) {
  return String(x).replace(/<[^>]+>/g, '').replace(/&lt;/g, '<').replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&amp;/g, '&');
}

/** xlsx (zip) → her sayfa için [{A: değer, B: …}] satırları. */
function xlsxSatirlari_(blob) {
  var dosyalar = {};
  Utilities.unzip(blob.setContentType('application/zip')).forEach(function (x) {
    var a = x.getName();
    if (a === 'xl/sharedStrings.xml' || /^xl\/worksheets\/sheet\d+\.xml$/.test(a)) dosyalar[a] = x.getDataAsString('UTF-8');
  });
  var paylasilan = [], m, re = /<si>([\s\S]*?)<\/si>/g;
  while ((m = re.exec(dosyalar['xl/sharedStrings.xml'] || ''))) {
    var t = '', m2, re2 = /<t[^>]*>([\s\S]*?)<\/t>/g;
    while ((m2 = re2.exec(m[1]))) t += m2[1];
    paylasilan.push(xmlMetin_(t));
  }
  return Object.keys(dosyalar).sort().filter(function (a) { return a.indexOf('worksheets') > 0; }).map(function (ad) {
    var satirlar = [], mr, reR = /<row[^>]*>([\s\S]*?)<\/row>/g;
    while ((mr = reR.exec(dosyalar[ad]))) {
      var h = {}, mc, reC = /<c r="([A-Z]+)\d+"([^>]*?)(?:\/>|>([\s\S]*?)<\/c>)/g;
      while ((mc = reC.exec(mr[1]))) {
        var tip = (/t="(\w+)"/.exec(mc[2]) || [])[1], ic = mc[3] || '', vm = /<v>([\s\S]*?)<\/v>/.exec(ic);
        h[mc[1]] = tip === 's' ? (vm ? paylasilan[Number(vm[1])] : '')
          : tip === 'inlineStr' ? xmlMetin_((/<t[^>]*>([\s\S]*?)<\/t>/.exec(ic) || [])[1] || '')
          : (tip === 'str' || tip === 'b') ? (vm ? xmlMetin_(vm[1]) : '')
          : (vm ? Number(vm[1]) : '');
      }
      satirlar.push(h);
    }
    return satirlar;
  });
}

/** Polar değeri dosyada 1741 / "1.73" / 181 gibi farklı yazılıyor → % 17,41 / 17,3 / 18,1. */
function polarDuzelt_(v) {
  var p = typeof v === 'number' ? v : Number(String(v).replace(',', '.'));
  if (!(p > 0)) return null;
  while (p >= 100) p /= 10;
  if (p < 10) p *= 10;
  return Math.round(p * 100) / 100;
}

/** Günlük toplam anahtarı: ürün|çiftlik|kaynak|tarih. */
function teslimatTopla_(g, k) {
  var a = [k.urun, k.ciftlik, k.kaynak, k.tarih].join('|');
  var x = g[a];
  if (!x) x = g[a] = { urun: k.urun, ciftlik: k.ciftlik, kaynak: k.kaynak, alici: k.alici || '', tarih: k.tarih,
    sefer: 0, teslim: 0, net: 0, fiyat: null, tutar: 0, ekGelir: 0, polarT: 0, polarN: 0, kantar: 0, tahmini: !!k.tahmini };
  x.sefer += k.sefer || 1;
  x.teslim += k.teslim || 0;
  x.net += k.net || 0;
  if (k.fiyat) { x.fiyat = k.fiyat; x.tutar += (k.net || 0) * k.fiyat; }
  x.ekGelir += k.ekGelir || 0;
  if (k.polar) { x.polarT += k.polar * (k.net || 0); x.polarN += k.net || 0; }
  x.kantar += k.kantar || 0;
}

/**
 * Bir TarKop xlsx dosyasındaki tartım satırları. Tablo başlığı (Tarih + Tartım No + Net Miktar) her sayfada
 * herhangi bir satırda olabilir; başlık satırında ya da üstündeki iki satırda geçen çiftlik adı tabloya,
 * çiftlik adı veya "kantar" yazan ek sütun çiftlik kantarına atanır. Plaka ve satıcı no okunmaz (KVKK).
 */
function tarkopTablolari_(blob) {
  var out = [], CIFT = /(ASLIM|ŞEKER\s*SÜT|ŞEKERSÜT|FETHİYE|TAŞAĞIL|ORMANLIK|FİDANLIK)/;
  xlsxSatirlari_(blob).forEach(function (satirlar) {
    var s = null;
    for (var i = 0; i < satirlar.length; i++) {
      var h = satirlar[i], yeni = {}, baslikVar = false;
      Object.keys(h).forEach(function (k) {
        var x = String(h[k]).toLocaleLowerCase('tr').trim();
        if (x === 'tarih') { yeni.tarih = k; baslikVar = true; }
        else if (x.indexOf('tartım no') === 0) yeni.tartim = k;
        else if (x.indexOf('net miktar') === 0) yeni.net = k;
        else if (x.indexOf('fabpolar') === 0) yeni.polar = k;
        else if (x.indexOf('fireli miktar') === 0) yeni.fireli = k;
      });
      if (yeni.tarih && yeni.tartim && yeni.net) {
        yeni.ciftlik = '';
        var tanimli = {};
        [yeni.tarih, yeni.tartim, yeni.net, yeni.polar, yeni.fireli].forEach(function (k) { if (k) tanimli[k] = 1; });
        // Önce başlık satırı, sonra üstündeki satırlar (en yakın bilgi geçerli).
        for (var j = i; j >= Math.max(0, i - 2); j--) {
          Object.keys(satirlar[j]).forEach(function (k) {
            var x = String(satirlar[j][k]), ust = x.toLocaleUpperCase('tr'), m = CIFT.exec(ust);
            if (m && !yeni.ciftlik) yeni.ciftlik = ciftlikAdi_(m[1].toLocaleLowerCase('tr'));
            if (!yeni.kantar && k !== 'A' && !tanimli[k] && !/portal/i.test(x) && (m || /kantar/i.test(x)) && !/kantar adı/i.test(x)) yeni.kantar = k;
          });
        }
        s = yeni;
        continue;
      }
      if (baslikVar) { s = null; continue; } // tartım tablosu olmayan başka bir tablo başladı
      if (!s) continue;
      var tn = h[s.tartim], tr = h[s.tarih];
      if (typeof tn !== 'number' || typeof tr !== 'number') continue;
      out.push({ tartim: tn, tarih: tr, net: h[s.net], fireli: s.fireli ? h[s.fireli] : null, polar: s.polar ? h[s.polar] : null,
        kantar: s.kantar ? h[s.kantar] : null, ciftlik: s.ciftlik });
    }
  });
  return out;
}

/**
 * Pancar teslimatı: portaldan indirilen TarKop dosyası sezonun tamamını kümülatif içerdiği için yalnızca
 * Drive'a en son yüklenen dosya okunur (eski sürümler toplanmaz). Adında "karşılaştırma" geçen çalışma
 * dosyalarından yalnızca tartım no eşleşmesiyle çiftlik ve çiftlik kantarı bilgisi alınır.
 */
function tarkopOku_(g, kaynaklar) {
  var dosyalar = [], it = DriveApp.searchFiles("title contains 'TarKop' and trashed = false");
  while (it.hasNext()) {
    var f = it.next();
    if (!/\.xlsx$/i.test(f.getName()) || f.getMimeType() === 'application/vnd.google-apps.shortcut') continue;
    dosyalar.push(f);
  }
  if (!dosyalar.length) return;
  var yardimci = function (f) { return /karşılaştırma|karsilastirma/i.test(f.getName()); };
  var adaylar = dosyalar.filter(function (f) { return !yardimci(f); });
  if (!adaylar.length) adaylar = dosyalar.slice();
  adaylar.sort(function (a, b) { return b.getDateCreated().getTime() - a.getDateCreated().getTime(); });
  var ana = adaylar[0];

  var ek = {};
  dosyalar.forEach(function (f) {
    if (f.getId() === ana.getId()) return;
    var n = 0;
    tarkopTablolari_(f.getBlob()).forEach(function (r) {
      var e = ek[r.tartim] || (ek[r.tartim] = {});
      if (r.ciftlik) { e.ciftlik = r.ciftlik; n++; }
      if (typeof r.kantar === 'number' && r.kantar > 0) e.kantar = r.kantar;
    });
    kaynaklar.push({ ad: f.getName() + ' (yalnızca çiftlik ve kantar eşleştirmesi)', urun: 'Şeker Pancarı', ciftlik: '', satir: n,
      guncelleme: Utilities.formatDate(f.getLastUpdated(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm') });
  });

  var adCiftlik = (/(ASLIM|ŞEKER\s*SÜT|ŞEKERSÜT|FETHİYE|TAŞAĞIL|ORMANLIK|FİDANLIK)/i.exec(ana.getName()) || [])[1];
  // Aynı tartım no birden fazla satırda gelebilir (bir sefer iki parçaya bölünmüş): net miktarlar toplanır,
  // sefer ve fireli miktar bir kez sayılır. Birebir aynı satırlar yalnızca bir kez alınır.
  var tartimlar = {}, sira = [];
  tarkopTablolari_(ana.getBlob()).forEach(function (r) {
    var x = tartimlar[r.tartim];
    if (!x) { x = tartimlar[r.tartim] = { r: r, netler: {}, net: 0, fireli: 0 }; sira.push(r.tartim); }
    var nk = String(r.net);
    if (!x.netler[nk] && typeof r.net === 'number') { x.netler[nk] = 1; x.net += r.net; }
    if (typeof r.fireli === 'number' && r.fireli > x.fireli) x.fireli = r.fireli;
  });
  var say = 0;
  sira.forEach(function (tn) {
    var x = tartimlar[tn], r = { tartim: tn, tarih: x.r.tarih, net: x.net, fireli: x.fireli || null, polar: x.r.polar,
      kantar: x.r.kantar, ciftlik: x.r.ciftlik };
    say++;
    var e = ek[r.tartim] || {};
    var ciftlik = r.ciftlik || e.ciftlik || (adCiftlik ? ciftlikAdi_(adCiftlik) : 'Çiftlik belirtilmemiş');
    var t = Utilities.formatDate(new Date(Date.UTC(1899, 11, 30) + Math.round(r.tarih) * 86400000), 'UTC', 'yyyy-MM-dd');
    // Dosyada miktarlar ton; kg'a çevrilir. Çiftlik kantarı kg.
    var net = typeof r.net === 'number' ? r.net * 1000 : 0;
    var fireli = typeof r.fireli === 'number' ? r.fireli * 1000 : net;
    var kantar = typeof r.kantar === 'number' ? r.kantar : (e.kantar || 0);
    teslimatTopla_(g, { urun: 'Şeker Pancarı', ciftlik: ciftlik, kaynak: 'TarKop', alici: 'Konya Şeker',
      tarih: t, teslim: fireli, net: net, polar: polarDuzelt_(r.polar), kantar: kantar });
  });
  kaynaklar.unshift({ ad: ana.getName() + ' (güncel portal dosyası)', urun: 'Şeker Pancarı', ciftlik: '', satir: say,
    guncelleme: Utilities.formatDate(ana.getLastUpdated(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm') });
}

function patatesOku_(g, kaynaklar) {
  var ss = SpreadsheetApp.openById(PATATES_FIRE_ID);
  var sh = ss.getSheetByName('LİSTE');
  if (!sh || sh.getLastRow() < 3) return;
  var v = sh.getRange(1, 1, sh.getLastRow(), Math.max(sh.getLastColumn(), 22)).getDisplayValues();
  var bi = v.findIndex(function (r) { return /tartım no/i.test(r[0]); });
  if (bi < 0) return;
  var h = v[bi].map(function (x) { return String(x).toLocaleLowerCase('tr').trim(); });
  function sut(re) { return h.findIndex(function (x) { return re.test(x); }); }
  var c = { tarih: sut(/tartım tarihi/), fiyat: sut(/^fiyat/), bolge: sut(/bölge/), teslim: sut(/fireli kg/),
    net: sut(/bedele esas/), nakKg: sut(/^nakliye kg/), nakFiyat: sut(/^nakliye tl/) };
  var say = 0;
  for (var r = bi + 1; r < v.length; r++) {
    var x = v[r], m = /(\d{2})\.(\d{2})\.(\d{4})/.exec(x[c.tarih] || '');
    var net = sayi_(x[c.net]);
    if (!m || net === '' || !x[0]) continue;
    say++;
    var fiyat = sayi_(x[c.fiyat]), nk = c.nakKg >= 0 ? sayi_(x[c.nakKg]) : '', nf = c.nakFiyat >= 0 ? sayi_(x[c.nakFiyat]) : '';
    teslimatTopla_(g, { urun: 'Patates', ciftlik: ciftlikAdi_(x[c.bolge] || 'Taşağıl'), kaynak: 'Patates fire listesi',
      alici: 'Konya Şeker', tarih: m[3] + '-' + m[2] + '-' + m[1],
      teslim: sayi_(x[c.teslim]) || net, net: net, fiyat: fiyat || null,
      ekGelir: nk !== '' && nf !== '' ? nk * nf : 0 });
  }
  kaynaklar.push({ ad: ss.getName(), urun: 'Patates', ciftlik: 'Taşağıl', satir: say,
    guncelleme: Utilities.formatDate(DriveApp.getFileById(PATATES_FIRE_ID).getLastUpdated(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm') });
}

function elleTeslimatOku_(g, kaynaklar, elle) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName(TESLIMAT_SAYFASI);
  if (!sh || sh.getLastRow() < 2) return;
  var tz = ss.getSpreadsheetTimeZone() || 'Europe/Istanbul';
  var v = sh.getRange(2, 1, sh.getLastRow() - 1, TESLIMAT_BASLIK.length).getValues(), say = 0;
  v.forEach(function (r, i) {
    if (r[10] === 'Silindi' || !(r[0] instanceof Date) || !r[2]) return;
    var net = sayi_(r[5]) !== '' ? sayi_(r[5]) : (sayi_(r[3]) || 0) - (sayi_(r[4]) || 0);
    say++;
    var tarih = Utilities.formatDate(r[0], tz, 'yyyy-MM-dd');
    elle.push([i + 2, tarih, ciftlikAdi_(r[1]), String(r[2]), sayi_(r[3]), sayi_(r[4]), net,
      String(r[6] || ''), sayi_(r[7]), String(r[8] || '')]);
    teslimatTopla_(g, { urun: String(r[2]), ciftlik: ciftlikAdi_(r[1]), kaynak: 'Uygulama girişi',
      alici: String(r[6] || ''), tarih: Utilities.formatDate(r[0], tz, 'yyyy-MM-dd'),
      teslim: sayi_(r[3]) || net, net: net, fiyat: sayi_(r[7]) || null });
  });
  if (say) kaynaklar.push({ ad: TESLIMAT_SAYFASI + ' (uygulamadan girilen)', urun: '', ciftlik: '', satir: say, guncelleme: '' });
}

function urunTeslimatlari_() {
  return onbellekli_('teslimat_v3', 600, function () {
    var g = {}, kaynaklar = [], hatalar = [], elle = [];
    [tarkopOku_, patatesOku_, elleTeslimatOku_].forEach(function (f) {
      try { f(g, kaynaklar, elle); } catch (e) { hatalar.push(String(e).slice(0, 200)); }
    });
    var satirlar = Object.keys(g).sort().map(function (k) {
      var x = g[k];
      return [x.urun, x.ciftlik, x.kaynak, x.alici, x.tarih, x.sefer, Math.round(x.teslim), Math.round(x.net),
        x.fiyat === null ? '' : x.fiyat, Math.round(x.tutar), Math.round(x.ekGelir),
        x.polarN ? Math.round(x.polarT / x.polarN * 100) / 100 : '', Math.round(x.kantar)];
    });
    return { satirlar: satirlar, elle: elle, kaynaklar: kaynaklar, hatalar: hatalar,
      okunma: Utilities.formatDate(new Date(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm') };
  });
}

/** Uygulamadan elle teslimat/satış kaydı ekler ya da kaydı "Silindi" yapar. Kişi adı tutulmaz. */
function teslimatKaydet_(g) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName(TESLIMAT_SAYFASI);
  if (!sh) {
    sh = ss.insertSheet(TESLIMAT_SAYFASI);
    sh.appendRow(TESLIMAT_BASLIK);
    sh.setFrozenRows(1);
  }
  var tz = ss.getSpreadsheetTimeZone() || 'Europe/Istanbul';
  CacheService.getScriptCache().remove('teslimat_v2');
  if (g.tur === 'teslimatSil') {
    var no = parseInt(g.satir, 10);
    if (!(no >= 2) || no > sh.getLastRow()) return { ok: false, hata: 'Kayıt bulunamadı.' };
    sh.getRange(no, 11).setValue('Silindi');
    return { ok: true, mesaj: 'Kayıt silindi.' };
  }
  var m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(g.tarih || ''));
  var urun = String(g.urun || '').slice(0, 60), cf = String(g.ciftlik || '').slice(0, 60);
  var teslim = sayi_(g.teslim), kesinti = sayi_(g.kesinti), fiyat = sayi_(g.fiyat);
  if (!m || !urun || !cf || !(teslim > 0)) return { ok: false, hata: 'Tarih, çiftlik, ürün ve teslim edilen miktar gerekli.' };
  if (kesinti !== '' && (kesinti < 0 || kesinti > teslim)) return { ok: false, hata: 'Kesinti miktarı hatalı.' };
  var net = teslim - (kesinti || 0);
  sh.appendRow([new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3])), cf, urun, teslim, kesinti === '' ? 0 : kesinti, net,
    String(g.alici || '').slice(0, 80), fiyat === '' ? '' : fiyat, String(g.aciklama || '').slice(0, 200),
    Utilities.formatDate(new Date(), tz, 'dd.MM.yyyy HH:mm'), 'Aktif']);
  return { ok: true, mesaj: urun + ' · ' + cf + ': ' + net + ' kg kaydedildi.' };
}

function onbellekli_(anahtar, sure, uret) {
  var c = CacheService.getScriptCache();
  var v = c.get(anahtar);
  if (v) { try { return JSON.parse(v); } catch (e) {} }
  var sonuc = uret();
  try { c.put(anahtar, JSON.stringify(sonuc), sure); } catch (e) {}
  return sonuc;
}

function ciftlikAdi_(x) {
  var t = String(x).replace(/çiftliği/ig, '').replace(/\s+/g, ' ').trim();
  var k = t.toLocaleLowerCase('tr');
  if (k.indexOf('şeker') === 0 || k.indexOf('fethiye') >= 0) return 'Şekersüt';
  if (k.indexOf('aslım') >= 0) return 'Aslım';
  // Ormanlık, Taşağıl çiftliğine ait alandır.
  if (k.indexOf('taşağıl') >= 0 || k.indexOf('camili') >= 0 || k.indexOf('ormanlık') >= 0) return 'Taşağıl';
  if (k.indexOf('fidanlık') >= 0) return 'Fidanlık';
  return t;
}

/** Ekim Planı dosyasındaki "YYYY TARIM PLANI" tabloları: [Yıl, Çiftlik, Ürün, Plan (da)]. */
function ekimPlaniOku_() {
  return onbellekli_('ekimPlani', 3600, function () {
    var ss = SpreadsheetApp.openById(EKIM_PLANI_ID);
    var sh = ss.getSheets()[0];
    var v = sh.getRange(1, 1, sh.getLastRow(), Math.max(sh.getLastColumn(), 27)).getDisplayValues();
    var yil = '', urunler = null, cikti = [];
    v.forEach(function (r) {
      var metin = r.join(' ');
      var m = metin.match(/(\d{4})\s+TARIM PLANI/i);
      if (m) { yil = m[1]; urunler = null; return; }
      if (!yil) return;
      var i = r.findIndex(function (h) { return /toplam dekar/i.test(h); });
      if (i >= 0) { urunler = r; return; }
      if (!urunler) return;
      var ad = r.filter(function (x) { return String(x).trim() !== ''; })[0] || '';
      if (!ad || /toplam/i.test(ad)) { if (/toplam/i.test(ad)) urunler = null; return; }
      urunler.forEach(function (u, j) {
        u = String(u).trim();
        if (!u || /toplam/i.test(u)) return;
        var n = sayi_(r[j]);
        if (n === '' || n === 0) return;
        cikti.push([yil, ciftlikAdi_(ad), /boş|ıslah/i.test(u) ? 'Boş / ıslah edilen' : u, n]);
      });
    });
    return cikti;
  });
}

/** Tarımsal Faaliyet › PARSEL: [Çiftlik, İlçe, Köy, Ada, Parsel, Alan (da), Ürün]. */
function resmiParsellerOku_() {
  return onbellekli_('resmiParsel', 3600, function () {
    var sh = SpreadsheetApp.openById(TARIM_FAALIYET_ID).getSheetByName('PARSEL');
    if (!sh) return [];
    var v = sh.getRange(1, 1, sh.getLastRow(), 6).getDisplayValues();
    var cikti = [];
    v.forEach(function (r) {
      if (!r[0] || !r[1] || /^(İLÇESİ|TOPLAM)/i.test(r[0]) || !r[3]) return;
      var alan = sayi_(r[4]);
      cikti.push([ciftlikAdi_(r[1]), r[0].trim(), r[1].trim(), r[2].trim(), r[3].trim(),
        alan === '' ? '' : alan, String(r[5]).replace(/\d+$/, '').trim()]);
    });
    return cikti;
  });
}

function urunAnahtari_(u) {
  var k = String(u).toLocaleLowerCase('tr').replace(/\(.*?\)/g, '').trim();
  if (k.indexOf('pancar') >= 0) return 'pancar';
  if (k.indexOf('mısır') >= 0) return 'mısır';
  if (k.indexOf('buğday') >= 0) return 'buğday';
  if (k.indexOf('arpa') >= 0) return 'arpa';
  if (k.indexOf('yonca') >= 0) return 'yonca';
  if (k.indexOf('patates') >= 0) return 'patates';
  return k;
}

/** Ekim_Alanları "Plan (da)" sütununu bu yılın ekim planıyla günceller; Ekilen sütununa dokunmaz.
 * Eşleşmeyen plan satırları eklenmez, nota yazılır. */
function ekimAlanlariEsitle_(ss, notlar) {
  var yil = String(new Date().getFullYear());
  var plan = ekimPlaniOku_().filter(function (r) { return r[0] === yil && !/boş/i.test(r[2]); });
  if (!plan.length) return 0;
  var sh = ss.getSheetByName(SAYFALAR.ekim);
  if (!sh || sh.getLastRow() < 2) return 0;
  var rg = sh.getRange(2, 1, sh.getLastRow() - 1, 3), v = rg.getValues(), say = 0;
  plan.forEach(function (p) {
    var i = v.findIndex(function (r) {
      return ciftlikAdi_(r[0]) === p[1] && urunAnahtari_(r[1]) === urunAnahtari_(p[2]);
    });
    if (i < 0) { notlar.push('Ekim planında olup Ekim_Alanları\'nda olmayan: ' + p[1] + ' / ' + p[2] + ' ' + p[3] + ' da'); return; }
    if (Number(v[i][2]) !== Number(p[3])) { v[i][2] = p[3]; say++; }
  });
  if (say) rg.setValues(v);
  return say;
}

// ---------------------------------------------------------------------------
// SEZON PARSELLERİ: her sezon / çiftlik / parsel için TEK satır (en güncel hali; geçmiş tutulmaz).
// Satırlar tabloda elle de düzeltilebilir; uygulama her yenilemede tablodan okur.
// Sütunlar: Sezon | Çiftlik | Parsel | Ürün | Tohum / çeşit | Alan (da) | Son değişiklik
// Bölünmüş parsellerde "Ürün" uygulamanın yazdığı parça metnidir (ör. Arpa:240+Buğday:240); tohum o metnin içindedir.
// Kişi adı tutulmaz.
// ---------------------------------------------------------------------------
var SP_SAYFA_ = 'Sezon_Parselleri';
var SP_BASLIK_ = ['Sezon', 'Çiftlik', 'Parsel', 'Ürün', 'Tohum / çeşit', 'Alan (da)', 'Son değişiklik'];

/** "Buğday#Altındane" → ['Buğday', 'Altındane']; parça metni ya da tohumsuz ürün olduğu gibi kalır. */
function spBol_(urun) {
  var m = /^([^#+@:\/]+)#([^#+@:\/]+)$/.exec(String(urun || '').trim());
  return m ? [m[1].trim(), m[2].trim()] : [String(urun || '').trim(), ''];
}

/** Tablodaki Ürün ve Tohum sütunlarından uygulamanın okuduğu ürün metni. */
function spBirlestir_(urun, tohum) {
  urun = String(urun || '').trim(); tohum = String(tohum || '').trim();
  if (!tohum || /[#+@:\/]/.test(urun)) return urun;
  return urun + '#' + tohum;
}

/** Sayfayı getirir; eski geçmişli düzende (Durum sütunu) ise her parselin son aktif kaydına indirger. */
function spSayfa_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName(SP_SAYFA_);
  if (!sh) {
    sh = ss.insertSheet(SP_SAYFA_);
    sh.getRange(1, 1, 1, SP_BASLIK_.length).setValues([SP_BASLIK_]).setFontWeight('bold');
    sh.setFrozenRows(1);
    return sh;
  }
  if (String(sh.getRange(1, 7).getValue()).trim() !== 'Durum') return sh;
  var kilit = LockService.getScriptLock();
  kilit.waitLock(20000);
  try {
    if (String(sh.getRange(1, 7).getValue()).trim() !== 'Durum') return sh;
    var son = sh.getLastRow(), v = son >= 2 ? sh.getRange(2, 1, son - 1, 7).getValues() : [];
    var tz = ss.getSpreadsheetTimeZone() || 'Europe/Istanbul', guncel = {}, sira = [];
    v.forEach(function (r) {
      var k = [r[0], r[1], r[2]].map(function (x) { return String(x).trim(); }).join('|');
      if (!r[0] || !r[2]) return;
      if (r[6] === 'Aktif') { if (!(k in guncel)) sira.push(k); guncel[k] = r; }
      else if (r[6] === 'Geri alındı') delete guncel[k];
    });
    var satirlar = sira.filter(function (k) { return guncel[k]; }).map(function (k) {
      var r = guncel[k], b = spBol_(r[3]);
      return [String(r[0]).trim(), String(r[1]).trim(), String(r[2]).trim(), b[0], b[1], r[4],
        r[5] instanceof Date ? Utilities.formatDate(r[5], tz, 'dd.MM.yyyy') : String(r[5] || '')];
    });
    satirlar.sort(function (a, b) {
      return a[0] < b[0] ? -1 : a[0] > b[0] ? 1 : a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : a[2].localeCompare(b[2], 'tr', { numeric: true });
    });
    sh.clear();
    sh.getRange(1, 1, 1, SP_BASLIK_.length).setValues([SP_BASLIK_]).setFontWeight('bold');
    if (satirlar.length) sh.getRange(2, 1, satirlar.length, SP_BASLIK_.length).setValues(satirlar);
    sh.setFrozenRows(1);
    // Eski düzende F sütunu tarih biçimliydi; alan sayı, son değişiklik tarih olarak gösterilsin.
    sh.getRange('F2:F').setNumberFormat('#,##0');
    sh.getRange('G2:G').setNumberFormat('dd.mm.yyyy');
    return sh;
  } finally {
    kilit.releaseLock();
  }
}

/** Uygulamaya giden biçim: [Sezon, Çiftlik, Parsel, Ürün(#tohum), Alan, Tarih, 'Aktif']. */
function sezonParselOku_(tz) {
  var sh;
  try { sh = spSayfa_(); } catch (e) { return []; }
  var son = sh.getLastRow();
  if (son < 2) return [];
  return sh.getRange(2, 1, son - 1, 7).getValues().filter(function (r) {
    return String(r[0]).trim() !== '' && String(r[2]).trim() !== '' && String(r[3]).trim() !== '';
  }).map(function (r) {
    return [String(r[0]).trim(), String(r[1]).trim(), String(r[2]).trim(), spBirlestir_(r[3], r[4]),
      // Hücre yanlışlıkla tarih biçimli olsa da alan sayı olarak gider.
      r[5] instanceof Date ? Math.round((r[5].getTime() - Date.UTC(1899, 11, 30)) / 864e5) : (r[5] === null ? '' : r[5]),
      r[6] instanceof Date ? Utilities.formatDate(r[6], tz, 'dd.MM.yyyy') : String(r[6] || ''), 'Aktif'];
  });
}

/** Tarla Haritası'nda bir parselin ürününü, tohumunu ve alanını kaydeder (satır varsa üzerine yazar)
 * ya da girişi geri alır (satırı siler). */
function sezonParsel_(g) {
  var sezon = String(g.sezon || '').trim().slice(0, 20), cf = String(g.ciftlik || '').trim().slice(0, 60),
    parsel = String(g.parsel || '').trim().slice(0, 80);
  if (!sezon || !cf || !parsel) return { ok: false, hata: 'Sezon, çiftlik ya da parsel eksik.' };
  var sh = spSayfa_(), kilit = LockService.getScriptLock();
  kilit.waitLock(20000);
  try {
    var son = sh.getLastRow(), satir = -1, eski = '';
    if (son >= 2) {
      var v = sh.getRange(2, 1, son - 1, 5).getValues();
      for (var i = v.length - 1; i >= 0; i--) {
        if (String(v[i][0]).trim() === sezon && String(v[i][1]).trim() === cf && String(v[i][2]).trim() === parsel) {
          satir = i + 2; eski = spBirlestir_(v[i][3], v[i][4]); break;
        }
      }
    }
    if (g.tur === 'sezonParselGeriAl') {
      if (satir > 0) sh.deleteRow(satir);
      // Yıllık icmaldeki aynası da silinir; yoksa sonraki eşitlemede geri eklenirdi.
      try { tiSil_(sezon, cf, parsel); } catch (e) { /* icmal yoksa önemli değil */ }
      return { ok: true, mesaj: 'Parsel girişi kaldırıldı.' };
    }
    // Bölünmüş parsel, tohum adı ve çizilen bölgeler için 400 karakter (uygulama sezonParselSiniri ile bilir).
    var urun = String(g.urun || '').slice(0, 400);
    if (!urun) return { ok: false, hata: 'Ürün eksik.' };
    // Yalnızca dekar değiştirilirken girilmiş tohum / çeşit adı korunur.
    var ec = /^([^#+@\/]+)#([^+@\/]+)$/.exec(eski.trim());
    if (String(g.cesitKoru) === '1' && ec && /^[^#+@\/]+$/.test(urun) && ec[1].trim() === urun.trim()) urun = urun.trim() + '#' + ec[2].trim();
    var alan = sayi_(g.alan);
    if (alan !== '' && alan < 0) return { ok: false, hata: 'Alan okunamadı.' };
    var tz = SpreadsheetApp.getActiveSpreadsheet().getSpreadsheetTimeZone() || 'Europe/Istanbul';
    var b = spBol_(urun), deger = [[sezon, cf, parsel, b[0], b[1], alan, Utilities.formatDate(new Date(), tz, 'dd.MM.yyyy HH:mm')]];
    if (satir > 0) sh.getRange(satir, 1, 1, 7).setValues(deger);
    else sh.appendRow(deger[0]);
    SpreadsheetApp.flush();
    // Yıllık tarım icmalindeki TARLA HARİTASI sayfası da hemen güncellenir (2027 ve sonrası).
    try { tarlaIcmalEsitle_(sezon); } catch (e) { /* icmal güncellenemezse saatlik eşitlemede yazılır */ }
    return { ok: true, urun: urun, mesaj: sezon + ' · ' + parsel + ': ' + b[0] + (b[1] ? ' · tohum: ' + b[1] : '') +
      (alan === '' ? '' : ' · ' + alan + ' da') + ' kaydedildi.' };
  } finally {
    kilit.releaseLock();
  }
}

/** ÇKS_Parseller'den uygulamada seçilen satırı siler (sezon, çiftlik, ada, parsel, ürün ve alan eşleşmeli). */
function cksSil_(g) {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('ÇKS_Parseller');
  if (!sh || sh.getLastRow() < 2) return { ok: false, hata: 'ÇKS kaydı bulunamadı.' };
  var v = sh.getRange(2, 1, sh.getLastRow() - 1, 7).getDisplayValues();
  function es(a, b) { return String(a).trim() === String(b || '').trim(); }
  function sayiEs(a, b) { var x = sayi_(a), y = sayi_(b); return x === y || (x !== '' && y !== '' && Math.abs(x - y) < 0.01); }
  for (var i = v.length - 1; i >= 0; i--) {
    var r = v[i];
    if (es(r[0], g.sezon) && es(r[1], g.ciftlik) && es(r[3], g.ada) && es(r[4], g.parsel) && es(r[5], g.urun) && sayiEs(r[6], g.alan)) {
      sh.deleteRow(i + 2);
      return { ok: true, mesaj: 'ÇKS kaydı silindi: ' + [g.ada && 'Ada ' + g.ada, g.parsel && 'Parsel ' + g.parsel].filter(String).join(' / ') };
    }
  }
  return { ok: false, hata: 'ÇKS kaydı bulunamadı (tabloda değişmiş olabilir).' };
}

// ---------------------------------------------------------------------------
// TARLA HARİTASI ↔ YILLIK TARIM İCMALİ (2027 ve sonrası)
// "TARIM GÜNLÜK İCMAL <yıl>" dosyasındaki "TARLA HARİTASI" sayfası, Tarla Haritası'nın
// <yıl-1>-<yıl> sezon kayıtlarının (Sezon_Parselleri) aynasıdır; iki yönlü eşitlenir:
//  • Haritada kaydedilen parsel anında sayfaya yazılır.
//  • Sayfada değiştirilen ya da eklenen satır, saatlik eşitlemede (ve Anlık güncellemede) haritaya geçer.
//  • Aynı parsel iki yerde de değiştiyse son eşitlemeden sonra haritada yapılan değişiklik geçerlidir.
//  • Sayfadan silinen satır haritadan silinmez (yanlışlıkla silmeye karşı); sonraki eşitlemede geri yazılır.
// KVKK: kişi adı yoktur; yalnızca çiftlik, parsel, ürün, tohum ve alan.
var TI_SAYFA_ = 'TARLA HARİTASI';
var TI_BASLIK_ = ['SEZON', 'ÇİFTLİK', 'PARSEL', 'ÜRÜN', 'TOHUM / ÇEŞİT', 'ALAN (da)', 'SON DEĞİŞİKLİK'];

function tiZaman_(x) {
  if (x instanceof Date) return x.getTime();
  var m = /^(\d{1,2})\.(\d{1,2})\.(\d{4})(?:\s+(\d{1,2}):(\d{2}))?/.exec(String(x || '').trim());
  return m ? new Date(+m[3], +m[2] - 1, +m[1], +(m[4] || 0), +(m[5] || 0)).getTime() : 0;
}

/** Tüm yıllık icmal dosyaları (2027 ve sonrası) için eşitler; [sezon] verilirse yalnızca o sezonun dosyası. Not listesi döner. */
function tarlaIcmalEsitle_(sezon) {
  var notlar = [];
  icmalDosyalari_().forEach(function (d) {
    if (d.yil === null || d.yil < ICMAL_YENI_DUZEN_YILI_) return;
    var s = (d.yil - 1) + '-' + d.yil;
    if (sezon && sezon !== s) return;
    try { notlar.push(tiDosyaEsitle_(d, s)); } catch (e) { notlar.push('Tarla haritası ' + s + ' icmale eşitlenemedi: ' + e); }
  });
  return notlar.filter(String);
}

function tiDosyaEsitle_(d, s) {
  var tz = 'Europe/Istanbul', simdi = Utilities.formatDate(new Date(), tz, 'dd.MM.yyyy HH:mm');
  var p = PropertiesService.getScriptProperties(), anahtar = 'TI_SON_' + d.id, sonEsitleme = Number(p.getProperty(anahtar) || 0);
  var ss = SpreadsheetApp.openById(d.id), sh = ss.getSheetByName(TI_SAYFA_);
  if (!sh) {
    sh = ss.insertSheet(TI_SAYFA_);
    sh.getRange(1, 1, 1, TI_BASLIK_.length).setValues([TI_BASLIK_]).setFontWeight('bold').setFontColor('#ffffff').setBackground('#3D7A55');
    sh.setFrozenRows(1);
    [70, 150, 170, 220, 140, 80, 120].forEach(function (w, i) { sh.setColumnWidth(i + 1, w); });
  }
  var sp = spSayfa_(), son = sp.getLastRow(), harita = {}, sira = [];
  var hv = son >= 2 ? sp.getRange(2, 1, son - 1, 7).getValues() : [];
  function k(cf, pr) { return String(cf).trim().toLocaleLowerCase('tr') + '|' + String(pr).trim().toLocaleLowerCase('tr'); }
  hv.forEach(function (r, i) { if (String(r[0]).trim() === s && String(r[2]).trim()) harita[k(r[1], r[2])] = { satir: i + 2, r: r }; });
  var degisen = 0, eklenen = 0;
  if (sh.getLastRow() >= 2) {
    sh.getRange(2, 1, sh.getLastRow() - 1, 7).getValues().forEach(function (r) {
      var cf = String(r[1]).trim(), pr = String(r[2]).trim(), ur = String(r[3]).trim();
      if (!cf || !pr || !ur) return;
      var alan = sayi_(r[5]), h = harita[k(cf, pr)];
      if (h) {
        var ayni = String(h.r[3]).trim() === ur && String(h.r[4]).trim() === String(r[4]).trim() && String(sayi_(h.r[5])) === String(alan);
        // Haritada son eşitlemeden sonra değiştiyse harita geçerlidir.
        if (ayni || tiZaman_(h.r[6]) + 60000 > sonEsitleme) return; // zaman dakika hassasiyetinde
        sp.getRange(h.satir, 4, 1, 4).setValues([[ur, String(r[4]).trim(), alan, simdi]]);
        degisen++;
      } else {
        sp.appendRow([s, cf, pr, ur, String(r[4]).trim(), alan, simdi]);
        eklenen++;
      }
    });
  }
  // Sayfayı haritanın güncel haliyle yeniden yaz.
  son = sp.getLastRow();
  var satirlar = (son >= 2 ? sp.getRange(2, 1, son - 1, 7).getValues() : []).filter(function (r) {
    return String(r[0]).trim() === s && String(r[2]).trim();
  }).map(function (r) {
    return [s, String(r[1]).trim(), String(r[2]).trim(), String(r[3]).trim(), String(r[4]).trim(), sayi_(r[5]),
      r[6] instanceof Date ? Utilities.formatDate(r[6], tz, 'dd.MM.yyyy') : String(r[6] || '')];
  }).sort(function (a, b) { return a[1] < b[1] ? -1 : a[1] > b[1] ? 1 : a[2].localeCompare(b[2], 'tr', { numeric: true }); });
  if (sh.getLastRow() >= 2) sh.getRange(2, 1, sh.getLastRow() - 1, 7).clearContent();
  if (satirlar.length) {
    sh.getRange(2, 1, satirlar.length, 7).setValues(satirlar);
    sh.getRange(2, 6, satirlar.length, 1).setNumberFormat('#,##0.##');
    sh.getRange(2, 7, satirlar.length, 1).setNumberFormat('@');
  }
  try { tiTarlaListesi_(ss, sp); } catch (e) { /* liste güncellenemezse eşitleme yine tamamdır */ }
  try { tiParselSayfasi_(ss, satirlar); } catch (e) { /* PARSEL sayfası güncellenemezse eşitleme yine tamamdır */ }
  p.setProperty(anahtar, String(Date.now()));
  return degisen || eklenen ? 'Tarla haritası ' + s + ': icmalden ' + degisen + ' parsel güncellendi, ' + eklenen + ' parsel eklendi' : '';
}

/** Haritada geri alınan parselin yıllık icmaldeki satırını siler. */
function tiSil_(sezon, cf, parsel) {
  icmalDosyalari_().forEach(function (d) {
    if (d.yil === null || d.yil < ICMAL_YENI_DUZEN_YILI_ || (d.yil - 1) + '-' + d.yil !== sezon) return;
    var sh = SpreadsheetApp.openById(d.id).getSheetByName(TI_SAYFA_);
    if (!sh || sh.getLastRow() < 2) return;
    var v = sh.getRange(2, 1, sh.getLastRow() - 1, 3).getValues();
    for (var i = v.length - 1; i >= 0; i--) {
      if (String(v[i][1]).trim().toLocaleLowerCase('tr') === cf.toLocaleLowerCase('tr') &&
          String(v[i][2]).trim().toLocaleLowerCase('tr') === parsel.toLocaleLowerCase('tr')) sh.deleteRow(i + 2);
    }
  });
}

/** İcmalin Listeler sayfasındaki tarla listeleri (Tarla Haritası'ndaki tüm sezonların parsel adları):
 * "Parsel (tümü)" ve her çiftlik için "Parsel – <ÇİFTLİK>". Formlarda ve açılır kutularda kullanılır. */
/** Haritadaki ürün yazımını PARSEL sayfasına çevirir: "Arpa:230+Buğday:230/140,50" → "ARPA 230 da + BUĞDAY 230 da". */
function tiUrunMetni_(ur) {
  var ozel = { 'silajlık mısır': 'MISIR SİLAJI', 'yağlık ayçiçeği': 'AYÇİÇEĞİ' };
  function ad(x) {
    var p = String(x).split('#'), a = p[0].trim();
    a = ozel[a.toLocaleLowerCase('tr')] || a.toLocaleUpperCase('tr');
    return p[1] ? a + ' (' + p[1].trim() + ')' : a;
  }
  var par = String(ur).replace(/\/[^+]*$/, '').trim().split('+');
  if (par.length < 2) return ad(par[0].replace(/:.*$/, ''));
  return par.map(function (x) { var m = x.split(':'); return ad(m[0]) + (m[1] ? ' ' + m[1].trim() + ' da' : ''); }).join(' + ');
}

/** İcmal › PARSEL: haritadaki her tarla bir satırdır. Alan ve ürün haritadan güncellenir, yeni tarla eklenir.
 *  İlçe, köy, ada, parsel ve açıklama elle girilir; bunlara dokunulmaz, satır silinmez. */
function tiParselSayfasi_(ss, satirlar) {
  var sh = ss.getSheetByName('PARSEL');
  if (!sh || !satirlar.length) return;
  var bas = sh.getRange(1, 1, 1, sh.getLastColumn()).getValues()[0].map(function (x) { return String(x).trim(); });
  var c = { cf: bas.indexOf('ÇİFTLİK'), tr: bas.indexOf('PARSEL / TARLA'), alan: bas.indexOf('ALAN (da)'), urun: bas.indexOf('ÜRÜN') };
  if (c.cf < 0 || c.tr < 0 || c.alan < 0 || c.urun < 0) return;
  var adlar = { 'Şekersüt': 'ŞEKERSÜT', 'Aslım': 'ASLIM', 'Taşağıl': 'TAŞAĞIL', 'Fidanlık': 'FİDANLIK' };
  function cfAd(x) { return adlar[ciftlikAdi_(x)] || String(x).trim().toLocaleUpperCase('tr'); }
  function k(cf, tr) { return cfAd(cf) + '|' + String(tr).trim().toLocaleLowerCase('tr'); }
  var n = sh.getLastRow() - 1, v = n > 0 ? sh.getRange(2, 1, n, bas.length).getValues() : [], yer = {}, yeni = [];
  v.forEach(function (r, i) { if (String(r[c.tr]).trim()) yer[k(r[c.cf], r[c.tr])] = i; });
  satirlar.forEach(function (s) {
    var i = yer[k(s[1], s[2])], urun = tiUrunMetni_(s[3]);
    if (i === undefined) {
      var r = bas.map(function () { return ''; });
      r[c.cf] = cfAd(s[1]); r[c.tr] = s[2]; r[c.alan] = s[5]; r[c.urun] = urun;
      yer[k(s[1], s[2])] = -1;
      yeni.push(r);
    } else if (i >= 0) { v[i][c.alan] = s[5]; v[i][c.urun] = urun; }
  });
  if (n > 0) {
    sh.getRange(2, c.alan + 1, n, 1).setValues(v.map(function (r) { return [r[c.alan]]; }));
    sh.getRange(2, c.urun + 1, n, 1).setValues(v.map(function (r) { return [r[c.urun]]; }));
  }
  if (yeni.length) sh.getRange(n + 2, 1, yeni.length, bas.length).setValues(yeni);
}

function tiTarlaListesi_(ss, sp) {
  var ls = ss.getSheetByName('Listeler');
  if (!ls || sp.getLastRow() < 2) return;
  var adlar = { 'Şekersüt': 'ŞEKERSÜT', 'Aslım': 'ASLIM', 'Taşağıl': 'TAŞAĞIL', 'Fidanlık': 'FİDANLIK' }, m = {}, tum = {};
  sp.getRange(2, 2, sp.getLastRow() - 1, 2).getValues().forEach(function (r) {
    var cf = adlar[ciftlikAdi_(r[0])], pr = String(r[1]).trim();
    if (!cf || !pr) return;
    (m[cf] = m[cf] || {})[pr] = true; tum[pr] = true;
  });
  function sirala(o) { return Object.keys(o).sort(function (a, b) { return a.localeCompare(b, 'tr', { numeric: true }); }); }
  var bas = ls.getRange(1, 1, 1, Math.max(ls.getLastColumn(), 1)).getValues()[0].map(function (x) { return String(x).trim(); });
  var sutunlar = [['Parsel (tümü)', sirala(tum)]].concat(Object.keys(adlar).map(function (k) { return ['Parsel – ' + adlar[k], sirala(m[adlar[k]] || {})]; }));
  sutunlar.forEach(function (x) {
    var c = bas.indexOf(x[0]) + 1;
    if (!c) { c = bas.length + 1; bas.push(x[0]); ls.getRange(1, c).setValue(x[0]); }
    var n = Math.max(ls.getLastRow(), 2);
    ls.getRange(2, c, n - 1, 1).clearContent();
    if (x[1].length) ls.getRange(2, c, x[1].length, 1).setValues(x[1].map(function (v) { return [v]; }));
  });
}
