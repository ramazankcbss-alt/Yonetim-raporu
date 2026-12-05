// SuruSaglik.gs — Sürü sağlığı ve beslenme entegrasyonu.
// "SAĞLIK RAPORLARI" klasöründeki veteriner uygulama dosyaları (Fethiye / Pan-Gev-Erentepe / Aslım veteriner hekim uygulamaları,
// Şekersüt revir-fresh takip, buzağılık tedavi) küpe ve tasma (kemer) numarasıyla yem tüketimi dosyasındaki grup küpe listelerine
// bağlanır. Her hayvanın ay sonundaki fizyolojik dönemi (taze, sağmal, kuru, close-up, gebe düve, revir) kayıtlardan çıkarılır;
// bulunduğu rasyon grubuyla uyumu, ay içindeki hastalık / doğum / tohumlama / gebelik sonuçlarının grup dağılımı ve tedavi
// konumları SAYI olarak üretilir.
//
// KVKK ve kurum kuralı:
//  - Küpe ve tasma numaraları yalnızca işlev çalışırken bellekte eşleştirme anahtarıdır; hiçbir yere yazılmaz.
//  - Yalnızca tarih, küpe / tasma, inek-düve, sonuç, teşhis / hastalık, konum / grup sütunları kullanılır. Uygulayan, tohumlayan,
//    sorumlu, eksper, ad, açıklama, boğa, ilaç / tedavi adı ve diğer sütunlar hiç kullanılmaz.
//  - Kaynak dosyalara hiçbir şey yazılmaz.

var SS_GEBELIK_VARSAYILAN_ = 280;  // çiftlik kayıtlarından gebelik süresi hesaplanamazsa (Holstein ortalaması)

function ssCiftlik_(ad) {
  var a = rsAscii_(ad);
  if (/fethiye|seker ?sut/.test(a)) return 'Şekersüt';
  if (/pan ?gev|erentepe/.test(a)) return 'Pan-Gev';
  if (/aslim/.test(a)) return 'Aslım';
  if (/tasagil/.test(a)) return 'Taşağıl';
  return '';  // ör. "BUZAĞILIK TEDAVİ": yalnızca küpe ile eşlenir
}

/** Veteriner uygulama dosyaları (ilaç siparişi, günlük sayı özeti ve uygulama paneli dosyaları hariç). */
function ssDosyalar_() {
  if (ssDosyalar_.l) return ssDosyalar_.l;
  var l = [], gorulen = {};
  function ekle(f) {
    var a = rsAscii_(f.getName());
    if (gorulen[f.getId()]) return;
    gorulen[f.getId()] = true;
    if (!/google-apps\.spreadsheet|spreadsheetml|ms-excel/.test(f.getMimeType())) return;
    if (/ilac|siparis|panel|bilgisi|kopya/.test(a)) return;
    if (!/veteriner|revir|tedavi/.test(a)) return;
    l.push(f);
  }
  ['VETERİNER', 'veteriner', 'Veteriner', 'REVİR', 'TEDAVİ', 'tedavi'].forEach(function (q) {
    var it = DriveApp.searchFiles("title contains '" + q + "' and trashed = false");
    while (it.hasNext()) ekle(it.next());
    rsDriveAra_(q, function (ad) { var a = rsAscii_(ad); return /veteriner|revir|tedavi/.test(a) && !/ilac|siparis|panel|bilgisi|kopya/.test(a); }).forEach(ekle);
  });
  ssDosyalar_.l = l;
  return l;
}
function ssImza_() {
  if (ssImza_.v) return ssImza_.v;
  return ssImza_.v = ssDosyalar_().map(function (f) { return f.getId().slice(0, 6) + f.getLastUpdated().getTime(); }).sort().join(',');
}

function ssTur_(dosya, sayfa) {
  var d = rsAscii_(dosya), s = rsAscii_(sayfa);
  if (/revir|buzagilik/.test(d)) return 'ted';
  if (/abort/.test(s)) return 'abort';
  if (/olum/.test(s)) return 'olum';
  if (/dogum/.test(s)) return 'dogum';
  if (/tohum/.test(s)) return 'toh';
  if (/gebelik|muayene|muaneye/.test(s)) return 'geb';
  if (/senkron/.test(s)) return 'senk';  // yalnızca konum: blok başlığı ("A-5 SOL") altındaki hayvanlar o bölmededir
  if (/tedavi|revir|mastit/.test(s)) return 'ted';
  return '';
}

function ssBaslik_(satir) {
  var h = satir.map(function (x) { return kmKucuk_(String(x || '').replace(/\s+/g, ' ')).trim(); }), s = {}, taninan = 0;
  h.forEach(function (x, j) {
    if (!x) return;
    var t = false;
    if (/buza[gğ][ıi] k[üu]pe/.test(x)) { (s.buzKol = s.buzKol || []).push(j); return; }
    if (/^ya[şs]$/.test(x)) { s.yas = j; return; }
    if (/hayvan grubu|^grubu$|^hayvan grup$/.test(x)) { s.hgrup = j; return; }
    if (/kul[üu]be/.test(x)) { s.kulube = j; return; }
    if (/toh\.? ?say|tohumlama say/.test(x)) { s.tohNo = j; return; }
    if (/do[gğ]um tarih/.test(x)) { s.dogT = j; return; }
    if (/a[çc][ıi]klama/.test(x) && !/k[üu]pe/.test(x)) { s.aciklama = j; return; }  // yalnızca ölüm listesinde ölüm sebebi yoksa sebep olarak okunur
    if ((/k[üu]pe|kay[ıi]t numaras|hayvan bilgisi/.test(x)) && !/buza[gğ][ıi]|anne|ana |baba/.test(x)) { if (s.kupe === undefined) s.kupe = j; t = true; }
    else if (/^tasma|kemer|hayvan no|do[gğ]uran hayvan/.test(x)) { if (s.tasma === undefined) s.tasma = j; t = true; }
    else if (/te[şs]hi[sş]|hastal[ıi]k|otopsi|sebeb/.test(x)) { if (s.teshis === undefined) s.teshis = j; t = true; }
    else if (/^grup$|konum|^grup /.test(x) && !/in[e]k|d[üu]ve/.test(x)) { if (s.konum === undefined) s.konum = j; t = true; }
    else if (/ba[şs]lang/.test(x)) { s.bas = j; t = true; }
    else if (/biti[şs]/.test(x)) { s.bit = j; t = true; }
    else if (/sonu[çc]/.test(x)) { s.sonuc = j; t = true; }
    else if (/^(tsggs|gggs)$/.test(x)) { s.gun = j; t = true; }
    else if (/d[üu]ve|inek|^durum$/.test(x)) { if (s.tip === undefined) s.tip = j; t = true; }
    else if (/tarih|^s[ıi]ra/.test(x)) { t = true; }
    if (/toh/.test(x) && /tarih/.test(x)) (s.tohKol = s.tohKol || []).push(j);
    if (t) taninan++;
  });
  // Şekersüt revir tedavi: ilk sütun başlıksız tasma numarası.
  if (s.kupe === undefined && s.tasma === undefined && !h[0] && s.teshis !== undefined) s.tasma = 0;
  if (taninan < 2 || (s.kupe === undefined && s.tasma === undefined)) return null;
  s.basliklar = h;
  return s;
}

