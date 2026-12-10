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
    if (r[0]) kod[r[0]] = { depo: String(r[2]), ikili: String(r[4]) !== '' };
  });
  var veri = {
    eden: liste('A2:A30'), birim: liste('B2:B30'), tur: liste('C2:C30'),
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
    '<table><thead><tr><th>Çiftlik</th><th>Miktar</th><th>SAT no (varsa)</th><th>Süt / et</th><th>Depo yeri</th></tr></thead><tbody id="ciftlik"></tbody></table>' +
    '<label>Açıklama</label><textarea id="aciklama" rows="2"></textarea>' +
    '<div class="not">Doldurulan her çiftlik için ayrı talep açılır; talep no ve üretim / depo / masraf yeri kendiliğinden gelir.</div>' +
    '<button id="kaydet" onclick="kaydet()">Talepleri aç</button><div id="sonuc"></div>';
  var betik = '<script>var D=' + JSON.stringify(veri).replace(/</g, '\\u003c') + ';' +
    'function doldur(id,a,bos){var s=document.getElementById(id);if(bos){s.add(new Option("Seçin",""));}a.forEach(function(x){s.add(new Option(x,x));});}' +
    'doldur("eden",D.eden,true);doldur("tur",D.tur,true);doldur("olcu",D.olcu,true);doldur("oncelik",D.oncelik,false);' +
    'document.getElementById("tarih").value=D.bugun;' +
    'var tb=document.getElementById("ciftlik");' +
    'D.birim.forEach(function(b,i){var k=D.kod[b]||{depo:"",ikili:false};var tr=tb.insertRow();' +
    'tr.insertCell().textContent=b;' +
    'tr.insertCell().innerHTML=\'<input type="number" min="0" step="any" id="m\'+i+\'">\';' +
    'tr.insertCell().innerHTML=\'<input id="s\'+i+\'">\';' +
    'tr.insertCell().innerHTML=k.ikili?\'<select id="e\'+i+\'"><option value="">Seçin</option><option>Süt (anaç)</option><option>Et (buzağı-dana-düve)</option></select>\':"–";' +
    'tr.insertCell().textContent=k.depo||"–";});' +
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
