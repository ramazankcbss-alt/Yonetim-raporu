/**
 * Tarım ve Hayvancılık Operasyon Takip – formlar.
 * Kayıt gir, kayıt güncelle / cevap yaz, iki aşamalı değerlendirme, kritik olay bildir.
 * Değerlendirme iki aşamalıdır: Listeler!K3'teki kişi ilk değerlendirmeyi, Listeler!K2'deki kişi son onayı verir
 * (sütunlar başlığı "DEĞERLENDİRMESİ" ve "ONAYI" ile biten sütunlardır).
 * "Yalnızca yönetim arasında kalsın" seçilen kayıtlar ortak dosyaya değil, yalnızca bu iki kişiye açık
 * yönetim görüşmeleri dosyasına yazılır (dosya kimliği belge özelliklerinde tutulur, kodda yoktur);
 * o dosyaya erişimi olmayanlara bu seçenek görünmez.
 * Yalnızca bu iki tabloya yazar; dışarıya veri göndermez.
 */
var OT_IS_ = 'İŞ TAKİP';
var OT_KRITIK_ = 'KRİTİK OLAYLAR';
var OT_KAPALI_ = ['Kapandı', 'İptal', 'Bilgi verildi'];

var OT_STIL_ = '<style>body{font-family:Arial;font-size:13px;margin:8px}label{display:block;margin-top:8px;font-weight:bold}' +
  'input,select,textarea{width:100%;padding:5px;box-sizing:border-box;font-size:13px}input[type=checkbox],input[type=radio]{width:auto}' +
  'textarea{height:70px}table{width:100%;border-collapse:collapse;margin-top:6px}td,th{border:1px solid #ccc;padding:3px;font-size:12px;vertical-align:top}' +
  'th{background:#3d7a55;color:#fff;position:sticky;top:0}.iki{display:flex;gap:8px}.iki>div{flex:1}' +
  'button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}' +
  '#sonuc{margin-top:10px;font-weight:bold}.not{color:#555;font-size:12px}.gizli{background:#fff4d6;padding:6px;margin-top:8px}</style>';

/* ---------- ortak ---------- */
function otMenuEkle_(menu) {
  menu.addItem('Kayıt gir', 'otKayitFormu')
    .addItem('Kayıt güncelle / cevap yaz', 'otGuncelleFormu')
    .addItem('Değerlendir / onayla', 'otDegerlendirmeFormu')
    .addItem('Kritik olay bildir', 'otKritikFormu');
  // Bağlantı kurulduktan sonra menüde gösterilmez.
  var p = PropertiesService.getDocumentProperties();
  if (!p.getProperty('GIZLI_DOSYA')) {
    menu.addSeparator().addItem('Yönetim görüşmeleri dosyasını bağla (bir kez, dosya sahibi)', 'otGizliBagla');
  }
  if (!p.getProperty('ODEME_AKTARIM')) {
    menu.addSeparator().addItem('Ödeme takibine otomatik aktarımı kur (bir kez, dosya sahibi)', 'odemeAktarimiKur');
  }
  return menu;
}

function otSutun_(sh) {
  var b = sh.getRange(1, 1, 1, sh.getLastColumn()).getValues()[0], m = {};
  b.forEach(function (x, i) { if (x) m[String(x).trim()] = i + 1; });
  return m;
}
function otListe_(sh, a1) { return sh.getRange(a1).getValues().map(function (r) { return r[0]; }).filter(String); }
function otJson_(x) { return JSON.stringify(x).replace(/</g, '\\u003c'); }
function otTarih_(s) { if (!s) return ''; var p = String(s).split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); }
function otBugun_() { var d = new Date(); return new Date(d.getFullYear(), d.getMonth(), d.getDate()); }
function otGoster_(d) { return d instanceof Date ? Utilities.formatDate(d, Session.getScriptTimeZone(), 'dd.MM.yyyy') : String(d || ''); }

