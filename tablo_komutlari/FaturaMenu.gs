/**
 * Fatura İşlemleri menüsü (2027 Çiftlikler İş Birimi Gelen Fatura Raporları).
 * SAT, SAS ve fatura her sırayla gelebilir: SAT açılır (ya da SAP listesinden aktarılır), SAS ile tamamlanır,
 * fatura ile tamamlanır. SAT TAKİBİ'nde faturalanan miktar, tutar, SAS, fiyat kontrolü ve durum çiftlik
 * sayfalarından formülle hesaplanır; elle girilen fatura satırları da sayılır.
 * Formlar faturayı çiftliklere miktar ya da tutar oranında böler; depo yeri ve masraf yeri çiftliğe göre gelir.
 * Birden çok çiftliğe bölünen fatura ORTAK FATURALAR sayfasına bir kez kaydedilir.
 * Yalnızca bu tabloya yazar; dışarıya veri göndermez.
 * @OnlyCurrentDoc
 */
// masraf: tek kod = sabit (sayfada formülle gelir, yazılmaz); dizi = formda seçilir ve yazılır.
var FM_CIFTLIK_ = [
  { sayfa: 'ASLIM-2027', ad: 'Aslım', uy: '1605', depo: '1501', masraf: '1605010001' },
  { sayfa: 'ASLIM TARIM-2027', ad: 'Aslım Tarım', uy: '1611', depo: '0005', masraf: '1611010020' },
  { sayfa: 'TAŞAĞIL-2027', ad: 'Taşağıl', uy: '1604', depo: '1401', masraf: '1604010001' },
  { sayfa: 'TAŞAĞIL TARIM-2027', ad: 'Taşağıl Tarım', uy: '1611', depo: '0004', masraf: '1611010020' },
  { sayfa: 'FETHİYE (ŞEKERSÜT) 2027', ad: 'Fethiye (Şekersüt)', uy: '1613', depo: '1701',
    masraf: [['1613010002', 'Süt (anaç)'], ['1613010001', 'Et (buzağı-dana-düve)']] },
  { sayfa: 'FETHİYE (ŞEKERSÜT) TARIM-2027', ad: 'Fethiye (Şekersüt) Tarım', uy: '1611', depo: '0006', masraf: '1611010020' },
  { sayfa: 'ERENTEPE (PAN-GEV) 2027', ad: 'Erentepe (Pan-Gev)', uy: '1614', depo: '1201',
    masraf: [['1614010002', 'Süt (anaç)'], ['1614010001', 'Et (buzağı-dana-düve)']] }
];

function onOpen() {
  SpreadsheetApp.getUi().createMenu('Fatura İşlemleri')
    .addItem('1) SAT aç', 'satFormuAc')
    .addItem('2) SAS ile tamamla', 'sasFormuAc')
    .addItem('3) Fatura ile tamamla (SAT\'tan seç)', 'faturaDagitAc')
    .addSeparator()
    .addItem('Fatura gir (SAT kaydı olmadan)', 'faturaFormuAc')
    .addItem('SAP SAT listesini SAT TAKİBİ\'ne aktar', 'sapAktar')
    .addItem('SAT / SAS bekleyen faturaları göster', 'fmBekleyenler')
    .addToUi();
}

function fmBekleyenler() {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('SAT-SAS BEKLEYENLER');
  if (sh) sh.activate();
}

