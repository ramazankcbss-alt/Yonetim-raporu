/**
 * Kayıt gir menüsü (2027 veteriner, bakım onarım, ESK, tarım icmal ve işletme raporu dosyalarında aynı kod).
 * Formu sayfanın başlık satırından kurar (ilk 6 satırda en az 3 dolu hücresi olan ilk satır; çoğunda 1., tarım
 * icmalinin çiftlik sayfalarında 4. satır); formüllü (gri) sütunlara yazmaz; seçenekleri Listeler sayfasından alır.
 * Yalnızca bu dosyaya yazar; dışarıya veri göndermez.
 * @OnlyCurrentDoc
 */
var VM_HARIC_ = ['Açıklama', 'Listeler', 'ÖZET', 'AYLIK ÖZET', 'GÜNLÜK BAKIM', 'ARAÇ ÖZETİ', 'ÜRETİM ÖZETİ', 'ÜRÜN STOK DURUMU', 'TARLA BAZINDA ÜRÜN', 'MALİYET ÖZETİ', 'GİRDİ STOK DURUMU'];
var VM_TEDAVI_ = ['TEDAVİ', 'BUZAĞILIK TEDAVİ'];
/** Her güne tek satır yazılan sayfalar: aynı tarih ikinci kez yazılmaz (işletme raporu). */
var VM_GUNLUK_ = ['HAYVAN SAYISI', 'SÜT', 'SÜRÜDEN ÇIKANLAR', 'PERSONEL SAYISI', 'BAKIM HİZMET GİDERİ'];
/** Başlık → Listeler sayfasındaki liste adı. */
var VM_LISTE_ = [
  [/^HAYVAN GRUBU$/, 'Hayvan grubu'], [/^GEBELİK DURUMU$/, 'Gebelik durumu'], [/^TEŞHİS$/, 'Teşhis'],
  [/CİNSİYET$/, 'Cinsiyet'], [/^DÜVE \/ İNEK$/, 'Düve / İnek'], [/^İKİZ \/ TEK$/, 'İkiz / Tek'], [/IRK$/, 'Irk'],
  [/^BUZAĞI \d DURUM$/, 'Buzağı durumu'], [/^TESPİT$/, 'Tespit'], [/^SİGORTA$/, 'Sigorta'], [/^KESİM TİPİ$/, 'Kesim tipi'],
  [/^KESİM ŞEKLİ$/, 'Kesim şekli'], [/^UYGULANAN GRUP$/, 'Aşı grubu'], [/^GELDİĞİ YER$/, 'Çiftlik / yer'],
  // Tarım icmali
  [/^ÜRÜN( ADI)?$/, 'Ürün'], [/^ÇİFTLİK$/, 'Çiftlik'], [/^GİDER KALEMİ$/, 'Gider kalemi'], [/^GELİR KALEMİ$/, 'Gelir kalemi'],
  [/^GELİŞİM DÖNEMİ$/, 'Gelişim dönemi'], [/^HAREKET TÜRÜ$/, 'Stok hareketi'], [/^ALICI TÜRÜ$/, 'Alıcı türü'],
  [/^MALZEME$/, 'Girdi malzemesi'], [/^GİRDİ HAREKETİ$/, 'Girdi hareketi']
];
/** Sayfaya özel başlık eşleşmeleri. */
var VM_SAYFA_LISTE_ = {
  'TEDAVİ': { 'SONUÇ': 'Tedavi sonucu' }, 'BUZAĞILIK TEDAVİ': { 'SONUÇ': 'Tedavi sonucu' },
  'GEBELİK MUAYENESİ': { 'SONUÇ': 'Gebelik sonucu' }, 'ABORT - ÖLÜ DOĞUM': { 'TÜR': 'Abort türü' },
  'SENKRONİZASYON': { 'UYGULAMA': 'Senkronizasyon' }
};
/** Numara niteliğindeki sütunlar metin olarak yazılır; seri girişte her kayıttan sonra temizlenir. */
var VM_KIMLIK_ = /KÜPE|TASMA|KEMER|İŞLETME NO|KULÜBE \/|BELGE NO|KARTELA|BİLET NO|KANTAR FİŞİ|PLAKA|İRSALİYE/;
/** Yalnızca bu başlıklar sayı kutusu olur; diğerlerine (uygulama yapan, konum, ahır …) yazı yazılır. */
var VM_SAYI_ = /Miktar$|MİKTAR|DEKAR|\(da\)|^Tutar|[Ss]aati \/ km|Periyot|Model yılı|SAYISI|ADET$|TARTIM|TONAJ|AĞIRLI|^İCMAL$|EKSİK|ÖLEN$|^ÖLÜ \/ KESİM$|\(KG\)|₺|\(L\)|°C|\(%\)|^PH$|LAKTİK|YOĞUNLUK|SOMATİK|BAKTERİ|^ERKEK$|^DİŞİ$|MAMA|UYGULANAN$|İNEK|DÜVE|GÖSTEREN|TOHUMLANAN|GÜN\)|\(BAŞ\)|\(KİŞİ\)/;

function onOpen() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), ad = ss.getName();
  var baslik = /VETER[İI]NER/i.test(ad) ? 'Veteriner İşlemleri' : /TARIM/i.test(ad) ? 'Tarım İşlemleri' :
    /İŞLETME RAPORU/i.test(ad) ? 'İşletme İşlemleri' : 'Yönetici İşlemleri';
  var m = SpreadsheetApp.getUi().createMenu(baslik);
  if (tfSayfalar_(ss).length) m.addItem('Tarımsal faaliyet ekle', 'tfFormuAc');
  // İşletme raporu (GunlukRapor.gs): günlük giriş tek ekranda.
  if (typeof grFormuAc === 'function' && ss.getSheetByName('HAYVAN SAYISI') && ss.getSheetByName('PERSONEL SAYISI')) m.addItem('Günlük rapor gir', 'grFormuAc');
  m.addItem('Kayıt gir', 'vetFormuAc');
  if (VM_TEDAVI_.some(function (n) { return ss.getSheetByName(n); })) m.addItem('Tedavi sonucunu güncelle', 'vetSonucAc');
  if (ss.getSheetByName('ÜRÜN GELİŞİM') && ss.getSheetByName('PARSEL')) m.addItem('Ürün gelişim satırlarını güncelle', 'ugSatirlariGuncelle');
  if (ss.getSheetByName('TARLA HARİTASI') && ss.getSheetByName('PARSEL')) m.addItem('Tarla haritası anlık aktarımını kur (bir kez, dosya sahibi)', 'thAktarimKur');
  // Sayfa grupları (SayfaGruplari.gs) bu menünün alt menüsü olarak da eklenir.
  if (typeof sgUygula_ === 'function') m.addSeparator().addSubMenu(SpreadsheetApp.getUi().createMenu('Sayfa grupları')
    .addItem('Tüm sayfalar', 'sgTumu').addSeparator()
    .addItem('Genel', 'sgGenel').addItem('Günlük faaliyet', 'sgGunluk').addItem('Ürün takibi', 'sgUrun')
    .addItem('Maliyet ve sonuç', 'sgMaliyet').addItem('Depo', 'sgDepo'));
  m.addToUi();
  // Aynı dosyada Tarla Haritası menüsü de varsa (TarlaHaritaMenu.gs) onu da ekle.
  if (typeof thMenu_ === 'function') thMenu_();
  // Sayfa grupları (SayfaGruplari.gs) varsa açılışta tüm sayfaları görünür yap.
  if (typeof sgAcilis_ === 'function') sgAcilis_();
  // ÜRÜN GELİŞİM: PARSEL'de olup henüz satırı açılmamış tarla + ürünler eklenir.
  try { ugSatirlariTamamla_(ss); } catch (err) { /* yalnızca görüntüleme yetkisi olanlarda yazılamaz */ }
}