function ssTarihler_(satir, haric) {
  var l = [];
  satir.forEach(function (x, j) {
    if (haric && haric.indexOf(j) >= 0) return;
    var t = String(x || '').match(/\d{1,2}[.\/]\d{1,2}[.\/]\d{4}/g);
    (t || []).forEach(function (z) { var d = seTarih_(z); if (d) l.push(d); });
  });
  return l;
}

/** Konum hücresi: yalnızca yer bildiren yazılar ("AHIR 6 SOL", "A-5 SAĞ", "FRESH", "İGLO"); "TEMİZ GİTTİ" gibi notlar alınmaz. */
function ssKonum_(x) {
  var t = String(x || '').replace(/\s+/g, ' ').trim(), a = rsAscii_(t);
  if (!t || t.length > 30) return '';
  if (!/\d|fresh|revir|iglo|kuru|sagmal|topal|padok|ahir|buzag|kulube|dogumhane|close/.test(a)) return '';
  return kmMaske_(t);
}

/** Geçiş dönemi (doğum sonrası) bozukluğu: Cornell geçiş dönemi ölçütlerindeki başlıklar. */
function ssGecis_(t) {
  var a = rsAscii_(t);
  if (/retensiyo|retentio|retensiy|sekundin|secundin|plasenta|son atilma|son atma|son tutul|es atma|es atilma|eti(n)? at|\brs\b/.test(a)) return 'retensiyo';
  if (/humma|hipokalsem|felc|yatalak/.test(a)) return 'humma';
  if (/abomazum|sirden|deplasman|\bda\b|lda|rda/.test(a)) return 'abomazum';
  if (/ketoz|keton|asetonemi/.test(a)) return 'ketoz';
  if (/metrit|endometrit|akinti|piyometra/.test(a)) return 'metrit';
  if (/mastit|meme/.test(a)) return 'mastit';
  return '';
}

/** Teşhis metni → kategori (beslenmeyle ilişkili metabolik bozukluklar ayrı izlenir). */
function ssKategori_(t) {
  var a = rsAscii_(t);
  if (!a) return 'Belirtilmemiş';
  if (/mastit|meme/.test(a)) return 'Mastit / meme';
  if (/metrit|retensiyo|plasenta|endometrit|piyometra|akinti/.test(a)) return 'Metrit / döl yolu';
  if (/ketoz|asidoz|humma|hipokalsem|abomazum|sirden|deplasman|yagli karaciger|timpani|metabolik|felc|yatalak/.test(a)) return 'Metabolik';
  if (/topal|ayak|tirnak|dermatit|panaritium|eklem/.test(a)) return 'Topallık / ayak';
  if (/ishal|enterit|isal|kokzid/.test(a)) return 'İshal / sindirim';
  if (/solunum|pnomoni|pnemoni|oksuruk|bronsit|zaturre/.test(a)) return 'Solunum';
  if (/abort|yavru at/.test(a)) return 'Abort';
  return 'Diğer';
}

