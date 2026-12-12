/**
 * Fatura İşlemleri menüsü (2027 Çiftlikler İş Birimi Gelen Fatura Raporları). Dosyayı fatura sorumlusu doldurur.
 * FATURA TAKİBİ, satın alma dosyasında MIGO'su yapılan talepleri (gizli KAYNAK sayfası) gösterir.
 * 1. akış – Fatura gir (talepten): faturası beklenen talepler seçilir; fatura ve SAS birim fiyatı yazılır; kalem ilgili
 *   çiftlik sayfasına SAT, SAS, MIGO ve talep no ile yazılır. Fiyat farkı ya da fazla miktar kayıttan önce onay ister.
 * 2. akış – Fatura gir (talepsiz): fatura önce girilir, SAT / SAS boş kalabilir. Talep MIGO ile geldiğinde
 *   "Talepleri eşleştir" fatura no ve çiftlikten eşleştirip SAT, SAS, talep no ve MIGO'yu satıra yazar.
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
    .addItem('Fatura gir – 1. akış (talepten, MIGO yapılanlar)', 'fmTalepFaturaAc')
    .addItem('Fatura gir – 2. akış / talepsiz (SAT-SAS sonra)', 'faturaFormuAc')
    .addSeparator()
    .addItem('Talepleri eşleştir (2. akış)', 'fmEslestirMenu')
    .addItem('Fatura bekleyen talepleri göster', 'fmFaturaTakibi')
    .addItem('SAT / SAS bekleyen faturaları göster', 'fmBekleyenler')
    .addSeparator()
    .addItem('Otomatik eşleştirmeyi kur (bir kez, dosya sahibi)', 'fmOtomatikKur')
    .addToUi();
}

/** Diğer sayfalar gizlidir; her şey AYLIK GÖRÜNÜM sayfasında D1'deki görünüm seçimiyle izlenir. */
function fmGorunum_(g) {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('AYLIK GÖRÜNÜM');
  if (!sh) return;
  sh.getRange('D1').setValue(g);
  sh.activate();
}

function fmFaturaTakibi() { fmGorunum_('Fatura takibi (MIGO yapılan talepler)'); }

function fmBekleyenler() { fmGorunum_('SAT / SAS bekleyen faturalar'); }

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
    '<div id="sasFiyatKutu"><label>SAS birim fiyatı (varsa)</label><input id="sasFiyat" type="number" step="any" min="0"></div>' +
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
    'function degis(){var t=document.getElementById("sekil").value=="tutar";document.getElementById("fiyatKutu").style.display=t?"none":"block";document.getElementById("sasFiyatKutu").style.display=t?"none":"block";' +
    'document.getElementById("mikBaslik").textContent=t?"Tutar (KDV hariç)":"Miktar";}' +
    'function v(id){var e=document.getElementById(id);return e?e.value.trim():"";}' +
    'function ortak(k){var g=v(k+"G");for(var i=0;i<N;i++){document.getElementById(k+i).value=g;}}' +
    'function esitBol(){var T=Number(v("toplamMik").replace(",",".")),s=[],top=0;for(var i=0;i<N;i++){var x=Number(v("mik"+i));if(x>0){s.push(i);top+=x;}}' +
    'if(!s.length||!(T>0)){var r=document.getElementById("sonuc");r.style.color="#b00020";r.textContent="Önce ilgili çiftliklere oran yazın ve faturadaki toplam miktarı girin.";return;}' +
    'var kalan=T;s.forEach(function(i,j){var m=j==s.length-1?kalan:Math.round(T*Number(v("mik"+i))/top*1000)/1000;kalan=Math.round((kalan-m)*1000)/1000;document.getElementById("mik"+i).value=m;});}' +
    'function kaydet(){var d={tarih:v("tarih"),tur:v("tur"),no:v("no").replace(/\\s+/g,"").toUpperCase(),firma:v("firma"),icerik:v("icerik"),' +
    'sekil:v("sekil"),fiyat:v("fiyat"),sasFiyat:v("sasFiyat"),kdv:v("kdv"),genel:v("genel"),aciklama:v("aciklama"),pay:[]};' +
    'for(var i=0;i<N;i++){d.pay.push({sat:v("sat"+i),sas:v("sas"+i),mik:v("mik"+i),depo:v("depo"+i),masraf:v("mas"+i)});}' +
    'var s=document.getElementById("sonuc");s.style.color="#333";s.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){s.style.color="#1f6b3a";s.textContent=m;document.getElementById("btn").disabled=false;' +
    '["icerik","fiyat","sasFiyat","genel","aciklama","toplamMik"].forEach(function(x){document.getElementById(x).value="";});' +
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
      if (!tutar && fmSayi_(d.sasFiyat) > 0) sh.getRange(r, 21).setValue(fmSayi_(d.sasFiyat));
      toplam += Math.round(mik * bf * 100) / 100 * (1 + kdv);
    });
    var mesaj = paylar.map(function (x) { return x.c.ad; }).join(', ') + ' sayfasına yazıldı.';
    if (paylar.length > 1 || fmSayi_(d.genel) > 0) mesaj += fmOrtakEkle_(ss, d, tarih);
    if (eksik) mesaj += ' SAS yazılmayan satır SAT-SAS BEKLEYENLER sayfasında görünür; talep MIGO ile gelince "Talepleri eşleştir" doldurur.';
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