/** Başlık satırı: ilk 6 satırda en az 3 dolu hücresi olan ilk satır (yoksa 1). */
function vmBaslikSatiri_(sh) {
  var sut = Math.max(sh.getLastColumn(), 1), n = Math.min(Math.max(sh.getLastRow(), 1), 6);
  var v = sh.getRange(1, 1, n, sut).getDisplayValues();
  for (var i = 0; i < v.length; i++) {
    if (v[i].filter(function (x) { return String(x).trim() !== ''; }).length >= 3) return i + 1;
  }
  return 1;
}

function vmListeler_(ss) {
  var sh = ss.getSheetByName('Listeler'), l = {};
  if (!sh || sh.getLastRow() < 1) return l;
  var v = sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getDisplayValues();
  for (var c = 0; c < v[0].length; c++) {
    var ad = String(v[0][c]).trim();
    if (!ad) continue;
    l[ad] = [];
    for (var r = 1; r < v.length; r++) if (String(v[r][c]).trim()) l[ad].push(String(v[r][c]).trim());
  }
  return l;
}

/** Sayfanın form alanları: başlık, sütun, tür (tarih/sayı/metin/kimlik), liste. Formüllü sütunlar alınmaz. */
function vmAlanlar_(sh, listeler) {
  var sut = sh.getLastColumn();
  if (sut < 1) return [];
  var hs = vmBaslikSatiri_(sh), bas = sh.getRange(hs, 1, 1, sut).getDisplayValues()[0], r2 = sh.getRange(hs + 1, 1, 1, sut);
  var form = r2.getFormulas()[0], bicim = r2.getNumberFormats()[0], ozel = VM_SAYFA_LISTE_[sh.getName()] || {}, alan = [];
  // Depodan kullanım sayfası (ÜRÜN MALİYET): MALZEME yalnızca çiftliğin deposundaki stoktan seçilir.
  var stokSayfa = bas.some(function (x) { return String(x).trim() === 'DEKARA MİKTAR'; });
  for (var c = 0; c < sut; c++) {
    var b = String(bas[c]).trim();
    if (!b || form[c]) continue;
    if (stokSayfa && b === 'MALZEME') { alan.push({ b: b, c: c + 1, tur: 'stok', liste: null }); continue; }
    var ln = ozel[b];
    // Tarla (parsel) listesi; resmî PARSEL sayfasındaki ada-parsel numarası hariç.
    if (!ln && /^PARSEL( \/ TARLA)?$/.test(b) && sh.getName() !== 'PARSEL') {
      var fk = 'Parsel – ' + sh.getName().replace(/\s+/g, '').toLocaleUpperCase('tr-TR');
      ln = listeler[fk] ? fk : 'Parsel (tümü)';
    }
    if (!ln && listeler[b]) ln = b;  // Listeler'de başlıkla aynı adlı liste
    if (!ln) for (var i = 0; i < VM_LISTE_.length; i++) if (VM_LISTE_[i][0].test(b)) { ln = VM_LISTE_[i][1]; break; }
    var tur = /zaman(ı)?$/i.test(b) ? 'zaman' : /TARİH|[Tt]arih/.test(b) || /dd|yyyy/.test(bicim[c]) ? 'tarih' : c === 0 && /^(Kayıt|Talep|Bakım kayıt) no$/i.test(b) ? 'sira' : VM_KIMLIK_.test(b) ? 'kimlik' :
      !ln && VM_SAYI_.test(b) && !/DOZ/.test(b) ? 'sayi' : 'metin';
    alan.push({ b: b, c: c + 1, tur: tur, liste: ln && listeler[ln] ? listeler[ln] : null });
  }
  return alan;
}

/** Listeler'deki "Stok – <ÇİFTLİK>" / "Stok miktarı – <ÇİFTLİK>" sütunları: { 'ASLIM': [[malzeme, kalan, birim], ...] }. */
function vmStoklar_(listeler) {
  var o = {}, birim = {}, ad = listeler['Girdi malzemesi'] || [], br = listeler['Girdi birimi'] || [];
  ad.forEach(function (m, i) { birim[m] = br[i] || ''; });
  Object.keys(listeler).forEach(function (k) {
    var m = /^Stok – (.+)$/.exec(k);
    if (!m) return;
    var cf = m[1].trim().toLocaleUpperCase('tr-TR'), mik = listeler['Stok miktarı – ' + m[1].trim()] || [];
    o[cf] = listeler[k].map(function (x, i) {
      var n = Number(String(mik[i] || '0').replace(/\./g, '').replace(',', '.'));
      return [x, isNaN(n) ? 0 : n, birim[x] || ''];
    });
  });
  return o;
}

/** Listeler'deki "Parsel – <ÇİFTLİK>" sütunları: { 'ASLIM': [...], ... }. */
function vmParseller_(listeler) {
  var o = {};
  Object.keys(listeler).forEach(function (k) { var m = /^Parsel – (.+)$/.exec(k); if (m) o[m[1].trim().toLocaleUpperCase('tr-TR')] = listeler[k]; });
  return o;
}

function vmSayfalar_(ss) {
  return ss.getSheets().filter(function (s) { return VM_HARIC_.indexOf(s.getName()) < 0; });
}