function fmEsc_(s) { return String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;'); }

function faturaFormuAc() {
  var satirlar = FM_CIFTLIK_.map(function (c, i) {
    var m = Array.isArray(c.masraf)
      ? '<select id="mas' + i + '">' + c.masraf.map(function (x) { return '<option value="' + x[0] + '">' + x[1] + '</option>'; }).join('') + '</select>'
      : '<span class="sabit">' + c.masraf + '</span>';
    return '<tr><td>' + fmEsc_(c.ad) + '</td>' +
      '<td><input id="sat' + i + '" placeholder="SAT"></td>' +
      '<td><input id="sas' + i + '" placeholder="SAS"></td>' +
      '<td><input id="mik' + i + '" type="number" step="any" min="0" placeholder="0"></td>' +
      '<td><input id="depo' + i + '" value="' + c.depo + '"></td><td>' + m + '</td></tr>';
  }).join('');
  var html =
    '<style>body{font-family:Arial;font-size:13px;margin:8px}label{display:block;margin-top:8px;font-weight:bold}' +
    'input,select{width:100%;padding:5px;box-sizing:border-box;font-size:13px}table{width:100%;border-collapse:collapse;margin-top:6px}' +
    'td,th{border:1px solid #ccc;padding:3px;font-size:12px}th{background:#3d7a55;color:#fff}.sabit{color:#555}' +
    '.iki{display:flex;gap:8px}.iki>div{flex:1}button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}' +
    '#sonuc{margin-top:10px;font-weight:bold}.not{color:#555;font-size:12px}</style>' +
    '<div class="iki"><div><label>Fatura tarihi</label><input id="tarih" type="date"></div>' +
    '<div><label>Fatura türü</label><select id="tur"><option>E-fatura</option><option>E-arşiv</option><option>Kağıt fatura</option>' +
    '<option>E-serbest meslek makbuzu</option><option>Gider pusulası</option><option>Müstahsil makbuzu</option></select></div>' +
    '<div><label>Fatura no</label><input id="no" placeholder="ör. DRN2027000000001"></div></div>' +
    '<div class="iki"><div><label>Firma</label><input id="firma"></div>' +
    '<div><label>SAT (tüm çiftlikler için aynıysa)</label><input id="satG" oninput="ortak(\'sat\')"></div>' +
    '<div><label>SAS (tüm çiftlikler için aynıysa)</label><input id="sasG" oninput="ortak(\'sas\')"></div></div>' +
    '<label>İçerik (malın / hizmetin adı)</label><input id="icerik">' +
    '<div class="iki"><div><label>Bölme şekli</label><select id="sekil" onchange="degis()">' +
    '<option value="miktar">Miktara göre (kg, adet…)</option><option value="tutar">Tutara göre (nakliye, hizmet…)</option></select></div>' +
    '<div id="fiyatKutu"><label>Birim fiyatı (KDV hariç)</label><input id="fiyat" type="number" step="any" min="0"></div>' +
    '<div><label>KDV</label><select id="kdv"><option value="0.2">%20</option><option value="0.1">%10</option><option value="0.01">%1</option><option value="0">%0</option></select></div></div>' +
    '<label>Hangi çiftliğe ne kadar? (yalnızca ilgili çiftlikleri doldurun)</label>' +
    '<table><tr><th>Çiftlik</th><th>SAT</th><th>SAS</th><th id="mikBaslik">Miktar</th><th>Depo yeri</th><th>Masraf yeri</th></tr>' + satirlar + '</table>' +
    '<div class="not">SAT ya da SAS henüz yoksa boş bırakın; sonradan ilgili satıra yazılır. Eksik olanlar SAT-SAS BEKLEYENLER sayfasında görünür.</div>' +
    '<div class="iki"><div><label>Faturadaki toplam miktar</label><input id="toplamMik" type="number" step="any" min="0"></div>' +
    '<div><label>&nbsp;</label><button type="button" style="margin:0;width:100%" onclick="esitBol()">Doldurulan çiftliklere oranında böl</button></div></div>' +
    '<div class="not">Faturada çiftlik ayrımı yoksa: ilgili çiftliklere oran (ör. 60 ve 40) yazıp toplamı girin, düğmeye basın; miktar bu oranla bölünür.</div>' +
    '<label>Faturanın genel toplamı (KDV dahil)</label><input id="genel" type="number" step="any" min="0">' +
    '<div class="not">Fatura birden çok çiftliğe bölünüyorsa yazın; kontrol için ORTAK FATURALAR sayfasına kaydedilir.</div>' +
    '<label>Açıklama</label><input id="aciklama">' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var N=' + FM_CIFTLIK_.length + ';' +
    'function degis(){var t=document.getElementById("sekil").value=="tutar";document.getElementById("fiyatKutu").style.display=t?"none":"block";' +
    'document.getElementById("mikBaslik").textContent=t?"Tutar (KDV hariç)":"Miktar";}' +
    'function v(id){var e=document.getElementById(id);return e?e.value.trim():"";}' +
    'function ortak(k){var g=v(k+"G");for(var i=0;i<N;i++){document.getElementById(k+i).value=g;}}' +
    'function esitBol(){var T=Number(v("toplamMik").replace(",",".")),s=[],top=0;for(var i=0;i<N;i++){var x=Number(v("mik"+i));if(x>0){s.push(i);top+=x;}}' +
    'if(!s.length||!(T>0)){var r=document.getElementById("sonuc");r.style.color="#b00020";r.textContent="Önce ilgili çiftliklere oran yazın ve faturadaki toplam miktarı girin.";return;}' +
    'var kalan=T;s.forEach(function(i,j){var m=j==s.length-1?kalan:Math.round(T*Number(v("mik"+i))/top*1000)/1000;kalan=Math.round((kalan-m)*1000)/1000;document.getElementById("mik"+i).value=m;});}' +
    'function kaydet(){var d={tarih:v("tarih"),tur:v("tur"),no:v("no").replace(/\\s+/g,"").toUpperCase(),firma:v("firma"),icerik:v("icerik"),' +
    'sekil:v("sekil"),fiyat:v("fiyat"),kdv:v("kdv"),genel:v("genel"),aciklama:v("aciklama"),pay:[]};' +
    'for(var i=0;i<N;i++){d.pay.push({sat:v("sat"+i),sas:v("sas"+i),mik:v("mik"+i),depo:v("depo"+i),masraf:v("mas"+i)});}' +
    'var s=document.getElementById("sonuc");s.style.color="#333";s.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){s.style.color="#1f6b3a";s.textContent=m;document.getElementById("btn").disabled=false;' +
    '["icerik","fiyat","genel","aciklama","toplamMik"].forEach(function(x){document.getElementById(x).value="";});' +
    'for(var i=0;i<N;i++){document.getElementById("mik"+i).value="";}})' +
    '.withFailureHandler(function(e){s.style.color="#b00020";s.textContent=e.message;document.getElementById("btn").disabled=false;}).faturaKaydet(d);}' +
    '</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(760).setHeight(820), 'Fatura gir');
}

function fmSayi_(x) { var n = Number(String(x || '').replace(',', '.')); return isNaN(n) ? 0 : n; }
function fmKod_(x) { return String(x || '').replace(/\s+/g, ''); }

/** SAT numaraları 2 ile, SAS numaraları 3 ile başlar; karıştırılmasın diye kontrol edilir. */
function fmNoKontrol_(no, tur, yer) {
  if (!no) return;
  if (!/^\d+$/.test(no)) throw new Error((yer ? yer + ': ' : '') + tur + ' numarası yalnızca rakamdan oluşmalı (' + no + ').');
  var bas = tur === 'SAT' ? '2' : '3', diger = tur === 'SAT' ? 'SAS' : 'SAT';
  if (no.charAt(0) !== bas) throw new Error((yer ? yer + ': ' : '') + no + ' bir ' + tur + ' numarası değil gibi görünüyor. ' +
    tur + ' numaraları ' + bas + ' ile başlar; ' + (no.charAt(0) === (bas === '2' ? '3' : '2') ? 'bu bir ' + diger + ' numarası olabilir.' : 'numarayı kontrol edin.'));
}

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
  d.pay.forEach(function (p, i) { if (fmSayi_(p.mik) > 0) paylar.push({ c: FM_CIFTLIK_[i], p: p, mik: fmSayi_(p.mik) }); });
  if (!paylar.length) throw new Error('Hiçbir çiftliğe miktar ya da tutar yazılmadı.');
  if (paylar.length > 1 && !(fmSayi_(d.genel) > 0)) throw new Error('Fatura birden çok çiftliğe bölünüyor: faturanın genel toplamını (KDV dahil) yazın.');
  paylar.forEach(function (x) { fmNoKontrol_(fmKod_(x.p.sat), 'SAT', x.c.ad); fmNoKontrol_(fmKod_(x.p.sas), 'SAS', x.c.ad); });
  var ss = SpreadsheetApp.getActiveSpreadsheet(), t = d.tarih.split('-'), tarih = new Date(+t[0], +t[1] - 1, +t[2]);
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  var toplam = 0, eksik = 0;
  try {
    paylar.forEach(function (x) {
      var sh = ss.getSheetByName(x.c.sayfa);
      if (!sh) throw new Error('Sayfa bulunamadı: ' + x.c.sayfa);
      var r = fmBosSatir_(sh), mik = tutar ? 1 : x.mik, bf = tutar ? x.mik : fiyat;
      var sat = fmKod_(x.p.sat), sas = fmKod_(x.p.sas);
      if (!sas) eksik++;
      sh.getRange(r, 1, 1, 10).setValues([[tarih, d.tur, sat, sas, d.no, d.firma, d.icerik, mik, bf, kdv]]);
      sh.getRange(r, 14, 1, 3).setValues([[d.aciklama, x.c.uy, x.p.depo || x.c.depo]]);
      if (Array.isArray(x.c.masraf)) sh.getRange(r, 17).setValue(x.p.masraf || x.c.masraf[0][0]);
      toplam += Math.round(mik * bf * 100) / 100 * (1 + kdv);
    });
    var mesaj = paylar.map(function (x) { return x.c.ad; }).join(', ') + ' sayfasına yazıldı.';
    if (paylar.length > 1 || fmSayi_(d.genel) > 0) mesaj += fmOrtakEkle_(ss, d, tarih);
    if (eksik) mesaj += ' SAS yazılmayan satır SAT-SAS BEKLEYENLER sayfasında görünür.';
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

/* ---------- SAT TAKİBİ: 1) SAT aç  2) SAS ile tamamla  3) fatura ile tamamla  · SAP listesinden aktarım ----------
 * Girdi sütunları A–J ve S; K–R formülle hesaplanır (yazılmaz). */
var FM_SAT_ = 'SAT TAKİBİ';
var FM_SAT_GIRDI_ = 10;   // A SAT NO … J SAS BİRİM FİYATI
var FM_SAT_SUT_ = 19;     // S AÇIKLAMA dahil
var FM_SAT_ACIKLAMA_ = 19;

var FM_STIL_ = '<style>body{font-family:Arial;font-size:13px;margin:8px}label{display:block;margin-top:8px;font-weight:bold}' +
  'input,select{width:100%;padding:5px;box-sizing:border-box;font-size:13px}input[type=checkbox]{width:auto}' +
  'table{width:100%;border-collapse:collapse;margin-top:6px}td,th{border:1px solid #ccc;padding:3px;font-size:12px}' +
  'th{background:#3d7a55;color:#fff;position:sticky;top:0}.iki{display:flex;gap:8px}.iki>div{flex:1}' +
  'button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}' +
  '#sonuc{margin-top:10px;font-weight:bold}.not{color:#555;font-size:12px}</style>';

function fmSatSayfa_(ss) {
  var sh = ss.getSheetByName(FM_SAT_);
  if (!sh) throw new Error('SAT TAKİBİ sayfası bulunamadı.');
  return sh;
}
function fmTarih_(s) { var p = String(s).split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); }
function fmCiftlik_(ad) { return FM_CIFTLIK_.filter(function (x) { return x.ad === ad; })[0]; }

/** SAT TAKİBİ'nde A sütunundaki son dolu satırdan sonraki satır (K–R formülleri tüm satırlarda durur). */
function fmSatBos_(sh) { return fmBosSatir_(sh); }

/** Üretim yeri + depo yerinden çiftlik (SAP listesi için). */
function fmCiftlikKoddan_(uy, depo) {
  uy = fmKod_(uy); depo = fmKod_(depo);
  if (uy === '1611') return FM_CIFTLIK_.filter(function (c) { return c.uy === '1611' && c.depo === depo; })[0];
  return FM_CIFTLIK_.filter(function (c) { return c.uy === uy && c.uy !== '1611'; })[0];
}

function satFormuAc() {
  var satirlar = FM_CIFTLIK_.map(function (c, i) {
    return '<tr><td>' + fmEsc_(c.ad) + '</td><td><input id="sat' + i + '" placeholder="SAT no"></td>' +
      '<td><input id="mik' + i + '" type="number" step="any" min="0" placeholder="0"></td>' +
      '<td><input id="depo' + i + '" value="' + c.depo + '"></td></tr>';
  }).join('');
  var html = FM_STIL_ +
    '<div class="iki"><div><label>SAT tarihi</label><input id="tarih" type="date"></div>' +
    '<div><label>Birim</label><select id="birim"><option>KG</option><option>TON</option><option>ADET</option><option>LT</option>' +
    '<option>M3</option><option>PAKET</option><option>ÇUVAL</option><option>HİZMET</option></select></div>' +
    '<div><label>SAS (yapıldıysa)</label><input id="sas"></div><div><label>SAS birim fiyatı (KDV hariç)</label><input id="sfiyat" type="number" step="any" min="0"></div></div>' +
    '<label>Malzeme / hizmet</label><input id="malzeme">' +
    '<label>Hangi çiftlik için ne kadar istendi? (yalnızca ilgili çiftlikleri doldurun)</label>' +
    '<table><tr><th>Çiftlik</th><th>SAT</th><th>Miktar</th><th>Depo yeri</th></tr>' + satirlar + '</table>' +
    '<label>Faturası önceden girildiyse fatura no</label><input id="fno" placeholder="Boş bırakılabilir">' +
    '<div class="not">Fatura SAT\'tan önce girildiyse numarasını yazın: o faturanın bu çiftlikteki SAT\'sız satırlarına SAT numarası yazılır; SAT TAKİBİ kendiliğinden güncellenir.</div>' +
    '<label>Açıklama</label><input id="aciklama">' +
    '<button id="btn" onclick="kaydet()">SAT\'ı kaydet</button><div id="sonuc"></div>' +
    '<script>function v(id){return document.getElementById(id).value.trim();}' +
    'function kaydet(){var d={tarih:v("tarih"),birim:v("birim"),sas:v("sas"),sfiyat:v("sfiyat"),malzeme:v("malzeme"),fno:v("fno").replace(/\\s+/g,"").toUpperCase(),aciklama:v("aciklama"),pay:[]};' +
    'for(var i=0;i<' + FM_CIFTLIK_.length + ';i++){d.pay.push({sat:v("sat"+i),mik:v("mik"+i),depo:v("depo"+i)});}' +
    'var s=document.getElementById("sonuc");s.style.color="#333";s.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){s.style.color="#1f6b3a";s.textContent=m;document.getElementById("btn").disabled=false;' +
    '["malzeme","aciklama","fno","sas","sfiyat"].forEach(function(x){document.getElementById(x).value="";});' +
    'for(var i=0;i<' + FM_CIFTLIK_.length + ';i++){document.getElementById("mik"+i).value="";}})' +
    '.withFailureHandler(function(e){s.style.color="#b00020";s.textContent=e.message;document.getElementById("btn").disabled=false;}).satKaydet(d);}' +
    '</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(700).setHeight(720), 'SAT aç');
}

function satKaydet(d) {
  if (!d.tarih) throw new Error('SAT tarihi yazılmadı.');
  if (!d.malzeme) throw new Error('Malzeme / hizmet yazılmadı.');
  var paylar = [];
  d.pay.forEach(function (p, i) {
    if (fmSayi_(p.mik) > 0) {
      if (!p.sat) throw new Error(FM_CIFTLIK_[i].ad + ' için SAT numarası yazılmadı.');
      paylar.push({ c: FM_CIFTLIK_[i], sat: fmKod_(p.sat), mik: fmSayi_(p.mik), depo: p.depo || FM_CIFTLIK_[i].depo });
    }
  });
  if (!paylar.length) throw new Error('Hiçbir çiftliğe miktar yazılmadı.');
  paylar.forEach(function (x) { fmNoKontrol_(x.sat, 'SAT', x.c.ad); });
  var sas = fmKod_(d.sas);
  fmNoKontrol_(sas, 'SAS');
  var ss = SpreadsheetApp.getActiveSpreadsheet(), lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    var sh = fmSatSayfa_(ss), n = fmSatBos_(sh), mevcut = n > 2 ? sh.getRange(2, 1, n - 2, 5).getValues() : [];
    var malz = d.malzeme.toLocaleUpperCase('tr-TR'), notlar = [], tarih = fmTarih_(d.tarih);
    paylar.forEach(function (x) {
      mevcut.forEach(function (m) {
        if (fmKod_(m[0]) === x.sat && m[3] === x.c.ad && String(m[4]).toLocaleUpperCase('tr-TR') === malz)
          throw new Error(x.sat + ' / ' + x.c.ad + ' / ' + d.malzeme + ' zaten kayıtlı; ikinci kez girilmedi.');
      });
    });
    paylar.forEach(function (x) {
      var r = fmSatBos_(sh);
      sh.getRange(r, 1, 1, FM_SAT_GIRDI_).setValues([[x.sat, '', tarih, x.c.ad, d.malzeme, x.mik, d.birim, x.depo, sas, d.sfiyat ? fmSayi_(d.sfiyat) : '']]);
      if (d.aciklama) sh.getRange(r, FM_SAT_ACIKLAMA_).setValue(d.aciklama);
      var bag = 0;
      if (d.fno) {
        var f = ss.getSheetByName(x.c.sayfa), m = Math.max(f.getLastRow(), 2), v = f.getRange(2, 1, m - 1, 7).getValues();
        v.forEach(function (row, i) {
          if (String(row[4]).replace(/\s+/g, '').toUpperCase() === d.fno && !fmKod_(row[2])) {
            f.getRange(i + 2, 3).setValue(x.sat);
            if (sas && !fmKod_(row[3])) f.getRange(i + 2, 4).setValue(sas);
            bag++;
          }
        });
      }
      notlar.push(x.c.ad + ' (' + x.sat + ')' + (d.fno ? (bag ? ': ' + bag + ' fatura satırına bağlandı' : ': ' + d.fno + ' bu çiftlikte SAT\'sız satır olarak bulunamadı') : ''));
    });
    SpreadsheetApp.flush();
    return 'SAT kaydedildi: ' + notlar.join('; ') + '. Durum SAT TAKİBİ sayfasında kendiliğinden hesaplanır.';
  } finally { lock.releaseLock(); }
}

