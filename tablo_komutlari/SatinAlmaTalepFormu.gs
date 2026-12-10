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
    eden: liste('A2:A30'), tur: liste('C2:C30'),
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
    '<label>Malzeme / iş</label><input id="malzeme">' +
    '<div class="iki"><div><label>Ölçü birimi</label><select id="olcu"></select></div>' +
    '<div><label>Öncelik</label><select id="oncelik"></select></div>' +
    '<div><label>İstenen teslim tarihi (varsa)</label><input type="date" id="istenen"></div></div>' +
    '<label>Hangi çiftlik için ne kadar istendi? (yalnızca ilgili çiftlikleri doldurun)</label>' +
    '<table><thead><tr><th>Çiftlik</th><th>Miktar</th><th>SAT no (varsa)</th><th>Süt / et</th><th>Üretim yeri</th><th>Depo yeri</th></tr></thead><tbody id="ciftlik"></tbody></table>' +
    '<label>Açıklama</label><textarea id="aciklama" rows="2"></textarea>' +
    '<div class="not">Doldurulan her çiftlik için ayrı talep açılır; talep no ve üretim / depo / masraf yeri kendiliğinden gelir.</div>' +
    '<button id="kaydet" onclick="kaydet()">Talepleri aç</button><div id="sonuc"></div>';
  var betik = '<script>var D=' + JSON.stringify(veri).replace(/</g, '\\u003c') + ';' +
    'function doldur(id,a,bos){var s=document.getElementById(id);if(bos){s.add(new Option("Seçin",""));}a.forEach(function(x){s.add(new Option(x,x));});}' +
    'doldur("eden",D.eden,true);doldur("tur",D.tur,true);doldur("olcu",D.olcu,true);doldur("oncelik",D.oncelik,false);' +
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
    'var d={tarih:v("tarih"),eden:v("eden"),tur:v("tur"),malzeme:v("malzeme"),olcu:v("olcu"),oncelik:v("oncelik"),istenen:v("istenen"),aciklama:v("aciklama"),ciftlik:c};' +
    'var hata=!d.eden?"Talep edeni seçin.":!d.tur?"Talep türünü seçin.":!d.malzeme?"Malzeme / işi yazın.":!c.length?"En az bir çiftlik için miktar girin.":"";' +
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
    sh.getRange(satir, 2, ust.length, 10).setValues(ust);
    sh.getRange(satir, 14, ust.length, 1).setValues(d.ciftlik.map(function (c) { return [c.sat]; }));
    sh.getRange(satir, 26, ust.length, 1).setValues(d.ciftlik.map(function (c) { return [c.sutEt]; }));
    saNumaraVer_();
    var no = sh.getRange(satir, 1, ust.length, 1).getValues().map(function (r) { return r[0]; });
    return ust.length + ' talep açıldı: ' + no.join(', ');
  } finally { kilit.releaseLock(); }
}