/** A sütunundaki son dolu satırdan sonraki satır (formüller aşağı doğru hazır olduğu için getLastRow kullanılmaz). */
function vmBosSatir_(sh) {
  var ilk = vmBaslikSatiri_(sh) + 1, n = Math.max(sh.getLastRow(), ilk), a = sh.getRange(ilk, 1, n - ilk + 1, 1).getValues();
  for (var i = a.length - 1; i >= 0; i--) if (a[i][0] !== '' && a[i][0] !== null) return ilk + i + 1;
  return ilk;
}

/** Sütundaki YIL-NNNN biçimli en büyük numaradan sonraki numara (yıl, dosyadaki 4 haneli yıldan; yoksa bu yıl). */
function vmSiraNo_(sh, c) {
  var m = SpreadsheetApp.getActiveSpreadsheet().getName().match(/(20\d\d)/), yil = m ? m[1] : String(new Date().getFullYear());
  var n = Math.max(sh.getLastRow(), 2), a = sh.getRange(2, c, n - 1, 1).getDisplayValues(), en = 0;
  a.forEach(function (x) { var k = String(x[0]).match(/^(\d{4})-(\d+)$/); if (k && k[1] === yil) en = Math.max(en, +k[2]); });
  return yil + '-' + ('000' + (en + 1)).slice(-4);
}

function vmTarih_(s) { var p = String(s).split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); }

var VM_STIL_ = '<style>body{font-family:Arial;font-size:13px;margin:8px}label{display:block;margin-top:7px;font-weight:bold;font-size:12px}' +
  'input,select{width:100%;padding:5px;box-sizing:border-box;font-size:13px}.izgara{display:grid;grid-template-columns:1fr 1fr;gap:0 12px}' +
  'button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}' +
  '#sonuc{margin-top:10px;font-weight:bold}.not{color:#555;font-size:12px;margin-top:4px}table{width:100%;border-collapse:collapse;margin-top:8px}' +
  'td,th{border:1px solid #ccc;padding:4px;font-size:12px}th{background:#3d7a55;color:#fff}</style>';

function vetFormuAc() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), listeler = vmListeler_(ss), aktif = ss.getActiveSheet().getName(), tanim = {};
  var sayfalar = vmSayfalar_(ss);
  sayfalar.forEach(function (s) { tanim[s.getName()] = vmAlanlar_(s, listeler); });
  var adlar = sayfalar.map(function (s) { return s.getName(); });
  if (adlar.indexOf(aktif) < 0) aktif = adlar[0];
  var veri = JSON.stringify({ t: tanim, a: adlar, s: aktif, p: vmParseller_(listeler), m: vmStoklar_(listeler) }).replace(/</g, '\\u003c');
  var html = VM_STIL_ +
    '<label>Kayıt türü (sayfa)</label><select id="sayfa" onchange="kur()"></select>' +
    '<div class="izgara" id="alanlar"></div>' +
    '<div class="not">Listeli kutularda yazmaya başlayınca seçenekler çıkar. MALZEME yalnızca seçilen çiftliğin deposunda stoğu olan malzemelerden, kalan miktarıyla seçilir. Gri (formül) sütunlar kendiliğinden hesaplanır.</div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var V=' + veri + ',seri={};' +
    'function el(t){return document.createElement(t);}' +
    'function kur(){var s=document.getElementById("sayfa").value,k=document.getElementById("alanlar");k.innerHTML="";' +
    'V.t[s].forEach(function(a,i){var l=el("label");l.textContent=a.b;var x=el(a.tur=="stok"?"select":"input");x.id="a"+i;' +
    'if(a.tur=="tarih")x.type="date";else if(a.tur=="zaman")x.type="datetime-local";else if(a.tur=="sayi"){x.type="number";x.step="any";}' +
    'if(a.tur=="sira")x.placeholder="Boş bırakılırsa sıradaki numara verilir";' +
    'if(a.liste){var d=el("datalist");d.id="l"+i;a.liste.forEach(function(o){var op=el("option");op.value=o;d.appendChild(op);});x.setAttribute("list","l"+i);k.appendChild(d);}' +
    // Çiftlik seçilince tarla listesi o çiftliğin tarlalarına daralır.
    'if(a.b=="ÇİFTLİK")x.addEventListener("change",function(){var t=V.p[x.value.trim().toLocaleUpperCase("tr")];V.t[s].forEach(function(z,j){if(/^PARSEL/.test(z.b)&&z.liste&&s!="PARSEL"){var d=document.getElementById("l"+j);d.innerHTML="";(t||z.liste).forEach(function(o){var op=el("option");op.value=o;d.appendChild(op);});}});mlz(s);});' +
    // Malzeme seçilince BİRİM kendiliğinden yazılır.
    'if(a.tur=="stok")x.addEventListener("change",function(){var o=x.options[x.selectedIndex],b=o&&o.dataset.b;if(b)V.t[s].forEach(function(z,j){if(z.b=="BİRİM")document.getElementById("a"+j).value=b;});});' +
    'if(seri[s]&&seri[s][a.b]!=null&&a.tur!="kimlik"&&a.tur!="sira")x.value=seri[s][a.b];' +
    'var d2=el("div");d2.appendChild(l);d2.appendChild(x);k.appendChild(d2);});mlz(s);document.getElementById("sonuc").textContent="";}' +
    // Depodaki stok: yalnızca kalanı olan malzemeler, kalan miktarıyla.
    'function mlz(s){var cf="";V.t[s].forEach(function(z,j){if(z.b=="ÇİFTLİK")cf=document.getElementById("a"+j).value.trim().toLocaleUpperCase("tr");});' +
    'V.t[s].forEach(function(z,j){if(z.tur!="stok")return;var x=document.getElementById("a"+j),eski=x.value||(seri[s]&&seri[s][z.b])||"";x.innerHTML="";' +
    'var o=el("option");o.value="";o.textContent=cf?"— Depo dışı gider (malzeme yok) —":"— Önce çiftlik seçin —";x.appendChild(o);' +
    'var L=(V.m[cf]||[]).filter(function(r){return r[1]>0;});L.forEach(function(r){var p=el("option");p.value=r[0];p.dataset.b=r[2];p.textContent=r[0]+" — kalan "+r[1].toLocaleString("tr-TR")+" "+r[2];x.appendChild(p);});' +
    'if(cf&&!L.length){var q=el("option");q.value="";q.disabled=true;q.textContent="Bu çiftliğin deposunda stok yok";x.appendChild(q);}x.value=eski;if(x.value!==eski)x.value="";});}' +
    'function kaydet(){var s=document.getElementById("sayfa").value,d={sayfa:s,deger:{}};seri[s]={};' +
    'V.t[s].forEach(function(a,i){var v=document.getElementById("a"+i).value.trim();d.deger[a.c]=v;seri[s][a.b]=v;});' +
    'var r=document.getElementById("sonuc");r.style.color="#333";r.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){r.style.color="#1f6b3a";r.textContent=m;document.getElementById("btn").disabled=false;' +
    'V.t[s].forEach(function(a,i){if(a.tur=="kimlik"||a.tur=="sira")document.getElementById("a"+i).value="";});' +
    'var ilk=V.t[s].filter(function(a){return a.tur=="kimlik";})[0];if(ilk)document.getElementById("a"+V.t[s].indexOf(ilk)).focus();})' +
    '.withFailureHandler(function(e){r.style.color="#b00020";r.textContent=e.message;document.getElementById("btn").disabled=false;}).vetKaydet(d);}' +
    'var sel=document.getElementById("sayfa");V.a.forEach(function(n){var o=el("option");o.textContent=n;sel.appendChild(o);});sel.value=V.s;kur();' +
    '</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(720).setHeight(720), 'Kayıt gir');
}