/** SAT TAKİBİ satırları (formül sonuçlarıyla birlikte). */
function fmSatListe_(sh, kosul) {
  var n = fmSatBos_(sh);
  if (n <= 2) return [];
  return sh.getRange(2, 1, n - 2, FM_SAT_SUT_).getValues().map(function (r, i) {
    var t = r[2] instanceof Date ? Utilities.formatDate(r[2], Session.getScriptTimeZone(), 'dd.MM.yyyy') : String(r[2]);
    return { r: i + 2, sat: fmKod_(r[0]), tarih: t, ciftlik: r[3], malzeme: String(r[4]), birim: r[6], depo: fmKod_(r[7]),
      sas: fmKod_(r[8]) || fmKod_(r[15]), sfiyat: fmSayi_(r[9]), kalan: fmSayi_(r[11]), durum: r[16] };
  }).filter(function (x) { return x.sat && kosul(x); });
}

function sasFormuAc() {
  var liste = fmSatListe_(fmSatSayfa_(SpreadsheetApp.getActiveSpreadsheet()), function (x) { return !x.sas; });
  if (!liste.length) { SpreadsheetApp.getUi().alert('SAS bekleyen SAT kaydı yok.'); return; }
  var veri = JSON.stringify(liste).replace(/</g, '\\u003c');
  var html = FM_STIL_ +
    '<div class="iki"><div><label>SAS numarası</label><input id="sas"></div>' +
    '<div><label>SAS birim fiyatı (KDV hariç, tüm işaretlilere)</label><input id="sfiyat" type="number" step="any" min="0" oninput="ortak()"></div></div>' +
    '<label>Bu SAS\'ın kapsadığı SAT kayıtlarını işaretleyin</label><input id="ara" placeholder="Ara: SAT no, çiftlik ya da malzeme" oninput="listele()">' +
    '<div style="max-height:380px;overflow:auto"><table id="tablo"></table></div>' +
    '<div class="not">SAS, işaretlenen SAT kayıtlarına ve bu SAT ile girilmiş SAS\'sız fatura satırlarına yazılır. Birim fiyat yazılırsa fatura fiyatıyla karşılaştırılır.</div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var L=' + veri + ';function v(id){var e=document.getElementById(id);return e?e.value.trim():"";}' +
    'function ortak(){L.forEach(function(s,i){if(document.getElementById("c"+i).checked)document.getElementById("f"+i).value=v("sfiyat");});}' +
    'function listele(){var q=v("ara").toLocaleUpperCase("tr-TR"),t=document.getElementById("tablo");' +
    'if(!t.rows.length){var h=t.insertRow();["","SAT","SAT tarihi","Çiftlik","Malzeme / hizmet","Durum","SAS birim fiyatı"].forEach(function(x){var e=document.createElement("th");e.textContent=x;h.appendChild(e);});' +
    'L.forEach(function(s,i){var r=t.insertRow();r.id="r"+i;var c=document.createElement("input");c.type="checkbox";c.id="c"+i;' +
    'c.onchange=function(){var f=document.getElementById("f"+i);if(c.checked&&!f.value)f.value=v("sfiyat");};r.insertCell().appendChild(c);' +
    '[s.sat,s.tarih,s.ciftlik,s.malzeme,s.durum].forEach(function(x){r.insertCell().textContent=x;});' +
    'var f=document.createElement("input");f.id="f"+i;f.type="number";f.step="any";f.min="0";r.insertCell().appendChild(f);});}' +
    'L.forEach(function(s,i){var g=!q||(s.sat+" "+s.ciftlik+" "+s.malzeme).toLocaleUpperCase("tr-TR").indexOf(q)>=0||document.getElementById("c"+i).checked;' +
    'document.getElementById("r"+i).style.display=g?"":"none";});}' +
    'function kaydet(){var d={sas:v("sas"),satir:[]};L.forEach(function(s,i){if(document.getElementById("c"+i).checked)d.satir.push({r:s.r,sat:s.sat,ciftlik:s.ciftlik,fiyat:v("f"+i)});});' +
    'var s=document.getElementById("sonuc");s.style.color="#333";s.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){s.style.color="#1f6b3a";s.textContent=m;})' +
    '.withFailureHandler(function(e){s.style.color="#b00020";s.textContent=e.message;document.getElementById("btn").disabled=false;}).sasKaydet(d);}' +
    'listele();</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(820).setHeight(660), 'SAS ile tamamla');
}

