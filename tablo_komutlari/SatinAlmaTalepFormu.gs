/**
 * Satın Alma Talep Takip dosyası – "Talep aç" formu.
 * Malzeme / iş bir kez yazılır; çiftlik tablosunda miktar girilen her çiftlik için
 * TALEPLER sayfasına ayrı satır açılır (kodlar birime göre kendiliğinden gelir).
 * Listeler sayfasından okur, yalnızca bu dosyaya yazar; dışarıya veri göndermez.
 */
function saTalepFormu() {
  var L = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('Listeler');
  var liste = function (a1) { return L.getRange(a1).getValues().map(function (r) { return String(r[0]); }).filter(String); };
  var kod = {};
  L.getRange('I2:N30').getValues().forEach(function (r) {
    if (r[0]) kod[r[0]] = { uretim: String(r[1]), depo: String(r[2]), ikili: String(r[4]) !== '' };
  });
  var veri = {
    eden: liste('A2:A30'), tur: liste('C2:C30'), acan: liste('P2:P30'),
    akis: liste('G2:G30').filter(function (x) { return x !== 'İptal'; }),
    // Formda yalnızca depo yeri kodu olan çiftlikler listelenir.
    birim: liste('B2:B30').filter(function (b) { return kod[b] && kod[b].depo !== ''; }),
    olcu: liste('D2:D30'), oncelik: liste('E2:E30'), kod: kod,
    bugun: Utilities.formatDate(new Date(), Session.getScriptTimeZone(), 'yyyy-MM-dd')
  };
  var html = HtmlService.createHtmlOutput(saFormHtml_(veri)).setWidth(760).setHeight(640);
  SpreadsheetApp.getUi().showModalDialog(html, 'Talep aç');
}

function saFormHtml_(veri) {
  var stil = '<style>body{font-family:Arial,sans-serif;font-size:13px;margin:0 6px}label{display:block;margin-top:8px;font-weight:bold}' +
    'input,select,textarea{width:100%;box-sizing:border-box;padding:5px;font-size:13px}.iki{display:flex;gap:8px}.iki>div{flex:1}' +
    'table{border-collapse:collapse;width:100%;margin-top:6px}th,td{border:1px solid #ccc;padding:3px 5px}' +
    'th{background:#3d7a55;color:#fff}td input,td select{padding:3px}.not{color:#555;font-size:12px}' +
    'button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}#sonuc{margin-top:10px;font-weight:bold}</style>';
  var govde =
    '<div class="iki"><div><label>Tarih</label><input type="date" id="tarih"></div>' +
    '<div><label>Talep eden</label><select id="eden"></select></div>' +
    '<div><label>Talep türü</label><select id="tur"></select></div></div>' +
    '<div class="iki"><div><label>Akış türü</label><select id="akis"></select></div>' +
    '<div><label>SAT açan (yetkili)</label><select id="acan"></select></div></div>' +
    '<label>Malzeme / iş</label><input id="malzeme">' +
    '<div class="iki"><div><label>Ölçü birimi</label><select id="olcu"></select></div>' +
    '<div><label>Öncelik</label><select id="oncelik"></select></div>' +
    '<div><label>İstenen teslim tarihi (varsa)</label><input type="date" id="istenen"></div></div>' +
    '<label>Hangi çiftlik için ne kadar istendi? (yalnızca ilgili çiftlikleri doldurun)</label>' +
    '<table><thead><tr><th>Çiftlik</th><th>Miktar</th><th>SAT no (2000……, varsa)</th><th>Süt / et</th><th>Üretim yeri</th><th>Depo yeri</th></tr></thead><tbody id="ciftlik"></tbody></table>' +
    '<label>Açıklama</label><textarea id="aciklama" rows="2"></textarea>' +
    '<div class="not">Doldurulan her çiftlik için ayrı talep açılır; talep no ve üretim / depo / masraf yeri kendiliğinden gelir. Sonradan SAT akışında SAT no fatura geldikten sonra Talep güncelle formuyla girilir.</div>' +
    '<button id="kaydet" onclick="kaydet()">Talepleri aç</button><div id="sonuc"></div>';
  var betik = '<script>var D=' + JSON.stringify(veri).replace(/</g, '\\u003c') + ';' +
    'function doldur(id,a,bos){var s=document.getElementById(id);if(bos){s.add(new Option("Seçin",""));}a.forEach(function(x){s.add(new Option(x,x));});}' +
    'doldur("akis",D.akis,false);doldur("acan",D.acan,true);doldur("eden",D.eden,true);doldur("tur",D.tur,true);doldur("olcu",D.olcu,true);doldur("oncelik",D.oncelik,false);' +
    'document.getElementById("tarih").value=D.bugun;' +
    'var tb=document.getElementById("ciftlik");' +
    'D.birim.forEach(function(b,i){var k=D.kod[b]||{uretim:"",depo:"",ikili:false};var tr=tb.insertRow();' +
    'tr.insertCell().textContent=b;' +
    'tr.insertCell().innerHTML=\'<input type="number" min="0" step="any" id="m\'+i+\'">\';' +
    'tr.insertCell().innerHTML=\'<input id="s\'+i+\'">\';' +
    'tr.insertCell().innerHTML=k.ikili?\'<select id="e\'+i+\'"><option value="">Seçin</option><option>Süt (anaç)</option><option>Et (buzağı-dana-düve)</option></select>\':"–";' +
    'tr.insertCell().textContent=k.uretim||"–";tr.insertCell().textContent=k.depo||"–";});' +
    'function v(id){var e=document.getElementById(id);return e?e.value.trim():"";}' +
    'function kaydet(){var c=[];D.birim.forEach(function(b,i){var m=parseFloat(v("m"+i).replace(",","."));' +
    'if(m>0)c.push({birim:b,miktar:m,sat:v("s"+i),sutEt:v("e"+i)});});' +
    'var d={tarih:v("tarih"),akis:v("akis"),acan:v("acan"),eden:v("eden"),tur:v("tur"),malzeme:v("malzeme"),olcu:v("olcu"),oncelik:v("oncelik"),istenen:v("istenen"),aciklama:v("aciklama"),ciftlik:c};' +
    'var yanlis=c.filter(function(x){return x.sat&&!/^2000\\d{6}$/.test(x.sat);});' +
    'var hata=!d.acan?"SAT açan yetkiliyi seçin.":!d.eden?"Talep edeni seçin.":yanlis.length?"SAT no 2000 ile başlayan 10 haneli olmalı ("+yanlis[0].birim+").":!d.tur?"Talep türünü seçin.":!d.malzeme?"Malzeme / işi yazın.":!c.length?"En az bir çiftlik için miktar girin.":"";' +
    'var s=document.getElementById("sonuc");if(hata){s.style.color="#b00";s.textContent=hata;return;}' +
    'document.getElementById("kaydet").disabled=true;s.style.color="#333";s.textContent="Kaydediliyor…";' +
    'google.script.run.withSuccessHandler(function(r){s.style.color="#3d7a55";s.textContent=r;setTimeout(function(){google.script.host.close();},2500);})' +
    '.withFailureHandler(function(e){document.getElementById("kaydet").disabled=false;s.style.color="#b00";s.textContent="Kaydedilemedi: "+e.message;}).saTalepKaydet(d);}' +
    '</script>';
  return stil + govde + betik;
}

