/**
 * 2027 Çiftlikler İş Birimi Gelen Fatura Raporları – talep ve fatura akışı (satın alma ve muhasebe dosyalarındaki düzenin birleşik hali).
 * 1. Akış – SAT açarak: çiftlik SAT açar → satın alma teklif toplar, mail onayıyla SAS yapar (SAS birim fiyatıyla) → çiftlik teslim alır, MIGO yapar.
 * 2. Akış – Talep ederek (SAT sonradan): satın alma malzemeyi alır → fatura çiftliğe ulaşır, çiftlik fatura no ve
 *    faturaya istinaden SAT no girer → satın alma SAS yapar → çiftlik MIGO yapar.
 * Sayfalar: İHTİYAÇ TALEPLERİ → kabul → SATIN ALMA İŞLEMLERİ → MIGO girilince FATURA TAKİBİ sayfasına taşınır ve
 * "Fatura bekleniyor" olur → fatura "Fatura gir (talepten)" formuyla çiftlik sayfasına yazılır; muhasebe onayı yoktur.
 * Listeler: AKIŞ LİSTELERİ (kişiler, birimler, kodlar) ve SAP MALZEME.
 * Numara biçimi: SAT 2000……, SAS 3000……, MIGO 5000…… (10 hane).
 * Yalnızca bu dosyada çalışır; dışarıya veri göndermez.
 */
var SA_AYLAR = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
var SA_CIFTLIK = 'İHTİYAÇ TALEPLERİ', SA_ISLEM = 'SATIN ALMA İŞLEMLERİ', SA_ARSIV = 'FATURA TAKİBİ', SA_LISTE = 'AKIŞ LİSTELERİ';
var SA_AKIS1 = '1. Akış – SAT açarak', SA_AKIS2 = '2. Akış – Talep ederek (SAT sonradan)', SA_IPTAL = 'İptal';
// İHTİYAÇ TALEPLERİ: A no, B durum (formül), C atanan yetkili, D birim, E malzeme, F miktar, G ölçü, H öncelik,
//   I istenen, J talep eden, K tür, L açıklama, M tarih, N süt / et, O–Q üretim / depo / masraf (formül),
//   R alım şekli (talep edenin seçtiği akış), S alım şekli gerekçesi, T ihtiyaç talebi (birlikte açılan kalemlerin ilk no'su)
var SA_C_SUTUN = 20;
// SATIN ALMA İŞLEMLERİ: A–N çiftlik talebi (B formül), O sorumlu, P teklif tarihi, Q tedarikçi, R SAS, S vade
//   (satın alma) · T SAT, U fatura no, V teslim, W MIGO (çiftlik) · X not, Y süt / et, Z–AB kodlar (formül), AC kabul tarihi,
//   AD SAS birim fiyatı (KDV hariç, satın alma)
var SA_I_SUTUN = 30;

/** Talep İşlemleri menüsü (onOpen FaturaMenu.gs içindedir). */
function saMenu_() {
  SpreadsheetApp.getUi().createMenu('Talep İşlemleri')
    .addItem('İhtiyaç talebi aç (talep eden)', 'saTalepAcFormu')
    .addItem('İhtiyaç talebini kabul et – 1. / 2. akış (çiftlik yetkilisi)', 'saKabulFormu')
    .addSeparator()
    .addItem('Çiftlik işlemi gir: fatura no, SAT, teslim, MIGO (çiftlik yetkilisi)', 'saCiftlikIslemFormu')
    .addItem('Satın alma işlemi gir: teklif, alım, SAS, vade (satın alma)', 'saSatinAlmaFormu')
    .addSeparator()
    .addItem('Şimdi eşitle', 'saEsitle')
    .addItem('Otomatik eşitlemeyi kur (bir kez, dosya sahibi)', 'saOtomatikKur')
    .addToUi();
}

function onEdit(e) {
  var ad = e.range.getSheet().getName();
  if ((ad === SA_CIFTLIK || ad === SA_ISLEM) && e.range.getRow() >= 2) saEsitle();
}

function saEsitle() {
  var kilit = LockService.getDocumentLock();
  if (!kilit.tryLock(20000)) return;
  try { saNumaraVer_(); saFaturayaAktar_(); } finally { kilit.releaseLock(); }
}

/** SAP belge numarası: 10 hane, verilen önekle başlar (SAT 2000, SAS 3000, MIGO 5000). */
function saNoGecerli_(x, onek) { return new RegExp('^' + onek + '\\d{6}$').test(String(x).trim()); }
function saTalepNo_(x) { return /^T-\d+$/.test(String(x).trim()); }
function saSayfa_(ad) { return SpreadsheetApp.getActiveSpreadsheet().getSheetByName(ad); }
function saSutunA_(sh) { return sh.getRange(2, 1, Math.max(sh.getMaxRows() - 1, 1), 1).getValues(); }

/** Talep no'su olan satırları {no: satır} olarak döndürür. */
function saSatirBul_(sh, no) {
  var a = saSutunA_(sh);
  for (var i = 0; i < a.length; i++) if (String(a[i][0]).trim() === no) return i + 2;
  return 0;
}

/** İlk boş satır (A ve E sütunlarına göre). */
function saBosSatir_(sh) {
  var n = Math.max(sh.getMaxRows() - 1, 1), v = sh.getRange(2, 1, n, 5).getValues(), son = 0;
  v.forEach(function (r, i) { if (String(r[0]).trim() !== '' || String(r[4]).trim() !== '') son = i + 1; });
  if (son + 2 > sh.getMaxRows() - 50) sh.insertRowsAfter(sh.getMaxRows(), 400);
  return son + 2;
}