/** Tüm veteriner dosyalarından küpe bazlı olay indeksi (bellekte; çalışma boyunca bir kez kurulur). */
function ssIndeks_() {
  if (ssIndeks_.o) return ssIndeks_.o;
  var hayvan = {}, tasma = {}, buzTed = {}, buzIlk = {}, buzBek = [], bekleyen = [], dosyalar = [], cozulmeyen = 0, bugun = new Date(Date.now() + 864e5);
  function hy(k) { return hayvan[k] || (hayvan[k] = { dogum: [], toh: [], geb: [], ted: [], olum: [], abort: [], senk: [], duve: false, inek: false, cf: '' }); }
  function ekle(k, e) {
    var h = hy(k);
    if (e.cf) h.cf = e.cf;
    if (e.tip === 'D') h.duve = true;
    if (e.tip === 'I') h.inek = true;
    if (e.tur) h[e.tur].push(e);
  }
  var t0 = Date.now(), sureDoldu = false;
  ssDosyalar_().forEach(function (f) {
    // 6 dakikalık çalışma sınırı: yarım indeksle sonuç üretilmez.
    if (sureDoldu || (typeof RS_BAS_ !== 'undefined' && RS_BAS_ && Date.now() - RS_BAS_ > 290000)) { sureDoldu = true; return; }
    // Yalnızca son iki yılın kayıtları dönem hesabına girer (önceki yıllar ay sonundaki dönemi etkilemez).
    var yl = (f.getName().match(/20\d\d/) || [])[0];
    if (yl && +yl < new Date().getFullYear() - 1) return;
    var dn;
    try { dn = kaynakDonustur_(f); } catch (e) { return; }
    if (!dn || dn.hata) return;
    var cf = ssCiftlik_(f.getName()), okundu = false;
    SpreadsheetApp.openById(dn.id).getSheets().forEach(function (sh) {
      var tur = ssTur_(f.getName(), sh.getName());
      if (!tur || sureDoldu) return;
      if (typeof RS_BAS_ !== 'undefined' && RS_BAS_ && Date.now() - RS_BAS_ > 290000) { sureDoldu = true; return; }
      var r = sh.getLastRow(), c = sh.getLastColumn();
      if (!r || !c) return;
      var d = sh.getRange(1, 1, r, c).getDisplayValues(), s = null, blokTarih = null, blokKonum = '';
      okundu = true;
      for (var i = 0; i < d.length; i++) {
        var satir = d[i], yeni = ssBaslik_(satir);
        if (yeni) { s = yeni; continue; }
        // Senkronizasyon listelerinde konum, listenin üstündeki tek hücrelik başlıktır ("A-5 SOL", "A-6 SOL").
        var dolu = satir.filter(function (x) { return String(x || '').trim(); });
        if (tur === 'senk' && dolu.length === 1 && !ytKupeNorm_(dolu[0]) && /[a-zçğıöşü]/i.test(dolu[0]) && /\d/.test(dolu[0]) &&
            !/\d{1,2}[.\/]\d{1,2}[.\/]\d{4}/.test(dolu[0])) { blokKonum = kmMaske_(String(dolu[0]).trim()).slice(0, 40); s = null; continue; }
        var rt = ssTarihler_(satir, s && tur === 'dogum' ? s.tohKol : null);  // doğum satırındaki tohumlama tarihi olay tarihi değildir
        if (!s) { if (rt.length) blokTarih = rt[0]; continue; }
        var k = s.kupe !== undefined ? ytKupeNorm_(satir[s.kupe]) : '';
        var tm = s.tasma !== undefined ? String(satir[s.tasma] || '').trim() : '';
        // Küpe sütununa kısa numara (tasma / kemer) yazılmışsa tasma numarası olarak kullanılır.
        if (!k && !tm && s.kupe !== undefined) tm = String(satir[s.kupe] || '').trim();
        tm = /^\d{1,7}$/.test(tm) ? String(+tm) : '';
        if (!k && !tm) {
          // Revir listelerinde blok başlığı: "01.11.2026 REVİR TEDAVİ LİSTESİ".
          if (rt.length) blokTarih = rt[0];
          continue;
        }
        if (k && tm && cf) { tasma[cf] = tasma[cf] || {}; tasma[cf][tm] = k; }
        var tarih = null;
        if (s.bas !== undefined) tarih = seTarih_(satir[s.bas]);
        if (!tarih && rt.length) tarih = rt.reduce(function (a, b) { return b > a ? b : a; });
        if (!tarih) tarih = blokTarih;
        if (!tarih || tarih > bugun) continue;
        var tipMetin = s.tip !== undefined ? rsAscii_(satir[s.tip]) : '';
        var e = { tur: tur, t: tarih.getTime(), tip: /duve/.test(tipMetin) ? 'D' : /inek|sagmal|kuru/.test(tipMetin) ? 'I' : '', cf: cf };
        // Buzağılık tedavi dosyası (BUZAĞILIK TEDAVİ …) Şekersüt'ündür; dosyada çiftlik adı yazmaz.
        if (!cf && /buzagilik/.test(rsAscii_(f.getName()))) e.cf = 'Şekersüt';
        if (tur === 'dogum') {
          // Satırdaki en eski tarih doğuran hayvanın kendi doğum tarihiyse (doğumdan en az 400 gün önce) ilk buzağılama yaşı için alınır.
          var en = rt.reduce(function (a, b) { return b < a ? b : a; }, tarih);
          if (tarih - en > 400 * 864e5) e.anneDogum = en.getTime();
          if (s.buzKol) e.buzagi = s.buzKol.filter(function (j) { return ytKupeNorm_(satir[j]); }).length;
        }
        if (tur === 'toh' && s.tohNo !== undefined) { var no = seSayi_(satir[s.tohNo]); if (no > 0 && no < 20) e.no = no; }
        if (tur === 'ted' || tur === 'olum') {
          var tes = s.teshis !== undefined ? satir[s.teshis] : (tur === 'olum' && s.aciklama !== undefined ? satir[s.aciklama] : '');
          e.kat = ssKategori_(tes);
          e.gecis = ssGecis_(tes);
          var grupMetni = rsAscii_((s.hgrup !== undefined ? satir[s.hgrup] : '') + ' ' + (s.konum !== undefined ? satir[s.konum] : '') + ' ' +
            (s.kulube !== undefined ? 'kulube' : '') + ' ' + rsAscii_(f.getName()));
          var yas = s.yas !== undefined ? rsAscii_(satir[s.yas]) : '';
          var ayYas = /(\d+)\s*(gun|gunluk)/.test(yas) ? +RegExp.$1 / 30 : /(\d+)\s*ay/.test(yas) ? +RegExp.$1 : /(\d+)\s*(yas|yil)/.test(yas) ? +RegExp.$1 * 12 : null;
          e.buz = (ayYas !== null && ayYas < 6) || /buzag|iglo|kulube|sut emen|mama/.test(grupMetni);
          if (s.dogT !== undefined) { var dt = seTarih_(satir[s.dogT]); if (dt && dt < tarih) e.dogT = dt.getTime(); }
          e.konum = s.konum !== undefined ? ssKonum_(satir[s.konum]) : '';
          var bt = s.bit !== undefined ? seTarih_(satir[s.bit]) : null;
          e.bit = bt && bt >= tarih ? bt.getTime() : e.t;
        }
        if (tur === 'senk') { if (!blokKonum) continue; e.konum = blokKonum; }
        if (tur === 'geb' && s.konum !== undefined) e.konum = ssKonum_(satir[s.konum]);
        if (tur === 'geb') {
          var so = s.sonuc !== undefined ? rsAscii_(satir[s.sonuc]) : '';
          e.gebe = /gebe/.test(so) && !/degil|bos/.test(so);
          e.bos = /bos|degil/.test(so);
          var g = s.gun !== undefined ? seSayi_(satir[s.gun]) : 0;
          e.gun = g > 0 && g < 300 ? g : 0;
          if (!e.gebe && !e.bos) continue;
        }
        // Buzağı tedavileri küpe çözümünden bağımsız sayılır (buzağılar çoğunlukla tasma / geçici numarayla yazılır).
        if (tur === 'ted' && e.buz) buzBek.push([e.cf || cf, Utilities.formatDate(tarih, 'Europe/Istanbul', 'yyyy-MM'), k, tm]);
        if (k) ekle(k, e);
        else bekleyen.push([cf, tm, e]);
      }
    });
    if (okundu) dosyalar.push(kmMaske_(f.getName()));
  });
  // Yalnızca tasma numarası yazılan kayıtlar: aynı çiftliğin dosyalarındaki küpe–tasma eşlerinden çözülür.
  bekleyen.forEach(function (x) {
    var k = x[0] && tasma[x[0]] ? tasma[x[0]][x[1]] : '';
    if (k) ekle(k, x[2]); else cozulmeyen++;
  });
  // Buzağı tedavileri: çiftliği yazmayan satırlar (buzağılık dosyası) hayvanın diğer kayıtlarındaki çiftliğe bağlanır.
  buzBek.forEach(function (x) {
    var k = x[2] || (x[0] && x[3] && tasma[x[0]] ? tasma[x[0]][x[3]] : ''), cf = x[0] || (k && hayvan[k] ? hayvan[k].cf : '');
    if (!cf) return;
    // Her buzağı yalnızca İLK tedavi gördüğü ayda sayılır: dönem toplamı = tedavi gören farklı buzağı (hastalanma oranı için).
    var id = cf + '|' + (k || x[3]);
    if (!buzIlk[id] || x[1] < buzIlk[id]) buzIlk[id] = x[1];
  });
  Object.keys(buzIlk).forEach(function (id) {
    var a = id.split('|')[0] + '|' + buzIlk[id];
    (buzTed[a] = buzTed[a] || {})[id] = 1;
  });
  Object.keys(hayvan).forEach(function (k) {
    ['dogum', 'toh', 'geb', 'ted', 'olum', 'abort', 'senk'].forEach(function (t) { hayvan[k][t].sort(function (a, b) { return a.t - b.t; }); });
  });
  // Çiftliğin kendi gebelik süresi: doğumdan önceki son tohumlamaya kadar geçen gün (250–300 gün arası kayıtlar).
  var sureler = [];
  Object.keys(hayvan).forEach(function (k) {
    var h = hayvan[k];
    h.dogum.forEach(function (dg) {
      var t = h.toh.filter(function (x) { return x.t < dg.t; }).pop();
      if (!t) return;
      var g = Math.round((dg.t - t.t) / 864e5);
      if (g >= 250 && g <= 300) sureler.push(g);
    });
  });
  var gebelikSuresi = sureler.length >= 10 ? Math.round(sureler.reduce(function (a, b) { return a + b; }, 0) / sureler.length) : SS_GEBELIK_VARSAYILAN_;
  ssIndeks_.o = { hayvan: hayvan, buzTed: buzTed, cozulmeyen: cozulmeyen, dosyalar: dosyalar, gebelikSuresi: gebelikSuresi, gebelikOrnek: sureler.length,
    sureDoldu: sureDoldu, sure: Date.now() - t0 };
  return ssIndeks_.o;
}

