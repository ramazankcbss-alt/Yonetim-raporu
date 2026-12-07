/**
 * Fatura İşlemleri menüsü (2027 Çiftlikler İş Birimi Gelen Fatura Raporları).
 * Form ile girilen fatura kalemini ilgili çiftlik sayfalarına satır olarak yazar; birden çok çiftliğe bölünen faturayı
 * ORTAK FATURALAR sayfasına bir kez kaydeder. Yalnızca bu tabloya yazar; dışarıya veri göndermez.
 * @OnlyCurrentDoc
 */
var FM_CIFTLIK_ = [
  { sayfa: 'ASLIM-2027', ad: 'Aslım', uy: '1605' },
  { sayfa: 'ASLIM TARIM-2027', ad: 'Aslım Tarım', uy: '1611' },
  { sayfa: 'TAŞAĞIL-2027', ad: 'Taşağıl', uy: '1604' },
  { sayfa: 'FETHİYE (ŞEKERSÜT) 2027', ad: 'Fethiye (Şekersüt)', uy: '1613' },
  { sayfa: 'FETHİYE (ŞEKERSÜT) TARIM-2027', ad: 'Fethiye (Şekersüt) Tarım', uy: '1611' },
  { sayfa: 'ERENTEPE (PAN-GEV) 2027', ad: 'Erentepe (Pan-Gev)', uy: '1614' }
];

function onOpen() {
  SpreadsheetApp.getUi().createMenu('Fatura İşlemleri')
    .addItem('1) SAT aç', 'satFormuAc')
    .addItem('2) Gelen faturayı SAT\'lara dağıt', 'faturaDagitAc')
    .addSeparator()
    .addItem('Fatura gir (SAT kaydı olmadan)', 'faturaFormuAc')
    .addToUi();
}

