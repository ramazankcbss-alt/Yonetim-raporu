// SuruEnvanteri.gs — Sürü envanteri: YALNIZCA Drive'daki "11 - Sürü Envanteri – SAP dökümleri" klasörü (alt klasörler dahil):
// SAP çiftlik geçmiş envanter raporları ve detaylı ölüm raporları; mutabakat için çiftlik günlük raporları (Hayvan_Detay).
// Her dosyadan YALNIZCA toplu sayılar üretilir: küpe numarası, ana/baba küpe, kullanıcı (Yaratan), satıcı ve
// müşteri sütunları burada okunmaz; hiçbir hayvan tek tek saklanmaz (KVKK ve veri en aza indirme). Hayvanın kendi küpe sütunu
// yalnızca Rasyon.gs ytKupeEsle_ içinde, yem tüketimi grup listeleriyle eşleştirme için bellekte kullanılır (saklanmaz).

var SE_DOSYA_ = 'suru_envanteri.json';
var SE_SURUM_ = 4;  // 4: 11 - Sürü Envanteri klasörü, çiftlik envanter ve ölüm raporları  // 3: cins × cinsiyet × menşei ve cins × rasyon kırılımı
var SE_SURUM_ESKI_ = 2;  // hesap kuralı değişince önbellek yenilenir
// Kararla kapsam dışı bırakılan dökümler (dosya kimliği → neden). Drive'daki dosyaya dokunulmaz.
var SE_HARIC_ = {
  '1mXHWVfzLdEsi_dNsbYptfxwBoST1_82U': 'Eylül 2025 Şekersüt dökümü: tekil eski döküm, aylık süreklilik yok (kararla kapsam dışı)',
  // Paylaşılan eski Excel kopyaları: yerine "… canlı hayvan envanter" aylık dökümleri geldi (04.12.2026 kararı).
  '1DgGP77uXBu48LGXR1EglkXOinfF3nF2w': '1613 31.10.2026 ENV.xls: eski kopya, yerine aylık döküm geldi (kararla kapsam dışı)',
  '1gaHAHD5lJAp1KvfBsGt1ZpH6g0iu1ZWQ': '1614 31.10.2026 ENV.xls: eski kopya, yerine aylık döküm geldi (kararla kapsam dışı)',
  '1rN1ibX4qvcJ7lPWa05BgnETyPJJMkQHo': '30.11.2026 şk env.xls: eski kopya, yerine aylık döküm gelecek (kararla kapsam dışı)',
  '18mqyaEnX30Gq57Qo9cv-vbCX5N2RLVkr': '30.11.2026 pg env.xlsx: eski kopya, yerine aylık döküm gelecek (kararla kapsam dışı)'
};

/** Dosya adı "… env" / "… ENV" ile biter (uzantı ve "(1)" gibi ekler hariç). */
function seEnvDosyasi_(ad) {
  var a = String(ad || '').replace(/\.(xlsx|xlsm|xls|csv)$/i, '').replace(/\s*\(\d+\)\s*$/, '').trim();
  if (/\(kopya\)$/i.test(a)) return false;
  if (/(^|[\s_.-])env$/i.test(a)) return true;
  // SAP "… canlı hayvan envanter" dökümleri ve 11 - Sürü Envanteri klasöründeki çiftlik envanter / ölüm raporları.
  var k = kmKucuk_(a);
  // SAP Çiftlik Maliyet Raporu da hayvan bazında (küpe) döküm: ham alınmaz, yalnızca Mali Raporlar › SAP maliyet toplamları.
  return /canl[ıi] hayvan envanter[i]?$/.test(k) || /envanter raporu|[öo]l[üu]m raporu|[öo]l[üu]m neden|sap [cç]iftlik maliyet raporu/.test(k);
}