/** Formdan gelen talebi, doldurulan her çiftlik için ayrı satır olarak TALEPLER sayfasına yazar. */
function saTalepKaydet(d) {
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(20000);
  try {
    var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('TALEPLER');
    var son = sh.getMaxRows() - 1;
    var af = sh.getRange(2, 1, son, 6).getValues();
    var bos = 0;
    af.forEach(function (r, i) { if (String(r[0]).trim() !== '' || String(r[5]).trim() !== '') bos = i + 1; });
    var satir = bos + 2;
    var tarih = function (s) { if (!s) return ''; var p = s.split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); };
    var ust = d.ciftlik.map(function (c) {
      return [tarih(d.tarih), d.eden, c.birim, d.tur, d.malzeme, c.miktar, d.olcu, d.aciklama, d.oncelik || 'Normal', tarih(d.istenen)];
    });
    if (satir + ust.length - 1 > sh.getMaxRows()) sh.insertRowsAfter(sh.getMaxRows(), ust.length + 100);
    if (!d.acan) throw new Error('SAT açan yetkili seçilmedi.');
    d.ciftlik.forEach(function (c) { if (c.sat && !saNoGecerli_(c.sat, '2000')) throw new Error('SAT no 2000 ile başlayan 10 haneli olmalı.'); });
    sh.getRange(satir, 2, ust.length, 10).setValues(ust);
    sh.getRange(satir, 13, ust.length, 1).setValues(ust.map(function () { return [d.akis]; }));         // M: akış türü
    sh.getRange(satir, 28, ust.length, 1).setValues(ust.map(function () { return [d.acan]; }));         // AB: SAT açan
    sh.getRange(satir, 14, ust.length, 1).setValues(d.ciftlik.map(function (c) { return [c.sat]; }));
    sh.getRange(satir, 26, ust.length, 1).setValues(d.ciftlik.map(function (c) { return [c.sutEt]; }));
    saNumaraVer_();
    var no = sh.getRange(satir, 1, ust.length, 1).getValues().map(function (r) { return r[0]; });
    return ust.length + ' talep açıldı: ' + no.join(', ');
  } finally { kilit.releaseLock(); }
}