function vetKaydet(d) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName(d.sayfa);
  if (!sh) throw new Error('Sayfa bulunamadı: ' + d.sayfa);
  var alan = vmAlanlar_(sh, {});
  if (!alan.length) throw new Error('Bu sayfada yazılabilir sütun yok.');
  var ilk = alan[0];
  if (ilk.c === 1 && (ilk.tur === 'tarih' || ilk.tur === 'zaman') && !d.deger[1]) throw new Error(ilk.b + ' yazılmadı.');
  if (!alan.some(function (a) { return a.tur !== 'sira' && a.tur !== 'tarih' && a.tur !== 'zaman' && String(d.deger[a.c] || '') !== ''; }))
    throw new Error('Tarih ve numaradan başka hiçbir bilgi yazılmadı.');
  vmStokDenetle_(ss, alan, d.deger);
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    if (VM_GUNLUK_.indexOf(d.sayfa) >= 0 && ilk.c === 1 && d.deger[1]) {
      var ayni = vmAyniTarih_(sh, vmTarih_(d.deger[1]));
      if (ayni) throw new Error('Bu tarihin kaydı ' + d.sayfa + ' sayfasında zaten var (satır ' + ayni + '). Düzeltme gerekiyorsa o satırı doğrudan düzeltin.');
    }
    var r = vmBosSatir_(sh), yeniNo = '';
    alan.forEach(function (a) {
      var v = String(d.deger[a.c] == null ? '' : d.deger[a.c]).trim();
      if (v === '' && a.tur === 'sira') v = vmSiraNo_(sh, a.c);
      if (v === '') return;
      var cell = sh.getRange(r, a.c);
      if (a.tur === 'sira') { cell.setNumberFormat('@').setValue(v); yeniNo = v; }
      else if (a.tur === 'zaman') { var z = v.split('T'), t = vmTarih_(z[0]), hm = String(z[1] || '0:0').split(':'); t.setHours(+hm[0], +hm[1]); cell.setValue(t); }
      else if (a.tur === 'tarih') cell.setValue(vmTarih_(v));
      else if (a.tur === 'kimlik') cell.setNumberFormat('@').setValue(v);
      else if (/^-?\d+([.,]\d+)?$/.test(v)) cell.setValue(Number(v.replace(',', '.')));
      else cell.setValue(v);
    });
    return 'Kaydedildi (' + d.sayfa + ', satır ' + r + (yeniNo ? ', no ' + yeniNo : '') + '). Aynı türden sonraki kayıt için yalnızca numaraları değiştirip yeniden Kaydet\'e basabilirsiniz.';
  } finally { lock.releaseLock(); }
}

/** A sütununda aynı tarih varsa satır numarası, yoksa 0. */
function vmAyniTarih_(sh, t) {
  var n = sh.getLastRow();
  if (n < 2) return 0;
  var a = sh.getRange(2, 1, n - 1, 1).getValues(), k = t.toDateString();
  for (var i = 0; i < a.length; i++) if (a[i][0] instanceof Date && a[i][0].toDateString() === k) return i + 2;
  return 0;
}

/** Depodan kullanım: malzeme çiftliğin deposunda olmalı, kullanılan miktar kalanı aşmamalı. */
function vmStokDenetle_(ss, alan, deger) {
  var ma = alan.filter(function (a) { return a.tur === 'stok'; })[0];
  if (!ma) return;
  var malz = String(deger[ma.c] || '').trim();
  if (!malz) return;
  function v(b) { var a = alan.filter(function (x) { return x.b === b; })[0]; return a ? String(deger[a.c] || '').trim() : ''; }
  function n(b) { var x = Number(v(b).replace(',', '.')); return isNaN(x) ? 0 : x; }
  var cf = v('ÇİFTLİK').toLocaleUpperCase('tr-TR');
  if (!cf) throw new Error('Depodan malzeme için önce ÇİFTLİK seçilmelidir.');
  var stok = (vmStoklar_(vmListeler_(ss))[cf] || []).filter(function (r) { return r[0] === malz; })[0];
  if (!stok) throw new Error('"' + malz + '" ' + cf + ' deposunda kayıtlı değil; listeden seçin.');
  var kul = n('DEKARA MİKTAR') > 0 && n('UYGULANAN DEKAR') > 0 ? n('DEKARA MİKTAR') * n('UYGULANAN DEKAR') : n('TOPLU MİKTAR (dekar dışı)');
  if (!(kul > 0)) throw new Error('Kullanılan miktar yazılmadı: dekara miktar ve uygulanan dekar girin.');
  if (kul > stok[1] + 1e-9) throw new Error('Depoda yeterli stok yok: ' + malz + ' kalan ' + stok[1].toLocaleString('tr-TR') + ' ' + stok[2] + ', kullanılmak istenen ' + kul.toLocaleString('tr-TR') + '.');
}