// Sürü envanteri kaynak klasörü (Drive: Yönetim Raporu › 11 - Sürü Envanteri – SAP dökümleri). Alt klasörler dahil bütün tablolar okunur.
var SE_KLASOR_ = '1DxcnyGrUEsJI1aZK9ynN0KMJNO3_kdHr';
var SE_DURUM_ = { YH: 'Yetişkin hayvan', GH: 'Genç hayvan', DG: 'Doğan hayvan', DV: 'Duran varlık', SA: 'SAS ile gelen', KS: 'Kesim', OL: 'Ölüm', IM: 'İmha' };
var SE_MALIYET_ = { A: 'Duran varlık', B: 'Besi', D: 'Damızlık', Y: 'Yavru', X: 'Besi-YOY' };
// Ölüm / kesim sebebi kodu → grup (SAP "Hayvan Ölüm/Kesim Sebep Tablosu"; yönetim raporu için gruplanmıştır).
var SE_NEDEN_GRUP_ = {
  'Planlı / ekonomik çıkış': ['BSS', 'YAŞ', 'DAM'],
  'Üreme ve döl yolu': ['İNF', 'OVA', 'MET', 'UTE'],
  'Meme sağlığı': ['KM', 'MAS'],
  'Ayak, iskelet ve travma': ['TOP', 'ART', 'AYK', 'BCK', 'FEM', 'FMR', 'HUM', 'KAM', 'TRA', 'DSK', 'ÇAT'],
  'Sindirim ve metabolik': ['İND', 'ASİ', 'ABO', 'DEP', 'SAĞ', 'SOL', 'OBS', 'OM', 'OMA', 'TİM', 'TYM', 'EN', 'PER', 'KAR', 'ASI', 'VEN'],
  'Solunum': ['PNO', 'PNÖ'],
  'Bulaşıcı hastalıklar': ['İSH', 'ENT', 'SEP', 'TOK', 'BRU', 'TÜB', 'PAR', 'LPT', 'NEO', 'ŞAP', 'TET', 'BOT', 'PAP'],
  'Doğum ve gelişim': ['ASF', 'ANO', 'GEL']
};
function seNedenGrup_(kod) {
  var k = String(kod || '').trim().toLocaleUpperCase('tr-TR');
  for (var g in SE_NEDEN_GRUP_) if (SE_NEDEN_GRUP_[g].indexOf(k) >= 0) return g;
  return k ? 'Diğer' : 'Belirtilmemiş';
}

/** Dosyayı tablo olarak okur: SAP "Dinamik liste çıktısı" .xls dosyaları aslında UTF-16 sekme ayraçlı metindir (dönüştürmeden okunur);
 *  gerçek Excel / E-Tablo dosyaları E-Tablo üzerinden. Aynı çalışmada aynı dosya bir kez okunur. */
var SE_TABLO_ONB_ = {};
function seTablo_(f) {
  var id = f.getId();
  if (SE_TABLO_ONB_[id]) return SE_TABLO_ONB_[id];
  var d = null, mt = f.getMimeType();
  if (mt !== MimeType.GOOGLE_SHEETS) {
    var b = f.getBlob(), bayt = b.getBytes();
    var u16 = bayt.length > 1 && bayt[0] === -1 && bayt[1] === -2, metin = null;
    if (u16) metin = b.getDataAsString('UTF-16');
    else if (/text\//.test(mt) || (bayt.length > 0 && bayt[0] !== -48 && bayt[0] !== 80 && bayt[0] !== 60)) {
      try { metin = b.getDataAsString('UTF-8'); if (metin.indexOf('\t') < 0) metin = null; } catch (e) { metin = null; }
    }
    if (metin !== null) {
      d = metin.replace(/^\uFEFF/, '').split(/\r?\n/).map(function (l) { return l.split('\t'); });
    }
  }
  if (!d) {
    var dn = kaynakDonustur_(f);
    if (!dn) return { hata: 'tablo değil' };
    if (dn.hata) return { hata: dn.hata };
    var sh = SpreadsheetApp.openById(dn.id).getSheets()[0], r = sh.getLastRow(), c = sh.getLastColumn();
    if (!r || !c) return { hata: 'boş' };
    d = sh.getRange(1, 1, r, c).getDisplayValues();
  }
  return SE_TABLO_ONB_[id] = { d: d };
}

/** Üretim yeri kodu / dosya adı → çiftlik. */
function seCiftlik_(kod, ad) {
  var k = String(kod || '').trim(), a = kmKucuk_(ad);
  if (k === '1613') return 'Şekersüt';
  if (k === '1614') return 'Pan-Gev';
  if (/(^|\s)1613(\s|$)/.test(a) || /(^|\s)(şk|şek|sk|sek|şeker|seker|şekersüt|sekersut|fethiye)(\s|$)/.test(a)) return 'Şekersüt';
  if (/(^|\s)1614(\s|$)/.test(a) || /(^|\s)(pg|pangev|pan-gev|erentepe)(\s|$)/.test(a)) return 'Pan-Gev';
  if (/(^|\s)(asl[ıi]m)(\s|$)/.test(a)) return 'Aslım';
  return k ? 'Üretim yeri ' + k : 'Belirsiz';
}