/** Rasyon / küpe listesi grup adı → sınıf. */
function ssSinif_(ad) {
  var a = rsAscii_(ad);
  if (/close|yakin|transition|dogum oncesi/.test(a)) return 'close';
  if (/fresh|taze/.test(a)) return 'fresh';
  if (/revir|hasta|topal/.test(a)) return 'revir';
  if (/kuru/.test(a)) return 'kuru';
  if (/gebe ?duve/.test(a)) return 'gebeduve';
  if (/besi|ithal|dana|tosun|erkek/.test(a)) return 'besi';
  if (/duve/.test(a)) return 'duve';
  if (/yuksek/.test(a)) return 'yuksek';
  if (/orta|dusuk/.test(a)) return 'orta';
  if (/sagmal|verim|sagilan|inek/.test(a)) return 'sagmal';
  if (/buzagi|mama|kulube|iglo|sut emen/.test(a)) return 'buzagi';
  return 'diger';
}

var SS_DONEMLER_ = [
  ['fresh', 'Taze (doğumdan sonraki 0–21 gün)', [['fresh'], ['yuksek'], ['sagmal']]],
  ['sagmal', 'Sağmal (laktasyonda)', [['sagmal', 'yuksek', 'orta', 'fresh']]],
  ['kuru', 'Kuru (doğuma 22–60 gün)', [['kuru'], ['close']]],
  ['close', 'Close-up (doğuma 0–21 gün)', [['close']]],
  ['duveClose', 'Gebe düve, doğuma 0–21 gün', [['close'], ['gebeduve']]],
  ['gebeDuve', 'Gebe düve', [['gebeduve'], ['duve']]],
  ['gecikmis', 'Beklenen doğum tarihi geçmiş (doğum kaydı yok)', []],
  ['revir', 'Ay sonunda revirde / tedavide', []]
];

/**
 * gruplar: [{ad, kupeler}] (yem tüketimi grup küpe listeleri). yil, ay: dosyanın dönemi; dönem ay sonuna göre belirlenir.
 * Dönüş yalnızca sayıdır.
 */