function faturaFormuAc() {
  var satirlar = FM_CIFTLIK_.map(function (c, i) {
    return '<tr><td>' + c.ad + '</td>' +
      '<td><input id="sat' + i + '" placeholder="SAT no"></td>' +
      '<td><input id="mik' + i + '" type="number" step="any" min="0" placeholder="0"></td>' +
      '<td><input id="depo' + i + '" placeholder="Depo"></td></tr>';
  }).join('');
  var html =
    '<style>body{font-family:Arial;font-size:13px;margin:8px}label{display:block;margin-top:8px;font-weight:bold}' +
    'input,select{width:100%;padding:5px;box-sizing:border-box;font-size:13px}table{width:100%;border-collapse:collapse;margin-top:6px}' +
    'td,th{border:1px solid #ccc;padding:3px;font-size:12px}th{background:#3d7a55;color:#fff}' +
    '.iki{display:flex;gap:8px}.iki>div{flex:1}button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}' +
    '#sonuc{margin-top:10px;font-weight:bold}.not{color:#555;font-size:12px}</style>' +
    '<div class="iki"><div><label>Fatura tarihi</label><input id="tarih" type="date"></div>' +
    '<div><label>Fatura türü</label><select id="tur"><option>E-fatura</option><option>E-arşiv</option><option>Kağıt fatura</option>' +
    '<option>E-serbest meslek makbuzu</option><option>Gider pusulası</option><option>Müstahsil makbuzu</option></select></div></div>' +
    '<div class="iki"><div><label>Fatura no</label><input id="no" placeholder="ör. DRN2027000000001"></div>' +
    '<div><label>SAS</label><input id="sas"></div></div>' +
    '<label>Firma</label><input id="firma">' +
    '<label>İçerik (malın / hizmetin adı)</label><input id="icerik">' +
    '<div class="iki"><div><label>Bölme şekli</label><select id="sekil" onchange="degis()">' +
    '<option value="miktar">Miktara göre (kg, adet…)</option><option value="tutar">Tutara göre (nakliye, hizmet…)</option></select></div>' +
    '<div id="fiyatKutu"><label>Birim fiyatı (KDV hariç)</label><input id="fiyat" type="number" step="any" min="0"></div>' +
    '<div><label>KDV</label><select id="kdv"><option value="0.2">%20</option><option value="0.1">%10</option><option value="0.01">%1</option><option value="0">%0</option></select></div></div>' +
    '<label id="tabloBaslik">Hangi çiftliğe ne kadar? (yalnızca ilgili çiftlikleri doldurun)</label>' +
    '<table><tr><th>Çiftlik</th><th>SAT</th><th id="mikBaslik">Miktar</th><th>Depo yeri</th></tr>' + satirlar + '</table>' +
    '<label>Faturanın genel toplamı (KDV dahil)</label><input id="genel" type="number" step="any" min="0">' +
    '<div class="not">Fatura birden çok çiftliğe bölünüyorsa yazın; kontrol için ORTAK FATURALAR sayfasına kaydedilir.</div>' +
    '<label>Açıklama</label><input id="aciklama">' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>' +
    'function degis(){var t=document.getElementById("sekil").value=="tutar";document.getElementById("fiyatKutu").style.display=t?"none":"block";' +
    'document.getElementById("mikBaslik").textContent=t?"Tutar (KDV hariç)":"Miktar";}' +
    'function v(id){return document.getElementById(id).value.trim();}' +
    'function kaydet(){var d={tarih:v("tarih"),tur:v("tur"),no:v("no").replace(/\\s+/g,"").toUpperCase(),sas:v("sas"),firma:v("firma"),icerik:v("icerik"),' +
    'sekil:v("sekil"),fiyat:v("fiyat"),kdv:v("kdv"),genel:v("genel"),aciklama:v("aciklama"),pay:[]};' +
    'for(var i=0;i<' + FM_CIFTLIK_.length + ';i++){d.pay.push({sat:v("sat"+i),mik:v("mik"+i),depo:v("depo"+i)});}' +
    'var s=document.getElementById("sonuc");s.style.color="#333";s.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){s.style.color="#1f6b3a";s.textContent=m;document.getElementById("btn").disabled=false;' +
    '["icerik","fiyat","genel","aciklama"].forEach(function(x){document.getElementById(x).value="";});' +
    'for(var i=0;i<' + FM_CIFTLIK_.length + ';i++){document.getElementById("mik"+i).value="";}})' +
    '.withFailureHandler(function(e){s.style.color="#b00020";s.textContent=e.message;document.getElementById("btn").disabled=false;}).faturaKaydet(d);}' +
    '</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(640).setHeight(760), 'Fatura gir');
}

function fmSayi_(x) { var n = Number(String(x || '').replace(',', '.')); return isNaN(n) ? 0 : n; }

/** Sayfada A sütunundaki (tarih) son dolu satırdan sonraki satır. */
function fmBosSatir_(sh) {
  var n = Math.max(sh.getLastRow(), 2), a = sh.getRange(2, 1, n - 1, 1).getValues();
  for (var i = a.length - 1; i >= 0; i--) if (a[i][0] !== '' && a[i][0] !== null) return i + 3;
  return 2;
}