var SE_AYLAR_ = { oca: 1, şub: 2, sub: 2, mar: 3, nis: 4, may: 5, haz: 6, tem: 7, ağu: 8, agu: 8, eyl: 9, eki: 10, kas: 11, ara: 12 };

/** "30.11.2026" / "9 eyl 2025" → Date (yoksa null). */
function seTarih_(t) {
  var s = String(t || ''), m = s.match(/(\d{1,2})[.\/](\d{1,2})[.\/](\d{4})/);
  if (m) return new Date(+m[3], +m[2] - 1, +m[1]);
  m = kmKucuk_(s).match(/(\d{1,2})\s+([a-zçğıöşü]{3})[a-zçğıöşü]*\s+(\d{4})/);
  if (m && SE_AYLAR_[m[2]]) return new Date(+m[3], SE_AYLAR_[m[2]] - 1, +m[1]);
  return null;
}
function seGun_(d) { return d ? Utilities.formatDate(d, 'Europe/Istanbul', 'yyyy-MM-dd') : ''; }

/** Türkçe biçimli sayı: "170.822,60" → 170822.6, "0,576" → 0.576, "4.552" → 4552, "10,00 YTL" → 10. */
function seSayi_(x) {
  var s = String(x == null ? '' : x).replace(/[^\d,.\-]/g, '');
  if (!s || s === '-') return 0;
  if (s.indexOf(',') >= 0) s = s.replace(/\./g, '').replace(',', '.');
  else if (/^-?\d{1,3}(\.\d{3})+$/.test(s)) s = s.replace(/\./g, '');
  var n = parseFloat(s);
  return isNaN(n) ? 0 : n;
}

function seEkle_(o, k, n) { k = String(k || '').trim() || 'Belirtilmemiş'; o[k] = (o[k] || 0) + (n === undefined ? 1 : n); }

function seYasGrubu_(dogum, tarih) {
  if (!dogum || !tarih) return 'Belirtilmemiş';
  var ay = (tarih.getFullYear() - dogum.getFullYear()) * 12 + (tarih.getMonth() - dogum.getMonth()) - (tarih.getDate() < dogum.getDate() ? 1 : 0);
  if (ay < 3) return '0–3 ay';
  if (ay < 6) return '3–6 ay';
  if (ay < 12) return '6–12 ay';
  if (ay < 24) return '12–24 ay';
  if (ay < 48) return '2–4 yaş';
  return '4 yaş ve üzeri';
}

/** Başlık satırı ve sütunlar (yalnızca izin verilen alanlar). */
function seSutunlar_(d) {
  var bas = -1;
  for (var i = 0; i < Math.min(20, d.length) && bas < 0; i++) {
    var h = d[i].map(kmKucuk_);
    if (h.some(function (x) { return /^cins/.test(x); }) && h.some(function (x) { return /^do[gğ]um/.test(x); })) bas = i;
  }
  if (bas < 0) return null;
  var h = d[bas].map(function (x) { return kmKucuk_(x).trim(); });
  // Aynı adlı birden çok sütundan metin (harf) içereni seçilir: "Cins" kod, "Cins tn" ad gibi.
  function metinli(j) {
    for (var r = bas + 1; r < Math.min(d.length, bas + 60); r++) { var v = String(d[r][j] || ''); if (/[a-zçğıöşü]/i.test(v)) return true; }
    return false;
  }
  function bul(desenler, metinGerek) {
    for (var p = 0; p < desenler.length; p++) {
      var adaylar = [];
      h.forEach(function (x, j) { if (desenler[p].test(x)) adaylar.push(j); });
      if (!adaylar.length) continue;
      if (!metinGerek) return adaylar[0];
      for (var a = 0; a < adaylar.length; a++) if (metinli(adaylar[a])) return adaylar[a];
    }
    return -1;
  }
  return {
    bas: bas,
    cins: bul([/^cins tn/, /^canlı hay/, /^cins$/], true),
    dogum: bul([/^do[gğ]um/]),
    durum: bul([/^durum$/]),
    irk: bul([/^ırk tan/, /^irk tan/, /^[ıi]rk/], true),
    cinsiyet: bul([/^cinsiyet/], true),
    mensei: bul([/^menşei$/, /^mensei$/], true),
    giris: bul([/^giri[şs] t/]),
    girisKg: bul([/^giri[şs] kg/]),
    rasyon: bul([/^rasyon tan/, /^malzeme kısa metni/, /^tanım$/, /^rasyon/], true),
    uretimYeri: bul([/^üretim y/]),
    cikis: bul([/^[çc][ıi]k[ıi][şs] t/, /^çiftlik çı/]),
    deger: bul([/^kyr\.?\s*ort/, /^kayar ort/, /^kayan ort/]),
    duranVarlik: bul([/^duran varl/, /^dv$/]),
    satisKg: bul([/^satış kg/, /^satis kg/]),
    olum: bul([/^öl\.?\s*seb/], true),
    maliyet: bul([/^mlyt/, /^maliyet t/])
  };
}