/**
 * "Talep güncelle" formu: açık talebin bilgileri (sorumlu, akış türü, SAT, teklif, tedarikçi, SAS, ödeme vadesi,
 * fatura no, teslim, MIGO, süt / et, not) form üzerinden girilir. MIGO no girilince talep muhasebeye aktarılır.
 */
function saGuncelleFormu() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName('TALEPLER'), L = ss.getSheetByName('Listeler');
  var liste = function (a1) { return L.getRange(a1).getValues().map(function (r) { return String(r[0]); }).filter(String); };
  var gun = function (d) { return d instanceof Date ? Utilities.formatDate(d, Session.getScriptTimeZone(), 'yyyy-MM-dd') : ''; };
  var ikili = {};
  L.getRange('I2:N30').getValues().forEach(function (r) { if (r[0]) ikili[r[0]] = String(r[4]) !== ''; });
  var son = Math.max(sh.getMaxRows() - 1, 1);
  var talep = sh.getRange(2, 1, son, SA_SUTUN).getValues()
    .filter(function (r) { return /^T-\d+$/.test(String(r[0]).trim()); })
    .map(function (r) {
      return { no: String(r[0]), birim: String(r[3]), malzeme: String(r[5]), miktar: String(r[6]), olcu: String(r[7]),
        oncelik: String(r[9]), istenen: gun(r[10]), sorumlu: String(r[11]), akis: String(r[12]), sat: String(r[13]),
        teklif: gun(r[14]), ted: String(r[15]), sas: String(r[16]), vade: gun(r[17]), teslim: gun(r[18]),
        migo: String(r[19]), fatura: String(r[20]), not: String(r[21]), sutEt: String(r[25]), ikili: !!ikili[r[3]], durum: String(r[22]) };
    });
  var veri = { talep: talep, sorumlu: liste('F2:F30'), akis: liste('G2:G30'), oncelik: liste('E2:E30') };
  var html = HtmlService.createHtmlOutput(saGuncelleHtml_(veri)).setWidth(760).setHeight(640);
  SpreadsheetApp.getUi().showModalDialog(html, 'Talep güncelle');
}

function saGuncelleHtml_(veri) {
  var stil = '<style>body{font-family:Arial,sans-serif;font-size:13px;margin:0 6px}label{display:block;margin-top:8px;font-weight:bold}' +
    'input,select,textarea{width:100%;box-sizing:border-box;padding:5px;font-size:13px}.iki{display:flex;gap:8px}.iki>div{flex:1}' +
    '.bilgi{background:#eef5f0;padding:6px;margin-top:6px}.not{color:#555;font-size:12px}' +
    'button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}#sonuc{margin-top:10px;font-weight:bold}</style>';
  var govde =
    '<label>Talep</label><select id="talep" onchange="sec()"></select><div id="bilgi" class="bilgi"></div>' +
    '<div class="iki"><div><label>Satın alma sorumlusu</label><select id="sorumlu"></select></div>' +
    '<div><label>Akış türü</label><select id="akis"></select></div>' +
    '<div><label>Öncelik</label><select id="oncelik"></select></div></div>' +
    '<div class="iki"><div><label>SAT no (2000……)</label><input id="sat"></div><div><label>Teklifler toplandı (tarih)</label><input type="date" id="teklif"></div>' +
    '<div><label>İstenen teslim tarihi</label><input type="date" id="istenen"></div></div>' +
    '<div class="iki"><div><label>Tedarikçi / servis</label><input id="ted"></div><div><label>SAS no (3000……)</label><input id="sas"></div>' +
    '<div><label>Ödeme vadesi (anlaşılan tarih)</label><input type="date" id="vade"></div></div>' +
    '<div class="iki"><div><label>Fatura no</label><input id="fatura"></div><div><label>Teslim tarihi</label><input type="date" id="teslim"></div>' +
    '<div><label>MIGO no (5000……)</label><input id="migo"></div>' +
    '<div id="sutKutu"><label>Süt / et</label><select id="sutEt"><option value="">Seçin</option><option>Süt (anaç)</option><option>Et (buzağı-dana-düve)</option></select></div></div>' +
    '<label>Son durum / not</label><textarea id="not" rows="2"></textarea>' +
    '<div class="not">MIGO no girildiğinde talep muhasebeye aktarılır (SAT ve SAS girilmiş olmalı; teslim tarihi boşsa bugün yazılır). Talep iptal edilecekse akış türünde "İptal" seçin.</div>' +
    '<button id="kaydet" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>';
  var betik = '<script>var D=' + JSON.stringify(veri).replace(/</g, '\\u003c') + ';' +
    'function doldur(id,a){var s=document.getElementById(id);s.add(new Option("Seçin",""));a.forEach(function(x){s.add(new Option(x,x));});}' +
    'doldur("sorumlu",D.sorumlu);doldur("akis",D.akis);doldur("oncelik",D.oncelik);' +
    'var ts=document.getElementById("talep");ts.add(new Option("Talep seçin",""));' +
    'D.talep.forEach(function(t,i){ts.add(new Option(t.no+" · "+t.birim+" · "+t.malzeme,i));});' +
    'var A=["sorumlu","akis","oncelik","sat","teklif","istenen","ted","sas","vade","fatura","teslim","migo","not","sutEt"];' +
    'function sec(){var t=D.talep[ts.value];document.getElementById("sonuc").textContent="";' +
    'if(!t){document.getElementById("bilgi").textContent="";return;}' +
    'document.getElementById("bilgi").textContent=t.birim+" · "+t.malzeme+" · "+t.miktar+" "+t.olcu+" · Durum: "+t.durum;' +
    'A.forEach(function(k){document.getElementById(k).value=t[k]||"";});' +
    'document.getElementById("sutKutu").style.display=t.ikili?"":"none";}' +
    'function no(x,o){return !x||new RegExp("^"+o+"\\\\d{6}$").test(x);}' +
    'function kaydet(){var s=document.getElementById("sonuc"),t=D.talep[ts.value];' +
    'if(!t){s.style.color="#b00";s.textContent="Talep seçin.";return;}' +
    'var d={no:t.no};A.forEach(function(k){d[k]=document.getElementById(k).value.trim();});' +
    'var h=!no(d.sat,"2000")?"SAT no 2000 ile başlayan 10 haneli olmalı.":!no(d.sas,"3000")?"SAS no 3000 ile başlayan 10 haneli olmalı.":' +
    '!no(d.migo,"5000")?"MIGO no 5000 ile başlayan 10 haneli olmalı.":(d.migo&&(!d.sat||!d.sas))?"MIGO girmek için önce SAT ve SAS no girilmeli.":' +
    '(d.migo&&t.ikili&&!d.sutEt)?"MIGO girmek için süt / et seçilmeli.":"";' +
    'if(h){s.style.color="#b00";s.textContent=h;return;}' +
    'document.getElementById("kaydet").disabled=true;s.style.color="#333";s.textContent="Kaydediliyor…";' +
    'google.script.run.withSuccessHandler(function(r){s.style.color="#3d7a55";s.textContent=r;setTimeout(function(){google.script.host.close();},2500);})' +
    '.withFailureHandler(function(e){document.getElementById("kaydet").disabled=false;s.style.color="#b00";s.textContent="Kaydedilemedi: "+e.message;}).saTalepGuncelle(d);}' +
    '</script>';
  return stil + govde + betik;
}