/** Malzeme / iş yazılmış, numarası olmayan çiftlik taleplerine sıradaki talep numarasını verir. */
function saNumaraVer_() {
  var sh = saSayfa_(SA_CIFTLIK), son = sh.getLastRow();
  if (son < 2) return;
  var a = sh.getRange(2, 1, son - 1, 1).getValues(), e = sh.getRange(2, 5, son - 1, 1).getValues();
  var enBuyuk = 0;
  a.concat(saSutunA_(saSayfa_(SA_ISLEM)), saSutunA_(saSayfa_(SA_ARSIV))).forEach(function (r) {
    var m = /^T-(\d+)$/.exec(String(r[0]).trim());
    if (m) enBuyuk = Math.max(enBuyuk, +m[1]);
  });
  var degisti = false;
  a.forEach(function (r, i) {
    if (String(r[0]).trim() === '' && String(e[i][0]).trim() !== '') { enBuyuk++; r[0] = 'T-' + ('000' + enBuyuk).slice(-4); degisti = true; }
  });
  if (degisti) sh.getRange(2, 1, a.length, 1).setValues(a);
}

/**
 * Atanan yetkilinin kabul ettiği talepleri SATIN ALMA İŞLEMLERİ sayfasına taşır (akış, SAT no, satın alma personeli ile).
 * İptal seçilirse talep iz kalması için "İptal" olarak taşınır.
 */
function saKabulEt_(nolar, akis, sat, sorumlu) {
  var c = saSayfa_(SA_CIFTLIK), is = saSayfa_(SA_ISLEM), bugun = new Date(), silinecek = [];
  nolar.forEach(function (no) {
    var s = saSatirBul_(c, no);
    if (!s) return;
    var r = c.getRange(s, 1, 1, SA_C_SUTUN).getValues()[0], h = saBosSatir_(is);
    is.getRange(h, 1).setValue(r[0]);
    is.getRange(h, 3).setValue(akis);                          // C: akış
    is.getRange(h, 4, 1, 10).setValues([r.slice(3, 13)]);      // D–M: birim … tarih
    is.getRange(h, 14, 1, 2).setValues([[r[2], sorumlu]]);     // N: SAT açan (kabul eden), O: satın alma personeli
    is.getRange(h, 20).setValue(sat);                          // T: SAT no
    is.getRange(h, 25).setValue(r[13]);                        // Y: süt / et
    is.getRange(h, 29).setValue(bugun);                        // AC: kabul tarihi
    silinecek.push(s);
  });
  silinecek.sort(function (a, b) { return b - a; }).forEach(function (s) { c.deleteRow(s); });
  if (c.getMaxRows() < 300) c.insertRowsAfter(c.getMaxRows(), 300);
  return silinecek.length;
}

/**
 * MIGO no girilen talepleri arşive taşır (SAT, SAS ve MIGO geçerli; Şekersüt / Pan-Gev için süt / et seçili olmalı).
 * Teslim tarihi boşsa aktarım günü yazılır.
 */
function saFaturayaAktar_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = saSayfa_(SA_ISLEM), ars = saSayfa_(SA_ARSIV);
  var son = sh.getLastRow();
  if (son < 2) return;
  var v = sh.getRange(2, 1, son - 1, SA_I_SUTUN).getValues();
  var bugun = new Date(), ay = bugun.getFullYear() + '-' + ('0' + (bugun.getMonth() + 1)).slice(-2) + ' ' + SA_AYLAR[bugun.getMonth()];
  var tasinan = [], silinecek = [], eksik = 0;
  v.forEach(function (r, i) {
    if (String(r[22]).trim() === '' || r[2] === SA_IPTAL || !saTalepNo_(r[0])) return;
    var tamam = saNoGecerli_(r[19], '2000') && saNoGecerli_(r[17], '3000') && saNoGecerli_(r[22], '5000') && r[27] !== 'Süt / et seçin';
    if (!tamam) { eksik++; return; }
    if (!(r[21] instanceof Date)) r[21] = bugun;
    tasinan.push(r); silinecek.push(i + 2);
  });
  if (eksik) ss.toast(eksik + ' talepte MIGO girilmiş ama SAT (2000……), SAS (3000……), MIGO (5000……) ya da süt / et eksik veya hatalı; fatura takibine aktarılmadı.', 'Talep İşlemleri', 8);
  if (!tasinan.length) return;
  var bas = saSutunA_(ars).filter(function (r) { return String(r[0]).trim() !== ''; }).length + 2;
  if (bas + tasinan.length > ars.getMaxRows()) ars.insertRowsAfter(ars.getMaxRows(), 500);
  // FATURA TAKİBİ'nde B (fatura durumu) ve U (fatura no) çiftlik sayfalarından formülle dolar; onlara yazılmaz.
  ars.getRange(bas, 1, tasinan.length, 1).setValues(tasinan.map(function (r) { return [r[0]]; }));                   // A
  ars.getRange(bas, 3, tasinan.length, 18).setValues(tasinan.map(function (r) { return r.slice(2, 20); }));          // C–T
  ars.getRange(bas, 22, tasinan.length, 12).setValues(tasinan.map(function (r) {                                    // V–AG
    return r.slice(21, 29).concat([bugun, ay, r[20], r[29]]);  // V–AC, AD: aktarım, AE: ay, AF: girilen fatura no, AG: SAS fiyatı
  }));
  silinecek.reverse().forEach(function (s) { sh.deleteRow(s); });
  if (sh.getMaxRows() < 300) sh.insertRowsAfter(sh.getMaxRows(), 300);
}

function saOtomatikKur() {
  ScriptApp.getProjectTriggers().forEach(function (t) {
    if (t.getHandlerFunction() === 'saEsitle') ScriptApp.deleteTrigger(t);
  });
  ScriptApp.newTrigger('saEsitle').timeBased().everyMinutes(5).create();
  saEsitle();
  SpreadsheetApp.getUi().alert('Kuruldu: talep numaraları ve MIGO girilen taleplerin fatura takibine aktarımı 5 dakikada bir de kontrol edilir.');
}