function fmTarih_(s) { var p = String(s).split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); }
function fmCiftlik_(ad) { return FM_CIFTLIK_.filter(function (x) { return x.ad === ad; })[0]; }

/* ---------- Fatura gir (talepten): FATURA TAKİBİ'ndeki MIGO yapılmış talepler ---------- */
var FM_TAKIP_ = 'FATURA TAKİBİ';
var FM_STIL_ = '<style>body{font-family:Arial;font-size:13px;margin:8px}label{display:block;margin-top:8px;font-weight:bold}' +
  'input,select{width:100%;padding:5px;box-sizing:border-box;font-size:13px}input[type=checkbox]{width:auto}' +
  'table{width:100%;border-collapse:collapse;margin-top:6px}td,th{border:1px solid #ccc;padding:3px;font-size:12px;vertical-align:top}' +
  'th{background:#3d7a55;color:#fff;position:sticky;top:0}.iki{display:flex;gap:8px}.iki>div{flex:1}.liste{max-height:220px;overflow:auto;border:1px solid #ccc}' +
  '.liste label{font-weight:normal;margin:0;padding:4px;border-bottom:1px solid #eee}.uyari{background:#fde2e2;padding:6px;margin-top:8px;display:none}' +
  'button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}' +
  '#sonuc{margin-top:10px;font-weight:bold}.not{color:#555;font-size:12px}</style>';

/** Talep no → çiftlik sayfalarına yazılmış toplam fatura miktarı. */
function fmFaturalanan_(ss) {
  var m = {};
  FM_CIFTLIK_.forEach(function (c) {
    var sh = ss.getSheetByName(c.sayfa);
    if (!sh || sh.getLastRow() < 2) return;
    sh.getRange(2, 1, sh.getLastRow() - 1, 19).getValues().forEach(function (r) {
      var t = String(r[18]).trim();
      if (t) m[t] = (m[t] || 0) + fmSayi_(r[7]);
    });
  });
  return m;
}

function fmTalepler_(ss) {
  var sh = ss.getSheetByName(FM_TAKIP_), son = sh ? sh.getLastRow() : 0;
  if (son < 2) return [];
  var fat = fmFaturalanan_(ss);
  return sh.getRange(2, 1, son - 1, 32).getValues().filter(function (r) {
    return /^T-\d+$/.test(String(r[0]).trim()) && String(r[1]).indexOf('Kapandı') !== 0 && r[2] !== 'İptal';
  }).map(function (r) {
    var no = String(r[0]).trim(), mik = fmSayi_(r[5]), f = fat[no] || 0;
    return { no: no, durum: String(r[1]), birim: String(r[3]), malzeme: String(r[4]), miktar: mik, olcu: String(r[6]),
      ted: String(r[16]), sas: fmKod_(r[17]), sat: fmKod_(r[19]), migo: fmKod_(r[22]), sutEt: String(r[24]),
      faturalanan: f, kalan: Math.max(Math.round((mik - f) * 1000) / 1000, 0) };
  }).filter(function (x) { return x.kalan > 0; });
}