function faturaKaydet(d) {
  if (!d.tarih) throw new Error('Fatura tarihi yazılmadı.');
  if (!d.no) throw new Error('Fatura no yazılmadı.');
  if (!d.firma) throw new Error('Firma yazılmadı.');
  var tutar = d.sekil === 'tutar', fiyat = fmSayi_(d.fiyat), kdv = fmSayi_(d.kdv);
  if (!tutar && !(fiyat > 0)) throw new Error('Birim fiyatı yazılmadı.');
  var paylar = [];
  d.pay.forEach(function (p, i) { if (fmSayi_(p.mik) > 0) paylar.push({ c: FM_CIFTLIK_[i], sat: p.sat, mik: fmSayi_(p.mik), depo: p.depo }); });
  if (!paylar.length) throw new Error('Hiçbir çiftliğe miktar ya da tutar yazılmadı.');
  if (paylar.length > 1 && !(fmSayi_(d.genel) > 0)) throw new Error('Fatura birden çok çiftliğe bölünüyor: faturanın genel toplamını (KDV dahil) yazın.');
  var ss = SpreadsheetApp.getActiveSpreadsheet(), p = d.tarih.split('-'), tarih = new Date(+p[0], +p[1] - 1, +p[2]);
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  var toplam = 0;
  try {
    paylar.forEach(function (x) {
      var sh = ss.getSheetByName(x.c.sayfa);
      if (!sh) throw new Error('Sayfa bulunamadı: ' + x.c.sayfa);
      var r = fmBosSatir_(sh), mik = tutar ? 1 : x.mik, bf = tutar ? x.mik : fiyat;
      sh.getRange(r, 1, 1, 10).setValues([[tarih, d.tur, x.sat, d.sas, d.no, d.firma, d.icerik, mik, bf, kdv]]);
      sh.getRange(r, 14, 1, 3).setValues([[d.aciklama, x.c.uy, x.depo]]);
      toplam += Math.round(mik * bf * 100) / 100 * (1 + kdv);
    });
    var mesaj = paylar.map(function (x) { return x.c.ad; }).join(', ') + ' sayfasına yazıldı.';
    if (paylar.length > 1 || fmSayi_(d.genel) > 0) mesaj += fmOrtakEkle_(ss, d, tarih);
    return 'Kaydedildi. ' + mesaj + ' Bu kalemin KDV dahil tutarı: ' + fmTl_(toplam);
  } finally { lock.releaseLock(); }
}