function sasKaydet(d) {
  var sas = fmKod_(d.sas);
  if (!sas) throw new Error('SAS numarası yazılmadı.');
  fmNoKontrol_(sas, 'SAS');
  if (!d.satir.length) throw new Error('Hiçbir SAT kaydı işaretlenmedi.');
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = fmSatSayfa_(ss), lock = LockService.getDocumentLock(); lock.waitLock(20000);
  var fs = 0;
  try {
    d.satir.forEach(function (k) {
      var s = sh.getRange(k.r, 1, 1, 4).getValues()[0];
      if (fmKod_(s[0]) !== k.sat || s[3] !== k.ciftlik) throw new Error('SAT TAKİBİ sayfası değişmiş; formu kapatıp yeniden açın.');
      sh.getRange(k.r, 9, 1, 2).setValues([[sas, k.fiyat ? fmSayi_(k.fiyat) : '']]);
      var c = fmCiftlik_(k.ciftlik), f = c && ss.getSheetByName(c.sayfa);
      if (!f) return;
      var m = Math.max(f.getLastRow(), 2), v = f.getRange(2, 3, m - 1, 2).getValues();
      v.forEach(function (row, i) { if (fmKod_(row[0]) === k.sat && !fmKod_(row[1])) { f.getRange(i + 2, 4).setValue(sas); fs++; } });
    });
    SpreadsheetApp.flush();
    return 'Kaydedildi: ' + d.satir.length + ' SAT kaydına SAS yazıldı.' + (fs ? ' ' + fs + ' fatura satırına da SAS yazıldı.' : '') + ' Durumlar SAT TAKİBİ sayfasında güncellendi.';
  } finally { lock.releaseLock(); }
}