function otGizli_() {
  var id = PropertiesService.getDocumentProperties().getProperty('GIZLI_DOSYA');
  if (!id) return null;
  try { return SpreadsheetApp.openById(id).getSheets()[0]; } catch (e) { return null; }
}

function otGizliBagla() {
  var ui = SpreadsheetApp.getUi();
  if (otGizli_()) { ui.alert('Yönetim görüşmeleri dosyası zaten bağlı.'); return; }
  var c = ui.prompt('Yönetim görüşmeleri dosyası', 'Dosyanın bağlantısını ya da kimliğini yapıştırın:', ui.ButtonSet.OK_CANCEL);
  if (c.getSelectedButton() !== ui.Button.OK) return;
  var m = /[-\w]{25,}/.exec(c.getResponseText());
  if (!m) { ui.alert('Geçerli bir dosya bağlantısı bulunamadı.'); return; }
  try { SpreadsheetApp.openById(m[0]); } catch (e) { ui.alert('Dosya açılamadı; erişiminizi kontrol edin.'); return; }
  PropertiesService.getDocumentProperties().setProperty('GIZLI_DOSYA', m[0]);
  ui.alert('Bağlandı.');
}

/** Listeler!K2 = son onay veren, K3 = ilk değerlendiren. */
function otYonetim_() {
  var L = SpreadsheetApp.getActiveSpreadsheet().getSheetByName('Listeler');
  return { son: String(L.getRange('K2').getValue()), ilk: String(L.getRange('K3').getValue()) };
}
function otDegSutun_(s) {
  var o = {};
  Object.keys(s).forEach(function (k) { if (/DEĞERLENDİRMESİ$/.test(k)) o.ilk = s[k]; if (/ ONAYI$/.test(k)) o.son = s[k]; });
  return o;
}

/** Son dolu satırdan sonraki satır (verilen sütuna göre; formül sütunları dikkate alınmaz). */
function otBosSatir_(sh, sutun) {
  var n = sh.getLastRow();
  if (n < 2) return 2;
  var v = sh.getRange(2, sutun, n - 1, 1).getValues();
  for (var i = v.length - 1; i >= 0; i--) if (v[i][0] !== '') return i + 3;
  return 2;
}

function otVeri_() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), L = ss.getSheetByName('Listeler');
  var mat = L.getRange('H2:N300').getValues().filter(function (r) { return r[0] && r[1]; })
    .map(function (r) { return [r[0], r[1], r[5], r[6]]; });
  return {
    birim: otListe_(L, 'A2:A30'), konu: otListe_(L, 'B2:B40'), tur: otListe_(L, 'C2:C15'),
    durum: otListe_(L, 'D2:D15'), sorumlu: otListe_(L, 'E2:E40'), olay: otListe_(L, 'F2:F30'),
    kisi: otListe_(L, 'K2:K15'), mat: mat, gizli: !!otGizli_(), yon: otYonetim_()
  };
}

function otAc_(html, baslik, gen, yuk) {
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(OT_STIL_ + html).setWidth(gen).setHeight(yuk), baslik);
}

var OT_JS_ORTAK_ = 'function v(id){var e=document.getElementById(id);return e?e.value.trim():"";}' +
  'function doldur(id,l,bos){var s=document.getElementById(id);s.innerHTML="";if(bos){var o=document.createElement("option");o.value="";o.textContent=bos;s.appendChild(o);}' +
  'l.forEach(function(x){var o=document.createElement("option");o.value=x;o.textContent=x;s.appendChild(o);});}' +
  'function sonuc(m,hata){var s=document.getElementById("sonuc");s.style.color=hata?"#b00020":"#1f6b3a";s.textContent=m;}';