var SA_STIL_ = '<style>body{font-family:Arial,sans-serif;font-size:13px;margin:0 6px}label{display:block;margin-top:8px;font-weight:bold}' +
  'input,select,textarea{width:100%;box-sizing:border-box;padding:5px;font-size:13px}input[type=checkbox]{width:auto}.iki{display:flex;gap:8px}.iki>div{flex:1}' +
  'table{border-collapse:collapse;width:100%;margin-top:6px}th,td{border:1px solid #ccc;padding:3px 5px}th{background:#3d7a55;color:#fff}td input,td select{padding:3px}' +
  '.bilgi{background:#eef5f0;padding:6px;margin-top:6px}.liste{max-height:220px;overflow:auto;border:1px solid #ccc;margin-top:4px}.liste label{font-weight:normal;margin:0;padding:4px;border-bottom:1px solid #eee}.not{color:#555;font-size:12px;margin-top:6px}.kutu{margin-top:10px;background:#fff4d6;padding:6px}' +
  '.mavi{border-left:4px solid #6fa8dc;padding-left:6px}.turuncu{border-left:4px solid #f6b26b;padding-left:6px}' +
  'button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}#sonuc{margin-top:10px;font-weight:bold}</style>';

var SA_JS_ = 'function v(id){var e=document.getElementById(id);return e?String(e.value).trim():"";}' +
  'function doldur(id,a,bos){var s=document.getElementById(id);if(bos)s.add(new Option(bos,""));a.forEach(function(x){s.add(new Option(x,x));});}' +
  'function no(x,o){return !x||new RegExp("^"+o+"\\\\d{6}$").test(x);}' +
  'function sonuc(m,h){var s=document.getElementById("sonuc");s.style.color=h?"#b00":"#3d7a55";s.textContent=m;}' +
  'function gonder(f,d){document.getElementById("kaydet").disabled=true;sonuc("Kaydediliyor…");' +
  'google.script.run.withSuccessHandler(function(r){sonuc(r);setTimeout(function(){google.script.host.close();},3000);})' +
  '.withFailureHandler(function(e){document.getElementById("kaydet").disabled=false;sonuc("Kaydedilemedi: "+e.message,1);})[f](d);}';

function saListe_(L, a1) { return L.getRange(a1).getValues().map(function (r) { return String(r[0]); }).filter(String); }
function saGun_(d) { return d instanceof Date ? Utilities.formatDate(d, Session.getScriptTimeZone(), 'yyyy-MM-dd') : ''; }
function saTarih_(s) { if (!s) return ''; var p = String(s).split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); }
function saAc_(html, baslik) {
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(SA_STIL_ + html).setWidth(780).setHeight(660), baslik);
}
function saJson_(x) { return JSON.stringify(x).replace(/</g, '\\u003c'); }
/** Birim → {uretim, depo, ikili (süt / et seçimi gerekir)} */
function saKodlar_(L) {
  var kod = {};
  L.getRange('I2:N30').getValues().forEach(function (r) {
    if (r[0]) kod[r[0]] = { uretim: String(r[1]), depo: String(r[2]), ikili: String(r[4]) !== '' };
  });
  return kod;
}

/** SAP MALZEME sayfası (A kod, B tanım, C ölçü birimi) varsa "kod – tanım" listesi. */
function saMalzemeler_() {
  var sh = saSayfa_('SAP MALZEME');
  if (!sh || sh.getLastRow() < 2) return [];
  return sh.getRange(2, 1, sh.getLastRow() - 1, 3).getValues().filter(function (r) { return String(r[0]).trim() && String(r[1]).trim(); })
    .map(function (r) { return { ad: String(r[0]).trim() + ' – ' + String(r[1]).trim(), olcu: String(r[2]).trim() }; });
}

