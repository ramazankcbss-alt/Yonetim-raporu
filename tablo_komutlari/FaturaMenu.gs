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
    .addItem('Fatura gir', 'faturaFormuAc')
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
    if (paylar.length > 1 || fmSayi_(d.genel) > 0) {
      var o = ss.getSheetByName('ORTAK FATURALAR');
      if (o) {
        var n = Math.max(o.getLastRow(), 2), a = o.getRange(2, 1, n - 1, 1).getValues(), var_ = false, bos = 2;
        for (var i = 0; i < a.length; i++) { if (String(a[i][0]).replace(/\s+/g, '').toUpperCase() === d.no) var_ = true; if (a[i][0] !== '') bos = i + 3; }
        if (!var_) o.getRange(bos, 1, 1, 4).setValues([[d.no, d.firma, tarih, fmSayi_(d.genel)]]);
        SpreadsheetApp.flush();
        mesaj += ' Ortak fatura kontrolü: ORTAK FATURALAR sayfasında DURUM sütununa bakın (faturanın başka kalemi varsa onu da aynı fatura no ile girin).';
      }
    }
    return 'Kaydedildi. ' + mesaj + ' Bu kalemin KDV dahil tutarı: ' + toplam.toLocaleString('tr-TR', { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + ' ₺';
  } finally { lock.releaseLock(); }
}
