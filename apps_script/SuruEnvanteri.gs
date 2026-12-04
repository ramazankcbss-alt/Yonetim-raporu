// SuruEnvanteri.gs — SAP "Dinamik liste çıktısı" canlı hayvan envanterleri (… env / … ENV dosyaları)
// Her dosyadan YALNIZCA toplu sayılar üretilir: küpe numarası, ana/baba küpe, kullanıcı (Yaratan), satıcı ve
// müşteri sütunları burada okunmaz; hiçbir hayvan tek tek saklanmaz (KVKK ve veri en aza indirme). Hayvanın kendi küpe sütunu
// yalnızca Rasyon.gs ytKupeEsle_ içinde, yem tüketimi grup listeleriyle eşleştirme için bellekte kullanılır (saklanmaz).

var SE_DOSYA_ = 'suru_envanteri.json';
var SE_SURUM_ = 3;  // 3: cins × cinsiyet × menşei ve cins × rasyon kırılımı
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
  // SAP "… canlı hayvan envanter" dökümleri (ör. "pangev ağustos 2026 canlı hayvan envanter.xls").
  return /canl[ıi] hayvan envanter[i]?$/i.test(kmKucuk_(a));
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
    olum: bul([/^öl\.?\s*seb/], true)
  };
}

/** Bir envanter dosyasının toplu özeti. */
/** "pangev ağustos 2026 …" → ayın son günü (dosya adında gün yoksa döküm ay sonu itibarıyladır). */
function seAyAdi_(ad) {
  var m = kmKucuk_(ad).match(/(^|[\s_.-])([a-zçğıöşü]{3})[a-zçğıöşü]*\s+(20\d\d)/);
  return m && SE_AYLAR_[m[2]] ? new Date(+m[3], SE_AYLAR_[m[2]], 0) : null;
}
function seOzetle_(f) {
  var dn = kaynakDonustur_(f);
  if (!dn) return { hata: 'tablo değil' };
  if (dn.hata) return { hata: dn.hata };
  var ss = SpreadsheetApp.openById(dn.id), sh = ss.getSheets()[0];
  var r = sh.getLastRow(), c = sh.getLastColumn();
  if (!r || !c) return { hata: 'boş' };
  var d = sh.getRange(1, 1, r, c).getDisplayValues();
  var s = seSutunlar_(d);
  if (!s || s.cins < 0) return { hata: 'envanter başlığı bulunamadı' };
  var tarih = seTarih_(f.getName()) || seAyAdi_(f.getName()) || seTarih_(d[0] && d[0][0]);
  var o = { toplam: 0, cins: {}, irk: {}, cinsiyet: {}, durum: {}, mensei: {}, rasyon: {}, yas: {}, cinsYas: {}, capraz: {}, cinsRasyon: {},
    deger: 0, degerCins: {}, duranVarlik: 0, girisAy: 0, girisKg: 0, dogumAy: 0, cikis: 0, cikisCins: {}, olum: {}, satisKg: 0, uretimYeri: {} };
  function v(satir, j) { return j >= 0 ? String(satir[j] || '').trim() : ''; }
  for (var i = s.bas + 1; i < d.length; i++) {
    var satir = d[i], cins = v(satir, s.cins);
    if (!cins || !/[a-zçğıöşü]/i.test(cins)) continue;  // boş / toplam satırları
    cins = cins.toLocaleUpperCase('tr-TR');
    seEkle_(o.uretimYeri, v(satir, s.uretimYeri) || '—');
    var cik = seTarih_(v(satir, s.cikis));
    if (cik && (!tarih || cik <= tarih)) {
      o.cikis++; seEkle_(o.cikisCins, cins);
      if (v(satir, s.olum)) seEkle_(o.olum, v(satir, s.olum));
      o.satisKg += seSayi_(v(satir, s.satisKg));
      continue;
    }
    o.toplam++;
    seEkle_(o.cins, cins);
    seEkle_(o.irk, v(satir, s.irk).toLocaleUpperCase('tr-TR'));
    seEkle_(o.cinsiyet, v(satir, s.cinsiyet).toLocaleUpperCase('tr-TR'));
    seEkle_(o.durum, v(satir, s.durum));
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
  delete o.uretimYeri;
  o.deger = Math.round(o.deger * 100) / 100;
  Object.keys(o.degerCins).forEach(function (k) { o.degerCins[k] = Math.round(o.degerCins[k] * 100) / 100; });
  return o;
}

/** Drive'daki envanter dosyaları; aynı çiftlik + tarih için tek dosya (Google E-Tablo kopyası yerine asıl dosya da olabilir). */
function seDosyalar_() {
  var it = DriveApp.searchFiles("title contains 'env' and trashed = false"), l = [], gorulen = {};
  var tum = [];
  while (it.hasNext()) tum.push(it.next());
  tum = tum.concat(rsDriveAra_('env', function (ad) { return seEnvDosyasi_(ad); }));  // ortak Drive'lar (yalnızca adı uyanlar açılır)
  for (var t = 0; t < tum.length; t++) {
    var f = tum[t], mt = f.getMimeType();
    if (gorulen[f.getId()]) continue;
    gorulen[f.getId()] = true;
    if (!seEnvDosyasi_(f.getName())) continue;
    if (SE_HARIC_[f.getId()]) continue;
    if (!/google-apps\.spreadsheet|spreadsheetml|ms-excel|text\/csv/.test(mt)) continue;
    l.push(f);
  }
  return l;
}

function seListe_(yeniden) {
  var bas = Date.now(), onb = kmJsonOku_(SE_DOSYA_, {}), yeni = {}, hatalar = [], eksik = 0;
  if (onb.surum !== SE_SURUM_ || yeniden) onb = { surum: SE_SURUM_, dosyalar: {} };
  var dosyalar = seDosyalar_();
  dosyalar.forEach(function (f) {
    var id = f.getId(), imza = String(f.getLastUpdated().getTime()), k = onb.dosyalar[id];
    if (k && k.imza === imza) { yeni[id] = k; return; }
    if (Date.now() - bas > 240000) { eksik++; return; }
    var oz;
    try { oz = seOzetle_(f); } catch (e) { oz = { hata: String(e).slice(0, 200) }; }
    oz.imza = imza; oz.ad = f.getName(); oz.id = id; oz.tur = f.getMimeType();
    yeni[id] = oz;
  });
  kmJsonYaz_(SE_DOSYA_, { surum: SE_SURUM_, dosyalar: yeni });
  // Aynı çiftlik ve tarih: tek döküm (Excel ile E-Tablo kopyası aynı içeriktir).
  var tekil = {};
  Object.keys(yeni).forEach(function (id) {
    var x = yeni[id];
    if (x.hata) { hatalar.push({ ad: x.ad, hata: x.hata }); return; }
    var a = x.ciftlik + '|' + x.tarih, var0 = tekil[a];
    if (!var0 || (x.tur === MimeType.GOOGLE_SHEETS && var0.tur !== MimeType.GOOGLE_SHEETS)) tekil[a] = x;
  });
  var l = Object.keys(tekil).map(function (a) { var x = JSON.parse(JSON.stringify(tekil[a])); delete x.imza; return x; })
    .sort(function (a, b) { return a.ciftlik === b.ciftlik ? String(b.tarih).localeCompare(String(a.tarih)) : a.ciftlik.localeCompare(b.ciftlik); });
  var sonuc = { ok: true, dokumler: l, hatalar: hatalar, eksik: eksik, dosyaSayisi: dosyalar.length,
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