/* ---------- 1) Kayıt gir ---------- */
function otKayitFormu() {
  var html =
    '<div class="iki"><div><label>Tarih</label><input id="tarih" type="date"></div>' +
    '<div><label>Kayıt türü</label><select id="tur"></select></div>' +
    '<div><label>Yazan</label><select id="yazan"></select></div></div>' +
    '<div id="gizliKutu" class="gizli" style="display:none"><label><input type="checkbox" id="gizli" onchange="gz()"> <span id="gizliYazi"></span></label></div>' +
    '<div class="iki"><div><label>Birim</label><select id="birim"></select></div>' +
    '<div><label>Konu</label><select id="konu" onchange="altlar()"></select></div>' +
    '<div id="altKutu"><label>Alt konu</label><select id="alt" onchange="kisiler()"></select></div></div>' +
    '<label>Açıklama</label><textarea id="aciklama"></textarea>' +
    '<div class="iki" id="kisiKutu"><div><label>Sorumlu</label><select id="sorumlu"></select></div>' +
    '<div><label>Bilgi verecekler</label><input id="bilgi"></div></div>' +
    '<div class="iki"><div><label>Hedef tarih (varsa)</label><input id="hedef" type="date"></div>' +
    '<div><label>Öncelik</label><select id="oncelik"><option>Normal</option><option>Acil</option></select></div></div>' +
    '<div class="not">Sorumlu ve bilgi verecekler konu / alt konuya göre kendiliğinden gelir; gerekirse değiştirilebilir.</div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var D=' + otJson_(otVeri_()) + ';' + OT_JS_ORTAK_ +
    'document.getElementById("tarih").valueAsDate=new Date();doldur("tur",D.tur,"Seçin");doldur("yazan",D.kisi,"Seçin");' +
    'doldur("birim",D.birim,"Seçin");doldur("konu",D.konu,"Seçin");doldur("sorumlu",D.sorumlu,"Seçin");' +
    'if(D.gizli){document.getElementById("gizliKutu").style.display="block";document.getElementById("gizliYazi").textContent="Yalnızca "+D.yon.son+" ile "+D.yon.ilk+" arasında kalsın (ortak dosyaya yazılmaz)";}' +
    'function altlar(){var k=v("konu");doldur("alt",D.mat.filter(function(m){return m[0]==k;}).map(function(m){return m[1];}),"Seçin");kisiler();}' +
    'function kisiler(){var k=v("konu"),a=v("alt"),m=D.mat.filter(function(x){return x[0]==k&&(!a||x[1]==a);})[0];' +
    'if(m){document.getElementById("sorumlu").value=m[2];document.getElementById("bilgi").value=m[3];}}' +
    'function gz(){var g=document.getElementById("gizli").checked;["altKutu","kisiKutu"].forEach(function(i){document.getElementById(i).style.display=g?"none":"";});}' +
    'function kaydet(){var d={tarih:v("tarih"),tur:v("tur"),yazan:v("yazan"),birim:v("birim"),konu:v("konu"),alt:v("alt"),aciklama:v("aciklama"),' +
    'sorumlu:v("sorumlu"),bilgi:v("bilgi"),hedef:v("hedef"),oncelik:v("oncelik"),gizli:D.gizli&&document.getElementById("gizli").checked};' +
    'document.getElementById("btn").disabled=true;sonuc("Kaydediliyor…");' +
    'google.script.run.withSuccessHandler(function(m){sonuc(m);document.getElementById("aciklama").value="";document.getElementById("btn").disabled=false;})' +
    '.withFailureHandler(function(e){sonuc(e.message,1);document.getElementById("btn").disabled=false;}).otKayitKaydet(d);}' +
    '</script>';
  otAc_(html, 'Kayıt gir', 760, 640);
}

