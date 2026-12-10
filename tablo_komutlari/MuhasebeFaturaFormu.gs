/**
 * Muhasebe Fatura Takip dosyası – "Fatura gir (birden çok SAT / SAS)" formu.
 * Fatura no ve tarih bir kez yazılır; faturanın kapsadığı talepler işaretlenir, her birine
 * düşen tutar ve "son fatura / devamı var" seçilir. Bekleme listesindeki talepler önce
 * kendiliğinden faturalandırılır; onaylanan satırlar aylık arşive taşınır.
 * Yalnızca bu dosyada çalışır; dışarıya veri göndermez.
 */
function mhFaturaFormu() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var oku = function (ad, n) {
    var sh = ss.getSheetByName(ad), son = Math.max(sh.getMaxRows() - 1, 1);
    return sh.getRange(2, 1, son, n).getValues().filter(function (r) { return mhTalepNo_(String(r[0]).trim()); });
  };
  var goster = function (d) { return d instanceof Date ? Utilities.formatDate(d, Session.getScriptTimeZone(), 'dd.MM.yyyy') : String(d || ''); };
  var satirlar = [];
  // FATURA GİRİŞİ: A talep, B malzeme, C birim, D SAT, E tedarikçi, F SAS, H fatura no
  oku('FATURA GİRİŞİ', 8).forEach(function (r) {
    if (String(r[7]).trim() === '') satirlar.push({ no: r[0], malzeme: r[1], birim: r[2], sat: r[3], ted: r[4], sas: r[5], yer: 'Fatura girişinde' });
  });
  // AKTARILAN TALEPLER: A talep, C birim, E malzeme, H SAT, I tedarikçi, J SAS
  oku('AKTARILAN TALEPLER', 12).forEach(function (r) {
    satirlar.push({ no: r[0], malzeme: r[4], birim: r[2], sat: r[7], ted: r[8], sas: r[9], yer: 'Bekleme listesinde' });
  });
  satirlar.forEach(function (s) { Object.keys(s).forEach(function (k) { s[k] = goster(s[k]); }); });
  var veri = { satir: satirlar, bugun: Utilities.formatDate(new Date(), Session.getScriptTimeZone(), 'yyyy-MM-dd') };
  var html = HtmlService.createHtmlOutput(mhFaturaHtml_(veri)).setWidth(900).setHeight(640);
  SpreadsheetApp.getUi().showModalDialog(html, 'Fatura gir (birden çok SAT / SAS)');
}