function fmTalepFaturaAc() {
  var D = { talep: fmTalepler_(SpreadsheetApp.getActiveSpreadsheet()), birim: FM_CIFTLIK_.map(function (c) { return c.ad; }) };
  var html = FM_STIL_ +
    '<div class="iki"><div><label>Çiftlik (süzmek için)</label><select id="birim" onchange="listele()"><option value="">Tümü</option></select></div></div>' +
    '<label>Faturası beklenen talepler (faturadaki kalemleri işaretleyin)</label><div id="liste" class="liste"></div>' +
    '<div class="iki"><div><label>Fatura tarihi</label><input id="tarih" type="date"></div>' +
    '<div><label>Fatura türü</label><select id="tur"><option>E-fatura</option><option>E-arşiv</option><option>Kağıt fatura</option>' +
    '<option>E-serbest meslek makbuzu</option><option>Gider pusulası</option><option>Müstahsil makbuzu</option></select></div>' +
    '<div><label>Fatura no</label><input id="no" placeholder="ör. DRN2027000000001"></div></div>' +
    '<div class="iki"><div><label>Firma</label><input id="firma"></div>' +
    '<div><label>KDV</label><select id="kdv"><option value="0.2">%20</option><option value="0.1">%10</option><option value="0.01">%1</option><option value="0">%0</option></select></div></div>' +
    '<label>Kalemler</label><table><thead><tr><th>Talep</th><th>Malzeme / iş</th><th style="width:16%">Miktar</th><th style="width:18%">Fatura birim fiyatı (KDV hariç)</th><th style="width:18%">SAS birim fiyatı (KDV hariç)</th></tr></thead><tbody id="kalem"></tbody></table>' +
    '<div class="not">Miktar faturadaki miktar, birim fiyat faturadaki KDV hariç birim fiyattır. Kalan miktar kutuya kendiliğinden gelir; SAS birim fiyatını SAS belgesinden yazın.</div>' +
    '<label>Faturanın genel toplamı (KDV dahil – fatura birden çok çiftliğe bölünüyorsa)</label><input id="genel" type="number" step="any" min="0">' +
    '<label>Açıklama</label><input id="aciklama">' +
    '<div class="uyari" id="uyari"></div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var D=' + JSON.stringify(D).replace(/</g, '\\u003c') + ',onay=false;' +
    'function v(id){var e=document.getElementById(id);return e?String(e.value).trim():"";}' +
    'function sonuc(m,h){var s=document.getElementById("sonuc");s.style.color=h?"#b00020":"#1f6b3a";s.textContent=m;}' +
    'D.birim.forEach(function(b){document.getElementById("birim").add(new Option(b,b));});' +
    'function t(no){return D.talep.filter(function(x){return x.no==no;})[0];}' +
    'function listele(){var b=v("birim"),l=document.getElementById("liste");l.innerHTML="";var tt=D.talep.filter(function(x){return !b||x.birim==b;});' +
    'if(!tt.length){l.textContent="Faturası beklenen talep yok.";secim();return;}' +
    'tt.forEach(function(x){var e=document.createElement("label"),c=document.createElement("input");c.type="checkbox";c.value=x.no;c.onchange=secim;e.appendChild(c);' +
    'e.appendChild(document.createTextNode(" "+x.no+" · "+x.birim+" · "+x.malzeme+" · kalan "+x.kalan+" / "+x.miktar+" "+x.olcu+" · "+x.ted+" · SAS "+x.sas+" · MIGO "+x.migo));l.appendChild(e);});secim();}' +
    'function secili(){return [].map.call(document.querySelectorAll("#liste input:checked"),function(c){return t(c.value);});}' +
    'function secim(){onay=false;document.getElementById("uyari").style.display="none";var tb=document.getElementById("kalem"),eski={};' +
    '[].forEach.call(tb.querySelectorAll("tr"),function(r){eski[r.dataset.no]=[r.querySelector(".m").value,r.querySelector(".f").value,r.querySelector(".s").value];});tb.innerHTML="";' +
    'secili().forEach(function(x){var r=tb.insertRow();r.dataset.no=x.no;r.insertCell().textContent=x.no;r.insertCell().textContent=x.malzeme+" ("+x.olcu+")";' +
    'var m=document.createElement("input");m.type="number";m.step="any";m.min="0";m.className="m";m.value=eski[x.no]?eski[x.no][0]:x.kalan;r.insertCell().appendChild(m);' +
    'var f=document.createElement("input");f.type="number";f.step="any";f.min="0";f.className="f";f.value=eski[x.no]?eski[x.no][1]:"";r.insertCell().appendChild(f);' +
    'var p=document.createElement("input");p.type="number";p.step="any";p.min="0";p.className="s";p.value=eski[x.no]?eski[x.no][2]:"";r.insertCell().appendChild(p);});var s=secili();if(s.length&&!v("firma"))document.getElementById("firma").value=s[0].ted;}' +
    'function kaydet(){var s=secili();if(!s.length){sonuc("En az bir talep işaretleyin.",1);return;}' +
    'var d={tarih:v("tarih"),tur:v("tur"),no:v("no").replace(/\\s+/g,"").toUpperCase(),firma:v("firma"),kdv:v("kdv"),genel:v("genel"),aciklama:v("aciklama"),onay:onay,kalem:[]};' +
    '[].forEach.call(document.querySelectorAll("#kalem tr"),function(r){d.kalem.push({no:r.dataset.no,mik:Number(r.querySelector(".m").value),fiyat:Number(r.querySelector(".f").value),sas:Number(r.querySelector(".s").value)});});' +
    'var h=!d.tarih?"Fatura tarihini girin.":!d.no?"Fatura no yazın.":!d.firma?"Firma yazın.":d.kalem.some(function(k){return !(k.mik>0)||!(k.fiyat>0)||!(k.sas>0);})?"Her kalem için miktar, fatura birim fiyatı ve SAS birim fiyatı yazın.":"";' +
    'if(h){sonuc(h,1);return;}' +
    'var fark=d.kalem.filter(function(k){return Math.abs(k.fiyat-k.sas)>0.00001;}).map(function(k){return k.no+" (fatura "+k.fiyat+", SAS "+k.sas+")";});' +
    'var fazla=d.kalem.filter(function(k){return k.mik>t(k.no).kalan+0.0001;}).map(function(k){return k.no+" (kalan "+t(k.no).kalan+", fatura "+k.mik+")";});' +
    'if((fark.length||fazla.length)&&!onay){var u=document.getElementById("uyari");u.style.display="block";' +
    'u.textContent=(fark.length?"Fatura fiyatı SAS fiyatından farklı: "+fark.join(", ")+". ":"")+(fazla.length?"Faturalanan miktar kalan miktarı aşıyor: "+fazla.join(", ")+". ":"")+"Doğruysa Kaydet\'e yeniden basın.";' +
    'onay=true;sonuc("Kontrol edip yeniden Kaydet\'e basın.",1);return;}d.onay=true;' +
    'document.getElementById("btn").disabled=true;sonuc("Kaydediliyor…");' +
    'google.script.run.withSuccessHandler(function(m){sonuc(m);setTimeout(function(){google.script.host.close();},3500);})' +
    '.withFailureHandler(function(e){document.getElementById("btn").disabled=false;sonuc(e.message,1);}).fmTalepFaturaKaydet(d);}' +
    'listele();</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(860).setHeight(760), 'Fatura gir (talepten)');
}