function otKayitKaydet(d) {
  ['tarih', 'tur', 'yazan', 'birim', 'konu', 'aciklama'].forEach(function (k) {
    if (!d[k]) throw new Error('Eksik alan: ' + { tarih: 'tarih', tur: 'kayıt türü', yazan: 'yazan', birim: 'birim', konu: 'konu', aciklama: 'açıklama' }[k]);
  });
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    if (d.gizli) {
      var g = otGizli_();
      if (!g) throw new Error('Yönetim Görüşmeleri dosyasına erişiminiz yok.');
      var rg = otBosSatir_(g, 7);
      g.getRange(rg, 2, 1, 11).setValues([[otTarih_(d.tarih), d.yazan, d.tur, d.birim, d.konu, d.aciklama,
        otTarih_(d.hedef), d.oncelik, d.tur === 'Bilgilendirme' ? '' : 'Açık', '', otBugun_()]]);
      return 'Kaydedildi (yalnızca Yönetim Görüşmeleri dosyasında, satır ' + rg + ').';
    }
    if (!d.alt) throw new Error('Alt konu seçilmedi.');
    if (!d.sorumlu) throw new Error('Sorumlu seçilmedi.');
    var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(OT_IS_), s = otSutun_(sh), r = otBosSatir_(sh, s['AÇIKLAMA']);
    var deger = {
      'TARİH': otTarih_(d.tarih), 'KAYIT TÜRÜ': d.tur, 'YAZAN': d.yazan, 'BİRİM': d.birim, 'KONU': d.konu, 'ALT KONU': d.alt,
      'AÇIKLAMA': d.aciklama, 'SORUMLU': d.sorumlu, 'BİLGİ VERECEKLER': d.bilgi, 'HEDEF TARİH': otTarih_(d.hedef),
      'ÖNCELİK': d.oncelik, 'DURUM': d.tur === 'Bilgilendirme' ? '' : 'Açık', 'GÜNCELLEME TARİHİ': otBugun_()
    };
    Object.keys(deger).forEach(function (k) { if (s[k]) sh.getRange(r, s[k]).setValue(deger[k]); });
    SpreadsheetApp.flush();
    return 'Kaydedildi: ' + sh.getRange(r, s['NO']).getValue() + ' – sorumlu ' + d.sorumlu + '.';
  } finally { lock.releaseLock(); }
}

/* ---------- açık kayıt listeleri ---------- */
function otAcikAna_() {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(OT_IS_), s = otSutun_(sh), n = sh.getLastRow();
  if (n < 2) return [];
  var v = sh.getRange(2, 1, n - 1, sh.getLastColumn()).getValues(), c = function (r, k) { return r[s[k] - 1]; }, ds = otDegSutun_(s);
  return v.map(function (r, i) {
    return { k: 'ana', r: i + 2, no: c(r, 'NO'), tarih: otGoster_(c(r, 'TARİH')), tur: c(r, 'KAYIT TÜRÜ'), yazan: c(r, 'YAZAN'),
      birim: c(r, 'BİRİM'), konu: c(r, 'KONU') + ' › ' + c(r, 'ALT KONU'), aciklama: c(r, 'AÇIKLAMA'), sorumlu: c(r, 'SORUMLU'),
      hedef: otGoster_(c(r, 'HEDEF TARİH')), durum: c(r, 'DURUM'), son: c(r, 'SON DURUM / CEVAP'),
      ilk: ds.ilk ? r[ds.ilk - 1] : '', son2: ds.son ? r[ds.son - 1] : '', takip: c(r, 'TAKİP DURUMU') };
  }).filter(function (x) { return x.aciklama !== '' && OT_KAPALI_.indexOf(x.takip) < 0; });
}
function otAcikGizli_() {
  var g = otGizli_(), y = otYonetim_();
  if (!g || g.getLastRow() < 2) return [];
  return g.getRange(2, 1, g.getLastRow() - 1, 13).getValues().map(function (r, i) {
    return { k: 'gizli', r: i + 2, no: r[0], tarih: otGoster_(r[1]), tur: r[3], yazan: r[2], birim: r[4], konu: r[5], aciklama: r[6],
      sorumlu: r[2] === y.ilk ? y.son : y.ilk, hedef: otGoster_(r[7]), durum: r[9], son: r[10], takip: r[12] };
  }).filter(function (x) { return x.aciklama !== '' && OT_KAPALI_.indexOf(x.takip) < 0; });
}

