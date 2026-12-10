/**
 * Satın Alma Talep Takip dosyası – formlar.
 * 1) Talep aç (1. akış / 2. akış): çiftlik yetkilisi talebi ÇİFTLİK TALEPLERİ sayfasına açar; isterse hemen satın almaya aktarır.
 * 2) Çiftlik talebini düzelt / satın almaya aktar / sil (aktarılmamış talepler).
 * 3) Satın alma işlemi gir: sorumlu, teklif tarihi, tedarikçi, SAS, ödeme vadesi (mavi alanlar).
 * 4) Çiftlik işlemi gir: fatura no, SAT no, teslim tarihi, MIGO no, süt / et (turuncu alanlar). MIGO girilince talep muhasebeye geçer.
 * Listeler sayfasından okur, yalnızca bu dosyaya yazar; dışarıya veri göndermez.
 */
var SA_STIL_ = '<style>body{font-family:Arial,sans-serif;font-size:13px;margin:0 6px}label{display:block;margin-top:8px;font-weight:bold}' +
  'input,select,textarea{width:100%;box-sizing:border-box;padding:5px;font-size:13px}input[type=checkbox]{width:auto}.iki{display:flex;gap:8px}.iki>div{flex:1}' +
  'table{border-collapse:collapse;width:100%;margin-top:6px}th,td{border:1px solid #ccc;padding:3px 5px}th{background:#3d7a55;color:#fff}td input,td select{padding:3px}' +
  '.bilgi{background:#eef5f0;padding:6px;margin-top:6px}.not{color:#555;font-size:12px;margin-top:6px}.kutu{margin-top:10px;background:#fff4d6;padding:6px}' +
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

/* ---------- 1) Talep aç ---------- */
function saTalepFormu1() { saTalepFormu_(SA_AKIS1); }
function saTalepFormu2() { saTalepFormu_(SA_AKIS2); }