/* ---------- 1) İhtiyaç talebi aç ---------- */
function saTalepAcFormu() {
  var L = saSayfa_(SA_LISTE), kod = saKodlar_(L);
  var D = {
    eden: saListe_(L, 'A2:A40'), yetkili: saListe_(L, 'P2:P30'), tur: saListe_(L, 'C2:C30'), olcu: saListe_(L, 'D2:D30'),
    oncelik: saListe_(L, 'E2:E30'), kod: kod, bugun: saGun_(new Date()), malzeme: saMalzemeler_(), a1: SA_AKIS1, a2: SA_AKIS2,
    birim: saListe_(L, 'B2:B30').filter(function (b) { return kod[b] && kod[b].depo !== ''; })
  };
  var html =
    '<div class="iki"><div><label>Tarih</label><input type="date" id="tarih"></div><div><label>Talep eden</label><select id="eden"></select></div>' +
    '<div><label>Talebin gideceği çiftlik yetkilisi</label><select id="yetkili"></select></div></div>' +
    '<div class="iki"><div><label>Çiftlik (kalemlere varsayılan olarak gelir)</label><select id="birim" onchange="birimSec()"></select></div>' +
    '<div><label>Talep türü</label><select id="tur"></select></div><div><label>Öncelik</label><select id="oncelik"></select></div>' +
    '<div><label>İstenen teslim tarihi</label><input type="date" id="istenen"></div></div>' +
        '<div class="kutu"><label>Alım şekli</label><select id="sekil" onchange="sekilSec()"><option value="">Seçin</option>' +
    '<option value="1">Planlı alım – önce SAT açılsın (1. akış)</option><option value="2">Acil, iş durmasın – önce alım yapılsın, SAT sonra (2. akış)</option></select>' +
    '<div id="gerKutu" style="display:none"><label>Gerekçe (neden beklenemez?)</label><input id="gerekce" placeholder="Örn. sağım makinesi arızalı, sağım durur"></div></div>' +
    '<label>İhtiyaç kalemleri</label><div class="not">Birden fazla çiftlik için her kalemin çiftliğini satırda seçin; üretim yeri ve depo yeri çiftliğe göre kendiliğinden gelir.</div>' +
    '<table><thead><tr><th style="width:22%">Çiftlik</th><th style="width:45%">Malzeme / iş' + (D.malzeme.length ? ' (kod ya da adın birkaç harfini yazıp listeden seçin)' : '') +
    '</th><th>Miktar</th><th>Ölçü birimi</th><th></th></tr></thead><tbody id="kalem"></tbody></table>' +
    '<button type="button" onclick="satirEkle()" style="background:#777;padding:5px 12px;font-size:12px">+ Kalem ekle</button>' +
    '<datalist id="mlist"></datalist>' +
    '<label>Açıklama</label><textarea id="aciklama" rows="2"></textarea>' +
    '<div class="not">Her ihtiyaç kalemi ayrı satır olarak açılır ve seçilen çiftlik yetkilisinin kabulüne düşer. Fiyat ve kişisel bilgi yazılmaz.</div>' +
    '<button id="kaydet" onclick="kaydet()">İhtiyaç talebini aç</button><div id="sonuc"></div>' +
    '<script>var D=' + saJson_(D) + ';' + SA_JS_ +
    'doldur("eden",D.eden,"Seçin");doldur("yetkili",D.yetkili,"Seçin");doldur("birim",D.birim,"Seçin");doldur("tur",D.tur,"Seçin");doldur("oncelik",D.oncelik);' +
    'document.getElementById("tarih").value=D.bugun;var ml=document.getElementById("mlist");D.malzeme.forEach(function(m){var o=document.createElement("option");o.value=m.ad;ml.appendChild(o);});' +
    'var n=0;function satirEkle(){var i=n++;var tr=document.getElementById("kalem").insertRow();tr.id="k"+i;' +
    'var cc=tr.insertCell(),b=document.createElement("select");b.id="b"+i;b.add(new Option("Seçin",""));D.birim.forEach(function(x){b.add(new Option(x,x));});' +
    'b.value=v("birim");b.onchange=function(){kodGoster(i);};cc.appendChild(b);' +
    'var se=document.createElement("select");se.id="s"+i;se.style.marginTop="3px";["Süt / et seçin","Süt (anaç)","Et (buzağı-dana-düve)"].forEach(function(x,j){se.add(new Option(x,j?x:""));});cc.appendChild(se);' +
    'var kd=document.createElement("div");kd.id="d"+i;kd.className="not";cc.appendChild(kd);' +
    'tr.insertCell().innerHTML=\'<input id="m\'+i+\'" list="mlist" onchange="olcuBul(\'+i+\')">\';' +
    'tr.insertCell().innerHTML=\'<input type="number" min="0" step="any" id="q\'+i+\'">\';' +
    'var c=tr.insertCell();var s=document.createElement("select");s.id="o"+i;s.add(new Option("Seçin",""));D.olcu.forEach(function(x){s.add(new Option(x,x));});c.appendChild(s);' +
    'tr.insertCell().innerHTML=\'<a href="#" onclick="this.parentNode.parentNode.remove();return false">sil</a>\';kodGoster(i);}' +
    'function kodGoster(i){var k=D.kod[v("b"+i)];document.getElementById("s"+i).style.display=k&&k.ikili?"":"none";' +
    'document.getElementById("d"+i).textContent=k?"Üretim yeri "+k.uretim+" · depo yeri "+k.depo:"";}' +
    'function olcuBul(i){var m=v("m"+i),f=D.malzeme.filter(function(x){return x.ad==m;})[0];if(f&&f.olcu){var s=document.getElementById("o"+i);' +
    'if(![].some.call(s.options,function(o){return o.value==f.olcu;}))s.add(new Option(f.olcu,f.olcu));s.value=f.olcu;}}' +
    'function birimSec(){for(var i=0;i<n;i++){if(!document.getElementById("k"+i)||v("m"+i))continue;document.getElementById("b"+i).value=v("birim");kodGoster(i);}}' +
    'satirEkle();satirEkle();satirEkle();function sekilSec(){document.getElementById("gerKutu").style.display=v("sekil")=="2"?"":"none";}' +
    'function kaydet(){var k=[];for(var i=0;i<n;i++){if(!document.getElementById("k"+i))continue;var m=v("m"+i);if(!m)continue;' +
    'var bk=D.kod[v("b"+i)];k.push({birim:v("b"+i),sutEt:bk&&bk.ikili?v("s"+i):"",ikili:!!(bk&&bk.ikili),malzeme:m,miktar:parseFloat(v("q"+i).replace(",",".")),olcu:v("o"+i)});}' +
    'var d={tarih:v("tarih"),eden:v("eden"),yetkili:v("yetkili"),tur:v("tur"),oncelik:v("oncelik"),istenen:v("istenen"),aciklama:v("aciklama"),sekil:v("sekil")=="1"?D.a1:v("sekil")=="2"?D.a2:"",gerekce:v("gerekce"),kalem:k};' +
    'var h=!d.eden?"Talep edeni seçin.":!d.yetkili?"Talebin gideceği çiftlik yetkilisini seçin.":!d.tur?"Talep türünü seçin.":!d.sekil?"Alım şeklini seçin.":(d.sekil==D.a2&&!d.gerekce)?"Acil alım için gerekçe yazın.":!k.length?"En az bir kalem yazın.":' +
    'k.some(function(x){return !x.birim;})?"Her kalem için çiftliği seçin.":k.some(function(x){return x.ikili&&!x.sutEt;})?"Şekersüt / Pan-Gev kalemleri için süt / et seçin.":' +
    'k.some(function(x){return !(x.miktar>0)||!x.olcu;})?"Her kalem için miktar ve ölçü birimi girin.":"";' +
    'if(h){sonuc(h,1);return;}gonder("saTalepKaydet",d);}' +
    '</script>';
  saAc_(html, 'İhtiyaç talebi aç');
}

function saTalepKaydet(d) {
  if (!d.eden || !d.yetkili || !d.kalem.length || d.kalem.some(function (k) { return !k.birim; }) || (d.sekil !== SA_AKIS1 && d.sekil !== SA_AKIS2)) throw new Error('Eksik bilgi.');
  if (d.sekil === SA_AKIS2 && !d.gerekce) throw new Error('Acil alım için gerekçe yazılmalı.');
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(20000);
  try {
    var sh = saSayfa_(SA_CIFTLIK), satir = saBosSatir_(sh);
    var satirlar = d.kalem.map(function (k) {
      // C atanan yetkili, D birim, E malzeme, F miktar, G ölçü, H öncelik, I istenen, J talep eden, K tür, L açıklama, M tarih, N süt / et
      return [d.yetkili, k.birim, k.malzeme, k.miktar, k.olcu, d.oncelik || 'Normal', saTarih_(d.istenen), d.eden, d.tur, d.aciklama,
        saTarih_(d.tarih), k.sutEt || ''];
    });
    sh.getRange(satir, 3, satirlar.length, 12).setValues(satirlar);
    saNumaraVer_();
    var nolar = sh.getRange(satir, 1, satirlar.length, 1).getValues().map(function (r) { return String(r[0]); });
    sh.getRange(satir, 18, satirlar.length, 3).setValues(satirlar.map(function () { return [d.sekil, d.gerekce, nolar[0]]; }));  // R–T
    return satirlar.length + ' ihtiyaç talebi açıldı ve ' + d.yetkili + ' kabulüne gönderildi: ' + nolar.join(', ');
  } finally { kilit.releaseLock(); }
}