/* ---------- 2) Kayıt güncelle / cevap yaz ---------- */
function otGuncelleFormu() {
  var veri = { liste: otAcikAna_().concat(otAcikGizli_()), kisi: otVeri_().sorumlu, durum: otVeri_().durum };
  var html =
    '<div class="iki"><div><label>Sorumluya göre süz</label><select id="kim" onchange="listele()"></select></div>' +
    '<div><label>Ara</label><input id="ara" oninput="listele()" placeholder="No, birim, konu ya da açıklama"></div></div>' +
    '<div style="max-height:300px;overflow:auto"><table id="tablo"></table></div>' +
    '<div class="iki"><div><label>Durum</label><select id="durum"></select></div><div><label>Seçilen kayıt</label><input id="secili" readonly></div></div>' +
    '<label>Son durum / cevap</label><textarea id="cevap"></textarea>' +
    '<div class="not">Yazılan cevap önceki cevabın altına tarihle eklenir. Güncelleme tarihi kendiliğinden yazılır.</div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var D=' + otJson_(veri) + ',S=null;' + OT_JS_ORTAK_ +
    'doldur("kim",D.kisi,"Tümü");doldur("durum",D.durum.filter(function(x){return x!="Açık";}));' +
    'function listele(){var k=v("kim"),q=v("ara").toLocaleUpperCase("tr-TR"),t=document.getElementById("tablo");t.innerHTML="";' +
    'var h=t.insertRow();["","No","Tarih","Birim","Konu","Açıklama","Sorumlu","Hedef","Takip"].forEach(function(x){var e=document.createElement("th");e.textContent=x;h.appendChild(e);});' +
    'D.liste.forEach(function(x,i){if(k&&x.sorumlu!=k)return;if(q&&(x.no+" "+x.birim+" "+x.konu+" "+x.aciklama).toLocaleUpperCase("tr-TR").indexOf(q)<0)return;' +
    'var r=t.insertRow(),c=document.createElement("input");c.type="radio";c.name="s";c.onchange=function(){S=x;document.getElementById("secili").value=x.no+(x.k=="gizli"?" (yönetim görüşmesi)":"");' +
    'if(x.durum)document.getElementById("durum").value=x.durum;};r.insertCell().appendChild(c);' +
    '[x.no,x.tarih,x.birim,x.konu,x.aciklama+(x.son?"\\n— "+x.son:""),x.sorumlu,x.hedef,x.takip].forEach(function(y){var z=r.insertCell();z.style.whiteSpace="pre-wrap";z.textContent=y;});});}' +
    'function kaydet(){if(!S){sonuc("Önce bir kayıt seçin.",1);return;}document.getElementById("btn").disabled=true;sonuc("Kaydediliyor…");' +
    'google.script.run.withSuccessHandler(function(m){sonuc(m);document.getElementById("cevap").value="";document.getElementById("btn").disabled=false;})' +
    '.withFailureHandler(function(e){sonuc(e.message,1);document.getElementById("btn").disabled=false;}).otGuncelleKaydet({k:S.k,r:S.r,no:S.no,durum:v("durum"),cevap:v("cevap")});}' +
    'listele();</script>';
  otAc_(html, 'Kayıt güncelle / cevap yaz', 1000, 720);
}