function saTalepFormu_(akis) {
  var L = saSayfa_('Listeler'), kod = saKodlar_(L);
  var D = {
    akis: akis, ilk: akis === SA_AKIS1, eden: saListe_(L, 'A2:A30'), tur: saListe_(L, 'C2:C30'), acan: saListe_(L, 'P2:P30'),
    birim: saListe_(L, 'B2:B30').filter(function (b) { return kod[b] && kod[b].depo !== ''; }),
    olcu: saListe_(L, 'D2:D30'), oncelik: saListe_(L, 'E2:E30'), kod: kod, bugun: saGun_(new Date())
  };
  var html =
    '<div class="bilgi"><b>' + akis + '</b> – ' + (D.ilk
      ? 'SAP\'de SAT açılır, SAT no her çiftlik için girilir; satın alma teklif toplayıp SAS yapar.'
      : 'Talep satın almaya iletilir; satın alma malzemeyi alır, fatura geldikten sonra çiftlik faturaya istinaden SAT açar.') + '</div>' +
    '<div class="iki"><div><label>Tarih</label><input type="date" id="tarih"></div>' +
    '<div><label>SAT açan / talebi giren (yetkili)</label><select id="acan"></select></div>' +
    '<div><label>Talep eden</label><select id="eden"></select></div></div>' +
    '<div class="iki"><div><label>Talep türü</label><select id="tur"></select></div><div><label>Öncelik</label><select id="oncelik"></select></div>' +
    '<div><label>İstenen teslim tarihi (varsa)</label><input type="date" id="istenen"></div></div>' +
    '<div class="iki"><div style="flex:3"><label>Malzeme / iş</label><input id="malzeme"></div><div><label>Ölçü birimi</label><select id="olcu"></select></div></div>' +
    '<label>Hangi çiftlik için ne kadar? (yalnızca ilgili çiftlikleri doldurun)</label>' +
    '<table><thead><tr><th>Çiftlik</th><th>Miktar</th>' + (D.ilk ? '<th>SAT no (2000……)</th>' : '') +
    '<th>Süt / et</th><th>Üretim yeri</th><th>Depo yeri</th></tr></thead><tbody id="ciftlik"></tbody></table>' +
    '<label>Açıklama</label><textarea id="aciklama" rows="2"></textarea>' +
    '<div class="kutu"><label><input type="checkbox" id="aktar" checked> Kaydettikten sonra satın almaya aktar</label>' +
    '<div class="not">İşaret kaldırılırsa talep ÇİFTLİK TALEPLERİ sayfasında bekler; sonra "Çiftlik talebini düzelt / satın almaya aktar" ile gönderilir.' +
    (D.ilk ? ' 1. akışta SAT no girilmeden satın almaya aktarılamaz.' : '') + '</div></div>' +
    '<button id="kaydet" onclick="kaydet()">Talepleri aç</button><div id="sonuc"></div>' +
    '<script>var D=' + saJson_(D) + ';' + SA_JS_ +
    'doldur("acan",D.acan,"Seçin");doldur("eden",D.eden,"Seçin");doldur("tur",D.tur,"Seçin");doldur("olcu",D.olcu,"Seçin");doldur("oncelik",D.oncelik);' +
    'document.getElementById("tarih").value=D.bugun;var tb=document.getElementById("ciftlik");' +
    'D.birim.forEach(function(b,i){var k=D.kod[b];var tr=tb.insertRow();tr.insertCell().textContent=b;' +
    'tr.insertCell().innerHTML=\'<input type="number" min="0" step="any" id="m\'+i+\'">\';' +
    'if(D.ilk)tr.insertCell().innerHTML=\'<input id="s\'+i+\'">\';' +
    'tr.insertCell().innerHTML=k.ikili?\'<select id="e\'+i+\'"><option value="">Seçin</option><option>Süt (anaç)</option><option>Et (buzağı-dana-düve)</option></select>\':"–";' +
    'tr.insertCell().textContent=k.uretim||"–";tr.insertCell().textContent=k.depo||"–";});' +
    'function kaydet(){var c=[];D.birim.forEach(function(b,i){var m=parseFloat(v("m"+i).replace(",","."));' +
    'if(m>0)c.push({birim:b,miktar:m,sat:v("s"+i),sutEt:v("e"+i)});});' +
    'var d={akis:D.akis,tarih:v("tarih"),acan:v("acan"),eden:v("eden"),tur:v("tur"),malzeme:v("malzeme"),olcu:v("olcu"),oncelik:v("oncelik"),' +
    'istenen:v("istenen"),aciklama:v("aciklama"),aktar:document.getElementById("aktar").checked,ciftlik:c};' +
    'var y=c.filter(function(x){return !no(x.sat,"2000");}),bos=c.filter(function(x){return !x.sat;});' +
    'var h=!d.acan?"SAT açan / talebi giren yetkiliyi seçin.":!d.eden?"Talep edeni seçin.":!d.tur?"Talep türünü seçin.":!d.malzeme?"Malzeme / işi yazın.":' +
    '!c.length?"En az bir çiftlik için miktar girin.":y.length?"SAT no 2000 ile başlayan 10 haneli olmalı ("+y[0].birim+").":' +
    '(D.ilk&&d.aktar&&bos.length)?"1. akışta satın almaya aktarmak için her çiftliğin SAT no\'su girilmeli ("+bos[0].birim+").":"";' +
    'if(h){sonuc(h,1);return;}gonder("saTalepKaydet",d);}' +
    '</script>';
  saAc_(html, D.ilk ? '1. Akış – SAT açarak talep' : '2. Akış – Talep ederek alım (SAT sonradan)');
}