/** Bir envanter dosyasının toplu özeti. */
/** "pangev ağustos 2026 …" → ayın son günü (dosya adında gün yoksa döküm ay sonu itibarıyladır). */
function seAyAdi_(ad) {
  var m = kmKucuk_(ad).match(/(^|[\s_.-])([a-zçğıöşü]{3})[a-zçğıöşü]*\s+(20\d\d)/);
  return m && SE_AYLAR_[m[2]] ? new Date(+m[3], SE_AYLAR_[m[2]], 0) : null;
}
function seOzetle_(f) {
  var tb = seTablo_(f);
  if (tb.hata) return { hata: tb.hata };
  var d = tb.d;
  var s = seSutunlar_(d);
  if (!s || s.cins < 0) return { hata: 'envanter başlığı bulunamadı' };
  // Tarihi dosya adında olmayan rapor (ör. "pangev çiftlik envanter raporu"): rapor alındığı günün durumu + bütün giriş / çıkış geçmişi.
  var adTarih = seTarih_(f.getName()) || seAyAdi_(f.getName());
  var tarih = adTarih || seTarih_(d[0] && d[0][0]);
  var gecmis = !adTarih, aylik = {}, ilkAy = Utilities.formatDate(new Date(new Date().getFullYear() - 1, 0, 1), 'Europe/Istanbul', 'yyyy-MM');
  function ayEkle(t, k) {
    if (!t) return;
    var a = Utilities.formatDate(t, 'Europe/Istanbul', 'yyyy-MM');
    if (a < ilkAy) return;
    aylik[a] = aylik[a] || {}; aylik[a][k] = (aylik[a][k] || 0) + 1;
  }
  var o = { toplam: 0, cins: {}, irk: {}, cinsiyet: {}, durum: {}, mensei: {}, rasyon: {}, yas: {}, cinsYas: {}, capraz: {}, cinsRasyon: {},
    deger: 0, degerCins: {}, maliyet: {}, duranVarlik: 0, girisAy: 0, girisKg: 0, dogumAy: 0, cikis: 0, cikisCins: {}, olum: {}, satisKg: 0, uretimYeri: {} };
  function v(satir, j) { return j >= 0 ? String(satir[j] || '').trim() : ''; }
  for (var i = s.bas + 1; i < d.length; i++) {
    var satir = d[i], cins = v(satir, s.cins);
    if (!cins || !/[a-zçğıöşü]/i.test(cins)) continue;  // boş / toplam satırları
    cins = cins.toLocaleUpperCase('tr-TR');
    seEkle_(o.uretimYeri, v(satir, s.uretimYeri) || '—');
    var cik = seTarih_(v(satir, s.cikis)), dk = v(satir, s.durum).toLocaleUpperCase('tr-TR');
    if (gecmis) {
      // Aylık hareket: doğan (DG) doğum tarihinde, diğerleri giriş tarihinde girer; kesim / ölüm / imha çıkış tarihinde çıkar.
      if (dk === 'DG') ayEkle(seTarih_(v(satir, s.dogum)), 'dogum');
      else ayEkle(seTarih_(v(satir, s.giris)), 'giris');
      if (cik) ayEkle(cik, dk === 'KS' ? 'kesim' : dk === 'OL' ? 'olum' : dk === 'IM' ? 'imha' : 'cikis');
    }
    if (cik && (!tarih || cik <= tarih)) {
      o.cikis++; seEkle_(o.cikisCins, cins);
      if (v(satir, s.olum)) seEkle_(o.olum, v(satir, s.olum));
      o.satisKg += seSayi_(v(satir, s.satisKg));
      continue;
    }
    // Durumu kesim / ölüm / imha olup çıkış tarihi girilmemiş kayıt: mevcut sayılmaz, veri kalitesi uyarısı olarak raporlanır.
    if (!cik && (dk === 'KS' || dk === 'OL' || dk === 'IM')) { o.tarihsizCikis = (o.tarihsizCikis || 0) + 1; seEkle_(o.cikisCins, cins); o.cikis++; continue; }
    o.toplam++;
    seEkle_(o.cins, cins);
    seEkle_(o.irk, v(satir, s.irk).toLocaleUpperCase('tr-TR'));
    seEkle_(o.cinsiyet, v(satir, s.cinsiyet).toLocaleUpperCase('tr-TR'));
    seEkle_(o.durum, SE_DURUM_[dk] || dk);
    if (s.maliyet >= 0) seEkle_(o.maliyet, SE_MALIYET_[v(satir, s.maliyet).toUpperCase()] || v(satir, s.maliyet));
    seEkle_(o.mensei, v(satir, s.mensei).toLocaleUpperCase('tr-TR'));
    seEkle_(o.rasyon, v(satir, s.rasyon).toLocaleUpperCase('tr-TR'));
    // SAP sınıflaması (Canlı hayvan Cins / Cinsiyet / Menşei uyarlama tabloları): rasyon ve şube raporuyla birebir eşleştirme için.
    seEkle_(o.capraz, cins + '|' + v(satir, s.cinsiyet).toLocaleUpperCase('tr-TR') + '|' + v(satir, s.mensei).toLocaleUpperCase('tr-TR'));
    seEkle_(o.cinsRasyon, cins + '|' + (v(satir, s.rasyon).toLocaleUpperCase('tr-TR') || 'BELİRTİLMEMİŞ'));
    var dg = seTarih_(v(satir, s.dogum)), yg = seYasGrubu_(dg, tarih);
    seEkle_(o.yas, yg);
    o.cinsYas[cins] = o.cinsYas[cins] || {}; seEkle_(o.cinsYas[cins], yg);
    var deger = seSayi_(v(satir, s.deger));
    o.deger += deger; seEkle_(o.degerCins, cins, deger);
    if (v(satir, s.duranVarlik)) o.duranVarlik++;
    var gr = seTarih_(v(satir, s.giris));
    if (tarih && gr && gr.getFullYear() === tarih.getFullYear() && gr.getMonth() === tarih.getMonth()) { o.girisAy++; o.girisKg += seSayi_(v(satir, s.girisKg)); }
    if (tarih && dg && dg.getFullYear() === tarih.getFullYear() && dg.getMonth() === tarih.getMonth()) o.dogumAy++;
  }
  // Çiftlik: tablodaki üretim yeri kodu (en sık), yoksa dosya adı.
  var kod = Object.keys(o.uretimYeri).filter(function (k) { return k !== '—'; }).sort(function (a, b) { return o.uretimYeri[b] - o.uretimYeri[a]; })[0];
  o.ciftlik = seCiftlik_(kod, f.getName());
  o.tarih = seGun_(tarih);
  if (gecmis) { o.gecmis = true; o.aylik = aylik; o.tur2 = 'envanter'; }
  delete o.uretimYeri;
  o.deger = Math.round(o.deger * 100) / 100;
  Object.keys(o.degerCins).forEach(function (k) { o.degerCins[k] = Math.round(o.degerCins[k] * 100) / 100; });
  return o;
}