/**
 * "Talep güncelle" formu: açık talebin satın alma bilgileri (sorumlu, onay, SAT, teklif, tedarikçi,
 * SAS, ödeme vadesi, teslim, süt / et, not) form üzerinden girilir; "Muhasebeye aktar" işaretlenirse
 * talep aktarım kurallarına göre arşive taşınır.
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
        oncelik: String(r[9]), istenen: gun(r[10]), sorumlu: String(r[11]), onay: String(r[12]), sat: String(r[13]),
        teklif: gun(r[14]), ted: String(r[15]), sas: String(r[16]), vade: gun(r[17]), teslim: gun(r[18]),
        not: String(r[21]), sutEt: String(r[25]), ikili: !!ikili[r[3]], durum: String(r[22]), onaylayan: String(r[27]) };
    });
  var veri = { talep: talep, sorumlu: liste('F2:F30'), onay: liste('G2:G30'), oncelik: liste('E2:E30'), onaylayan: liste('P2:P30') };
  var html = HtmlService.createHtmlOutput(saGuncelleHtml_(veri)).setWidth(760).setHeight(640);
  SpreadsheetApp.getUi().showModalDialog(html, 'Talep güncelle');
}

function saGuncelleHtml_(veri) {
  var stil = '<style>body{font-family:Arial,sans-serif;font-size:13px;margin:0 6px}label{display:block;margin-top:8px;font-weight:bold}' +
    'input,select,textarea{width:100%;box-sizing:border-box;padding:5px;font-size:13px}.iki{display:flex;gap:8px}.iki>div{flex:1}' +
    '.bilgi{background:#eef5f0;padding:6px;margin-top:6px}.not{color:#555;font-size:12px}.kutu{margin-top:10px;background:#fff4d6;padding:6px}' +
    '.kutu input{width:auto}button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}#sonuc{margin-top:10px;font-weight:bold}</style>';
  var govde =
    '<label>Talep</label><select id="talep" onchange="sec()"></select><div id="bilgi" class="bilgi"></div>' +
    '<div class="iki"><div><label>Satın alma sorumlusu</label><select id="sorumlu"></select></div>' +
    '<div><label>Onay</label><select id="onay"></select></div><div><label>Onaylayan</label><select id="onaylayan"></select></div>' +
    '<div><label>Öncelik</label><select id="oncelik"></select></div></div>' +
    '<div class="iki"><div><label>SAT no</label><input id="sat"></div><div><label>Teklifler toplandı (tarih)</label><input type="date" id="teklif"></div>' +
    '<div><label>İstenen teslim tarihi</label><input type="date" id="istenen"></div></div>' +
    '<div class="iki"><div><label>Tedarikçi / servis</label><input id="ted"></div><div><label>SAS no</label><input id="sas"></div></div>' +
    '<div class="iki"><div><label>Ödeme vadesi (anlaşılan tarih)</label><input type="date" id="vade"></div>' +
    '<div><label>Teslim tarihi</label><input type="date" id="teslim"></div>' +
    '<div id="sutKutu"><label>Süt / et</label><select id="sutEt"><option value="">Seçin</option><option>Süt (anaç)</option><option>Et (buzağı-dana-düve)</option></select></div></div>' +
    '<label>Son durum / not</label><textarea id="not" rows="2"></textarea>' +
    '<div class="kutu"><label><input type="checkbox" id="aktar"> Muhasebeye aktar (SAS no ve teslim tarihi girilmiş olmalı)</label></div>' +
    '<button id="kaydet" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>';
  var betik = '<script>var D=' + JSON.stringify(veri).replace(/</g, '\\u003c') + ';' +
    'function doldur(id,a){var s=document.getElementById(id);s.add(new Option("Seçin",""));a.forEach(function(x){s.add(new Option(x,x));});}' +
    'doldur("sorumlu",D.sorumlu);doldur("onay",D.onay);doldur("onaylayan",D.onaylayan);doldur("oncelik",D.oncelik);' +
    'var ts=document.getElementById("talep");ts.add(new Option("Talep seçin",""));' +
    'D.talep.forEach(function(t,i){ts.add(new Option(t.no+" · "+t.birim+" · "+t.malzeme,i));});' +
    'var A=["sorumlu","onay","onaylayan","oncelik","sat","teklif","istenen","ted","sas","vade","teslim","not","sutEt"];' +
    'function sec(){var t=D.talep[ts.value];document.getElementById("sonuc").textContent="";document.getElementById("aktar").checked=false;' +
    'if(!t){document.getElementById("bilgi").textContent="";return;}' +
    'document.getElementById("bilgi").textContent=t.birim+" · "+t.malzeme+" · "+t.miktar+" "+t.olcu+" · Durum: "+t.durum;' +
    'A.forEach(function(k){document.getElementById(k).value=t[k]||"";});' +
    'document.getElementById("sutKutu").style.display=t.ikili?"":"none";}' +
    'function kaydet(){var s=document.getElementById("sonuc"),t=D.talep[ts.value];' +
    'if(!t){s.style.color="#b00";s.textContent="Talep seçin.";return;}' +
    'var d={no:t.no,aktar:document.getElementById("aktar").checked};A.forEach(function(k){d[k]=document.getElementById(k).value.trim();});' +
    'if(d.onay&&!d.onaylayan){s.style.color="#b00";s.textContent="Onay seçildiyse onaylayanı da seçin.";return;}' +
    'if(d.aktar&&(!d.sas||!d.teslim||(t.ikili&&!d.sutEt))){s.style.color="#b00";s.textContent="Muhasebeye aktarmak için SAS no, teslim tarihi"+(t.ikili?" ve süt / et":"")+" girilmeli.";return;}' +
    'document.getElementById("kaydet").disabled=true;s.style.color="#333";s.textContent="Kaydediliyor…";' +
    'google.script.run.withSuccessHandler(function(r){s.style.color="#3d7a55";s.textContent=r;setTimeout(function(){google.script.host.close();},2500);})' +
    '.withFailureHandler(function(e){document.getElementById("kaydet").disabled=false;s.style.color="#b00";s.textContent="Kaydedilemedi: "+e.message;}).saTalepGuncelle(d);}' +
    '</script>';
  return stil + govde + betik;
}

/** Formdan gelen bilgileri talebin satırına yazar; işaretliyse muhasebeye aktarır. */
function saTalepGuncelle(d) {
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(20000);
  try {
    var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('TALEPLER');
    var son = Math.max(sh.getMaxRows() - 1, 1), a = sh.getRange(2, 1, son, 1).getValues(), satir = 0;
    a.forEach(function (r, i) { if (String(r[0]).trim() === d.no) satir = i + 2; });
    if (!satir) throw new Error(d.no + ' bulunamadı; sayfayı yenileyip tekrar deneyin.');
    var tarih = function (s) { if (!s) return ''; var p = s.split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); };
    // AB–AC: onaylayan ve onay tarihi; onay ya da onaylayan değiştiyse tarih bugün olur.
    var eski = sh.getRange(satir, 13).getValue(), eskiK = sh.getRange(satir, 28).getValue();
    var ot = sh.getRange(satir, 29).getValue();
    if (!d.onay) ot = ''; else if (d.onay !== String(eski) || d.onaylayan !== String(eskiK) || !(ot instanceof Date)) ot = new Date();
    sh.getRange(satir, 10, 1, 2).setValues([[d.oncelik || 'Normal', tarih(d.istenen)]]);           // J–K
    sh.getRange(satir, 12, 1, 8).setValues([[d.sorumlu, d.onay, d.sat, tarih(d.teklif), d.ted, d.sas, tarih(d.vade), tarih(d.teslim)]]); // L–S
    sh.getRange(satir, 22).setValue(d.not);                                                         // V
    sh.getRange(satir, 26).setValue(d.sutEt);                                                       // Z
    sh.getRange(satir, 28, 1, 2).setValues([[d.onay ? d.onaylayan : '', ot]]);
    if (d.aktar) sh.getRange(satir, 20).setValue('Muhasebeye aktar');                               // T
    saNumaraVer_();
    if (d.aktar) { SpreadsheetApp.flush(); saMuhasebeyeAktar_(); return d.no + ' kaydedildi ve muhasebeye aktarıldı.'; }
    return d.no + ' kaydedildi.';
  } finally { kilit.releaseLock(); }
}