/** Formdan gelen talebi her çiftlik için ayrı satır olarak ÇİFTLİK TALEPLERİ sayfasına yazar; istenirse satın almaya aktarır. */
function saTalepKaydet(d) {
  if (d.akis !== SA_AKIS1 && d.akis !== SA_AKIS2) throw new Error('Akış türü geçersiz.');
  if (!d.acan || !d.eden || !d.malzeme || !d.ciftlik.length) throw new Error('Eksik bilgi.');
  d.ciftlik.forEach(function (c) {
    if (c.sat && !saNoGecerli_(c.sat, '2000')) throw new Error('SAT no 2000 ile başlayan 10 haneli olmalı.');
    if (d.akis === SA_AKIS1 && d.aktar && !c.sat) throw new Error('1. akışta satın almaya aktarmak için SAT no girilmeli.');
  });
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(20000);
  try {
    var sh = saSayfa_(SA_CIFTLIK), satir = saBosSatir_(sh);
    var satirlar = d.ciftlik.map(function (c) {
      // C akış, D birim, E malzeme, F miktar, G ölçü, H öncelik, I istenen, J talep eden, K tür, L açıklama, M tarih, N SAT açan, O SAT, P süt / et
      return [d.akis, c.birim, d.malzeme, c.miktar, d.olcu, d.oncelik || 'Normal', saTarih_(d.istenen), d.eden, d.tur, d.aciklama,
        saTarih_(d.tarih), d.acan, c.sat, c.sutEt];
    });
    sh.getRange(satir, 3, satirlar.length, 14).setValues(satirlar);
    saNumaraVer_();
    var nolar = sh.getRange(satir, 1, satirlar.length, 1).getValues().map(function (r) { return String(r[0]); });
    if (!d.aktar) return satirlar.length + ' talep açıldı (çiftlikte bekliyor): ' + nolar.join(', ');
    var hata = saSatinAlmayaAktar_(nolar);
    return satirlar.length + ' talep açıldı ve satın almaya aktarıldı: ' + nolar.join(', ') + (hata ? '. Aktarılamayan: ' + hata : '');
  } finally { kilit.releaseLock(); }
}

/* ---------- 2) Çiftlik talebini düzelt / satın almaya aktar / sil ---------- */
function saCiftlikTalepFormu() {
  var sh = saSayfa_(SA_CIFTLIK), L = saSayfa_('Listeler'), kod = saKodlar_(L);
  var n = Math.max(sh.getMaxRows() - 1, 1);
  var talep = sh.getRange(2, 1, n, SA_C_SUTUN).getValues().filter(function (r) { return saTalepNo_(r[0]); }).map(function (r) {
    return { no: String(r[0]), akis: String(r[2]), birim: String(r[3]), malzeme: String(r[4]), miktar: String(r[5]), olcu: String(r[6]),
      oncelik: String(r[7]), istenen: saGun_(r[8]), aciklama: String(r[11]), sat: String(r[14]), sutEt: String(r[15]),
      ikili: !!(kod[r[3]] && kod[r[3]].ikili), durum: String(r[1]) };
  });
  var D = { talep: talep, oncelik: saListe_(L, 'E2:E30'), akis1: SA_AKIS1 };
  var html =
    '<label>Çiftlikte bekleyen talep</label><select id="talep" onchange="sec()"></select><div id="bilgi" class="bilgi"></div>' +
    '<div class="iki"><div><label>SAT no (2000……)</label><input id="sat"></div><div><label>Öncelik</label><select id="oncelik"></select></div>' +
    '<div><label>İstenen teslim tarihi</label><input type="date" id="istenen"></div>' +
    '<div id="sutKutu"><label>Süt / et</label><select id="sutEt"><option value="">Seçin</option><option>Süt (anaç)</option><option>Et (buzağı-dana-düve)</option></select></div></div>' +
    '<label>Açıklama</label><textarea id="aciklama" rows="2"></textarea>' +
    '<label>İşlem</label><select id="islem"><option value="kaydet">Kaydet (çiftlikte beklesin)</option><option value="aktar" selected>Kaydet ve satın almaya aktar</option>' +
    '<option value="sil">Talebi sil (satın almaya aktarılmamış talep)</option></select>' +
    '<button id="kaydet" onclick="kaydet()">Uygula</button><div id="sonuc"></div>' +
    '<script>var D=' + saJson_(D) + ';' + SA_JS_ +
    'doldur("oncelik",D.oncelik);var ts=document.getElementById("talep");ts.add(new Option(D.talep.length?"Talep seçin":"Çiftlikte bekleyen talep yok",""));' +
    'D.talep.forEach(function(t,i){ts.add(new Option(t.no+" · "+t.birim+" · "+t.malzeme,i));});' +
    'var A=["sat","oncelik","istenen","aciklama","sutEt"];' +
    'function sec(){var t=D.talep[ts.value];sonuc("");if(!t){document.getElementById("bilgi").textContent="";return;}' +
    'document.getElementById("bilgi").textContent=t.akis+" · "+t.birim+" · "+t.malzeme+" · "+t.miktar+" "+t.olcu+" · "+t.durum;' +
    'A.forEach(function(k){document.getElementById(k).value=t[k]||"";});document.getElementById("sutKutu").style.display=t.ikili?"":"none";}' +
    'function kaydet(){var t=D.talep[ts.value];if(!t){sonuc("Talep seçin.",1);return;}var d={no:t.no,islem:v("islem")};A.forEach(function(k){d[k]=v(k);});' +
    'if(!no(d.sat,"2000")){sonuc("SAT no 2000 ile başlayan 10 haneli olmalı.",1);return;}' +
    'if(d.islem=="aktar"&&t.akis==D.akis1&&!d.sat){sonuc("1. akışta satın almaya aktarmak için SAT no girilmeli.",1);return;}' +
    'gonder("saCiftlikTalepKaydet",d);}' +
    '</script>';
  saAc_(html, 'Çiftlik talebini düzelt / satın almaya aktar');
}