/* ---------- Tedavi sonucunu güncelle ---------- */
function vetSonucAc() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sayfa = VM_TEDAVI_.filter(function (n) { return ss.getSheetByName(n); });
  if (!sayfa.length) { SpreadsheetApp.getUi().alert('Bu dosyada TEDAVİ sayfası yok.'); return; }
  var secenek = (vmListeler_(ss)['Tedavi sonucu'] || []);
  var veri = JSON.stringify({ s: sayfa, o: secenek }).replace(/</g, '\\u003c');
  var html = VM_STIL_ +
    '<div class="izgara"><div><label>Sayfa</label><select id="sayfa"></select></div>' +
    '<div><label>Küpe no</label><input id="kupe" onkeydown="if(event.key==\'Enter\')ara()"></div></div>' +
    '<button onclick="ara()">Açık tedavileri bul</button><div id="liste"></div><div id="sonuc"></div>' +
    '<script>var V=' + veri + ';function el(t,x){var e=document.createElement(t);if(x!=null)e.textContent=x;return e;}' +
    'var sel=document.getElementById("sayfa");V.s.forEach(function(n){sel.appendChild(el("option",n));});' +
    'function yaz(m,h){var r=document.getElementById("sonuc");r.style.color=h?"#b00020":"#1f6b3a";r.textContent=m;}' +
    'function ara(){var k=document.getElementById("kupe").value.trim();if(!k){yaz("Küpe no yazın.",1);return;}yaz("Aranıyor…");' +
    'google.script.run.withSuccessHandler(goster).withFailureHandler(function(e){yaz(e.message,1);}).vetTedaviAra(sel.value,k);}' +
    'function goster(L){var d=document.getElementById("liste");d.innerHTML="";yaz("");' +
    'if(!L.length){yaz("Bu küpe için sonucu girilmemiş tedavi kaydı yok.",1);return;}var t=el("table"),h=t.insertRow();' +
    '["Tarih","Teşhis","Şimdiki sonuç","Yeni sonuç","Bitiş tarihi",""].forEach(function(x){h.appendChild(el("th",x));});' +
    'L.forEach(function(k,i){var r=t.insertRow();[k.tarih,k.teshis,k.sonuc||"—"].forEach(function(x){r.insertCell().textContent=x;});' +
    'var s=el("select");s.id="s"+i;V.o.forEach(function(o){s.appendChild(el("option",o));});r.insertCell().appendChild(s);' +
    'var b=el("input");b.type="date";b.id="b"+i;b.disabled=!k.bitisVar;r.insertCell().appendChild(b);' +
    'var btn=el("button","Kaydet");btn.style.margin="0";btn.style.padding="5px 10px";btn.onclick=function(){btn.disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){yaz(m);r.style.background="#e6f2ea";}).withFailureHandler(function(e){btn.disabled=false;yaz(e.message,1);})' +
    '.vetSonucKaydet(sel.value,k.r,k.kupe,s.value,b.value);};r.insertCell().appendChild(btn);});d.appendChild(t);}' +
    '</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(760).setHeight(520), 'Tedavi sonucunu güncelle');
}

function vmSutun_(sh) {
  var bas = sh.getRange(1, 1, 1, sh.getLastColumn()).getDisplayValues()[0].map(function (b) { return String(b).trim(); });
  return { kupe: bas.indexOf('KÜPE NO'), teshis: bas.indexOf('TEŞHİS'), sonuc: bas.indexOf('SONUÇ'), bitis: bas.indexOf('BİTİŞ TARİHİ'), n: bas.length };
}

function vmNo_(x) { return String(x).replace(/\s+/g, '').toLocaleUpperCase('tr-TR'); }

function vetTedaviAra(sayfa, kupe) {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(sayfa);
  if (VM_TEDAVI_.indexOf(sayfa) < 0 || !sh) throw new Error('Sayfa bulunamadı: ' + sayfa);
  var k = vmSutun_(sh), son = vmBosSatir_(sh) - 1;
  if (k.kupe < 0 || k.sonuc < 0) throw new Error(sayfa + ' sayfasında KÜPE NO ya da SONUÇ başlığı yok.');
  if (son < 2) return [];
  var v = sh.getRange(2, 1, son - 1, k.n).getValues(), aranan = vmNo_(kupe), tz = Session.getScriptTimeZone(), L = [];
  v.forEach(function (r, i) {
    var s = String(r[k.sonuc]).trim();
    if (vmNo_(r[k.kupe]) !== aranan || (s && s !== 'Tedavi sürüyor')) return;
    L.push({ r: i + 2, kupe: String(r[k.kupe]), tarih: r[0] instanceof Date ? Utilities.formatDate(r[0], tz, 'dd.MM.yyyy') : String(r[0]),
      teshis: k.teshis >= 0 ? String(r[k.teshis]) : '', sonuc: s, bitisVar: k.bitis >= 0 });
  });
  return L;
}

function vetSonucKaydet(sayfa, satir, kupe, sonuc, bitis) {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(sayfa);
  if (VM_TEDAVI_.indexOf(sayfa) < 0 || !sh) throw new Error('Sayfa bulunamadı: ' + sayfa);
  if (!sonuc) throw new Error('Sonuç seçilmedi.');
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    var k = vmSutun_(sh);
    if (vmNo_(sh.getRange(satir, k.kupe + 1).getValue()) !== vmNo_(kupe)) throw new Error('Sayfa değişmiş; küpeyi yeniden arayın.');
    sh.getRange(satir, k.sonuc + 1).setValue(sonuc);
    if (bitis && k.bitis >= 0) sh.getRange(satir, k.bitis + 1).setValue(vmTarih_(bitis));
    return 'Satır ' + satir + ' güncellendi: ' + sonuc + '.';
  } finally { lock.releaseLock(); }
}


