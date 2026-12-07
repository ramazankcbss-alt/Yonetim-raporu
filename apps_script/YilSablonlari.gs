/**
 * Yıl şablonları (Drive › 2027 klasörü ve sonraki yıllar): birimlerin yeni yıl dosyaları adlarıyla bulunur.
 *   "SÜRÜ HAREKETLERİ <yıl>"        → sürü hareketleri (o yılın sayfası)
 *   "Bakım Onarım Kayıtları <yıl>"  → bakım onarım kayıtları
 *   "Fatura Listesi <yıl>"          → Mali Raporlar (gider ve gelir faturaları)
 *   "Sağlık Kayıtları <yıl>"        → hastalık ve ölüm sayıları
 *   "ÇİFTLİKLER : MALİYET TAKİP <yıl>" sade düzeni → maliyetTakipSadeCekirdek_
 * Yeni yıl için kod değişikliği gerekmez. Yıl dosyası varsa o yılın verisi yalnızca yıl dosyasından alınır
 * (eski ortak dosyadaki aynı yılın satırları sayılmaz); böylece iki dosyaya yazılan kayıt iki kez sayılmaz.
 * KVKK: yalnızca başlığı tanımlı sütunlar okunur; not / açıklama sütunları okunmaz. Kaynak dosyalara yazılmaz.
 */