function saCiftlikTalepKaydet(d) {
  if (d.sat && !saNoGecerli_(d.sat, '2000')) throw new Error('SAT no 2000 ile başlayan 10 haneli olmalı.');
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(20000);
  try {
    var sh = saSayfa_(SA_CIFTLIK), s = saSatirBul_(sh, d.no);
    if (!s) throw new Error(d.no + ' çiftlik taleplerinde bulunamadı; formu kapatıp yeniden açın.');
    if (d.islem === 'sil') { sh.deleteRow(s); return d.no + ' silindi.'; }
    sh.getRange(s, 8, 1, 2).setValues([[d.oncelik || 'Normal', saTarih_(d.istenen)]]);  // H–I
    sh.getRange(s, 12).setValue(d.aciklama);                                         // L
    sh.getRange(s, 15, 1, 2).setValues([[d.sat, d.sutEt]]);                          // O–P
    if (d.islem !== 'aktar') return d.no + ' kaydedildi (çiftlikte bekliyor).';
    var hata = saSatinAlmayaAktar_([d.no]);
    if (hata) throw new Error(hata);
    return d.no + ' satın almaya aktarıldı.';
  } finally { kilit.releaseLock(); }
}

/* ---------- 3–4) Satın alma işlemi / çiftlik işlemi (SATIN ALMA İŞLEMLERİ sayfası) ---------- */
function saIslemTalepleri_() {
  var sh = saSayfa_(SA_ISLEM), kod = saKodlar_(saSayfa_('Listeler')), n = Math.max(sh.getMaxRows() - 1, 1);
  return sh.getRange(2, 1, n, SA_I_SUTUN).getValues().filter(function (r) { return saTalepNo_(r[0]); }).map(function (r) {
    return { no: String(r[0]), durum: String(r[1]), akis: String(r[2]), birim: String(r[3]), malzeme: String(r[4]), miktar: String(r[5]),
      olcu: String(r[6]), sorumlu: String(r[14]), teklif: saGun_(r[15]), ted: String(r[16]), sas: String(r[17]), vade: saGun_(r[18]),
      sat: String(r[19]), fatura: String(r[20]), teslim: saGun_(r[21]), migo: String(r[22]), not: String(r[23]), sutEt: String(r[24]),
      ikili: !!(kod[r[3]] && kod[r[3]].ikili) };
  });
}