function faturaDagitAc() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), liste = fmSatListe_(fmSatSayfa_(ss), function (x) { return x.kalan > 0.0005; });
  if (!liste.length) { SpreadsheetApp.getUi().alert('Faturası beklenen SAT kaydı yok. SAT\'sız fatura için: Fatura gir (SAT kaydı olmadan).'); return; }
  liste.forEach(function (x) { var c = fmCiftlik_(x.ciftlik); x.mas = c && Array.isArray(c.masraf) ? c.masraf : null; });
  var veri = JSON.stringify(liste).replace(/</g, '\\u003c');
  var html = FM_STIL_ +
    '<div class="iki"><div><label>Fatura tarihi</label><input id="tarih" type="date"></div>' +
    '<div><label>Fatura türü</label><select id="tur"><option>E-fatura</option><option>E-arşiv</option><option>Kağıt fatura</option>' +
    '<option>E-serbest meslek makbuzu</option><option>Gider pusulası</option><option>Müstahsil makbuzu</option></select></div>' +
    '<div><label>Fatura no</label><input id="no"></div></div>' +
    '<div class="iki"><div><label>Firma</label><input id="firma"></div><div><label>SAS (SAT kaydında yoksa)</label><input id="sas" oninput="ortak(\'sas\')"></div>' +
    '<div><label>Birim fiyatı (KDV hariç)</label><input id="fiyat" type="number" step="any" min="0" oninput="ortak(\'fiyat\')"></div>' +
    '<div><label>KDV</label><select id="kdv"><option value="0.2">%20</option><option value="0.1">%10</option><option value="0.01">%1</option><option value="0">%0</option></select></div></div>' +
    '<label>Faturanın kapsadığı SAT\'ları işaretleyin</label><input id="ara" placeholder="Ara: SAT no, çiftlik ya da malzeme" oninput="listele()">' +
    '<div style="max-height:270px;overflow:auto"><table id="tablo"></table></div>' +
    '<div class="iki"><div><label>Faturadaki toplam miktar</label><input id="toplamMik" type="number" step="any" min="0"></div>' +
    '<div><label>&nbsp;</label><button type="button" style="margin:0;width:100%" onclick="dagit()">İşaretli SAT\'lara kalan miktar oranında böl</button></div></div>' +
    '<div class="not">Fatura miktarı çiftliklere göre yazılı değilse toplam miktarı yazıp bu düğmeye basın; miktar SAT\'ların kalan miktarı oranında bölünür. SAS fiyatından farklı fiyat girilirse uyarı verilir.</div>' +
    '<div class="iki"><div><label>Faturanın genel toplamı (KDV dahil)</label><input id="genel" type="number" step="any" min="0"></div>' +
    '<div><label>Açıklama</label><input id="aciklama"></div></div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var L=' + veri + ';' +
    'function v(id){var e=document.getElementById(id);return e?e.value.trim():"";}' +
    'function el(t,x){var e=document.createElement(t);if(x!=null)e.textContent=x;return e;}' +
    'function inp(i,k,tip){var e=document.createElement("input");e.id=k+i;if(tip){e.type="number";e.step="any";e.min="0";}return e;}' +
    'function sec(i,m){var e=document.createElement("select");e.id="ms"+i;m.forEach(function(x){var o=document.createElement("option");o.value=x[0];o.textContent=x[1];e.appendChild(o);});return e;}' +
    'function listele(){var q=v("ara").toLocaleUpperCase("tr-TR"),t=document.getElementById("tablo");' +
    'if(!t.rows.length){var h=t.insertRow();["","SAT","SAT tarihi","Çiftlik","Malzeme / hizmet","Kalan","Bu faturadaki miktar","Birim fiyatı","SAS","Masraf yeri"].forEach(function(x){h.appendChild(el("th",x));});' +
    'L.forEach(function(s,i){var r=t.insertRow();r.id="r"+i;var c=document.createElement("input");c.type="checkbox";c.id="c"+i;' +
    'c.onchange=function(){var m=document.getElementById("m"+i);if(c.checked&&!m.value)m.value=s.kalan;if(!c.checked)m.value="";' +
    'if(c.checked){if(!document.getElementById("f"+i).value)document.getElementById("f"+i).value=v("fiyat")||(s.sfiyat||"");if(!document.getElementById("s"+i).value)document.getElementById("s"+i).value=s.sas||v("sas");}};' +
    'r.insertCell().appendChild(c);[s.sat,s.tarih,s.ciftlik,s.malzeme,s.kalan+" "+s.birim].forEach(function(x){r.insertCell().textContent=x;});' +
    'r.insertCell().appendChild(inp(i,"m",1));r.insertCell().appendChild(inp(i,"f",1));var si=inp(i,"s");si.value=s.sas;r.insertCell().appendChild(si);' +
    'var mc=r.insertCell();if(s.mas)mc.appendChild(sec(i,s.mas));else mc.textContent="sabit";});}' +
    'L.forEach(function(s,i){var g=!q||(s.sat+" "+s.ciftlik+" "+s.malzeme).toLocaleUpperCase("tr-TR").indexOf(q)>=0||document.getElementById("c"+i).checked;' +
    'document.getElementById("r"+i).style.display=g?"":"none";});}' +
    'function ortak(k){var a=k=="sas"?"s":"f";L.forEach(function(s,i){if(document.getElementById("c"+i).checked&&!(a=="s"&&s.sas))document.getElementById(a+i).value=v(k);});}' +
    'function dagit(){var T=Number(v("toplamMik").replace(",",".")),sec=[],top=0;L.forEach(function(s,i){if(document.getElementById("c"+i).checked){sec.push(i);top+=s.kalan;}});' +
    'if(!sec.length||!(T>0)){var r=document.getElementById("sonuc");r.style.color="#b00020";r.textContent="Önce SAT işaretleyin ve faturadaki toplam miktarı yazın.";return;}' +
    'var kalan=T;sec.forEach(function(i,j){var m=j==sec.length-1?kalan:Math.round(T*L[i].kalan/top*1000)/1000;kalan=Math.round((kalan-m)*1000)/1000;document.getElementById("m"+i).value=m;});}' +
    'function kaydet(){var d={tarih:v("tarih"),tur:v("tur"),no:v("no").replace(/\\s+/g,"").toUpperCase(),firma:v("firma"),kdv:v("kdv"),' +
    'genel:v("genel"),aciklama:v("aciklama"),kalem:[]};var uyari=[];L.forEach(function(s,i){if(document.getElementById("c"+i).checked){' +
    'var f=v("f"+i)||v("fiyat");if(s.sfiyat&&Number(f)&&Math.abs(Number(f)/s.sfiyat-1)>0.005)uyari.push(s.sat+" "+s.ciftlik+": fatura "+f+" / SAS "+s.sfiyat);' +
    'd.kalem.push({r:s.r,sat:s.sat,ciftlik:s.ciftlik,mik:v("m"+i),fiyat:f,sas:v("s"+i)||v("sas"),masraf:v("ms"+i)});}});' +
    'if(uyari.length&&!confirm("Birim fiyat SAS fiyatından farklı:\\n"+uyari.join("\\n")+"\\n\\nYine de kaydedilsin mi?"))return;' +
    'var s=document.getElementById("sonuc");s.style.color="#333";s.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){s.style.color="#1f6b3a";s.textContent=m;})' +
    '.withFailureHandler(function(e){s.style.color="#b00020";s.textContent=e.message;document.getElementById("btn").disabled=false;}).faturaDagitKaydet(d);}' +
    'listele();</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(1000).setHeight(780), 'Fatura ile tamamla');
}