/* ---------- Tarımsal faaliyet ekle (tarım icmali: çiftlik sayfalarına gün gün) ---------- */
/** Çiftlik faaliyet sayfaları: başlık satırında TARİH ve UYGULAMA bulunan sayfalar. */
function tfSayfalar_(ss) {
  return ss.getSheets().filter(function (sh) {
    if (VM_HARIC_.indexOf(sh.getName()) >= 0 || sh.getLastColumn() < 3) return false;
    var b = sh.getRange(vmBaslikSatiri_(sh), 1, 1, sh.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
    return b.indexOf('TARİH') >= 0 && b.some(function (x) { return x === 'UYGULAMA'; });
  });
}

function tfFormuAc() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), l = vmListeler_(ss), sayfalar = tfSayfalar_(ss).map(function (s) { return s.getName(); });
  var aktif = ss.getActiveSheet().getName();
  var pl = vmParseller_(l), tarla = {};
  // Çiftlik sayfası adı ("ŞEKER SÜT") → Listeler'deki çiftlik adı ("ŞEKERSÜT")
  sayfalar.forEach(function (n) { tarla[n] = pl[n.replace(/\s+/g, '').toLocaleUpperCase('tr-TR')] || l['Parsel (tümü)'] || []; });
  var veri = JSON.stringify({ s: sayfalar, a: sayfalar.indexOf(aktif) >= 0 ? aktif : sayfalar[0], u: l['Ürün'] || [], t: tarla,
    bugun: Utilities.formatDate(new Date(), 'Europe/Istanbul', 'yyyy-MM-dd') }).replace(/</g, '\\u003c');
  var html = VM_STIL_ + '<style>.satir{border:1px solid #ddd;border-radius:6px;padding:6px 8px;margin-top:8px}.sil{background:#999;margin:4px 0 0;padding:4px 10px;font-size:12px}' +
    '.ikinci{background:#fff;color:#3d7a55;border:1px solid #3d7a55}</style>' +
    '<div class="izgara"><div><label>Çiftlik</label><select id="cf"></select></div><div><label>Tarih</label><input type="date" id="tarih"></div></div>' +
    '<label style="font-weight:normal"><input type="checkbox" id="yok" style="width:auto" onchange="yokDegisti()"> Bu gün zirai faaliyet yapılmadı</label>' +
    '<div id="satirlar"></div><button class="ikinci" id="ekle" onclick="satirEkle()">+ Faaliyet satırı ekle</button>' +
    '<div class="not">Her faaliyet bir satır olarak yazılır. Tarla (parsel) ve ürün listeden seçilir; dekar her satıra yazılır. İşlem hangi tarlada yapıldıysa o tarla seçilir. Tarla hazırlığında ekilecek ürün yazılır. Açıklamaya kişi adı yazılmaz.</div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<datalist id="urunler"></datalist><datalist id="tarlalar"></datalist>' +
    '<script>var V=' + veri + ';function el(t){return document.createElement(t);}' +
    'var cf=document.getElementById("cf");V.s.forEach(function(n){var o=el("option");o.textContent=n;cf.appendChild(o);});cf.value=V.a;' +
    'function tarlaKur(){var d=document.getElementById("tarlalar");d.innerHTML="";(V.t[cf.value]||[]).forEach(function(u){var o=el("option");o.value=u;d.appendChild(o);});}cf.onchange=tarlaKur;tarlaKur();' +
    'document.getElementById("tarih").value=V.bugun;var dl=document.getElementById("urunler");V.u.forEach(function(u){var o=el("option");o.value=u;dl.appendChild(o);});' +
    'var A=[["urun","Ürün","text"],["alan","Zirai alan (da)","number"],["uygulama","Uygulama","text"],["gubre","Gübreleme - ilaçlama","text"],["parsel","Parsel","text"],["aciklama","Açıklama","text"]];' +
    'function satirEkle(){var d=el("div");d.className="satir";var g=el("div");g.className="izgara";A.forEach(function(a){var w=el("div"),l=el("label"),x=el("input");l.textContent=a[1];x.type=a[2];x.dataset.k=a[0];' +
    'if(a[2]=="number")x.step="any";if(a[0]=="urun")x.setAttribute("list","urunler");if(a[0]=="parsel")x.setAttribute("list","tarlalar");w.appendChild(l);w.appendChild(x);g.appendChild(w);});d.appendChild(g);' +
    'var s=el("button");s.className="sil";s.textContent="Satırı sil";s.onclick=function(){d.remove();};d.appendChild(s);document.getElementById("satirlar").appendChild(d);}' +
    'function yokDegisti(){var y=document.getElementById("yok").checked;document.getElementById("satirlar").style.display=y?"none":"";document.getElementById("ekle").style.display=y?"none":"";}' +
    'function kaydet(){var d={sayfa:cf.value,tarih:document.getElementById("tarih").value,yok:document.getElementById("yok").checked,satirlar:[]};' +
    'if(!d.yok)document.querySelectorAll(".satir").forEach(function(s){var r={};s.querySelectorAll("input").forEach(function(x){r[x.dataset.k]=x.value.trim();});if(r.urun||r.uygulama||r.gubre||r.aciklama)d.satirlar.push(r);});' +
    'var r=document.getElementById("sonuc");r.style.color="#333";r.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){r.style.color="#1f6b3a";r.textContent=m;document.getElementById("btn").disabled=false;document.getElementById("satirlar").innerHTML="";satirEkle();})' +
    '.withFailureHandler(function(e){r.style.color="#b00020";r.textContent=e.message;document.getElementById("btn").disabled=false;}).tfKaydet(d);}' +
    'satirEkle();</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(720).setHeight(720), 'Tarımsal faaliyet ekle');
}

function tfKaydet(d) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName(d.sayfa);
  if (!sh || tfSayfalar_(ss).map(function (s) { return s.getName(); }).indexOf(d.sayfa) < 0) throw new Error('Çiftlik sayfası bulunamadı: ' + d.sayfa);
  if (!d.tarih) throw new Error('Tarih seçilmedi.');
  if (!d.yok && !d.satirlar.length) throw new Error('Faaliyet yazılmadı. Faaliyet yoksa "Bu gün zirai faaliyet yapılmadı" kutusunu işaretleyin.');
  var hs = vmBaslikSatiri_(sh), bas = sh.getRange(hs, 1, 1, sh.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
  function sut(re) { for (var i = 0; i < bas.length; i++) if (re.test(bas[i])) return i + 1; return 0; }
  var c = { tarih: sut(/^TARİH$/), urun: sut(/^ÜRÜN$/), alan: sut(/ALAN|DEKAR/), uygulama: sut(/^UYGULAMA$/), gubre: sut(/GÜBRELEME|İLAÇLAMA/),
    parsel: sut(/^PARSEL$/), aciklama: sut(/^AÇIKLAMA$/) };
  var satirlar = d.yok ? [{ aciklama: 'ZİRAİ FAALİYET YAPILMAMIŞTIR.' }] : d.satirlar;
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    var r = vmBosSatir_(sh), t = vmTarih_(d.tarih);
    satirlar.forEach(function (x, i) {
      var v = []; for (var j = 0; j < bas.length; j++) v.push(null);
      function koy(k, deger) { if (c[k] && deger !== undefined && deger !== '') v[c[k] - 1] = deger; }
      koy('tarih', t); koy('urun', x.urun); koy('uygulama', x.uygulama); koy('gubre', x.gubre); koy('parsel', x.parsel); koy('aciklama', x.aciklama);
      if (x.alan) koy('alan', Number(String(x.alan).replace(',', '.')));
      v.forEach(function (deger, j) { if (deger !== null) sh.getRange(r + i, j + 1).setValue(deger); });
    });
    return d.sayfa + ' · ' + d.tarih.split('-').reverse().join('.') + ': ' + (d.yok ? 'faaliyet yapılmadı olarak kaydedildi.' : satirlar.length + ' faaliyet kaydedildi (satır ' + r + (satirlar.length > 1 ? '–' + (r + satirlar.length - 1) : '') + ').');
  } finally { lock.releaseLock(); }
}