function ssAnaliz_(gruplar, yil, ay) {
  var ix = ssIndeks_(), D = new Date(yil, ay, 0, 23, 59).getTime(), ayBas = new Date(yil, ay - 1, 1).getTime(), gun = 864e5, gun_ = gun;
  var grupOf = {}, sinifVar = {};
  gruplar.forEach(function (g) {
    sinifVar[ssSinif_(g.ad)] = g.ad;
    g.kupeler.forEach(function (k) { if (!grupOf[k]) grupOf[k] = g.ad; });
  });
  var o = { tarih: Utilities.formatDate(new Date(D), 'Europe/Istanbul', 'yyyy-MM-dd'), gebelikSuresi: ix.gebelikSuresi,
    gebelikOrnek: ix.gebelikOrnek, kayitli: 0, kayitsiz: 0, donem: [], vaka: {}, tedaviGun: {}, konum: {}, konumKat: {}, yer: {}, dogum: {}, toh: {}, geb: {},
    olum: {}, listeDisi: { vaka: 0, dogum: 0, toh: 0 }, cozulmeyenTasma: ix.cozulmeyen, dosyalar: ix.dosyalar, indeksSure: ix.sure };
  if (ix.sureDoldu) return { sureDoldu: true };
  var donem = {};
  SS_DONEMLER_.forEach(function (x) {
    var bek = null;
    for (var p = 0; p < x[2].length && !bek; p++) if (x[2][p].some(function (s) { return sinifVar[s]; })) bek = x[2][p];
    donem[x[0]] = { ad: x[0], etiket: x[1], toplam: 0, uygun: 0, beklenen: bek ? bek.map(function (s) { return sinifVar[s]; }).filter(Boolean) : [], gruplar: {} };
  });
  function say(m, k, n) { m[k] = (m[k] || 0) + (n || 1); }
  Object.keys(grupOf).forEach(function (k) {
    var h = ix.hayvan[k], g = grupOf[k];
    if (!h) { o.kayitsiz++; return; }
    o.kayitli++;
    if (h.olum.some(function (e) { return e.t <= D; })) return;
    var once = function (l) { return l.filter(function (e) { return e.t <= D; }); };
    var dogum = once(h.dogum).pop(), sonDogum = dogum ? dogum.t : 0;
    var gebl = once(h.geb).filter(function (e) { return e.t > sonDogum; }), sonGeb = gebl.pop();
    var abortSonra = sonGeb && once(h.abort).some(function (e) { return e.t > sonGeb.t; });
    var duve = !dogum && (h.duve || !h.inek);
    var d = null;
    if (dogum && (D - sonDogum) / gun <= 21) d = 'fresh';
    else if (sonGeb && sonGeb.gebe && !abortSonra) {
      var toh = once(h.toh).filter(function (e) { return e.t > sonDogum && e.t <= sonGeb.t; }).pop();
      var gebeBas = toh ? toh.t : sonGeb.gun ? sonGeb.t - sonGeb.gun * gun : 0;
      if (gebeBas) {
        var kalan = (gebeBas + ix.gebelikSuresi * gun - D) / gun;
        if (kalan < -10) d = 'gecikmis';
        else if (kalan <= 21) d = duve ? 'duveClose' : 'close';
        else if (kalan <= 60 && !duve) d = 'kuru';
        else d = duve ? 'gebeDuve' : 'sagmal';
      }
    } else if (dogum) d = 'sagmal';
    if (d) {
      var x = donem[d];
      x.toplam++; say(x.gruplar, g);
      if (x.beklenen.indexOf(g) >= 0 || (d === 'sagmal' && x.beklenen.length && /sagmal|yuksek|orta|fresh/.test(ssSinif_(g)))) x.uygun++;
    }
    if (h.ted.some(function (e) { return e.t <= D && e.bit >= D - 2 * gun; })) { donem.revir.toplam++; say(donem.revir.gruplar, g); }
    // Son bilinen konum (son 60 gün içindeki tedavi, gebelik muayenesi ya da senkronizasyon kaydı): haritada bölme dağılımı.
    var kl = h.ted.concat(h.geb, h.senk).filter(function (e) { return e.konum && e.t <= D && e.t >= D - 60 * gun; })
      .sort(function (a, b) { return b.t - a.t; })[0];
    if (kl) { o.yer[kl.konum] = o.yer[kl.konum] || {}; say(o.yer[kl.konum], d || 'diger'); }
  });
  o.donem = SS_DONEMLER_.map(function (x) { return donem[x[0]]; }).filter(function (x) { return x.toplam > 0; });
  // Günlük olaylar (günlük / haftalık / aylık / yıllık görünüm için): gün → "tür|…|grup" → sayı. Hastalıkta YENİ vaka sayılır:
  // aynı hayvanda aynı kategoride son 7 günde kayıt yoksa (revir listeleri günlüktür; tedavideki hayvan her gün tekrar yazılır).
  o.gunluk = {};
  function gunEkle(t, anahtar, n) {
    var g = Utilities.formatDate(new Date(t), 'Europe/Istanbul', 'yyyy-MM-dd'), m = o.gunluk[g] = o.gunluk[g] || {};
    m[anahtar] = (m[anahtar] || 0) + (n || 1);
  }
  Object.keys(ix.hayvan).forEach(function (k) {
    var h = ix.hayvan[k], g = grupOf[k] || 'Grup listesinde yok', son = {};
    h.ted.forEach(function (e) {
      var yeni = !son[e.kat] || e.t - son[e.kat] > 7 * gun_;
      son[e.kat] = e.t;
      if (yeni && e.t >= ayBas && e.t <= D) gunEkle(e.t, 'vaka|' + e.kat + '|' + g);
    });
    h.dogum.forEach(function (e) { if (e.t >= ayBas && e.t <= D) gunEkle(e.t, 'dogum|' + g); });
    h.toh.forEach(function (e) { if (e.t >= ayBas && e.t <= D) gunEkle(e.t, 'toh|' + g); });
    h.geb.forEach(function (e) { if (e.t >= ayBas && e.t <= D) gunEkle(e.t, (e.gebe ? 'gebe|' : 'bos|') + g); });
    h.olum.forEach(function (e) { if (e.t >= ayBas && e.t <= D) gunEkle(e.t, 'olum|' + e.kat + '|' + g); });
  });
  // Ay içindeki olaylar: listedeki grubuna göre.
  Object.keys(ix.hayvan).forEach(function (k) {
    var h = ix.hayvan[k], g = grupOf[k], ici = function (e) { return e.t >= ayBas && e.t <= D; };
    // Revir listeleri günlüktür (aynı hayvan her gün yazılır): hayvan × kategori ve hayvan × konum bir kez sayılır.
    var katlar = {}, konumlar = {}, gunler = {}, konumKat = {};
    // Teşhisli kayıtta konum, konumlu kayıtta teşhis yazmayabilir (revir listesi bölme başlığıyla, tedavi listesi teşhisle tutulur):
    // aynı hayvanın ±7 gün içindeki diğer kaydından tamamlanır.
    var yakin = function (e, alan, gecerli) {
      var en = null, fark = 7 * gun + 1;
      h.ted.concat(h.geb, h.senk).forEach(function (x) {
        if (x === e || !gecerli(x[alan])) return;
        var f = Math.abs(x.t - e.t);
        if (f < fark) { fark = f; en = x[alan]; }
      });
      return en;
    };
    h.ted.filter(ici).forEach(function (e) {
      katlar[e.kat] = true;
      var kn = e.konum || yakin(e, 'konum', function (v) { return !!v; });
      var kt = e.kat && e.kat !== 'Belirtilmemiş' ? e.kat : yakin(e, 'kat', function (v) { return v && v !== 'Belirtilmemiş'; }) || e.kat;
      if (kn) konumKat[kn + '\u0001' + kt] = true;
      if (e.konum) konumlar[e.konum] = true;
      gunler[Math.floor(e.t / gun)] = true;
    });
    Object.keys(konumlar).forEach(function (kn) { say(o.konum, kn); });
    // Bölme × hastalık: ay içinde o bölmede o kategoride tedavi gören hayvan (hayvan başına bir kez).
    Object.keys(konumKat).forEach(function (x) { var p = x.split('\u0001'); o.konumKat[p[0]] = o.konumKat[p[0]] || {}; say(o.konumKat[p[0]], p[1]); });
    if (Object.keys(katlar).length) {
      if (!g) o.listeDisi.vaka++;
      else {
        Object.keys(katlar).forEach(function (kt) { o.vaka[kt] = o.vaka[kt] || {}; say(o.vaka[kt], g); });
        say(o.tedaviGun, g, Object.keys(gunler).length);
      }
    }
    h.dogum.filter(ici).forEach(function () { if (g) say(o.dogum, g); else o.listeDisi.dogum++; });
    h.toh.filter(ici).forEach(function () { if (g) say(o.toh, g); else o.listeDisi.toh++; });
    h.geb.filter(ici).forEach(function (e) { if (!g) return; o.geb[g] = o.geb[g] || [0, 0]; o.geb[g][e.gebe ? 0 : 1]++; });
    h.olum.filter(ici).forEach(function (e) { if (g) { o.olum[e.kat] = o.olum[e.kat] || {}; say(o.olum[e.kat], g); } });
  });
  return o;
}