function fmTl_(x) { return x.toLocaleString('tr-TR', { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + ' ₺'; }

/** Bölünen faturayı ORTAK FATURALAR sayfasına (aynı fatura no yoksa) bir kez ekler. */
function fmOrtakEkle_(ss, d, tarih) {
  var o = ss.getSheetByName('ORTAK FATURALAR');
  if (!o) return '';
  var n = Math.max(o.getLastRow(), 2), a = o.getRange(2, 1, n - 1, 1).getValues(), var_ = false, bos = 2;
  for (var i = 0; i < a.length; i++) { if (String(a[i][0]).replace(/\s+/g, '').toUpperCase() === d.no) var_ = true; if (a[i][0] !== '') bos = i + 3; }
  if (!var_) o.getRange(bos, 1, 1, 4).setValues([[d.no, d.firma, tarih, fmSayi_(d.genel)]]);
  SpreadsheetApp.flush();
  return ' Ortak fatura kontrolü: ORTAK FATURALAR sayfasında DURUM sütununa bakın (faturanın başka kalemi varsa onu da aynı fatura no ile girin).';
}

/* ---------- SAT TAKİBİ: 1) SAT aç  2) gelen faturayı SAT'lara dağıt ---------- */
var FM_SAT_ = 'SAT TAKİBİ';
var FM_SAT_BASLIK_ = ['SAT NO', 'SAT TARİHİ', 'ÇİFTLİK', 'MALZEME / HİZMET', 'SAT MİKTARI', 'BİRİM', 'DEPO YERİ',
  'FATURALANAN MİKTAR', 'KALAN MİKTAR', 'DURUM', 'FATURA NO', 'AÇIKLAMA'];

function fmSatSayfa_(ss) {
  var sh = ss.getSheetByName(FM_SAT_);
  if (sh) return sh;
  sh = ss.insertSheet(FM_SAT_);
  sh.getRange(1, 1, 1, 12).setValues([FM_SAT_BASLIK_]).setFontWeight('bold').setBackground('#3d7a55')
    .setFontColor('#ffffff').setWrap(true).setVerticalAlignment('middle');
  sh.setFrozenRows(1);
  ['A', 'G', 'K'].forEach(function (s) { sh.getRange(s + ':' + s).setNumberFormat('@'); });
  sh.getRange('B:B').setNumberFormat('dd.mm.yyyy');
  [110, 95, 170, 230, 95, 70, 110, 110, 95, 130, 200, 220].forEach(function (w, i) { sh.setColumnWidth(i + 1, w); });
  return sh;
}

function fmTarih_(s) { var p = String(s).split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); }

function fmDurum_(mik, fat) {
  var kalan = Math.round((mik - fat) * 1000) / 1000;
  return kalan < 0 ? 'Fazla faturalandı' : kalan === 0 ? 'Kapandı' : fat > 0 ? 'Kısmen faturalandı' : 'Açık';
}

function satFormuAc() {
  var satirlar = FM_CIFTLIK_.map(function (c, i) {
    return '<tr><td>' + c.ad + '</td><td><input id="sat' + i + '" placeholder="SAT no"></td>' +
      '<td><input id="mik' + i + '" type="number" step="any" min="0" placeholder="0"></td>' +
      '<td><input id="depo' + i + '" placeholder="Depo"></td></tr>';
  }).join('');
  var html = FM_STIL_ +
    '<div class="iki"><div><label>SAT tarihi</label><input id="tarih" type="date"></div>' +
    '<div><label>Birim</label><select id="birim"><option>KG</option><option>TON</option><option>ADET</option><option>LT</option>' +
    '<option>M3</option><option>PAKET</option><option>ÇUVAL</option><option>HİZMET</option></select></div></div>' +
    '<label>Malzeme / hizmet</label><input id="malzeme">' +
    '<label>Hangi çiftlik için ne kadar istendi? (yalnızca ilgili çiftlikleri doldurun)</label>' +
    '<table><tr><th>Çiftlik</th><th>SAT</th><th>Miktar</th><th>Depo yeri</th></tr>' + satirlar + '</table>' +
    '<label>Açıklama</label><input id="aciklama">' +
    '<button id="btn" onclick="kaydet()">SAT\'ı kaydet</button><div id="sonuc"></div>' +
    '<script>function v(id){return document.getElementById(id).value.trim();}' +
    'function kaydet(){var d={tarih:v("tarih"),birim:v("birim"),malzeme:v("malzeme"),aciklama:v("aciklama"),pay:[]};' +
    'for(var i=0;i<' + FM_CIFTLIK_.length + ';i++){d.pay.push({sat:v("sat"+i),mik:v("mik"+i),depo:v("depo"+i)});}' +
    'var s=document.getElementById("sonuc");s.style.color="#333";s.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){s.style.color="#1f6b3a";s.textContent=m;document.getElementById("btn").disabled=false;' +
    '["malzeme","aciklama"].forEach(function(x){document.getElementById(x).value="";});' +
    'for(var i=0;i<' + FM_CIFTLIK_.length + ';i++){document.getElementById("mik"+i).value="";}})' +
    '.withFailureHandler(function(e){s.style.color="#b00020";s.textContent=e.message;document.getElementById("btn").disabled=false;}).satKaydet(d);}' +
    '</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(640).setHeight(620), 'SAT aç');
}

function satKaydet(d) {
  if (!d.tarih) throw new Error('SAT tarihi yazılmadı.');
  if (!d.malzeme) throw new Error('Malzeme / hizmet yazılmadı.');
  var paylar = [];
  d.pay.forEach(function (p, i) {
    if (fmSayi_(p.mik) > 0) {
      if (!p.sat) throw new Error(FM_CIFTLIK_[i].ad + ' için SAT numarası yazılmadı.');
      paylar.push({ c: FM_CIFTLIK_[i], sat: p.sat.replace(/\s+/g, ''), mik: fmSayi_(p.mik), depo: p.depo });
    }
  });
  if (!paylar.length) throw new Error('Hiçbir çiftliğe miktar yazılmadı.');
  var ss = SpreadsheetApp.getActiveSpreadsheet(), lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    var sh = fmSatSayfa_(ss), n = sh.getLastRow(), mevcut = n > 1 ? sh.getRange(2, 1, n - 1, 4).getValues() : [];
    var malz = d.malzeme.toLocaleUpperCase('tr-TR');
    paylar.forEach(function (x) {
      mevcut.forEach(function (m) {
        if (String(m[0]) === x.sat && m[2] === x.c.ad && String(m[3]).toLocaleUpperCase('tr-TR') === malz)
          throw new Error(x.sat + ' / ' + x.c.ad + ' / ' + d.malzeme + ' zaten kayıtlı; ikinci kez girilmedi.');
      });
    });
    var tarih = fmTarih_(d.tarih);
    var satir = paylar.map(function (x) {
      return [x.sat, tarih, x.c.ad, d.malzeme, x.mik, d.birim, x.depo, 0, x.mik, 'Açık', '', d.aciklama];
    });
    sh.getRange(n + 1, 1, satir.length, 12).setValues(satir);
    return 'SAT kaydedildi: ' + paylar.map(function (x) { return x.c.ad + ' (' + x.sat + ')'; }).join(', ') +
      '. Fatura geldiğinde: Fatura İşlemleri › Gelen faturayı SAT\'lara dağıt.';
  } finally { lock.releaseLock(); }
}