/** 11 - Sürü Envanteri klasöründeki (alt klasörler dahil) bütün tablolar; klasör dışındaki dosyalar okunmaz. */
function seDosyalar_() {
  var l = [], gorulen = {};
  function ekle(f) {
    if (gorulen[f.getId()] || SE_HARIC_[f.getId()]) return;
    gorulen[f.getId()] = true;
    if (!/google-apps\.spreadsheet|spreadsheetml|ms-excel|text\/csv|text\/plain|text\/tab/.test(f.getMimeType())) return;
    if (/\(kopya\)/i.test(f.getName())) return;
    l.push(f);
  }
  function gez(kl, derinlik) {
    var fi = kl.getFiles();
    while (fi.hasNext()) ekle(fi.next());
    if (derinlik > 4) return;
    var ki = kl.getFolders();
    while (ki.hasNext()) { var k = ki.next(); if (!k.isTrashed()) gez(k, derinlik + 1); }
  }
  try { gez(DriveApp.getFolderById(SE_KLASOR_), 0); } catch (e) {}
  return l;
}

/** Dosya türü: ölüm raporu (detaylı / neden) ya da envanter. */
function seDosyaTuru_(ad) {
  var k = kmKucuk_(ad);
  if (/[öo]l[üu]m neden/.test(k)) return 'olumNeden';
  if (/[öo]l[üu]m/.test(k)) return 'olum';
  return 'envanter';
}