/* ---------- 2) İhtiyaç talebini kabul et ---------- */
function saKabulFormu() {
  var L = saSayfa_(SA_LISTE), sh = saSayfa_(SA_CIFTLIK), n = Math.max(sh.getMaxRows() - 1, 1);
  var talep = sh.getRange(2, 1, n, SA_C_SUTUN).getValues().filter(function (r) { return saTalepNo_(r[0]); }).map(function (r) {
    return { no: String(r[0]), yetkili: String(r[2]), birim: String(r[3]), malzeme: String(r[4]), miktar: String(r[5]), olcu: String(r[6]),
      oncelik: String(r[7]), istenen: r[8] instanceof Date ? Utilities.formatDate(r[8], Session.getScriptTimeZone(), 'dd.MM.yyyy') : '',
      eden: String(r[9]), tur: String(r[10]), aciklama: String(r[11]), sutEt: String(r[13]), uretim: String(r[14]), depo: String(r[15]), masraf: String(r[16]),
      sekil: String(r[17]), gerekce: String(r[18]), grup: String(r[19]) || String(r[0]) };
  });
  var D = { talep: talep, yetkili: saListe_(L, 'P2:P30'), sorumlu: saListe_(L, 'F2:F30'), a1: SA_AKIS1, a2: SA_AKIS2 };
  var html =
    '<div class="iki"><div><label>Adınız (çiftlik yetkilisi)</label><select id="ben" onchange="listele()"></select></div></div>' +
    '<label>Size atanan, kabul bekleyen ihtiyaç talepleri (birlikte işlenecek kalemleri işaretleyin)</label><div id="liste" class="liste" style="max-height:260px"></div>' +
    '<div id="satKutuListe" style="display:none"><label>SAT için kalem listesi (SAP\'de SAT açarken kullanın)</label>' +
    '<table><thead><tr><th>Çiftlik</th><th>Üretim yeri</th><th>Depo yeri</th><th>Masraf yeri</th><th>Malzeme / iş</th><th>Miktar</th><th>Ölçü</th></tr></thead><tbody id="satTablo"></tbody></table>' +
    '<button type="button" onclick="kopyala()" style="background:#777;padding:5px 12px;font-size:12px">Listeyi kopyala</button></div>' +
    '<div class="iki"><div><label>Akış (talep edenin seçimi gelir)</label><select id="akis" onchange="akisSec()"><option value="">Seçin</option><option></option><option></option><option value="İptal">Talebi iptal et</option></select></div>' +
    '<div id="satKutu"><label>SAT no (2000……)</label><input id="sat"></div>' +
    '<div id="sorKutu"><label>Satın alma personeli</label><select id="sorumlu"></select></div></div>' +
    '<label>Not <span id="notZorunlu" style="color:#b00"></span></label><textarea id="not" rows="2"></textarea>' +
    '<div class="not" id="aciklama"></div>' +
    '<button id="kaydet" onclick="kaydet()">Kabul et</button><div id="sonuc"></div>' +
    '<script>var D=' + saJson_(D) + ';' + SA_JS_ +
    'doldur("ben",D.yetkili,"Seçin");doldur("sorumlu",D.sorumlu,"Seçin");var ak=document.getElementById("akis");ak.options[1].value=ak.options[1].text=D.a1;ak.options[2].value=ak.options[2].text=D.a2;' +
    'function t(no){return D.talep.filter(function(x){return x.no==no;})[0];}' +
    'function el(tag,metin,stil){var e=document.createElement(tag);if(metin)e.textContent=metin;if(stil)e.style.cssText=stil;return e;}' +
    'function listele(){var b=v("ben"),l=document.getElementById("liste");l.innerHTML="";var tt=D.talep.filter(function(x){return x.yetkili==b;});' +
    'if(!tt.length){l.textContent=b?"Size atanmış, kabul bekleyen talep yok.":"";secimDegisti();return;}var gr={},sira=[];' +
    'tt.forEach(function(x){if(!gr[x.grup]){gr[x.grup]=[];sira.push(x.grup);}gr[x.grup].push(x);});' +
    'sira.forEach(function(g){var k=gr[g],x=k[0],kutu=el("div","","border-bottom:2px solid #ccc;padding:4px");' +
    'var bas=el("label","","font-weight:bold;background:#eef5f0;padding:4px");var cb=document.createElement("input");cb.type="checkbox";' +
    'cb.onchange=function(){kutu.querySelectorAll("input.k").forEach(function(c){c.checked=cb.checked;});secimDegisti();};bas.appendChild(cb);' +
    'var bl=k.map(function(y){return y.birim;}).filter(function(z,i,a){return a.indexOf(z)==i;}).join(", ");' +
    'bas.appendChild(document.createTextNode(" İhtiyaç talebi "+g+" · "+bl+" · talep eden: "+x.eden+" · "+x.tur+" · "+x.oncelik+(x.istenen?" · istenen: "+x.istenen:"")));kutu.appendChild(bas);' +
    'kutu.appendChild(el("div","Talep edenin seçimi: "+(x.sekil||"belirtilmemiş")+(x.gerekce?" – Gerekçe: "+x.gerekce:"")+(x.aciklama?" · Açıklama: "+x.aciklama:""),"font-size:12px;color:#7a4a00;padding:2px 6px"));' +
    'k.forEach(function(y){var e=el("label","","padding-left:22px");var c=document.createElement("input");c.type="checkbox";c.className="k";c.value=y.no;c.onchange=secimDegisti;' +
    'e.appendChild(c);e.appendChild(document.createTextNode(" "+y.no+" · "+y.birim+(y.sutEt?" ("+y.sutEt+")":"")+" · "+y.malzeme+" · "+y.miktar+" "+y.olcu));kutu.appendChild(e);});l.appendChild(kutu);});secimDegisti();}' +
    'function secili(){return [].map.call(document.querySelectorAll("#liste input.k:checked"),function(c){return t(c.value);});}' +
    'function secimDegisti(){var s=secili(),tb=document.getElementById("satTablo");tb.innerHTML="";document.getElementById("satKutuListe").style.display=s.length?"":"none";' +
    's.forEach(function(y){var r=tb.insertRow();[y.birim,y.uretim,y.depo,y.masraf,y.malzeme,y.miktar,y.olcu].forEach(function(z){r.insertCell().textContent=z;});});' +
    'var sk=s.map(function(y){return y.sekil;}).filter(function(z,i,a){return z&&a.indexOf(z)==i;});if(sk.length==1){ak.value=sk[0];}akisSec();}' +
    'function kopyala(){var m=secili().map(function(y){return [y.birim,y.uretim,y.depo,y.masraf,y.malzeme,y.miktar,y.olcu].join("\\t");}).join("\\n");' +
    'var ta=document.createElement("textarea");ta.value=m;document.body.appendChild(ta);ta.select();try{document.execCommand("copy");sonuc("Kalem listesi kopyalandı.");}catch(e){sonuc("Kopyalanamadı; listeyi elle seçip kopyalayın.",1);}ta.remove();}' +
    'function farkli(){var a=v("akis");return a&&a!="İptal"&&secili().some(function(y){return y.sekil&&y.sekil!=a;});}' +
    'function akisSec(){var a=v("akis");document.getElementById("satKutu").style.display=a==D.a1?"":"none";document.getElementById("sorKutu").style.display=a&&a!="İptal"?"":"none";' +
    'document.getElementById("notZorunlu").textContent=farkli()?"(talep edenin seçimi değiştirildi; nedenini yazın)":"";' +
    'document.getElementById("aciklama").textContent=a==D.a1?"SAP\'de açtığınız SAT no girilir; satın alma personeli teklif toplayıp SAS yapar.":' +
    'a==D.a2?"Satın alma personeli alımı yapar; fatura gelince fatura no ve faturaya istinaden SAT no\'yu Çiftlik işlemi gir formunda girersiniz.":a?"Seçilen talepler iptal edilir.":"";}akisSec();' +
    'function kaydet(){var s=secili(),nolar=s.map(function(y){return y.no;});' +
    'var d={ben:v("ben"),akis:v("akis"),sat:v("sat"),sorumlu:v("sorumlu"),not:v("not"),nolar:nolar};' +
    'var sk=s.map(function(y){return y.sekil;}).filter(function(z,i,a){return z&&a.indexOf(z)==i;});' +
    'var h=!d.ben?"Adınızı seçin.":!nolar.length?"En az bir kalem işaretleyin.":sk.length>1?"Farklı alım şekli seçilmiş talepler birlikte işlenemez; ayrı ayrı kabul edin.":' +
    '!d.akis?"Akışı seçin.":(farkli()&&!d.not)?"Talep edenin seçtiği alım şeklini değiştirdiniz; nedenini not alanına yazın.":' +
    '(d.akis==D.a1&&!d.sat)?"1. akışta SAT no girilmeli.":!no(d.sat,"2000")?"SAT no 2000 ile başlayan 10 haneli olmalı.":(d.akis!="İptal"&&!d.sorumlu)?"Satın alma personelini seçin.":"";' +
    'if(h){sonuc(h,1);return;}gonder("saKabulKaydet",d);}' +
    '</script>';
  saAc_(html, 'İhtiyaç talebini kabul et');
}