function otGuncelleKaydet(d) {
  if (!d.durum && !d.cevap) throw new Error('Durum ya da cevap yazılmadı.');
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    var ek = function (eski) { return d.cevap ? (eski ? eski + '\n' : '') + Utilities.formatDate(new Date(), Session.getScriptTimeZone(), 'dd.MM') + ': ' + d.cevap : eski; };
    if (d.k === 'gizli') {
      var g = otGizli_();
      if (!g || g.getRange(d.r, 1).getValue() !== d.no) throw new Error('Kayıt bulunamadı; formu kapatıp yeniden açın.');
      g.getRange(d.r, 10, 1, 3).setValues([[d.durum, ek(g.getRange(d.r, 11).getValue()), otBugun_()]]);
      return d.no + ' güncellendi.';
    }
    var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(OT_IS_), s = otSutun_(sh);
    if (sh.getRange(d.r, s['NO']).getValue() !== d.no) throw new Error('Kayıt bulunamadı; formu kapatıp yeniden açın.');
    if (d.durum) sh.getRange(d.r, s['DURUM']).setValue(d.durum);
    if (d.cevap) sh.getRange(d.r, s['SON DURUM / CEVAP']).setValue(ek(sh.getRange(d.r, s['SON DURUM / CEVAP']).getValue()));
    sh.getRange(d.r, s['GÜNCELLEME TARİHİ']).setValue(otBugun_());
    return d.no + ' güncellendi.';
  } finally { lock.releaseLock(); }
}

/* ---------- 3) Değerlendir / onayla (önce ilk değerlendiren, sonra son onay) ---------- */
function otDegerlendirmeFormu() {
  var veri = { liste: otAcikAna_(), yon: otYonetim_() };
  var html =
    '<label>Değerlendiren</label><select id="kim" onchange="listele()"></select>' +
    '<div class="not">Listede değerlendirmenizi bekleyen kayıtlar ile ek bilgi ya da yeniden yapılmasını istediğiniz kayıtlar görünür. Değerlendirmeyi yalnızca seçilen kişinin hesabı kaydedebilir.</div>' +
    '<div style="max-height:330px;overflow:auto"><table id="tablo"></table></div>' +
    '<div class="iki"><div><label>Karar</label><select id="karar"></select></div><div><label>Seçilen kayıt</label><input id="secili" readonly></div></div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var D=' + otJson_(veri) + ',S=null;' + OT_JS_ORTAK_ +
    'doldur("kim",[D.yon.ilk,D.yon.son]);' +
    'function listele(){var k=v("kim"),o=k==D.yon.ilk,t=document.getElementById("tablo");t.innerHTML="";S=null;document.getElementById("secili").value="";' +
    'doldur("karar",o?["Uygun","Ek bilgi istendi","Yeniden yapılsın"]:["Onaylandı – kapandı","Ek bilgi istendi","Yeniden yapılsın"]);' +
    'var h=t.insertRow();["","No","Birim","Konu","Açıklama / son durum","Sorumlu","Takip"].forEach(function(x){var e=document.createElement("th");e.textContent=x;h.appendChild(e);});' +
    'D.liste.forEach(function(x){var kendi=o?x.ilk:x.son2;if(x.takip.indexOf(k)!==0&&kendi!="Ek bilgi istendi"&&kendi!="Yeniden yapılsın")return;' +
    'var r=t.insertRow(),c=document.createElement("input");c.type="radio";c.name="s";c.onchange=function(){S=x;document.getElementById("secili").value=x.no;};r.insertCell().appendChild(c);' +
    '[x.no,x.birim,x.konu,x.aciklama+(x.son?"\\n— "+x.son:""),x.sorumlu,x.takip].forEach(function(y){var z=r.insertCell();z.style.whiteSpace="pre-wrap";z.textContent=y;});});}' +
    'function kaydet(){if(!S){sonuc("Önce bir kayıt seçin.",1);return;}document.getElementById("btn").disabled=true;sonuc("Kaydediliyor…");' +
    'google.script.run.withSuccessHandler(function(m){sonuc(m);document.getElementById("btn").disabled=false;})' +
    '.withFailureHandler(function(e){sonuc(e.message,1);document.getElementById("btn").disabled=false;}).otDegerlendirmeKaydet({r:S.r,no:S.no,kim:v("kim"),karar:v("karar")});}' +
    'listele();</script>';
  otAc_(html, 'Değerlendir / onayla', 1000, 680);
}