// ---- Metabolik profil analiz raporları (laboratuvar PDF'leri: "Metabolik Profil_… (Fethiye Şubesi)_13.11.2026.pdf") ----
// Kan serumu değerleri raporun kendi referans aralıklarıyla (MSD Veterinary Manual) karşılaştırılır; sonuç GRUP bazında saklanır
// (numune kodunun sonundaki harf: K, B, O …). Numune / hayvan numaraları saklanmaz. PDF metni, uygulama klasöründe geçici bir
// Google Dokümanına dönüştürülerek okunur ve geçici doküman hemen çöpe atılır; kaynak PDF'ye dokunulmaz.
var SS_MP_DOSYA_ = 'metabolik_profil.json';
var SS_MP_SURUM_ = 1;
var SS_MP_PARAM_ = [
  ['bun', 'BUN', 'mg/dl'], ['ca', 'Kalsiyum', 'mg/dl'], ['p', 'Fosfor', 'mg/dl'], ['mg', 'Magnezyum', 'mg/dl'], ['ast', 'AST', 'U/L'],
  ['ggt', 'GGT', 'U/L'], ['glu', 'Glukoz', 'mg/dl'], ['kol', 'Kolesterol', 'mg/dl'], ['tp', 'Total protein', 'g/dl'], ['alb', 'Albümin', 'g/dl'],
  ['bhb', 'BHB (keton)', 'mmol/l'], ['nefa', 'NEFA', 'mmol/l']
];

function ssMpMetin_(f) {
  if (typeof Drive === 'undefined') throw new Error('Drive API hizmeti ekli değil');
  var kl = DriveApp.getFolderById(UYGULAMA_VERI_KLASOR_), y, ad = 'geçici metin – ' + f.getName();
  try { y = Drive.Files.copy({ name: ad, mimeType: MimeType.GOOGLE_DOCS, parents: [kl.getId()] }, f.getId()); }
  catch (e) { y = Drive.Files.copy({ title: ad, mimeType: MimeType.GOOGLE_DOCS, parents: [{ id: kl.getId() }] }, f.getId(), { convert: true, ocr: true }); }
  // Metin Drive dışa aktarımıyla alınır (DocumentApp yeni bir yetki isterdi; Drive yetkisi zaten var).
  try {
    var r = UrlFetchApp.fetch('https://www.googleapis.com/drive/v3/files/' + y.id + '/export?mimeType=text%2Fplain',
      { headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() }, muteHttpExceptions: true });
    if (r.getResponseCode() !== 200) throw new Error('Metin alınamadı (' + r.getResponseCode() + ')');
    return r.getContentText();
  }
  finally { try { DriveApp.getFileById(y.id).setTrashed(true); } catch (e2) {} }
}

function ssMpSayi_(x) { x = String(x || '').trim(); return /^-$/.test(x) || !x ? null : seSayi_(x); }

/** Rapor metni → grup bazında özet. */
function ssMpCoz_(metin, dosyaAdi) {
  var t = String(metin || '').replace(/ /g, ' ');
  var ref = [], m, re = /(\d+[.,]\d+)\s*-\s*(\d+[.,]\d+)/g;
  while ((m = re.exec(t)) && ref.length < 11) ref.push([seSayi_(m[1].replace('.', ',')), seSayi_(m[2].replace('.', ','))]);
  var nefa = t.match(/<\s*(\d+[.,]\d+)/);
  ref.push([null, nefa ? seSayi_(nefa[1].replace('.', ',')) : null]);
  var tarih = (t.match(/RAPOR TAR[İI]H[İI][\s\S]{0,80}?(\d{2}\.\d{2}\.\d{4})/i) || dosyaAdi.match(/(\d{2}\.\d{2}\.\d{4})/) || [])[1] || '';
  var raporNo = (t.match(/\bMP_\d+\b/) || [''])[0];
  var deger = '(\\d+(?:[.,]\\d+)?|-)';
  var satir = new RegExp('(?:^|\\s)\\d{1,3}\\.\\s+([ŞTSFAP])\\s*-?\\s*\\d{1,6}(?:\\s*-?\\s*([A-ZÇĞİÖŞÜ]))?' + new Array(13).join('\\s+' + deger), 'g');
  var gruplar = {}, n = 0;
  while ((m = satir.exec(t))) {
    var h = m[2] || '—', g = gruplar[h] = gruplar[h] || { harf: h, n: 0, toplam: {}, sayi: {}, yuksek: {}, dusuk: {} };
    g.n++; n++;
    SS_MP_PARAM_.forEach(function (p, i) {
      var v = ssMpSayi_(m[3 + i]);
      if (v === null) return;
      g.toplam[p[0]] = (g.toplam[p[0]] || 0) + v; g.sayi[p[0]] = (g.sayi[p[0]] || 0) + 1;
      var r = ref[i] || [];
      if (r[1] !== null && r[1] !== undefined && v > r[1]) g.yuksek[p[0]] = (g.yuksek[p[0]] || 0) + 1;
      if (r[0] !== null && r[0] !== undefined && v < r[0]) g.dusuk[p[0]] = (g.dusuk[p[0]] || 0) + 1;
    });
  }
  var l = Object.keys(gruplar).map(function (k) {
    var g = gruplar[k], ort = {};
    Object.keys(g.toplam).forEach(function (p) { ort[p] = Math.round(g.toplam[p] / g.sayi[p] * 100) / 100; });
    return { harf: g.harf, n: g.n, ort: ort, olculen: g.sayi, yuksek: g.yuksek, dusuk: g.dusuk };
  }).sort(function (a, b) { return a.harf.localeCompare(b.harf); });
  return { tarih: tarih, raporNo: raporNo, numune: n, ciftlik: ssCiftlik_(dosyaAdi) || ssCiftlik_(t.slice(0, 400)),
    referans: SS_MP_PARAM_.map(function (p, i) { return { kod: p[0], ad: p[1], birim: p[2], alt: (ref[i] || [])[0], ust: (ref[i] || [])[1] }; }),
    gruplar: l };
}