/* ---------- Tarla listesi çiftliğe göre (tarım icmali) ---------- */
/** ÇİFTLİK hücresi değişince aynı satırdaki tarla (PARSEL) kutusunun listesi o çiftliğin tarlalarına daralır.
 * Basit tetikleyici: yalnızca bu dosyada çalışır, dışarıya veri göndermez. */
/** Menü: ÜRÜN GELİŞİM satırlarını PARSEL'e göre tamamlar. */
function ugSatirlariGuncelle() {
  var n = ugSatirlariTamamla_(SpreadsheetApp.getActiveSpreadsheet());
  SpreadsheetApp.getActiveSpreadsheet().toast(n ? n + ' yeni satır açıldı.' : 'Tüm tarla + ürün satırları zaten açık.', 'Ürün gelişim', 5);
}

/**
 * ÜRÜN GELİŞİM: PARSEL'deki her tarla + ürün için bir satır (ÇİFTLİK, ÜRÜN, PARSEL / TARLA) açar.
 * İki ürünlü tarla ("ARPA 110 da + BUĞDAY 290 da") iki satır olur; ürün adı Listeler › Ürün listesinden tanınır
 * (listede olmayan "ISLAH EDİLEN ALAN" gibi kullanımlar atlanır). Var olan satırlara dokunulmaz, satır silinmez;
 * yeni satırlar son dolu satırın altına eklenir. Ekilen dekar sayfadaki formülle PARSEL'den gelir.
 */
function ugSatirlariTamamla_(ss) {
  var ug = ss.getSheetByName('ÜRÜN GELİŞİM'), ps = ss.getSheetByName('PARSEL'), ls = ss.getSheetByName('Listeler');
  if (!ug || !ps || !ls || ps.getLastRow() < 2) return 0;
  function b_(x) { return String(x).trim().toLocaleUpperCase('tr-TR'); }
  var urunler = ls.getRange(2, 1, Math.max(ls.getLastRow() - 1, 1), 1).getValues()
    .map(function (r) { return String(r[0]).trim(); }).filter(String)
    .sort(function (a, b) { return b.length - a.length; });
  var p = ps.getRange(1, 1, ps.getLastRow(), ps.getLastColumn()).getValues(), h = p[0].map(function (x) { return String(x).trim(); });
  var iC = h.indexOf('ÇİFTLİK'), iT = h.indexOf('PARSEL / TARLA'), iU = h.indexOf('ÜRÜN');
  var gh = ug.getRange(1, 1, 1, ug.getLastColumn()).getValues()[0].map(function (x) { return String(x).trim(); });
  var gC = gh.indexOf('ÇİFTLİK'), gU = gh.indexOf('ÜRÜN'), gT = gh.indexOf('PARSEL / TARLA');
  if (iC < 0 || iT < 0 || iU < 0 || gC < 0 || gU !== gC + 1 || gT !== gC + 2) return 0;
  var son = ug.getLastRow(), var_ = {}, dolu = 1;
  if (son > 1) ug.getRange(2, gC + 1, son - 1, 3).getValues().forEach(function (r, i) {
    if (String(r[0]).trim() || String(r[1]).trim() || String(r[2]).trim()) dolu = i + 2;
    var_[b_(r[0]) + '|' + b_(r[1]) + '|' + b_(r[2])] = 1;
  });
  var yeni = [];
  p.slice(1).forEach(function (r) {
    var c = String(r[iC]).trim(), t = String(r[iT]).trim();
    if (!c || !t) return;
    String(r[iU]).split('+').forEach(function (parca) {
      var s = b_(parca), ad = urunler.filter(function (u) { return s.indexOf(b_(u)) === 0; })[0];
      if (!ad) return;
      var k = b_(c) + '|' + b_(ad) + '|' + b_(t);
      if (var_[k]) return;
      var_[k] = 1;
      yeni.push([c, ad, t]);
    });
  });
  if (yeni.length) ug.getRange(dolu + 1, gC + 1, yeni.length, 3).setValues(yeni);
  return yeni.length;
}

/**
 * TARLA HARİTASI sayfasında yapılan değişiklik (personel dahil) anında PARSEL'e (alan ve ürün) yazılır,
 * yeni tarla PARSEL'e ve ÜRÜN GELİŞİM'e eklenir. Haritaya (uygulama) saatlik eşitlemede ya da Anlık güncellemede geçer.
 * Yüklenebilir onEdit tetikleyicisi dosya sahibi adına çalışır; bu yüzden kilitli PARSEL'e yazabilir. Bir kez kurulur.
 */
function thAktarimKur() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var kurulu = ScriptApp.getProjectTriggers().some(function (t) { return t.getHandlerFunction() === 'thDuzenleme'; });
  if (!kurulu) ScriptApp.newTrigger('thDuzenleme').forSpreadsheet(ss).onEdit().create();
  var n = thParselGuncelle_(ss);
  ss.toast('Anlık aktarım etkin. PARSEL kontrol edildi (' + n + ' satır güncellendi / eklendi).', 'Tarla haritası', 6);
}

function thDuzenleme(e) {
  var r = e && e.range;
  if (!r || r.getSheet().getName() !== 'TARLA HARİTASI' || r.getLastRow() < 2) return;
  var ss = r.getSheet().getParent();
  thParselGuncelle_(ss);
  try { ugSatirlariTamamla_(ss); } catch (err) { /* ürün gelişim satırları açılışta tamamlanır */ }
}