/** Detaylı ölüm raporu → çiftlik × ay: ölüm / zorunlu kesim / imha sayıları, neden grubu ve nedeni, cins, sigorta, ortalama yaş.
 *  Küpe, ana / baba küpe, kayıt yapan kullanıcı okunmaz. */
function seOlumOzetle_(f) {
  var tb = seTablo_(f);
  if (tb.hata) return { hata: tb.hata };
  var d = tb.d, bas = -1;
  for (var i = 0; i < Math.min(20, d.length) && bas < 0; i++) {
    var hh = d[i].map(function (x) { return kmKucuk_(x).trim(); });
    if (hh.some(function (x) { return /^ölüm sebebi$/.test(x); }) && hh.some(function (x) { return /^[çc][ıi]k[ıi][şs] t/.test(x); })) bas = i;
  }
  if (bas < 0) return { hata: 'ölüm raporu başlığı bulunamadı' };
  var h = d[bas].map(function (x) { return kmKucuk_(x).trim(); });
  function j(re) { for (var k = 0; k < h.length; k++) if (re.test(h[k])) return k; return -1; }
  var c = { kod: j(/^öl\.\s*seb/), neden: j(/^ölüm sebebi$/), tip: j(/^ölüm seb\.?$/), durum: j(/^durum$/), cins: j(/^cins tn/),
    yas: j(/^yaş/), sigorta: j(/^tarsim t/), cikis: j(/^[çc][ıi]k[ıi][şs] t/), uy: j(/^üy$|^üretim y/), maliyet: j(/^mlyt/) };
  function v(r, k) { return k >= 0 ? String(r[k] || '').trim() : ''; }
  var o = { ciftlik: '', aylar: {}, nedenAd: {}, satir: 0 }, uy = {};
  for (var r = bas + 1; r < d.length; r++) {
    var row = d[r], t = seTarih_(v(row, c.cikis));
    if (!t || !v(row, c.cins)) continue;
    o.satir++;
    seEkle_(uy, v(row, c.uy) || '—');
    var a = Utilities.formatDate(t, 'Europe/Istanbul', 'yyyy-MM'), m = o.aylar[a] = o.aylar[a] || { n: 0, olum: 0, kesim: 0, imha: 0, sigortali: 0, yas_t: 0, yas_n: 0, grup: {}, neden: {}, cins: {} };
    var dk = v(row, c.durum).toUpperCase(), tip = kmKucuk_(v(row, c.tip));
    var tur = dk === 'KS' || /kesim/.test(tip) ? 'kesim' : dk === 'IM' || /imha/.test(tip) ? 'imha' : 'olum';
    m.n++; m[tur]++;
    var kod = v(row, c.kod).toLocaleUpperCase('tr-TR'), ad = v(row, c.neden).toLocaleUpperCase('tr-TR');
    if (kod && ad) o.nedenAd[kod] = ad;
    seEkle_(m.grup, seNedenGrup_(kod));
    seEkle_(m.neden, ad || kod || 'Belirtilmemiş');
    seEkle_(m.cins, v(row, c.cins).toLocaleUpperCase('tr-TR'));
    if (/^s[ıi]gortal[ıi]$/.test(kmKucuk_(v(row, c.sigorta)))) m.sigortali++;
    var y = seSayi_(v(row, c.yas));
    if (y > 0) { m.yas_t += y; m.yas_n++; }
  }
  var kod = Object.keys(uy).filter(function (k) { return k !== '—'; }).sort(function (x, y) { return uy[y] - uy[x]; })[0];
  o.ciftlik = seCiftlik_(kod, f.getName());
  o.tur2 = 'olum';
  return o;
}