function faturaDagitKaydet(d) {
  if (!d.tarih) throw new Error('Fatura tarihi yazılmadı.');
  if (!d.no) throw new Error('Fatura no yazılmadı.');
  if (!d.firma) throw new Error('Firma yazılmadı.');
  var kalem = d.kalem.filter(function (k) { return fmSayi_(k.mik) > 0; });
  if (!kalem.length) throw new Error('Hiçbir SAT işaretlenmedi ya da miktar yazılmadı.');
  kalem.forEach(function (k) {
    if (!(fmSayi_(k.fiyat) > 0)) throw new Error(k.sat + ' / ' + k.ciftlik + ' için birim fiyatı yazılmadı.');
    fmNoKontrol_(fmKod_(k.sas), 'SAS', k.ciftlik);
  });
  if (kalem.length > 1 && !(fmSayi_(d.genel) > 0)) throw new Error('Fatura birden çok SAT\'a bölünüyor: faturanın genel toplamını (KDV dahil) yazın.');
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = fmSatSayfa_(ss), tarih = fmTarih_(d.tarih), kdv = fmSayi_(d.kdv);
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  var toplam = 0, notlar = [];
  try {
    kalem.forEach(function (k) {
      var s = sh.getRange(k.r, 1, 1, FM_SAT_GIRDI_).getValues()[0];
      if (fmKod_(s[0]) !== k.sat || s[3] !== k.ciftlik) throw new Error('SAT TAKİBİ sayfası değişmiş; formu kapatıp yeniden açın.');
      var c = fmCiftlik_(s[3]);
      if (!c) throw new Error('Çiftlik tanınmadı: ' + s[3]);
      var f = ss.getSheetByName(c.sayfa);
      if (!f) throw new Error('Sayfa bulunamadı: ' + c.sayfa);
      var mik = fmSayi_(k.mik), bf = fmSayi_(k.fiyat), r = fmBosSatir_(f), sas = fmKod_(k.sas) || fmKod_(s[8]);
      f.getRange(r, 1, 1, 10).setValues([[tarih, d.tur, k.sat, sas, d.no, d.firma, s[4], mik, bf, kdv]]);
      f.getRange(r, 14, 1, 3).setValues([[d.aciklama, c.uy, s[7] || c.depo]]);
      if (Array.isArray(c.masraf)) f.getRange(r, 17).setValue(k.masraf || c.masraf[0][0]);
      toplam += Math.round(mik * bf * 100) / 100 * (1 + kdv);
      notlar.push(c.ad + ' (' + k.sat + ')');
    });
    var mesaj = 'Kaydedildi: ' + notlar.join(', ') + '. SAT TAKİBİ kendiliğinden güncellenir.';
    if (kalem.length > 1 || fmSayi_(d.genel) > 0) mesaj += fmOrtakEkle_(ss, d, tarih);
    return mesaj + ' Bu faturadan yazılan KDV dahil tutar: ' + fmTl_(toplam);
  } finally { lock.releaseLock(); }
}