/** "Arpa:230+Buğday:230/140,50" → "ARPA 230 da + BUĞDAY 230 da" (sunucudaki tiUrunMetni_ ile aynı kural). */
function thUrunMetni_(ur) {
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

function thCiftlik_(x) {
  var k = String(x).trim().toLocaleLowerCase('tr');
  if (k.indexOf('şeker') === 0 || k.indexOf('fethiye') >= 0) return 'ŞEKERSÜT';
  if (k.indexOf('aslım') >= 0) return 'ASLIM';
  if (k.indexOf('taşağıl') >= 0 || k.indexOf('ormanlık') >= 0) return 'TAŞAĞIL';
  if (k.indexOf('fidanlık') >= 0) return 'FİDANLIK';
  return String(x).trim().toLocaleUpperCase('tr');
}

/** PARSEL'i TARLA HARİTASI sayfasına göre günceller (alan, ürün; yeni tarla eklenir; tapu bilgisine ve satır silmeye dokunulmaz). */
function thParselGuncelle_(ss) {
  var th = ss.getSheetByName('TARLA HARİTASI'), ps = ss.getSheetByName('PARSEL');
  if (!th || !ps || th.getLastRow() < 2 || ps.getLastRow() < 1) return 0;
  var bas = ps.getRange(1, 1, 1, ps.getLastColumn()).getValues()[0].map(function (x) { return String(x).trim(); });
  var c = { cf: bas.indexOf('ÇİFTLİK'), tr: bas.indexOf('PARSEL / TARLA'), alan: bas.indexOf('ALAN (da)'), urun: bas.indexOf('ÜRÜN') };
  if (c.cf < 0 || c.tr < 0 || c.alan < 0 || c.urun < 0) return 0;
  function k(cf, tr) { return thCiftlik_(cf) + '|' + String(tr).trim().toLocaleLowerCase('tr'); }
  var n = ps.getLastRow() - 1, v = n > 0 ? ps.getRange(2, 1, n, bas.length).getValues() : [], yer = {}, yeni = [], degisen = 0;
  v.forEach(function (r, i) { if (String(r[c.tr]).trim()) yer[k(r[c.cf], r[c.tr])] = i; });
  th.getRange(2, 2, th.getLastRow() - 1, 5).getValues().forEach(function (s) {
    var cf = String(s[0]).trim(), tr = String(s[1]).trim(), ur = String(s[2]).trim();
    if (!cf || !tr || !ur) return;
    var alan = typeof s[4] === 'number' ? s[4] : Number(String(s[4]).replace(/\./g, '').replace(',', '.')) || 0;
    var urun = thUrunMetni_(ur), i = yer[k(cf, tr)];
    if (i === undefined) {
      var r = bas.map(function () { return ''; });
      r[c.cf] = thCiftlik_(cf); r[c.tr] = tr; r[c.alan] = alan; r[c.urun] = urun;
      yer[k(cf, tr)] = -1; yeni.push(r);
    } else if (i >= 0 && (Number(v[i][c.alan]) !== alan || String(v[i][c.urun]).trim() !== urun)) {
      v[i][c.alan] = alan; v[i][c.urun] = urun; degisen++;
    }
  });
  if (degisen) {
    ps.getRange(2, c.alan + 1, n, 1).setValues(v.map(function (r) { return [r[c.alan]]; }));
    ps.getRange(2, c.urun + 1, n, 1).setValues(v.map(function (r) { return [r[c.urun]]; }));
  }
  if (yeni.length) ps.getRange(n + 2, 1, yeni.length, bas.length).setValues(yeni);
  return degisen + yeni.length;
}

function onEdit(e) {
  try { tfTarlaListesiDaralt_(e.range); } catch (err) { /* düzenlemeyi engellemesin */ }
  try { tfMalzemeListesiDaralt_(e.range); } catch (err) { /* düzenlemeyi engellemesin */ }
}

/** ÜRÜN MALİYET: ÇİFTLİK seçilince aynı satırdaki MALZEME listesi o çiftliğin deposundaki malzemelere daralır; liste dışı ad kabul edilmez. */
function tfMalzemeListesiDaralt_(rng) {
  var sh = rng.getSheet();
  if (sh.getLastColumn() < 2) return;
  var hs = vmBaslikSatiri_(sh), bas = sh.getRange(hs, 1, 1, sh.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
  var cc = bas.indexOf('ÇİFTLİK') + 1, mc = bas.indexOf('MALZEME') + 1;
  if (!cc || !mc || bas.indexOf('DEKARA MİKTAR') < 0 || rng.getColumn() > cc || rng.getLastColumn() < cc) return;
  var ls = sh.getParent().getSheetByName('Listeler');
  if (!ls) return;
  var lb = ls.getRange(1, 1, 1, ls.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
  var tum = lb.indexOf('Girdi malzemesi') + 1;
  var r0 = Math.max(rng.getRow(), hs + 1), r1 = rng.getLastRow();
  if (r1 < r0) return;
  sh.getRange(r0, cc, r1 - r0 + 1, 1).getDisplayValues().forEach(function (x, k) {
    var c = lb.indexOf('Stok – ' + String(x[0]).trim().toLocaleUpperCase('tr-TR')) + 1 || tum;
    if (!c) return;
    var kural = SpreadsheetApp.newDataValidation().requireValueInRange(ls.getRange(2, c, 149, 1), true).setAllowInvalid(false)
      .setHelpText('Bu çiftliğin deposundaki malzemelerden seçin.').build();
    sh.getRange(r0 + k, mc).setDataValidation(kural);
  });
}

function tfTarlaListesiDaralt_(rng) {
  var sh = rng.getSheet();
  if (sh.getName() === 'PARSEL' || VM_HARIC_.indexOf(sh.getName()) >= 0 || sh.getLastColumn() < 2) return;
  var hs = vmBaslikSatiri_(sh), bas = sh.getRange(hs, 1, 1, sh.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
  var cc = bas.indexOf('ÇİFTLİK') + 1, pc = 0;
  for (var i = 0; i < bas.length; i++) if (/^PARSEL( \/ TARLA)?$/.test(bas[i])) { pc = i + 1; break; }
  if (!cc || !pc || rng.getColumn() > cc || rng.getLastColumn() < cc) return;
  var ls = sh.getParent().getSheetByName('Listeler');
  if (!ls) return;
  var lb = ls.getRange(1, 1, 1, ls.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
  var tum = lb.indexOf('Parsel (tümü)') + 1;
  var r0 = Math.max(rng.getRow(), hs + 1), r1 = rng.getLastRow();
  if (r1 < r0) return;
  var cfl = sh.getRange(r0, cc, r1 - r0 + 1, 1).getDisplayValues();
  cfl.forEach(function (x, k) {
    var c = lb.indexOf('Parsel – ' + String(x[0]).trim().toLocaleUpperCase('tr-TR')) + 1 || tum;
    if (!c) return;
    var kural = SpreadsheetApp.newDataValidation().requireValueInRange(ls.getRange(2, c, 199, 1), true).setAllowInvalid(true).build();
    sh.getRange(r0 + k, pc).setDataValidation(kural);
  });
}