function saKabulKaydet(d) {
  if (d.akis !== SA_AKIS1 && d.akis !== SA_AKIS2 && d.akis !== SA_IPTAL) throw new Error('Akış geçersiz.');
  if (d.akis === SA_AKIS1 && !saNoGecerli_(d.sat, '2000')) throw new Error('1. akışta SAT no 2000 ile başlayan 10 haneli olmalı.');
  if (d.akis !== SA_IPTAL && !d.sorumlu) throw new Error('Satın alma personeli seçilmedi.');
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(20000);
  try {
    var c = saSayfa_(SA_CIFTLIK), notlar = {}, gecerli = d.nolar.filter(function (no) {
      var s = saSatirBul_(c, no);
      if (!s) return false;
      var r = c.getRange(s, 1, 1, SA_C_SUTUN).getValues()[0];
      if (r[2] !== d.ben) return false;
      if (d.akis !== SA_IPTAL && r[17] && r[17] !== d.akis && !d.not) throw new Error(no + ': talep edenin seçtiği alım şekli değiştirildi; not yazılmalı.');
      notlar[no] = [r[18] ? 'Alım şekli gerekçesi (talep eden): ' + r[18] : '',
        r[17] && r[17] !== d.akis && d.akis !== SA_IPTAL ? 'Talep edenin seçimi (' + r[17] + ') değiştirildi' : '', d.not].filter(String).join(' · ');
      return true;
    });
    if (!gecerli.length) throw new Error('Seçilen talepler size atanmış görünmüyor; formu kapatıp yeniden açın.');
    var adet = saKabulEt_(gecerli, d.akis, d.akis === SA_AKIS1 ? d.sat : '', d.akis === SA_IPTAL ? '' : d.sorumlu);
    var is = saSayfa_(SA_ISLEM);
    gecerli.forEach(function (no) { var s = saSatirBul_(is, no); if (s && notlar[no]) is.getRange(s, 24).setValue(notlar[no]); });
    return adet + ' kalem ' + (d.akis === SA_IPTAL ? 'iptal edildi.' : 'kabul edildi ve ' + d.sorumlu + ' listesine düştü: ' + gecerli.join(', '));
  } finally { kilit.releaseLock(); }
}