function seListe_(yeniden) {
  var bas = Date.now(), onb = kmJsonOku_(SE_DOSYA_, {}), yeni = {}, hatalar = [], eksik = 0;
  if (onb.surum !== SE_SURUM_ || yeniden) onb = { surum: SE_SURUM_, dosyalar: {} };
  var dosyalar = seDosyalar_();
  dosyalar.forEach(function (f) {
    var id = f.getId(), imza = String(f.getLastUpdated().getTime()), k = onb.dosyalar[id];
    if (k && k.imza === imza) { yeni[id] = k; return; }
    if (Date.now() - bas > 240000) { eksik++; return; }
    var oz, tur = seDosyaTuru_(f.getName());
    try {
      if (tur === 'olum') oz = seOlumOzetle_(f);
      else if (tur === 'olumNeden') oz = { tur2: 'olumNeden' };  // detaylı ölüm raporu çıkış tarihini içerir; neden raporu ondan türetilmiştir
      else oz = seOzetle_(f);
    } catch (e) { oz = { hata: String(e).slice(0, 200) }; }
    oz.imza = imza; oz.ad = f.getName(); oz.id = id; oz.tur = f.getMimeType();
    yeni[id] = oz;
  });
  kmJsonYaz_(SE_DOSYA_, { surum: SE_SURUM_, dosyalar: yeni });
  // Aynı çiftlik ve tarih: tek döküm (Excel ile E-Tablo kopyası aynı içeriktir).
  var tekil = {}, olum = {}, nedenAd = {};
  Object.keys(yeni).forEach(function (id) {
    var x = yeni[id];
    if (x.hata) { hatalar.push({ ad: x.ad, hata: x.hata }); return; }
    if (x.tur2 === 'olumNeden') return;
    if (x.tur2 === 'olum') {
      var oc = olum[x.ciftlik] = olum[x.ciftlik] || {};
      Object.keys(x.aylar || {}).forEach(function (a) { if (!oc[a] || x.aylar[a].n > oc[a].n) oc[a] = x.aylar[a]; });
      Object.keys(x.nedenAd || {}).forEach(function (k) { nedenAd[k] = x.nedenAd[k]; });
      return;
    }
    var a = x.ciftlik + '|' + x.tarih, var0 = tekil[a];
    if (!var0 || (x.tur === MimeType.GOOGLE_SHEETS && var0.tur !== MimeType.GOOGLE_SHEETS)) tekil[a] = x;
  });
  var l = Object.keys(tekil).map(function (a) { var x = JSON.parse(JSON.stringify(tekil[a])); delete x.imza; return x; })
    .sort(function (a, b) { return a.ciftlik === b.ciftlik ? String(b.tarih).localeCompare(String(a.tarih)) : a.ciftlik.localeCompare(b.ciftlik); });
  // Veteriner kayıtlarındaki aylık doğan buzağı (SAP doğum kaydıyla karşılaştırma için; yalnızca sayı).
  var vet = {};
  try {
    var pf = ssPerformansOnb_();
    Object.keys(pf).forEach(function (cf) {
      Object.keys(pf[cf]).forEach(function (a) { if (pf[cf][a].buzDogan) (vet[cf] = vet[cf] || {})[a] = pf[cf][a].buzDogan; });
    });
  } catch (e) {}
  var gunluk = {};
  try { gunluk = seGunlukOzet_(); } catch (e) {}
  var sonuc = { ok: true, dokumler: l, olum: olum, vetDogum: vet, gunluk: gunluk, nedenAd: nedenAd, nedenGrup: SE_NEDEN_GRUP_, hatalar: hatalar, eksik: eksik, dosyaSayisi: dosyalar.length,
    zaman: Utilities.formatDate(new Date(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm') };
  kmJsonYaz_(SE_SONUC_, sonuc);
  return sonuc;
}

var SE_SONUC_ = 'suru_envanteri_sonuc.json';
/** mod: hizli (gece hazırlanan sonuç) · tara (yeni / değişen dosyalar) · yeniden (hepsi baştan). */
function seOzetListe_(mod) {
  rsGunlukKur_();
  if (mod !== 'tara' && mod !== 'yeniden') {
    var h = kmJsonOku_(SE_SONUC_, null);
    if (h && h.dokumler && !h.eksik) return h;
  }
  return seListe_(mod === 'yeniden');
}


// ---- Çiftlik günlük raporları (Hayvan_Detay) → çiftlik × ay: ay başı / ay sonu mevcut ve hareketler (mutabakat için; yalnızca sayı) ----
var SE_ISLETME_CIFTLIK_ = { 'Fethiye Şube': 'Şekersüt', 'Erentepe Şube': 'Pan-Gev', 'Aslım Çiftliği': 'Aslım' };
function seGunlukOzet_() {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(DETAY_SAYFA_);
  if (!sh || sh.getLastRow() < 2) return {};
  var sinir = new Date(new Date().getFullYear() - 1, 0, 1), o = {}, tz = 'Europe/Istanbul', gunGiris = {}, gunCikis = {};
  sh.getRange(2, 1, sh.getLastRow() - 1, 5).getValues().forEach(function (r) {
    var t = r[0];
    if (!(t instanceof Date)) t = seTarih_(String(t));
    if (!t || t < sinir) return;
    var cf = SE_ISLETME_CIFTLIK_[String(r[1]).trim()];
    if (!cf) return;
    var b = kmKucuk_(r[2]).trim(), g = kmKucuk_(r[3]).replace(/\s+/g, ' ').trim(), v = Number(r[4]) || 0;
    if (/personel|işçi|isci|taşeron|güvenlik/.test(g)) return;
    var a = Utilities.formatDate(t, tz, 'yyyy-MM'), gun = Utilities.formatDate(t, tz, 'yyyy-MM-dd');
    var m = (o[cf] = o[cf] || {})[a] = o[cf][a] || {};
    if (b === 'hayvan sayisi' && /^toplam hayv/.test(g)) {
      if (!m.ilkGun || gun < m.ilkGun) { m.ilkGun = gun; m.ilk = v; }
      if (!m.sonGun || gun > m.sonGun) { m.sonGun = gun; m.son = v; }
      return;
    }
    function ekle(k) { m[k] = (m[k] || 0) + v; }
    if (/bug[üu]n do[gğ]an/.test(g)) return ekle('dogum');
    if (!/[çc][ıi]kan/.test(b) || /^toplam/.test(g) || /at[ıi]k|[öo]l[üu] do[gğ]/.test(g)) return;
    if (/sat[ıi]n al|al[ıi]nan|gelen/.test(g)) { ekle('giris'); (gunGiris[cf + '|' + gun] = gunGiris[cf + '|' + gun] || 0); gunGiris[cf + '|' + gun] += v; return; }
    if (/sat[ıi]lan|giden|g[öo]nderilen|nakil/.test(g)) { ekle('satis'); (gunCikis[cf + '|' + gun] = gunCikis[cf + '|' + gun] || 0); gunCikis[cf + '|' + gun] += v; return; }
    if (/kesil|kesim/.test(g)) return ekle('kesim');
    if (/[öo]len|[öo]l[üu]m/.test(g)) return ekle('olum');
  });
  // Çiftlikler arası nakil: aynı gün bir çiftlikte "satılan / giden", diğerinde aynı sayıda "satın alınan / gelen" (ör. Pan-Gev → Şekersüt).
  Object.keys(gunGiris).forEach(function (kg) {
    var p = kg.split('|'), cf = p[0], gun = p[1], n = gunGiris[kg];
    Object.keys(gunCikis).forEach(function (kc) {
      var q = kc.split('|');
      if (q[1] !== gun || q[0] === cf || gunCikis[kc] !== n) return;
      var a = gun.slice(0, 7), mg = o[cf][a], mc = o[q[0]][a];
      mg.giris -= n; mg.nakilGelen = (mg.nakilGelen || 0) + n;
      mc.satis -= n; mc.nakilGiden = (mc.nakilGiden || 0) + n;
      gunCikis[kc] = -1;
    });
  });
  return o;
}