function fmAcikSatlar_(sh) {
  var n = sh.getLastRow();
  if (n < 2) return [];
  return sh.getRange(2, 1, n - 1, 12).getValues().map(function (r, i) {
    var t = r[1] instanceof Date ? Utilities.formatDate(r[1], Session.getScriptTimeZone(), 'dd.MM.yyyy') : String(r[1]);
    return { r: i + 2, sat: String(r[0]), tarih: t, ciftlik: r[2], malzeme: r[3], birim: r[5], kalan: fmSayi_(r[4]) - fmSayi_(r[7]) };
  }).filter(function (x) { return x.sat && x.kalan > 0.0005; });
}

function faturaDagitAc() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), liste = fmAcikSatlar_(fmSatSayfa_(ss));
  if (!liste.length) { SpreadsheetApp.getUi().alert('Faturası beklenen açık SAT yok. Önce Fatura İşlemleri › SAT aç ile SAT kaydedin.'); return; }
  var veri = JSON.stringify(liste).replace(/</g, '\\u003c');
  var html = FM_STIL_ +
    '<div class="iki"><div><label>Fatura tarihi</label><input id="tarih" type="date"></div>' +
    '<div><label>Fatura türü</label><select id="tur"><option>E-fatura</option><option>E-arşiv</option><option>Kağıt fatura</option>' +
    '<option>E-serbest meslek makbuzu</option><option>Gider pusulası</option><option>Müstahsil makbuzu</option></select></div>' +
    '<div><label>Fatura no</label><input id="no"></div></div>' +
    '<div class="iki"><div><label>Firma</label><input id="firma"></div><div><label>SAS</label><input id="sas" oninput="ortak(\'sas\')"></div>' +
    '<div><label>Birim fiyatı (KDV hariç)</label><input id="fiyat" type="number" step="any" min="0" oninput="ortak(\'fiyat\')"></div>' +
    '<div><label>KDV</label><select id="kdv"><option value="0.2">%20</option><option value="0.1">%10</option><option value="0.01">%1</option><option value="0">%0</option></select></div></div>' +
    '<label>Faturanın kapsadığı SAT\'ları işaretleyin</label><input id="ara" placeholder="Ara: SAT no, çiftlik ya da malzeme" oninput="listele()">' +
    '<div style="max-height:270px;overflow:auto"><table id="tablo"></table></div>' +
    '<div class="iki"><div><label>Faturadaki toplam miktar</label><input id="toplamMik" type="number" step="any" min="0"></div>' +
    '<div><label>&nbsp;</label><button type="button" style="margin:0;width:100%" onclick="dagit()">İşaretli SAT\'lara kalan miktar oranında böl</button></div></div>' +
    '<div class="not">Fatura miktarı çiftliklere göre yazılı değilse toplam miktarı yazıp bu düğmeye basın; miktar SAT\'ların kalan miktarı oranında bölünür. İsterseniz kutuları elle düzeltebilirsiniz.</div>' +
    '<div class="iki"><div><label>Faturanın genel toplamı (KDV dahil)</label><input id="genel" type="number" step="any" min="0"></div>' +
    '<div><label>Açıklama</label><input id="aciklama"></div></div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var L=' + veri + ';' +
    'function v(id){return document.getElementById(id).value.trim();}' +
    'function el(t,x){var e=document.createElement(t);if(x!=null)e.textContent=x;return e;}' +
    'function inp(i,k,tip){var e=document.createElement("input");e.id=k+i;if(tip){e.type="number";e.step="any";e.min="0";}return e;}' +
    'function listele(){var q=v("ara").toLocaleUpperCase("tr-TR"),t=document.getElementById("tablo");' +
    'if(!t.rows.length){var h=t.insertRow();["","SAT","SAT tarihi","Çiftlik","Malzeme / hizmet","Kalan","Bu faturadaki miktar","Birim fiyatı","SAS"].forEach(function(x){h.appendChild(el("th",x));});' +
    'L.forEach(function(s,i){var r=t.insertRow();r.id="r"+i;var c=document.createElement("input");c.type="checkbox";c.id="c"+i;' +
    'c.onchange=function(){var m=document.getElementById("m"+i);if(c.checked&&!m.value)m.value=s.kalan;if(!c.checked)m.value="";' +
    'if(c.checked){if(!document.getElementById("f"+i).value)document.getElementById("f"+i).value=v("fiyat");if(!document.getElementById("s"+i).value)document.getElementById("s"+i).value=v("sas");}};' +
    'r.insertCell().appendChild(c);[s.sat,s.tarih,s.ciftlik,s.malzeme,s.kalan+" "+s.birim].forEach(function(x){r.insertCell().textContent=x;});' +
    'r.insertCell().appendChild(inp(i,"m",1));r.insertCell().appendChild(inp(i,"f",1));r.insertCell().appendChild(inp(i,"s"));});}' +
    'L.forEach(function(s,i){var g=!q||(s.sat+" "+s.ciftlik+" "+s.malzeme).toLocaleUpperCase("tr-TR").indexOf(q)>=0||document.getElementById("c"+i).checked;' +
    'document.getElementById("r"+i).style.display=g?"":"none";});}' +
    'function ortak(k){var a=k=="sas"?"s":"f";L.forEach(function(s,i){if(document.getElementById("c"+i).checked)document.getElementById(a+i).value=v(k);});}' +
    'function dagit(){var T=Number(v("toplamMik").replace(",",".")),sec=[],top=0;L.forEach(function(s,i){if(document.getElementById("c"+i).checked){sec.push(i);top+=s.kalan;}});' +
    'if(!sec.length||!(T>0)){alertYok();return;}var kalan=T;sec.forEach(function(i,j){var m=j==sec.length-1?kalan:Math.round(T*L[i].kalan/top*1000)/1000;' +
    'kalan=Math.round((kalan-m)*1000)/1000;document.getElementById("m"+i).value=m;});}' +
    'function alertYok(){var s=document.getElementById("sonuc");s.style.color="#b00020";s.textContent="Önce SAT işaretleyin ve faturadaki toplam miktarı yazın.";}' +
    'function kaydet(){var d={tarih:v("tarih"),tur:v("tur"),no:v("no").replace(/\\s+/g,"").toUpperCase(),firma:v("firma"),kdv:v("kdv"),' +
    'genel:v("genel"),aciklama:v("aciklama"),kalem:[]};L.forEach(function(s,i){if(document.getElementById("c"+i).checked)' +
    'd.kalem.push({r:s.r,sat:s.sat,ciftlik:s.ciftlik,mik:v("m"+i),fiyat:v("f"+i)||v("fiyat"),sas:v("s"+i)||v("sas")});});' +
    'var s=document.getElementById("sonuc");s.style.color="#333";s.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){s.style.color="#1f6b3a";s.textContent=m;})' +
    '.withFailureHandler(function(e){s.style.color="#b00020";s.textContent=e.message;document.getElementById("btn").disabled=false;}).faturaDagitKaydet(d);}' +
    'listele();</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(900).setHeight(780), 'Gelen faturayı SAT\'lara dağıt');
}