/** Drive'daki metabolik profil raporları (aynı ad ve boyuttaki kopyalar bir kez). Önbellek yalnızca grup özetlerini tutar. */
function ssMetabolik_() {
  var onb = kmJsonOku_(SS_MP_DOSYA_, {}), yeni = {}, gorulen = {};
  if (onb.surum !== SS_MP_SURUM_) onb = { surum: SS_MP_SURUM_, dosyalar: {} };
  var it = DriveApp.searchFiles("title contains 'Metabolik Profil' and trashed = false");
  while (it.hasNext()) {
    var f = it.next();
    if (f.getMimeType() !== MimeType.PDF) continue;
    var anahtar = f.getName() + '|' + f.getSize();
    if (gorulen[anahtar]) continue;
    gorulen[anahtar] = true;
    var id = f.getId(), imza = String(f.getLastUpdated().getTime()), k = onb.dosyalar[id];
    if (k && k.imza === imza) { yeni[id] = k; continue; }
    if (typeof RS_BAS_ !== 'undefined' && RS_BAS_ && Date.now() - RS_BAS_ > 300000) continue;
    var o;
    try { o = ssMpCoz_(ssMpMetin_(f), f.getName()); } catch (e) { o = { hata: String(e).slice(0, 200) }; }
    o.imza = imza; o.ad = kmMaske_(f.getName());
    yeni[id] = o;
  }
  kmJsonYaz_(SS_MP_DOSYA_, { surum: SS_MP_SURUM_, dosyalar: yeni });
  return Object.keys(yeni).map(function (id) { var x = JSON.parse(JSON.stringify(yeni[id])); delete x.imza; return x; })
    .sort(function (a, b) { return String(b.tarih).split('.').reverse().join('').localeCompare(String(a.tarih).split('.').reverse().join('')); });
}

/** Ekran için önbellekteki metabolik profil özetleri (dosya okumaz). */
function ssMetabolikOnb_() {
  var o = kmJsonOku_(SS_MP_DOSYA_, {}) || {}, d = o.dosyalar || {};
  return Object.keys(d).map(function (id) { var x = JSON.parse(JSON.stringify(d[id])); delete x.imza; return x; })
    .sort(function (a, b) { return String(b.tarih).split('.').reverse().join('').localeCompare(String(a.tarih).split('.').reverse().join('')); });
}


// ---- Sürü performansı: döl verimi, geçiş dönemi, buzağı (çiftlik × ay; yalnızca toplam ve sayı) ----
// Ortalamalar ay ay "toplam (_t) ve adet (_n)" olarak saklanır; ekranda istenen döneme (hafta / ay / yıl) toplanıp bölünür.
var SS_PF_DOSYA_ = 'suru_performans.json';
var SS_PF_SURUM_ = 5;  // 5: buzağı ilk tedavi ayında bir kez sayılır  // 3: buzağı tedavileri tasma / geçici numarayla da sayılır  // 2: geri dönen (yeniden tohumlanan) inekler gebe değil sayılır; 300 günden kısa buzağılama aralığı alınmaz

