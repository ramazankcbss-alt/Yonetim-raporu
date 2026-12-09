/**
 * Rasyon ve yem tüketimi şablonları – "Yönetici İşlemleri › Bu ayın dosyasını oluştur".
 * Şablondan seçilen ayın kopyasını doğru adla (ör. "ŞEKERSÜT OCAK AYI RASYON 2027") şablonla aynı klasörde açar.
 * Uygulama aylık dosyaları adından bulduğu için ad elle yazılmaz. Menü yalnızca şablonda görünür, aylık kopyada görünmez.
 * KVKK: yalnızca dosya kopyalanır; kişi bilgisi okunmaz ve dışarıya veri gönderilmez.
 */
var AK_AYLAR_ = ['OCAK', 'ŞUBAT', 'MART', 'NİSAN', 'MAYIS', 'HAZİRAN', 'TEMMUZ', 'AĞUSTOS', 'EYLÜL', 'EKİM', 'KASIM', 'ARALIK'];

function onOpen() {
  if (!akSablon_(SpreadsheetApp.getActiveSpreadsheet().getName())) return;
  SpreadsheetApp.getUi().createMenu('Yönetici İşlemleri')
    .addItem('Bu ayın dosyasını oluştur', 'ayKopyaAc')
    .addToUi();
}

/** "ŞEKERSÜT RASYON ŞABLONU 2027 (taslak …)" → { ciftlik: 'ŞEKERSÜT', tur: 'RASYON', yil: 2027 }; şablon değilse null. */
function akSablon_(ad) {
  var m = /^(.+?)\s+(RASYON|YEM TÜKETİMİ)\s+ŞABLONU\s+(20\d\d)/.exec(String(ad).trim());
  return m ? { ciftlik: m[1].trim(), tur: m[2], yil: +m[3] } : null;
}

function ayKopyaAc() {
  var s = akSablon_(SpreadsheetApp.getActiveSpreadsheet().getName());
  if (!s) return;
  var simdi = new Date(), ay = simdi.getFullYear() < s.yil ? 0 : simdi.getMonth();
  var sec = AK_AYLAR_.map(function (a, i) { return '<option value="' + i + '"' + (i === ay ? ' selected' : '') + '>' + a + '</option>'; }).join('');
  var html = '<div style="font-family:sans-serif;font-size:14px;line-height:1.6">' +
    '<p>' + s.ciftlik + ' · ' + s.tur + ' · ' + s.yil + '</p>' +
    '<p><label>Ay: <select id="ay">' + sec + '</select></label></p>' +
    '<p id="ad" style="color:#3D7A55;font-weight:600"></p>' +
    '<p><button id="b" style="background:#3D7A55;color:#fff;border:0;padding:8px 16px;border-radius:6px">Oluştur</button></p>' +
    '<p id="sonuc"></p></div>' +
    '<script>var A=' + JSON.stringify(AK_AYLAR_) + ',S=' + JSON.stringify(s) + ',e=function(i){return document.getElementById(i)};' +
    'function ad(){return S.ciftlik+" "+A[+e("ay").value]+" AYI "+S.tur+" "+S.yil;}' +
    'function g(){e("ad").textContent="Dosya adı: "+ad();}e("ay").onchange=g;g();' +
    'e("b").onclick=function(){e("b").disabled=true;e("sonuc").textContent="Oluşturuluyor…";' +
    'google.script.run.withSuccessHandler(function(r){e("sonuc").innerHTML=r.mesaj+(r.url?\' <a target="_blank" href="\'+r.url+\'">Dosyayı aç</a>\':"");e("b").disabled=false;})' +
    '.withFailureHandler(function(x){e("sonuc").textContent="Oluşturulamadı: "+x.message;e("b").disabled=false;}).ayKopyaOlustur(+e("ay").value);};</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(420).setHeight(260), 'Bu ayın dosyasını oluştur');
}

/** Seçilen ayın kopyasını şablonun klasöründe açar; aynı adlı dosya varsa yenisini açmaz. */
function ayKopyaOlustur(ay) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), s = akSablon_(ss.getName());
  if (!s || !(ay >= 0 && ay < 12)) throw new Error('Şablon ya da ay tanınmadı.');
  var ad = s.ciftlik + ' ' + AK_AYLAR_[ay] + ' AYI ' + s.tur + ' ' + s.yil;
  var dosya = DriveApp.getFileById(ss.getId()), it = dosya.getParents(), klasor = it.hasNext() ? it.next() : DriveApp.getRootFolder();
  var var_ = klasor.getFilesByName(ad);
  while (var_.hasNext()) {
    var f = var_.next();
    if (!f.isTrashed()) return { mesaj: '"' + ad + '" zaten var; yenisi açılmadı.', url: f.getUrl() };
  }
  var kopya = dosya.makeCopy(ad, klasor);
  return { mesaj: '"' + ad + '" oluşturuldu.', url: kopya.getUrl() };
}