function faturaDagitKaydet(d) {
  if (!d.tarih) throw new Error('Fatura tarihi yazılmadı.');
  if (!d.no) throw new Error('Fatura no yazılmadı.');
  if (!d.firma) throw new Error('Firma yazılmadı.');
  var kalem = d.kalem.filter(function (k) { return fmSayi_(k.mik) > 0; });
  if (!kalem.length) throw new Error('Hiçbir SAT işaretlenmedi ya da miktar yazılmadı.');
  kalem.forEach(function (k) { if (!(fmSayi_(k.fiyat) > 0)) throw new Error(k.sat + ' / ' + k.ciftlik + ' için birim fiyatı yazılmadı.'); });
  if (kalem.length > 1 && !(fmSayi_(d.genel) > 0)) throw new Error('Fatura birden çok SAT\'a bölünüyor: faturanın genel toplamını (KDV dahil) yazın.');
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = fmSatSayfa_(ss), tarih = fmTarih_(d.tarih), kdv = fmSayi_(d.kdv);
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  var toplam = 0, notlar = [];
  try {
    kalem.forEach(function (k) {
      var s = sh.getRange(k.r, 1, 1, 12).getValues()[0];
      if (String(s[0]) !== k.sat || s[2] !== k.ciftlik) throw new Error('SAT TAKİBİ sayfası değişmiş; formu kapatıp yeniden açın.');
      var c = FM_CIFTLIK_.filter(function (x) { return x.ad === s[2]; })[0];
      if (!c) throw new Error('Çiftlik tanınmadı: ' + s[2]);
      var f = ss.getSheetByName(c.sayfa);
      if (!f) throw new Error('Sayfa bulunamadı: ' + c.sayfa);
      var mik = fmSayi_(k.mik), bf = fmSayi_(k.fiyat), r = fmBosSatir_(f);
      f.getRange(r, 1, 1, 10).setValues([[tarih, d.tur, k.sat, k.sas, d.no, d.firma, s[3], mik, bf, kdv]]);
      f.getRange(r, 14, 1, 3).setValues([[d.aciklama, c.uy, s[6]]]);
      toplam += Math.round(mik * bf * 100) / 100 * (1 + kdv);
      var fat = Math.round((fmSayi_(s[7]) + mik) * 1000) / 1000, satMik = fmSayi_(s[4]);
      var nolar = String(s[10] || '').split(/\s*,\s*/).filter(String);
      if (nolar.indexOf(d.no) < 0) nolar.push(d.no);
      sh.getRange(k.r, 8, 1, 4).setValues([[fat, Math.round((satMik - fat) * 1000) / 1000, fmDurum_(satMik, fat), nolar.join(', ')]]);
      notlar.push(c.ad + ' (' + k.sat + '): ' + fmDurum_(satMik, fat));
    });
    var mesaj = 'Kaydedildi. ' + notlar.join('; ') + '.';
    if (kalem.length > 1 || fmSayi_(d.genel) > 0) mesaj += fmOrtakEkle_(ss, d, tarih);
    return mesaj + ' Bu faturadan yazılan KDV dahil tutar: ' + fmTl_(toplam);
  } finally { lock.releaseLock(); }
}

var FM_STIL_ = '<style>body{font-family:Arial;font-size:13px;margin:8px}label{display:block;margin-top:8px;font-weight:bold}' +
  'input,select{width:100%;padding:5px;box-sizing:border-box;font-size:13px}input[type=checkbox]{width:auto}' +
  'table{width:100%;border-collapse:collapse;margin-top:6px}td,th{border:1px solid #ccc;padding:3px;font-size:12px}' +
  'th{background:#3d7a55;color:#fff;position:sticky;top:0}.iki{display:flex;gap:8px}.iki>div{flex:1}' +
  'button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}' +
  '#sonuc{margin-top:10px;font-weight:bold}.not{color:#555;font-size:12px}</style>';