function otDegerlendirmeKaydet(d) {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(OT_IS_), s = otSutun_(sh), ds = otDegSutun_(s), y = otYonetim_();
  if (sh.getRange(d.r, s['NO']).getValue() !== d.no) throw new Error('Kayıt bulunamadı; formu kapatıp yeniden açın.');
  var sutun = d.kim === y.ilk ? ds.ilk : ds.son;
  if (!sutun) throw new Error('Değerlendirme sütunu bulunamadı.');
  try { sh.getRange(d.r, sutun).setValue(d.karar); SpreadsheetApp.flush(); }
  catch (e) { throw new Error('Bu değerlendirmeyi yalnızca ' + d.kim + ' kaydedebilir.'); }
  return d.no + ': ' + d.karar + ' olarak kaydedildi.';
}

/* ---------- 4) Kritik olay bildir ---------- */
function otKritikFormu() {
  var v = otVeri_();
  var html =
    '<div class="iki"><div><label>Tarih</label><input id="tarih" type="date"></div><div><label>Saat</label><input id="saat" type="time"></div>' +
    '<div><label>Birim</label><select id="birim"></select></div></div>' +
    '<div class="iki"><div><label>Olay türü</label><select id="olay"></select></div>' +
    '<div><label>Etkilenen hayvan sayısı</label><input id="hayvan" type="number" min="0"></div>' +
    '<div><label>Etkilenen alan (dekar)</label><input id="dekar" type="number" min="0" step="any"></div></div>' +
    '<label>Olayın açıklaması</label><textarea id="aciklama"></textarea>' +
    '<label>Alınan önlem</label><textarea id="onlem"></textarea>' +
    '<label>Yönetime bildirim</label><select id="bildirim"><option>Aynı gün bildirildi</option><option>Ertesi gün bildirildi</option><option>Bildirilmedi</option></select>' +
    '<div class="not">İş kazasında kişinin kimliği ve sağlık bilgisi yazılmaz.</div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var D=' + otJson_({ birim: v.birim, olay: v.olay }) + ';' + OT_JS_ORTAK_ +
    'document.getElementById("tarih").valueAsDate=new Date();doldur("birim",D.birim,"Seçin");doldur("olay",D.olay,"Seçin");' +
    'function kaydet(){var d={tarih:v("tarih"),saat:v("saat"),birim:v("birim"),olay:v("olay"),hayvan:v("hayvan"),dekar:v("dekar"),aciklama:v("aciklama"),onlem:v("onlem"),bildirim:v("bildirim")};' +
    'document.getElementById("btn").disabled=true;sonuc("Kaydediliyor…");' +
    'google.script.run.withSuccessHandler(function(m){sonuc(m);document.getElementById("btn").disabled=false;})' +
    '.withFailureHandler(function(e){sonuc(e.message,1);document.getElementById("btn").disabled=false;}).otKritikKaydet(d);}' +
    '</script>';
  otAc_(html, 'Kritik olay bildir', 760, 620);
}

function otKritikKaydet(d) {
  if (!d.tarih || !d.birim || !d.olay || !d.aciklama) throw new Error('Tarih, birim, olay türü ve açıklama zorunludur.');
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(OT_KRITIK_);
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    var r = otBosSatir_(sh, 1);
    sh.getRange(r, 1, 1, 9).setValues([[otTarih_(d.tarih), d.saat, d.birim, d.olay, d.hayvan === '' ? '' : Number(d.hayvan),
      d.dekar === '' ? '' : Number(d.dekar), d.aciklama, d.onlem, d.bildirim]]);
    return 'Kritik olay kaydedildi (satır ' + r + ').';
  } finally { lock.releaseLock(); }
}