/** Formdan gelen bilgileri talebin satırına yazar; MIGO girildiyse talebi muhasebeye aktarır. */
function saTalepGuncelle(d) {
  [['sat', '2000', 'SAT'], ['sas', '3000', 'SAS'], ['migo', '5000', 'MIGO']].forEach(function (k) {
    if (d[k[0]] && !saNoGecerli_(d[k[0]], k[1])) throw new Error(k[2] + ' no ' + k[1] + ' ile başlayan 10 haneli olmalı.');
  });
  if (d.migo && (!d.sat || !d.sas)) throw new Error('MIGO girmek için önce SAT ve SAS no girilmeli.');
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(20000);
  try {
    var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('TALEPLER');
    var son = Math.max(sh.getMaxRows() - 1, 1), a = sh.getRange(2, 1, son, 1).getValues(), satir = 0;
    a.forEach(function (r, i) { if (String(r[0]).trim() === d.no) satir = i + 2; });
    if (!satir) throw new Error(d.no + ' bulunamadı; sayfayı yenileyip tekrar deneyin.');
    var tarih = function (s) { if (!s) return ''; var p = s.split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); };
    sh.getRange(satir, 10, 1, 2).setValues([[d.oncelik || 'Normal', tarih(d.istenen)]]);            // J–K
    sh.getRange(satir, 12, 1, 10).setValues([[d.sorumlu, d.akis, d.sat, tarih(d.teklif), d.ted, d.sas, tarih(d.vade),
      tarih(d.teslim), d.migo, d.fatura]]);                                                            // L–U
    sh.getRange(satir, 22).setValue(d.not);                                                          // V
    sh.getRange(satir, 26).setValue(d.sutEt);                                                        // Z
    saNumaraVer_();
    if (!d.migo) return d.no + ' kaydedildi.';
    SpreadsheetApp.flush();
    saMuhasebeyeAktar_();
    return d.no + (String(sh.getRange(satir, 1).getValue()).trim() === d.no ? ' kaydedildi; muhasebeye aktarılamadı (bilgileri kontrol edin).' : ' kaydedildi ve muhasebeye aktarıldı.');
  } finally { kilit.releaseLock(); }
}