function ssPerformans_() {
  var imza = ssImza_(), eski = kmJsonOku_(SS_PF_DOSYA_, null);
  if (eski && eski.surum === SS_PF_SURUM_ && eski.imza === imza) return eski;
  var ix = ssIndeks_();
  if (ix.sureDoldu) return eski;
  var gun = 864e5, bas = new Date(new Date().getFullYear() - 1, 0, 1).getTime(), c = {};
  function ay(t) { return Utilities.formatDate(new Date(t), 'Europe/Istanbul', 'yyyy-MM'); }
  function ekle(cf, t, k, v) {
    if (!cf || t < bas) return;
    var m = (c[cf] = c[cf] || {})[ay(t)] = c[cf][ay(t)] || {};
    m[k] = (m[k] || 0) + (v === undefined ? 1 : v);
  }
  Object.keys(ix.hayvan).forEach(function (k) {
    var h = ix.hayvan[k];
    // Tohumlamanın sonucu: sonraki tohumlamadan önce (25–100 gün) gebelik muayenesi ya da 260–295 gün sonra doğum.
    function sonuc(x, i) {
      var y = h.toh[i + 1], ust = Math.min(y ? y.t : Infinity, x.t + 100 * gun);
      var g = h.geb.filter(function (e) { return e.t > x.t + 25 * gun && e.t <= ust; })[0];
      if (g) return g.gebe ? 1 : 0;
      if (h.dogum.some(function (d) { return d.t >= x.t + 260 * gun && d.t <= x.t + 295 * gun; })) return 1;
      // Muayene kaydı yoksa: 18–100 gün içinde yeniden tohumlanan inek kızgınlığa geri dönmüştür (gebe değil).
      if (y && y.t >= x.t + 18 * gun && y.t <= x.t + 100 * gun) return 0;
      return null;
    }
    function oncekiDogum(t) { return h.dogum.filter(function (d) { return d.t < t; }).pop(); }
    h.dogum.forEach(function (dg, i) {
      var cf = dg.cf || h.cf, onceki = i > 0 ? h.dogum[i - 1] : null;
      if (onceki && dg.t - onceki.t < 250 * gun) return;  // aynı doğumun ikinci satırı (ikiz)
      ekle(cf, dg.t, 'dogum');
      if (dg.buzagi !== undefined) ekle(cf, dg.t, 'buzDogan', dg.buzagi);
      if (onceki) { var ba = (dg.t - onceki.t) / gun; if (ba >= 300 && ba <= 900) { ekle(cf, dg.t, 'ba_t', ba); ekle(cf, dg.t, 'ba_n'); } }
      else if ((dg.tip === 'D' || (h.duve && dg.tip !== 'I')) && dg.anneDogum) {
        ekle(cf, dg.t, 'iby_t', (dg.t - dg.anneDogum) / gun / 30.4); ekle(cf, dg.t, 'iby_n');
      }
      // Geçiş dönemi: doğumdan sonraki 30 gün içinde ilk kez görülen bozukluklar (her doğum için her tür bir kez).
      var gor = {};
      h.ted.forEach(function (e) { if (e.gecis && e.t >= dg.t - gun && e.t <= dg.t + 30 * gun) gor[e.gecis] = true; });
      Object.keys(gor).forEach(function (g) { ekle(cf, dg.t, 'gc_' + g); });
    });
    h.toh.forEach(function (x, i) {
      var cf = x.cf || h.cf, lc = oncekiDogum(x.t), ilk = lc ? !h.toh.some(function (y) { return y.t > lc.t && y.t < x.t; })
        : !h.toh.some(function (y) { return y.t < x.t && y.t > x.t - 400 * gun; });
      ekle(cf, x.t, 'toh');
      if (lc && ilk) { ekle(cf, x.t, 'itg_t', (x.t - lc.t) / gun); ekle(cf, x.t, 'itg_n'); }
      var so = sonuc(x, i);
      if (ilk && so !== null) { ekle(cf, x.t, 'ilk_n'); if (so) ekle(cf, x.t, 'ilk_g'); }
      if (so === 1) {
        var once = lc ? lc.t : x.t - 400 * gun, say = h.toh.filter(function (y) { return y.t > once && y.t <= x.t; }).length;
        ekle(cf, x.t, 'gbt_t', say); ekle(cf, x.t, 'gbt_n');
        if (lc) { ekle(cf, x.t, 'sp_t', (x.t - lc.t) / gun); ekle(cf, x.t, 'sp_n'); }
      }
    });
    // Buzağı: ay içinde tedavi gören (her buzağı ayda bir kez) ve ölen buzağılar.
    h.olum.forEach(function (e) { ekle(e.cf || h.cf, e.t, 'olum'); if (e.buz) ekle(e.cf || h.cf, e.t, 'buzOlum'); });
  });
  // Buzağı: ay içinde tedavi gören farklı buzağı sayısı (küpe ya da tasma numarasına göre; numaralar saklanmaz).
  Object.keys(ix.buzTed || {}).forEach(function (a) {
    var p = a.split('|'), cf = p[0], m = p[1];
    if (m < ay(bas)) return;
    var x = (c[cf] = c[cf] || {})[m] = c[cf][m] || {};
    x.buzHasta = (x.buzHasta || 0) + Object.keys(ix.buzTed[a]).length;
  });
  var o = { surum: SS_PF_SURUM_, imza: imza, zaman: Utilities.formatDate(new Date(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm'), ciftlik: c };
  kmJsonYaz_(SS_PF_DOSYA_, o);
  return o;
}

function ssPerformansGuncel_() {
  var o = kmJsonOku_(SS_PF_DOSYA_, null);
  return !!(o && o.surum === SS_PF_SURUM_ && o.imza === ssImza_());
}

function ssPerformansBaslat_(dk) {
  ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'ssPerformansArka_'; })
    .forEach(function (t) { ScriptApp.deleteTrigger(t); });
  ScriptApp.newTrigger('ssPerformansArka_').timeBased().after(dk * 60 * 1000).create();
}

/** Arka plan: sürü performansı kendi 6 dakikalık çalışmasında hesaplanır; süre yetmezse en çok 3 kez yeniden denenir. */
function ssPerformansArka_() {
  var kilit = LockService.getUserLock();
  if (!kilit.tryLock(30000)) { ssPerformansBaslat_(2); return; }
  var pr = PropertiesService.getScriptProperties(), deneme = +(pr.getProperty('SS_PF_DENEME') || 0) + 1;
  try {
    ScriptApp.getProjectTriggers().filter(function (t) { return t.getHandlerFunction() === 'ssPerformansArka_'; })
      .forEach(function (t) { ScriptApp.deleteTrigger(t); });
    RS_BAS_ = Date.now();
    var o = null;
    try { o = ssPerformans_(); }
    catch (e) { kmJsonYaz_(SS_PF_DOSYA_, { surum: 0, hata: String(e && e.message || e).slice(0, 300), zaman: new Date().toISOString() }); }
    if (o && o.imza === ssImza_()) {
      pr.deleteProperty('SS_PF_DENEME');
      var hp = kmJsonOku_(RS_SONUC_, null);
      if (hp) kmJsonYaz_(RS_HAFIF_, rsHafif_(hp));
    } else if (deneme < 3) { pr.setProperty('SS_PF_DENEME', String(deneme)); ssPerformansBaslat_(2); }
    else pr.deleteProperty('SS_PF_DENEME');
  } finally { kilit.releaseLock(); }
}

function ssPerformansOnb_() { var o = kmJsonOku_(SS_PF_DOSYA_, null); return o ? o.ciftlik || {} : {}; }

/** Düzenleyiciden elle çalıştırma: sürü performansı göstergelerini hemen hesaplar (işlev listesinde görünür). */
function suruPerformansiHesapla() { ssPerformansArka_(); }