function fmTalepFaturaKaydet(d) {
  if (!d.tarih || !d.no || !d.firma) throw new Error('Fatura tarihi, fatura no ve firma yazılmalı.');
  if (!d.kalem || !d.kalem.length) throw new Error('Kalem seçilmedi.');
  var ss = SpreadsheetApp.getActiveSpreadsheet(), kdv = fmSayi_(d.kdv), tarih = fmTarih_(d.tarih);
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    var talepler = {}, toplam = 0, ciftlikler = {};
    fmTalepler_(ss).forEach(function (x) { talepler[x.no] = x; });
    var satirlar = d.kalem.map(function (k) {
      var x = talepler[k.no];
      if (!x) throw new Error(k.no + ': faturası beklenen talepler arasında yok; formu kapatıp yeniden açın.');
      if (!(fmSayi_(k.mik) > 0) || !(fmSayi_(k.fiyat) > 0) || !(fmSayi_(k.sas) > 0)) throw new Error(k.no + ': miktar, fatura birim fiyatı ve SAS birim fiyatı yazılmalı.');
      var c = fmCiftlik_(x.birim);
      if (!c) throw new Error(k.no + ': ' + x.birim + ' için fatura sayfası tanımlı değil.');
      if (!d.onay && (Math.abs(fmSayi_(k.fiyat) - fmSayi_(k.sas)) > 0.00001 || fmSayi_(k.mik) > x.kalan + 0.0001))
        throw new Error(k.no + ': fiyat ya da miktar farkı onaylanmadı.');
      var sh = ss.getSheetByName(c.sayfa);
      if (!sh) throw new Error('Sayfa bulunamadı: ' + c.sayfa);
      if (sh.getLastRow() > 1 && sh.getRange(2, 5, sh.getLastRow() - 1, 15).getValues().some(function (r) {
        return fmKod_(r[0]).toUpperCase() === d.no && String(r[14]).trim() === k.no;
      })) throw new Error(k.no + ': ' + d.no + ' numaralı fatura bu talep için zaten girilmiş.');
      var masraf = '';
      if (Array.isArray(c.masraf)) {
        var m = c.masraf.filter(function (y) { return y[1] === x.sutEt; })[0];
        if (!m) throw new Error(k.no + ': ' + c.ad + ' için süt / et seçimi talepte yok.');
        masraf = m[0];
      }
      ciftlikler[c.ad] = 1;
      toplam += Math.round(fmSayi_(k.mik) * fmSayi_(k.fiyat) * 100) / 100 * (1 + kdv);
      return { sh: sh, c: c, x: x, mik: fmSayi_(k.mik), fiyat: fmSayi_(k.fiyat), sas: fmSayi_(k.sas), masraf: masraf };
    });
    if (Object.keys(ciftlikler).length > 1 && !(fmSayi_(d.genel) > 0)) throw new Error('Fatura birden çok çiftliğe bölünüyor: faturanın genel toplamını (KDV dahil) yazın.');
    satirlar.forEach(function (y) {
      var r = fmBosSatir_(y.sh);
      y.sh.getRange(r, 1, 1, 10).setValues([[tarih, d.tur, y.x.sat, y.x.sas, d.no, d.firma, y.x.malzeme, y.mik, y.fiyat, kdv]]);
      y.sh.getRange(r, 14, 1, 3).setValues([[d.aciklama, y.c.uy, y.c.depo]]);
      if (y.masraf) y.sh.getRange(r, 17).setValue(y.masraf);
      y.sh.getRange(r, 19, 1, 3).setValues([[y.x.no, y.x.migo, y.sas]]);
    });
    var mesaj = '';
    if (Object.keys(ciftlikler).length > 1 || fmSayi_(d.genel) > 0) mesaj = fmOrtakEkle_(ss, { no: d.no, firma: d.firma, genel: d.genel }, tarih);
    return 'Kaydedildi: ' + satirlar.map(function (y) { return y.x.no + ' → ' + y.c.ad; }).join(', ') + '. KDV dahil tutar: ' + fmTl_(toplam) + '.' + mesaj;
  } finally { lock.releaseLock(); }
}