/* ---------- SAP listesinden aktarım (ME5A: satınalma talepleri) ----------
 * SAP'den alınan Excel listesi "SAP AKTARIM" sayfasına başlıklarıyla yapıştırılır; menüden aktarılır.
 * SAT + kalem zaten varsa yalnızca boş SAS / SAS fiyatı doldurulur, yoksa yeni SAT kaydı eklenir. */
var FM_SAP_ = 'SAP AKTARIM';
var FM_SAP_BASLIK_ = {
  sat: ['SATINALMA TALEBI', 'STNLM.TALEBI', 'SAT NO', 'SAT', 'TALEP'],
  kalem: ['TALEP KALEMI', 'KALEM', 'KLM'],
  malzeme: ['KISA METIN', 'MALZEME TANIMI', 'MALZEME KISA METNI'],
  miktar: ['TALEP MIKTARI', 'MIKTAR'],
  birim: ['OLCU BIRIMI', 'BIRIM', 'OB'],
  uy: ['URETIM YERI', 'UR.YERI', 'URETIM Y.'],
  depo: ['DEPO YERI', 'DEPO'],
  tarih: ['TALEP TARIHI', 'TESLIMAT TARIHI', 'TARIH'],
  sas: ['SATINALMA SIPARISI', 'SA SPRS', 'SA SPRS.', 'SIPARIS', 'SAS'],
  fiyat: ['NET FIYAT', 'DEGERLEME FIYATI', 'FIYAT']
};
function fmAscii_(x) {
  return String(x || '').replace(/İ/g, 'I').replace(/ı/g, 'i').toUpperCase().replace(/Ş/g, 'S').replace(/Ğ/g, 'G')
    .replace(/Ü/g, 'U').replace(/Ö/g, 'O').replace(/Ç/g, 'C').replace(/\s+/g, ' ').trim();
}
/** Başlık satırından sütunları bulur: önce tam eşleşme, sonra "ile başlar". */
function fmSapSutun_(baslik) {
  var b = baslik.map(fmAscii_), o = {};
  Object.keys(FM_SAP_BASLIK_).forEach(function (k) {
    var adlar = FM_SAP_BASLIK_[k], i = -1;
    adlar.forEach(function (a) { if (i < 0) i = b.indexOf(a); });
    // "ile başlar" yalnızca çok sözcüklü adlarda (ör. "SATINALMA TALEBI (ÖZET)"); tek sözcükler yanlış sütunu tutmasın
    adlar.forEach(function (a) { if (i < 0 && /[ .]/.test(a)) b.forEach(function (x, j) { if (i < 0 && x.indexOf(a) === 0) i = j; }); });
    o[k] = i;
  });
  return o;
}