/* ---------- 3–4) Çiftlik / satın alma işlemi (SATIN ALMA İŞLEMLERİ sayfası) ---------- */
function saIslemTalepleri_() {
  var sh = saSayfa_(SA_ISLEM), kod = saKodlar_(saSayfa_(SA_LISTE)), n = Math.max(sh.getMaxRows() - 1, 1);
  return sh.getRange(2, 1, n, SA_I_SUTUN).getValues().filter(function (r) { return saTalepNo_(r[0]) && r[2] !== SA_IPTAL; }).map(function (r) {
    return { no: String(r[0]), durum: String(r[1]), akis: String(r[2]), birim: String(r[3]), malzeme: String(r[4]), miktar: String(r[5]),
      olcu: String(r[6]), acan: String(r[13]), sorumlu: String(r[14]), ted: String(r[16]), sas: String(r[17]), sat: String(r[19]),
      fatura: String(r[20]), sutEt: String(r[24]), ikili: !!(kod[r[3]] && kod[r[3]].ikili), fiyat: r[29] === '' ? '' : Number(r[29]) };
  });
}

/** Ortak çoklu seçimli işlem formu. kim: 'acan' (çiftlik) ya da 'sorumlu' (satın alma); taraf: durum metnindeki "– çiftlik" / "– satın alma". */
function saIslemHtml_(D, alanlar, kontrol, fonk) {
  return '<div class="iki"><div><label>Adınız</label><select id="ben" onchange="listele()"></select></div></div>' +
    '<label>Sırası sizde olan talepler (birlikte işlenecekleri işaretleyin)</label><div id="liste" class="liste"></div>' + alanlar +
    '<label>Son durum / not</label><textarea id="not" rows="2"></textarea>' +
    '<div class="not">Boş bırakılan alanlar talepteki mevcut bilgiyi değiştirmez.</div>' +
    '<button id="kaydet" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var D=' + saJson_(D) + ';' + SA_JS_ +
    'doldur("ben",D.kisi,"Seçin");' +
    'function secili(){return [].map.call(document.querySelectorAll("#liste input:checked"),function(x){return D.talep.filter(function(t){return t.no==x.value;})[0];});}' +
    'function listele(){var b=v("ben"),l=document.getElementById("liste");l.innerHTML="";' +
    'var t=D.talep.filter(function(x){return x[D.kim]==b&&x.durum.indexOf(D.taraf)>=0;});' +
    'if(!t.length){l.textContent=b?"Sırası sizde olan talep yok.":"";return;}' +
    't.forEach(function(x){var e=document.createElement("label");e.innerHTML=\'<input type="checkbox" value="\'+x.no+\'"> \';' +
    'e.appendChild(document.createTextNode(x.no+" · "+x.birim+" · "+x.malzeme+" · "+x.miktar+" "+x.olcu+" · SAT: "+(x.sat||"–")+" · SAS: "+(x.sas||"–")+" · "+x.durum));l.appendChild(e);' +
    'if(D.fiyat){var f=document.createElement("input");f.type="number";f.step="any";f.min="0";f.className="fiyat";f.dataset.no=x.no;f.placeholder="SAS birim fiyatı (KDV hariç)";' +
    'f.value=x.fiyat===""?"":x.fiyat;f.style.cssText="width:220px;margin:0 0 4px 26px";l.appendChild(f);}});}' +
    'function kaydet(){var s=secili();if(!v("ben")){sonuc("Adınızı seçin.",1);return;}if(!s.length){sonuc("En az bir talep işaretleyin.",1);return;}' +
    'var d={ben:v("ben"),nolar:s.map(function(x){return x.no;}),not:v("not")};' + kontrol +
    'gonder("' + fonk + '",d);}' +
    '</script>';
}

function saCiftlikIslemFormu() {
  var D = { talep: saIslemTalepleri_(), kisi: saListe_(saSayfa_(SA_LISTE), 'P2:P30'), kim: 'acan', taraf: '– çiftlik' };
  var alanlar = '<div class="turuncu"><div class="iki"><div><label>Fatura no (2. akış)</label><input id="fatura"></div>' +
    '<div><label>SAT no (2000……)</label><input id="sat"></div><div><label>Teslim tarihi</label><input type="date" id="teslim"></div>' +
    '<div><label>MIGO no (5000……)</label><input id="migo"></div>' +
    '<div><label>Süt / et (Şekersüt, Pan-Gev)</label><select id="sutEt"><option value="">–</option><option>Süt (anaç)</option><option>Et (buzağı-dana-düve)</option></select></div></div></div>' +
    '<div class="not">2. akışta fatura ulaşınca fatura no ve faturaya istinaden açılan SAT no birlikte girilir. SAS SAP\'den çiftliğe düşünce mal girişi yapılır ' +
    've MIGO no girilir; talep FATURA TAKİBİ sayfasına geçer (teslim tarihi boşsa bugün yazılır).</div>';
  var kontrol = '["fatura","sat","teslim","migo","sutEt"].forEach(function(k){d[k]=v(k);});' +
    'var h=!no(d.sat,"2000")?"SAT no 2000 ile başlayan 10 haneli olmalı.":!no(d.migo,"5000")?"MIGO no 5000 ile başlayan 10 haneli olmalı.":' +
    '(d.migo&&s.some(function(x){return !x.sas;}))?"MIGO için seçilen taleplerin SAS no\'su girilmiş olmalı.":' +
    '(d.migo&&s.some(function(x){return !x.sat&&!d.sat;}))?"MIGO için SAT no girilmiş olmalı.":' +
    '(d.migo&&s.some(function(x){return x.ikili&&!x.sutEt&&!d.sutEt;}))?"Şekersüt / Pan-Gev talepleri için süt / et seçin.":' +
    '(d.sat&&s.some(function(x){return x.akis==D.a2&&!x.fatura;})&&!d.fatura)?"2. akışta SAT faturaya istinaden açılır; fatura no da girilmeli.":"";' +
    'if(h){sonuc(h,1);return;}';
  D.a2 = SA_AKIS2;
  saAc_(saIslemHtml_(D, alanlar, kontrol, 'saCiftlikIslemKaydet'), 'Çiftlik işlemi gir');
}