/* ---------- 2. akış: fatura önce girildi, talep MIGO ile sonradan geldi → fatura no + çiftlikten eşleştir ---------- */
function fmNo_(x) { return String(x || '').replace(/\s+/g, '').toUpperCase(); }

/** Talep no'su boş çiftlik satırlarını, FATURA TAKİBİ'nde aynı fatura no ve çiftliğe sahip taleple eşleştirir. */
function fmEslestir() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), tk = ss.getSheetByName(FM_TAKIP_);
  if (!tk || tk.getLastRow() < 2) return 0;
  var kullanilan = fmFaturalanan_(ss), aday = {};
  tk.getRange(2, 1, tk.getLastRow() - 1, 32).getValues().forEach(function (r) {
    var no = String(r[0]).trim(), fno = fmNo_(r[31]);
    if (!/^T-\d+$/.test(no) || !fno || kullanilan[no] !== undefined) return;
    var k = fno + '|' + String(r[3]).trim();
    (aday[k] = aday[k] || []).push({ no: no, sat: fmKod_(r[19]), sas: fmKod_(r[17]), migo: fmKod_(r[22]) });
  });
  if (!Object.keys(aday).length) return 0;
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  var n = 0;
  try {
    FM_CIFTLIK_.forEach(function (c) {
      var sh = ss.getSheetByName(c.sayfa);
      if (!sh || sh.getLastRow() < 2) return;
      var v = sh.getRange(2, 1, sh.getLastRow() - 1, 20).getValues();
      v.forEach(function (r, i) {
        if (String(r[18]).trim() || !fmNo_(r[4])) return;
        var l = aday[fmNo_(r[4]) + '|' + c.ad];
        if (!l || !l.length) return;
        var x = l.shift(), sat = fmKod_(r[2]) || x.sat, sas = fmKod_(r[3]) || x.sas;
        sh.getRange(i + 2, 3, 1, 2).setValues([[sat, sas]]);
        sh.getRange(i + 2, 19, 1, 2).setValues([[x.no, x.migo]]);
        n++;
      });
    });
  } finally { lock.releaseLock(); }
  return n;
}

function fmEslestirMenu() {
  var n = fmEslestir();
  SpreadsheetApp.getUi().alert(n ? n + ' fatura satırı taleple eşleştirildi; SAT, SAS, talep no ve MIGO yazıldı.' : 'Eşleştirilecek yeni kayıt yok. (Satın alma dosyasında talebe fatura no girilmiş ve MIGO yapılmış olmalı.)');
}

/** Eski tetikleyicileri siler, eşleştirmeyi 5 dakikada bir çalıştıran tetikleyiciyi kurar. */
function fmOtomatikKur() {
  ScriptApp.getProjectTriggers().forEach(function (t) { ScriptApp.deleteTrigger(t); });
  ScriptApp.newTrigger('fmEslestir').timeBased().everyMinutes(5).create();
  SpreadsheetApp.getUi().alert('Otomatik eşleştirme kuruldu: 5 dakikada bir çalışır.');
}