function sapAktar() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), ui = SpreadsheetApp.getUi(), ap = ss.getSheetByName(FM_SAP_);
  if (!ap || ap.getLastRow() < 2) { ui.alert('SAP AKTARIM sayfası boş. SAP\'den (ME5A) alınan listeyi başlık satırıyla birlikte A1 hücresinden itibaren yapıştırın.'); return; }
  var v = ap.getDataRange().getValues(), c = fmSapSutun_(v[0]);
  var eksik = ['sat', 'malzeme', 'miktar', 'uy'].filter(function (k) { return c[k] < 0; });
  if (eksik.length) { ui.alert('Listede şu sütunlar bulunamadı: ' + eksik.join(', ') + '.\nBulunan başlıklar: ' + v[0].filter(String).join(' | ')); return; }
  var sh = fmSatSayfa_(ss), lock = LockService.getDocumentLock(); lock.waitLock(30000);
  var yeni = 0, guncel = 0, atla = [], tz = Session.getScriptTimeZone();
  try {
    var n = fmSatBos_(sh), mevcut = n > 2 ? sh.getRange(2, 1, n - 2, FM_SAT_GIRDI_).getValues() : [], dizin = {};
    mevcut.forEach(function (m, i) { dizin[fmKod_(m[0]) + '|' + fmKod_(m[1]) + '|' + m[3]] = i + 2; });
    var ekle = [];
    for (var i = 1; i < v.length; i++) {
      var r = v[i], sat = fmKod_(r[c.sat]);
      if (!sat) continue;
      if (!/^2\d+$/.test(sat)) { atla.push('satır ' + (i + 1) + ': ' + sat + ' SAT numarası değil'); continue; }
      var depo = c.depo >= 0 ? fmKod_(r[c.depo]) : '', cf = fmCiftlikKoddan_(r[c.uy], depo);
      if (!cf) { atla.push('satır ' + (i + 1) + ': üretim yeri ' + r[c.uy] + (depo ? ' / depo ' + depo : '') + ' tanınmadı'); continue; }
      var kalem = c.kalem >= 0 ? fmKod_(r[c.kalem]) : '', sas = c.sas >= 0 ? fmKod_(r[c.sas]) : '';
      if (sas && !/^3\d+$/.test(sas)) sas = '';
      var fiyat = c.fiyat >= 0 ? fmSayi_(r[c.fiyat]) : 0, key = sat + '|' + kalem + '|' + cf.ad;
      if (dizin[key]) {
        var row = dizin[key], s = sh.getRange(row, 9, 1, 2).getValues()[0], deg = false;
        if (sas && !fmKod_(s[0])) { s[0] = sas; deg = true; }
        if (fiyat > 0 && !fmSayi_(s[1])) { s[1] = fiyat; deg = true; }
        if (deg) { sh.getRange(row, 9, 1, 2).setValues([s]); guncel++; }
        continue;
      }
      var t = c.tarih >= 0 ? r[c.tarih] : '';
      if (!(t instanceof Date)) { var m = /^(\d{2})\.(\d{2})\.(\d{4})/.exec(String(t)); t = m ? new Date(+m[3], +m[2] - 1, +m[1]) : ''; }
      ekle.push([sat, kalem, t, cf.ad, String(r[c.malzeme]).trim(), fmSayi_(r[c.miktar]), c.birim >= 0 ? String(r[c.birim]).trim() : '',
        depo || cf.depo, sas, fiyat > 0 ? fiyat : '']);
      dizin[key] = -1; yeni++;
    }
    if (ekle.length) sh.getRange(fmSatBos_(sh), 1, ekle.length, FM_SAT_GIRDI_).setValues(ekle);
    SpreadsheetApp.flush();
  } finally { lock.releaseLock(); }
  ui.alert('SAP listesi aktarıldı: ' + yeni + ' yeni SAT kaydı, ' + guncel + ' kayıtta SAS / fiyat tamamlandı.' +
    (atla.length ? '\n\nAktarılmayan ' + atla.length + ' satır:\n' + atla.slice(0, 15).join('\n') + (atla.length > 15 ? '\n…' : '') : '') +
    '\n\nAktarılan liste SAP AKTARIM sayfasında duruyor; isterseniz silebilirsiniz.');
}