function mhFaturaHtml_(veri) {
  var stil = '<style>body{font-family:Arial,sans-serif;font-size:13px;margin:0 6px}label{display:block;margin-top:8px;font-weight:bold}' +
    'input,select{box-sizing:border-box;padding:4px;font-size:13px}.iki{display:flex;gap:8px}.iki>div{flex:1}.iki input{width:100%}' +
    'table{border-collapse:collapse;width:100%;margin-top:6px}th,td{border:1px solid #ccc;padding:3px 5px;vertical-align:middle}' +
    'th{background:#6b4d8c;color:#fff}td input[type=number]{width:110px}.not{color:#555;font-size:12px}' +
    'button{margin-top:12px;padding:9px 18px;background:#6b4d8c;color:#fff;border:0;font-size:14px;cursor:pointer}#sonuc{margin-top:10px;font-weight:bold}</style>';
  var govde =
    '<div class="iki"><div><label>Fatura no</label><input id="fno"></div><div><label>Fatura tarihi</label><input type="date" id="ftarih"></div>' +
    '<div><label>Not (isteğe bağlı)</label><input id="fnot"></div></div>' +
    '<label>Faturanın kapsadığı talepleri işaretleyin ve her birine düşen tutarı yazın</label>' +
    '<table><thead><tr><th></th><th>Talep</th><th>Çiftlik</th><th>Malzeme / iş</th><th>SAT</th><th>SAS</th><th>Tedarikçi</th><th>Tutar (TL)</th><th>Fatura durumu</th></tr></thead><tbody id="liste"></tbody></table>' +
    '<div id="toplam" class="not"></div>' +
    '<div class="not">"Bekleme listesinde" olan talepler kayıtla birlikte kendiliğinden faturalandırılır. "Son fatura" seçilen talep kapanır; "Devamı var" seçilen talep sonraki fatura için geri gelir.</div>' +
    '<button id="kaydet" onclick="kaydet()">Faturayı onayla</button><div id="sonuc"></div>';
  var betik = '<script>var D=' + JSON.stringify(veri).replace(/</g, '\\u003c') + ';' +
    'document.getElementById("ftarih").value=D.bugun;var tb=document.getElementById("liste");' +
    'if(!D.satir.length){tb.insertRow().insertCell().textContent="Fatura bekleyen talep yok.";}' +
    'D.satir.forEach(function(s,i){var tr=tb.insertRow();' +
    'tr.insertCell().innerHTML=\'<input type="checkbox" id="c\'+i+\'" onchange="topla()">\';' +
    '[s.no+" ("+s.yer+")",s.birim,s.malzeme,s.sat,s.sas,s.ted].forEach(function(x){tr.insertCell().textContent=x;});' +
    'tr.insertCell().innerHTML=\'<input type="number" min="0" step="0.01" id="t\'+i+\'" oninput="topla()">\';' +
    'tr.insertCell().innerHTML=\'<select id="d\'+i+\'"><option value="Onaylandı">Son fatura</option><option value="Onaylandı – devamı var">Devamı var</option></select>\';});' +
    'function sayi(id){return parseFloat(String(document.getElementById(id).value).replace(",","."))||0;}' +
    'function topla(){var t=0,n=0;D.satir.forEach(function(s,i){if(document.getElementById("c"+i).checked){t+=sayi("t"+i);n++;}});' +
    'document.getElementById("toplam").textContent=n?(n+" talep · toplam "+t.toLocaleString("tr-TR",{minimumFractionDigits:2,maximumFractionDigits:2})+" TL"):"";}' +
    'function kaydet(){var s=document.getElementById("sonuc"),sec=[];' +
    'D.satir.forEach(function(x,i){if(document.getElementById("c"+i).checked)sec.push({no:x.no.split(" ")[0],tutar:sayi("t"+i),onay:document.getElementById("d"+i).value});});' +
    'var d={fno:document.getElementById("fno").value.replace(/\\s+/g,""),ftarih:document.getElementById("ftarih").value,fnot:document.getElementById("fnot").value.trim(),secili:sec};' +
    'var bos=sec.filter(function(x){return !(x.tutar>0);}).length;' +
    'var hata=!d.fno?"Fatura no yazın.":!d.ftarih?"Fatura tarihini girin.":!sec.length?"En az bir talep işaretleyin.":bos?"İşaretlenen her talep için tutar girin.":"";' +
    'if(hata){s.style.color="#b00";s.textContent=hata;return;}' +
    'document.getElementById("kaydet").disabled=true;s.style.color="#333";s.textContent="Kaydediliyor…";' +
    'google.script.run.withSuccessHandler(function(r){s.style.color="#3d7a55";s.textContent=r;setTimeout(function(){google.script.host.close();},2500);})' +
    '.withFailureHandler(function(e){document.getElementById("kaydet").disabled=false;s.style.color="#b00";s.textContent="Kaydedilemedi: "+e.message;}).mhFaturaKaydet(d);}' +
    '</script>';
  return stil + govde + betik;
}

/** Formdan gelen faturayı işaretlenen her talebin satırına yazar ve onaylananları arşive taşır. */
function mhFaturaKaydet(d) {
  var kilit = LockService.getDocumentLock();
  kilit.waitLock(20000);
  try {
    var ss = SpreadsheetApp.getActiveSpreadsheet();
    var ak = ss.getSheetByName('AKTARILAN TALEPLER'), fg = ss.getSheetByName('FATURA GİRİŞİ');
    var nos = d.secili.map(function (x) { return x.no; });
    // Bekleme listesindekileri önce faturalandır.
    var n = Math.max(ak.getMaxRows() - 1, 1), a = ak.getRange(2, 1, n, 1).getValues(), degisti = false;
    a.forEach(function (r, i) { if (nos.indexOf(String(r[0]).trim()) >= 0) { ak.getRange(i + 2, 13).setValue('Faturalandır'); degisti = true; } });
    if (degisti) faturayaGonder_();
    var p = d.ftarih.split('-'), tarih = new Date(+p[0], +p[1] - 1, +p[2]);
    var m = Math.max(fg.getMaxRows() - 1, 1), v = fg.getRange(2, 1, m, 8).getValues(), yazilan = [];
    d.secili.forEach(function (x) {
      for (var i = 0; i < v.length; i++) {
        if (String(v[i][0]).trim() === x.no && String(v[i][7]).trim() === '') {
          fg.getRange(i + 2, 8, 1, 5).setValues([[d.fno, tarih, x.tutar, x.onay, d.fnot]]);
          v[i][7] = d.fno; yazilan.push(x.no); break;
        }
      }
    });
    onaylananlariTasi_();
    return d.fno + ' numaralı fatura ' + yazilan.length + ' talebe işlendi: ' + yazilan.join(', ');
  } finally { kilit.releaseLock(); }
}