/** Adı tam olarak verilen Google tablosunun kimliği (yoksa null). 10 dakika önbellekte. */
function yilSablonId_(ad) {
  var c = CacheService.getScriptCache(), k = 'ys_' + Utilities.base64EncodeWebSafe(ad).slice(0, 200), v = null;
  try { v = c.get(k); } catch (e) {}
  if (v) return v === '-' ? null : v;
  var id = null;
  try {
    var it = DriveApp.searchFiles("title = '" + ad.replace(/'/g, "\\'") + "' and mimeType = 'application/vnd.google-apps.spreadsheet' and trashed = false");
    var en = null;
    while (it.hasNext()) { var f = it.next(); if (!en || f.getLastUpdated() > en.getLastUpdated()) en = f; }
    if (en) id = en.getId();
  } catch (e) {}
  try { c.put(k, id || '-', 600); } catch (e) {}
  return id;
}

/** 2027'den gelecek yıla kadar, dosyası bulunan yıllar: [{yil, id}]. */
function yilSablonlari_(onEk) {
  var l = [], son = new Date().getFullYear() + 1;
  for (var y = 2027; y <= son; y++) { var id = yilSablonId_(onEk + y); if (id) l.push({ yil: y, id: id }); }
  return l;
}

/** Sayfanın başlık satırı (1. satır) ve verisi; başlıklar boşluk sadeleştirilmiş, büyük harf. */
function ysTablo_(ss, sayfa) {
  var sh = ss.getSheetByName(sayfa);
  if (!sh || sh.getLastRow() < 2) return null;
  var v = sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getValues();
  return { bas: v[0].map(ysBaslik_), satir: v.slice(1) };
}
function ysBaslik_(h) { return String(h || '').replace(/\s+/g, ' ').trim().toLocaleUpperCase('tr'); }

function ysSayi_(x) {
  if (typeof x === 'number') return x;
  var s = String(x === null || x === undefined ? '' : x).trim();
  if (!s) return null;
  s = s.replace(/\./g, '').replace(',', '.');
  var n = Number(s);
  return isNaN(n) ? null : n;
}

/** Tarih ya da "Ocak 2027" → [yıl, ay, gün]; gün yoksa 0. */
function ysTarih_(x) {
  if (x instanceof Date) return [x.getFullYear(), x.getMonth() + 1, x.getDate()];
  var s = String(x || '').trim(), m = s.match(/^(\d{1,2})[.\/](\d{1,2})[.\/](\d{4})/);
  if (m) return [+m[3], +m[2], +m[1]];
  m = s.toLocaleUpperCase('tr').match(/^(\S+)\s+(20\d\d)$/);
  if (m) {
    var a = MT_AYLAR_UST_.indexOf(m[1]) + 1;
    if (a) return [+m[2], a, 0];
  }
  return null;
}

// ---------------------------------------------------------------------------
// SAĞLIK KAYITLARI: "Hastalık ve Tedavi" ve "Ölüm" sayfaları → hastalık arşiviyle aynı biçimde sayılar.
// Çıktı satırı: [yıl, ay, gün, çiftlik, hayvan grubu, hastalık, sonuç, adet]. Bölme ve Not sütunları okunmaz.
var YS_SONUC_ = { 'TEDAVİ SÜRÜYOR': 'Tedavi (kalım)', 'İYİLEŞTİ': 'Tedavi (kalım)', 'KURUYA ÇIKARILDI': 'Kuru', 'KESİME AYRILDI': 'Kesim', 'İMHA': 'İmha' };
var YS_OLUM_NEDENI_ = { 'DOĞUM GÜÇLÜĞÜ': 'Güç doğum', 'KAZA / YARALANMA': 'Kırık/travma', 'ZEHİRLENME': 'Diğer', 'HASTALIK': 'Belirtilmemiş', 'BİLİNMİYOR': 'Belirtilmemiş' };

function saglikKayitOku_() {
  return onbellekli_('saglikKayit_v1', 1800, function () {
    var m = {};
    function ekle(t, cf, cins, hastalik, sonuc, adet) {
      if (!t || !cf || !cins || !adet || adet < 0) return;
      var k = [t[0], t[1], t[2], cf, cins, hastalik || 'Belirtilmemiş', sonuc].join('|');
      m[k] = (m[k] || 0) + Math.round(adet);
    }
    yilSablonlari_('Sağlık Kayıtları ').forEach(function (d) {
      var ss;
      try { ss = SpreadsheetApp.openById(d.id); } catch (e) { return; }
      var h = ysTablo_(ss, 'Hastalık ve Tedavi');
      if (h) {
        var i = function (ad) { return h.bas.indexOf(ad); };
        var iT = i('TARİH'), iC = i('ÇİFTLİK'), iG = i('HAYVAN GRUBU'), iH = i('HASTALIK'), iS = i('SONUÇ'), iA = i('HAYVAN SAYISI');
        h.satir.forEach(function (r) {
          var t = ysTarih_(r[iT]);
          if (!t || t[0] !== d.yil) return;
          var s = YS_SONUC_[ysBaslik_(r[iS])] || 'Tedavi (kalım)';
          var a = iA >= 0 ? ysSayi_(r[iA]) : null;
          ekle(t, String(r[iC] || '').trim(), String(r[iG] || '').trim(), String(r[iH] || '').trim(), s, a === null ? 1 : a);
        });
      }
      var o = ysTablo_(ss, 'Ölüm');
      if (o) {
        var j = function (ad) { return o.bas.indexOf(ad); };
        var jT = j('TARİH'), jC = j('ÇİFTLİK'), jG = j('HAYVAN GRUBU'), jN = j('NEDEN'), jH = j('HASTALIK (VARSA)'), jA = j('HAYVAN SAYISI');
        o.satir.forEach(function (r) {
          var t = ysTarih_(r[jT]);
          if (!t || t[0] !== d.yil) return;
          var hs = String(r[jH] || '').trim() || YS_OLUM_NEDENI_[ysBaslik_(r[jN])] || 'Belirtilmemiş';
          var a = jA >= 0 ? ysSayi_(r[jA]) : null;
          ekle(t, String(r[jC] || '').trim(), String(r[jG] || '').trim(), hs, 'Ölüm', a === null ? 1 : a);
        });
      }
    });
    return Object.keys(m).sort().map(function (k) {
      var p = k.split('|');
      return [+p[0], +p[1], +p[2], p[3], p[4], p[5], p[6], m[k]];
    });
  });
}

// ---------------------------------------------------------------------------
// FATURA LİSTESİ: yıl dosyasının gider ve gelir sayfaları, ana dosyanın sütun sırasına başlık adıyla taşınır.
// Yıl dosyasında o yılın en az bir satırı varsa ana dosyadaki aynı yılın satırları alınmaz.
function ysFaturaEkle_(ana, sayfa, tarihBasligi) {
  var dosyalar = yilSablonlari_('Fatura Listesi ');
  if (!dosyalar.length || !ana || !ana.length) return ana;
  var anaBas = ana[0].map(function (h) { return ysBaslik_(h).replace(/\s+/g, ' '); });
  var iTarihAna = anaBas.indexOf(ysBaslik_(tarihBasligi));
  var ek = [], yillar = {};
  dosyalar.forEach(function (d) {
    var t;
    try { t = ysTablo_(SpreadsheetApp.openById(d.id), sayfa); } catch (e) { return; }
    if (!t) return;
    var esle = anaBas.map(function (h) { return t.bas.indexOf(h); });
    var iT = t.bas.indexOf(ysBaslik_(tarihBasligi));
    t.satir.forEach(function (r) {
      var tr = ysTarih_(r[iT]);
      if (!tr || tr[0] !== d.yil) return;
      yillar[d.yil] = true;
      ek.push(esle.map(function (j) { return j < 0 ? '' : r[j]; }));
    });
  });
  if (!ek.length) return ana;
  var kalan = ana.slice(1).filter(function (r) {
    var tr = iTarihAna < 0 ? null : ysTarih_(r[iTarihAna]);
    return !(tr && yillar[tr[0]]);
  });
  return [ana[0]].concat(kalan, ek);
}

/** Fatura yıl dosyalarının değişiklik imzası (Mali Raporlar yeniden üretimi için). */
function ysFaturaImza_() {
  return yilSablonlari_('Fatura Listesi ').map(function (d) { return d.id + ':' + DriveApp.getFileById(d.id).getLastUpdated().getTime(); }).join('|');
}

// ---------------------------------------------------------------------------
// MALİYET TAKİP – sade düzen (2027 şablonu): her sayfa tek tablo, her satır bir ay. Çıktı 2026 okuyucusuyla aynı biçimdedir.
function mtSadeMi_(oku) { return !!(oku('Tarım Ekiliş Giderleri') || oku('Hayvancılık Giderleri')); }

function maliyetTakipSadeCekirdek_(oku, yil) {
  function tablo(ad) {
    var v = oku(ad);
    if (!v || v.length < 2) return [];
    var bas = v[0].map(ysBaslik_);
    return v.slice(1).map(function (r) {
      var o = {};
      bas.forEach(function (b, i) { if (b) o[b] = r[i]; });
      return o;
    });
  }
  function n(x) { var v = ysSayi_(x); return v === null ? null : Math.round(v * 100) / 100; }
  function ay(x) { return ysTarih_(x); }
  var hay = [];
  tablo('Hayvancılık Giderleri').forEach(function (r) {
    var t = ay(r['AY']), cf = String(r['ÇİFTLİK'] || '').trim();
    if (!t || !cf) return;
    var k = { ciftlik: cf, yil: t[0], ay: t[1], yem: n(r['YEM']), iscilik: n(r['İŞÇİLİK']), amortisman: n(r['AMORTİSMAN']), diger: n(r['DİĞER']),
      toplam: n(r['TOPLAM']), hayvan: n(r['HAYVAN SAYISI']) };
    if (k.toplam === null && (k.yem || k.iscilik || k.amortisman || k.diger)) k.toplam = Math.round(((k.yem || 0) + (k.iscilik || 0) + (k.amortisman || 0) + (k.diger || 0)) * 100) / 100;
    if (k.yem || k.iscilik || k.amortisman || k.diger || k.toplam || k.hayvan) hay.push(k);
  });
  var ortak = [];
  tablo('Tarım Ortak Giderler').forEach(function (r) {
    var t = ay(r['AY']);
    if (!t) return;
    var k = { yil: t[0], ay: t[1], iscilik: n(r['İŞÇİLİK']), amortisman: n(r['AMORTİSMAN']), diger: n(r['DİĞER']) };
    if (k.iscilik || k.amortisman || k.diger) ortak.push(k);
  });
  var E = {}, sira = [];
  tablo('Tarım Ekiliş Giderleri').forEach(function (r) {
    var t = ay(r['AY']), cf = String(r['ÇİFTLİK'] || '').trim(), u = String(r['ÜRÜN'] || '').trim(), tt = n(r['TUTAR (₺)']);
    if (!t || !cf || !u) return;
    var k = cf + '|' + u, e = E[k];
    if (!e) { e = E[k] = { ciftlik: cf, urun: u, dekar: null, aylik: {}, toplam: 0 }; sira.push(k); }
    var dk = n(r['DEKAR']);
    if (dk !== null && (e.dekar === null || dk > e.dekar)) e.dekar = dk;
    if (tt) {
      var a = t[0] + '-' + ('0' + t[1]).slice(-2);
      e.aylik[a] = Math.round(((e.aylik[a] || 0) + tt) * 100) / 100;
      e.toplam = Math.round((e.toplam + tt) * 100) / 100;
    }
  });
  var sut = [];
  tablo('Süt Maliyeti').forEach(function (r) {
    var t = ay(r['AY']), cf = String(r['ÇİFTLİK'] || '').trim(), v = n(r['LİTRE MALİYETİ (₺/L)']);
    if (t && cf && v !== null) sut.push({ ciftlik: cf, yil: t[0], ay: t[1], maliyet: v, satis: n(r['SATIŞ FİYATI (₺/L)']) });
  });
  var karkas = [];
  tablo('Karkas Maliyeti').forEach(function (r) {
    var t = ay(r['AY']), cf = String(r['ÇİFTLİK'] || '').trim(), v = n(r['MALİYET (₺/KG)']);
    if (t && t[0] === yil && cf && v !== null) karkas.push({ ciftlik: cf, tur: String(r['TÜR'] || '').trim(), ay: t[1], maliyet: v, not_: '' });
  });
  var canli = [];
  tablo('Canlı Hayvan Maliyeti').forEach(function (r) {
    var t = ay(r['AY']), cf = String(r['ÇİFTLİK'] || '').trim(), v = n(r['MALİYET (₺/BAŞ)']);
    if (t && t[0] === yil && cf && v !== null) canli.push({ ciftlik: cf, kategori: String(r['KATEGORİ'] || '').trim(), ay: t[1], maliyet: v });
  });
  var yem = [], G = {};
  tablo('Yem Tüketimi').forEach(function (r) {
    var t = ay(r['AY']), g = String(r['GRUP'] || '').trim(), m = String(r['MALZEME'] || '').trim(), q = n(r['MİKTAR (KG)']), tt = n(r['TUTAR (₺)']);
    if (!t || t[0] !== yil || !g || !m || !q) return;
    yem.push({ grup: g, malzeme: m, ay: t[1], miktar: q, tutar: tt });
    var x = G[g] || (G[g] = { grup: g, tutar: 0, miktar: 0 });
    x.tutar = Math.round((x.tutar + (tt || 0)) * 100) / 100; x.miktar = Math.round((x.miktar + q) * 100) / 100;
  });
  return {
    kaynak: 'ÇİFTLİKLER : MALİYET TAKİP ' + yil, uretim: 'sunucu (canlı, tam okuma, sade düzen)',
    hayvancilik: hay, tarim_ortak: ortak, tarim_ekilis: sira.map(function (k) { return E[k]; }), sut_litre: sut, karkas: karkas, canli: canli,
    yem: yem, yem_genel: Object.keys(G).map(function (k) { return G[k]; }),
    kontrol: { ref_hatalari: [], ozet_ref: 0, toplam_2025_pangev_kopya: 0, tasagil_2026_ocak_2025_kopya: false, sut_tablo_disi_hucre: [],
      yem_toplama_alinmayan: [], tarim_ortak_toplam_yazili: null }
  };
}
