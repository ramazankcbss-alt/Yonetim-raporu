/**
 * Fatura İşlemleri menüsü (2027 Çiftlikler İş Birimi Gelen Fatura Raporları).
 * Akış: fatura gelir, rapora girilir; SAT ve SAS biliniyorsa yazılır, bilinmiyorsa sonradan ilgili satıra eklenir.
 * Form, faturayı çiftliklere miktar ya da tutar oranında böler; depo yeri ve masraf yeri çiftliğe göre gelir.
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
    .addItem('Fatura gir', 'faturaFormuAc')
    .addItem('SAT / SAS bekleyenleri göster', 'fmBekleyenler')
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