function saSatinAlmaFormu() {
  var D = { talep: saIslemTalepleri_(), sorumlu: saListe_(saSayfa_('Listeler'), 'F2:F30') };
  var html =
    '<label>Talep</label><select id="talep" onchange="sec()"></select><div id="bilgi" class="bilgi"></div>' +
    '<div class="mavi"><div class="iki"><div><label>Satın alma sorumlusu</label><select id="sorumlu"></select></div>' +
    '<div><label>Teklifler toplandı (tarih)</label><input type="date" id="teklif"></div><div><label>Tedarikçi / servis</label><input id="ted"></div></div>' +
    '<div class="iki"><div><label>SAS no (3000……)</label><input id="sas"></div><div><label>Ödeme vadesi (anlaşılan tarih)</label><input type="date" id="vade"></div></div></div>' +
    '<label>Son durum / not</label><textarea id="not" rows="2"></textarea>' +
    '<div class="kutu"><label><input type="checkbox" id="iptal"> Talep iptal edildi</label></div>' +
    '<div class="not">Mavi alanlar satın almaya aittir. 1. akışta teklif ve firma onayı (mail) sonrası SAS girilir; 2. akışta önce tedarikçi girilir, ' +
    'SAS çiftlik faturaya istinaden SAT açtıktan sonra girilir.</div>' +
    '<button id="kaydet" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var D=' + saJson_(D) + ';' + SA_JS_ +
    'doldur("sorumlu",D.sorumlu,"Seçin");var ts=document.getElementById("talep");ts.add(new Option("Talep seçin",""));' +
    'D.talep.forEach(function(t,i){ts.add(new Option(t.no+" · "+t.birim+" · "+t.malzeme+" · "+t.durum,i));});' +
    'var A=["sorumlu","teklif","ted","sas","vade","not"];' +
    'function sec(){var t=D.talep[ts.value];sonuc("");if(!t){document.getElementById("bilgi").textContent="";return;}' +
    'document.getElementById("bilgi").textContent=t.akis+" · "+t.birim+" · "+t.malzeme+" · "+t.miktar+" "+t.olcu+" · SAT: "+(t.sat||"–")+" · Fatura: "+(t.fatura||"–");' +
    'A.forEach(function(k){document.getElementById(k).value=t[k]||"";});document.getElementById("iptal").checked=t.akis=="İptal";}' +
    'function kaydet(){var t=D.talep[ts.value];if(!t){sonuc("Talep seçin.",1);return;}var d={no:t.no,iptal:document.getElementById("iptal").checked};' +
    'A.forEach(function(k){d[k]=v(k);});if(!no(d.sas,"3000")){sonuc("SAS no 3000 ile başlayan 10 haneli olmalı.",1);return;}' +
    'if(d.sas&&!t.sat){sonuc("SAS girmek için önce çiftliğin SAT no girmesi gerekir.",1);return;}gonder("saSatinAlmaKaydet",d);}' +
    '</script>';
  saAc_(html, 'Satın alma işlemi gir');
}

function saSatinAlmaKaydet(d) {
  if (d.sas && !saNoGecerli_(d.sas, '3000')) throw new Error('SAS no 3000 ile başlayan 10 haneli olmalı.');
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(20000);
  try {
    var sh = saSayfa_(SA_ISLEM), s = saSatirBul_(sh, d.no);
    if (!s) throw new Error(d.no + ' bulunamadı; formu kapatıp yeniden açın.');
    if (d.sas && !String(sh.getRange(s, 20).getValue()).trim()) throw new Error('SAS girmek için önce çiftliğin SAT no girmesi gerekir.');
    sh.getRange(s, 15, 1, 5).setValues([[d.sorumlu, saTarih_(d.teklif), d.ted, d.sas, saTarih_(d.vade)]]);  // O–S
    sh.getRange(s, 24).setValue(d.not);                                                                     // X
    var akis = sh.getRange(s, 3).getValue();
    if (d.iptal && akis !== SA_IPTAL) sh.getRange(s, 3).setValue(SA_IPTAL);
    return d.no + ' kaydedildi' + (d.iptal ? ' (iptal edildi).' : '.');
  } finally { kilit.releaseLock(); }
}