function saCiftlikIslemKaydet(d) {
  [['sat', '2000', 'SAT'], ['migo', '5000', 'MIGO']].forEach(function (k) {
    if (d[k[0]] && !saNoGecerli_(d[k[0]], k[1])) throw new Error(k[2] + ' no ' + k[1] + ' ile başlayan 10 haneli olmalı.');
  });
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(20000);
  try {
    var sh = saSayfa_(SA_ISLEM), yazilan = [];
    d.nolar.forEach(function (no) {
      var s = saSatirBul_(sh, no);
      if (!s || sh.getRange(s, 14).getValue() !== d.ben) return;
      var r = sh.getRange(s, 1, 1, SA_I_SUTUN).getValues()[0];
      if (d.migo && (!String(r[17]).trim() || !(d.sat || String(r[19]).trim()))) throw new Error(no + ': MIGO için SAT ve SAS no girilmiş olmalı.');
      var yaz = function (sut, x) { if (x !== '' && x !== undefined) sh.getRange(s, sut).setValue(x); };
      yaz(20, d.sat); yaz(21, d.fatura); yaz(22, saTarih_(d.teslim)); yaz(23, d.migo); yaz(24, d.not); yaz(25, d.sutEt);
      yazilan.push(no);
    });
    if (!yazilan.length) throw new Error('Seçilen talepler size ait görünmüyor; formu kapatıp yeniden açın.');
    if (!d.migo) return yazilan.join(', ') + ' kaydedildi.';
    SpreadsheetApp.flush();
    saFaturayaAktar_();
    var kalan = yazilan.filter(function (no) { return saSatirBul_(sh, no); });
    return yazilan.join(', ') + ' kaydedildi' + (kalan.length ? '; fatura takibine aktarılamayan: ' + kalan.join(', ') + ' (SAT, SAS, MIGO ve süt / et bilgisini kontrol edin).' : ' ve fatura takibine aktarıldı.');
  } finally { kilit.releaseLock(); }
}

function saSatinAlmaFormu() {
  var D = { talep: saIslemTalepleri_(), kisi: saListe_(saSayfa_(SA_LISTE), 'F2:F30'), kim: 'sorumlu', taraf: '– satın alma', fiyat: 1 };
  var alanlar = '<div class="mavi"><div class="iki"><div><label>Teklifler toplandı (tarih)</label><input type="date" id="teklif"></div>' +
    '<div><label>Tedarikçi / servis</label><input id="ted"></div><div><label>SAS no (3000……)</label><input id="sas"></div>' +
    '<div><label>Ödeme vadesi (anlaşılan tarih)</label><input type="date" id="vade"></div></div></div>' +
    '<div class="kutu"><label><input type="checkbox" id="iptal"> Seçilen talepler iptal edildi</label></div>' +
    '<div class="not">1. akışta teklif ve firma onayı (mail) sonrası SAS girilir. 2. akışta alım yapılınca tedarikçi girilir; SAS, çiftlik faturaya istinaden SAT açtıktan sonra girilir. ' +
    'SAS girilirken her kalemin altındaki kutuya SAS birim fiyatı (KDV hariç) yazılır; fatura bu fiyatla karşılaştırılır.</div>';
  var kontrol = '["teklif","ted","sas","vade"].forEach(function(k){d[k]=v(k);});d.iptal=document.getElementById("iptal").checked;d.fiyat={};' +
    '[].forEach.call(document.querySelectorAll("#liste input.fiyat"),function(f){if(d.nolar.indexOf(f.dataset.no)>=0&&f.value!=="")d.fiyat[f.dataset.no]=Number(f.value);});' +
    'var h=!no(d.sas,"3000")?"SAS no 3000 ile başlayan 10 haneli olmalı.":(d.sas&&s.some(function(x){return !x.sat;}))?"SAS girmek için seçilen taleplerin SAT no\'su girilmiş olmalı.":' +
    '(d.sas&&!d.iptal&&s.some(function(x){return !(d.fiyat[x.no]>0)&&!(x.fiyat>0);}))?"SAS girilen her kalem için SAS birim fiyatı (KDV hariç) yazılmalı.":"";' +
    'if(h){sonuc(h,1);return;}';
  saAc_(saIslemHtml_(D, alanlar, kontrol, 'saSatinAlmaKaydet'), 'Satın alma işlemi gir');
}

function saSatinAlmaKaydet(d) {
  if (d.sas && !saNoGecerli_(d.sas, '3000')) throw new Error('SAS no 3000 ile başlayan 10 haneli olmalı.');
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(20000);
  try {
    var sh = saSayfa_(SA_ISLEM), yazilan = [];
    d.nolar.forEach(function (no) {
      var s = saSatirBul_(sh, no);
      if (!s || sh.getRange(s, 15).getValue() !== d.ben) return;
      if (d.sas && !String(sh.getRange(s, 20).getValue()).trim()) throw new Error(no + ': SAS girmek için önce SAT no girilmeli.');
      if (d.sas && !d.iptal && !(d.fiyat && d.fiyat[no] > 0) && !(Number(sh.getRange(s, 30).getValue()) > 0))
        throw new Error(no + ': SAS girilen kalem için SAS birim fiyatı (KDV hariç) yazılmalı.');
      var yaz = function (sut, x) { if (x !== '' && x !== undefined) sh.getRange(s, sut).setValue(x); };
      yaz(16, saTarih_(d.teklif)); yaz(17, d.ted); yaz(18, d.sas); yaz(19, saTarih_(d.vade)); yaz(24, d.not);
      if (d.fiyat && d.fiyat[no] > 0) sh.getRange(s, 30).setValue(d.fiyat[no]);  // AD: SAS birim fiyatı
      if (d.iptal) sh.getRange(s, 3).setValue(SA_IPTAL);
      yazilan.push(no);
    });
    if (!yazilan.length) throw new Error('Seçilen talepler size atanmış görünmüyor; formu kapatıp yeniden açın.');
    return yazilan.join(', ') + (d.iptal ? ' iptal edildi.' : ' kaydedildi.');
  } finally { kilit.releaseLock(); }
}