function saCiftlikIslemFormu() {
  var D = { talep: saIslemTalepleri_().filter(function (t) { return t.akis !== SA_IPTAL; }), akis2: SA_AKIS2 };
  var html =
    '<label>Talep</label><select id="talep" onchange="sec()"></select><div id="bilgi" class="bilgi"></div>' +
    '<div class="turuncu"><div class="iki"><div><label>Fatura no</label><input id="fatura"></div><div><label>SAT no (2000……)</label><input id="sat"></div>' +
    '<div><label>Teslim tarihi</label><input type="date" id="teslim"></div></div>' +
    '<div class="iki"><div><label>MIGO no (5000……)</label><input id="migo"></div>' +
    '<div id="sutKutu"><label>Süt / et</label><select id="sutEt"><option value="">Seçin</option><option>Süt (anaç)</option><option>Et (buzağı-dana-düve)</option></select></div></div></div>' +
    '<label>Son durum / not</label><textarea id="not" rows="2"></textarea>' +
    '<div class="not">Turuncu alanlar çiftliğe aittir. 2. akışta fatura ulaşınca fatura no ve faturaya istinaden açılan SAT no birlikte girilir. ' +
    'SAS SAP\'den çiftliğe düşünce mal girişi yapılır ve MIGO no girilir; talep muhasebeye geçer (teslim tarihi boşsa bugün yazılır).</div>' +
    '<button id="kaydet" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var D=' + saJson_(D) + ';' + SA_JS_ +
    'var ts=document.getElementById("talep");ts.add(new Option("Talep seçin",""));' +
    'D.talep.forEach(function(t,i){ts.add(new Option(t.no+" · "+t.birim+" · "+t.malzeme+" · "+t.durum,i));});' +
    'var A=["fatura","sat","teslim","migo","sutEt","not"];' +
    'function sec(){var t=D.talep[ts.value];sonuc("");if(!t){document.getElementById("bilgi").textContent="";return;}' +
    'document.getElementById("bilgi").textContent=t.akis+" · "+t.birim+" · "+t.malzeme+" · "+t.miktar+" "+t.olcu+" · Tedarikçi: "+(t.ted||"–")+" · SAS: "+(t.sas||"–");' +
    'A.forEach(function(k){document.getElementById(k).value=t[k]||"";});document.getElementById("sutKutu").style.display=t.ikili?"":"none";}' +
    'function kaydet(){var t=D.talep[ts.value];if(!t){sonuc("Talep seçin.",1);return;}var d={no:t.no};A.forEach(function(k){d[k]=v(k);});' +
    'var h=!no(d.sat,"2000")?"SAT no 2000 ile başlayan 10 haneli olmalı.":!no(d.migo,"5000")?"MIGO no 5000 ile başlayan 10 haneli olmalı.":' +
    '(d.migo&&(!d.sat||!t.sas))?"MIGO girmek için SAT no ve satın almanın SAS no\'su girilmiş olmalı.":(d.migo&&t.ikili&&!d.sutEt)?"MIGO girmek için süt / et seçilmeli.":' +
    '(t.akis==D.akis2&&d.sat&&!d.fatura)?"2. akışta SAT faturaya istinaden açılır; fatura no da girilmeli.":"";' +
    'if(h){sonuc(h,1);return;}gonder("saCiftlikIslemKaydet",d);}' +
    '</script>';
  saAc_(html, 'Çiftlik işlemi gir');
}

function saCiftlikIslemKaydet(d) {
  [['sat', '2000', 'SAT'], ['migo', '5000', 'MIGO']].forEach(function (k) {
    if (d[k[0]] && !saNoGecerli_(d[k[0]], k[1])) throw new Error(k[2] + ' no ' + k[1] + ' ile başlayan 10 haneli olmalı.');
  });
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(20000);
  try {
    var sh = saSayfa_(SA_ISLEM), s = saSatirBul_(sh, d.no);
    if (!s) throw new Error(d.no + ' bulunamadı; formu kapatıp yeniden açın.');
    if (d.migo && (!d.sat || !String(sh.getRange(s, 18).getValue()).trim())) throw new Error('MIGO girmek için SAT no ve SAS no girilmiş olmalı.');
    sh.getRange(s, 20, 1, 4).setValues([[d.sat, d.fatura, saTarih_(d.teslim), d.migo]]);  // T–W
    sh.getRange(s, 24, 1, 2).setValues([[d.not, d.sutEt]]);                                 // X–Y
    if (!d.migo) return d.no + ' kaydedildi.';
    SpreadsheetApp.flush();
    saMuhasebeyeAktar_();
    return d.no + (saSatirBul_(sh, d.no) ? ' kaydedildi; muhasebeye aktarılamadı (SAT, SAS, MIGO ve süt / et bilgisini kontrol edin).' : ' kaydedildi ve muhasebeye aktarıldı.');
  } finally { kilit.releaseLock(); }
}
