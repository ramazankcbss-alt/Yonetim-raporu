/**
 * İşletme raporu – "Günlük rapor gir" (VetMenu.gs ile aynı projede).
 * Her gün yalnızca o güne ait sayılar yazılır (doğan, sürüden çıkan, süt, bakım). Hayvan grubu ve personel
 * sayıları son kayıtlı günden dolu gelir; değişen varsa düzeltilir. Kaydet'e basınca her sayfaya o günün satırı
 * yazılır; aynı tarih yeniden kaydedilirse satır güncellenir.
 * KVKK: yalnızca sayı yazılır; kişisel veri okunmaz, dışarıya veri gönderilmez.
 */
var GR_SAYFALAR_ = ['HAYVAN SAYISI', 'SÜT', 'SÜRÜDEN ÇIKANLAR', 'PERSONEL SAYISI', 'BAKIM HİZMET GİDERİ'];
/** Her gün yeniden yazılan (dünden taşınmayan) sütunlar. */
function grGunluk_(sayfa, b) {
  if (sayfa === 'SÜT' || sayfa === 'SÜRÜDEN ÇIKANLAR') return true;
  if (sayfa === 'HAYVAN SAYISI') return /BUGÜN DOĞAN|^DIŞARIDAN ALINAN İTHAL BESİ/.test(b);
  if (sayfa === 'BAKIM HİZMET GİDERİ') return !/AHIRDA KALAN/.test(b);
  return false;
}

/** Sayfanın yazılabilir sayı sütunları ve son kayıtlı günün değerleri. */
function grTanim_(ss) {
  var t = [];
  GR_SAYFALAR_.forEach(function (ad) {
    var sh = ss.getSheetByName(ad);
    if (!sh) return;
    var alan = vmAlanlar_(sh, {}).filter(function (a) { return a.c > 1 && a.b !== 'AÇIKLAMA'; });
    var son = vmBosSatir_(sh) - 1, dun = {}, dunTarih = '';
    if (son >= 2) {
      var v = sh.getRange(son, 1, 1, sh.getLastColumn()).getValues()[0];
      dunTarih = v[0] instanceof Date ? Utilities.formatDate(v[0], Session.getScriptTimeZone(), 'dd.MM.yyyy') : '';
      alan.forEach(function (a) { if (v[a.c - 1] !== '' && v[a.c - 1] !== null) dun[a.c] = v[a.c - 1]; });
    }
    t.push({ s: ad, a: alan.map(function (a) { return { b: a.b, c: a.c, g: grGunluk_(ad, a.b), d: grGunluk_(ad, a.b) ? '' : (dun[a.c] == null ? '' : dun[a.c]) }; }), dt: dunTarih });
  });
  return t;
}

function grFormuAc() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), tz = Session.getScriptTimeZone();
  var veri = JSON.stringify({ t: grTanim_(ss), bugun: Utilities.formatDate(new Date(), tz, 'yyyy-MM-dd') }).replace(/</g, '\\u003c');
  var html = VM_STIL_ + '<style>h3{margin:14px 0 2px;color:#3d7a55;font-size:14px}details{margin-top:12px;border-top:1px solid #ccc}summary{cursor:pointer;font-weight:bold;margin-top:8px}</style>' +
    '<label>TARİH</label><input type="date" id="tarih">' +
    '<div id="bugun"></div>' +
    '<details><summary>Hayvan grubu ve personel sayıları (son kayıtlı günden dolu gelir; yalnızca değişeni düzeltin)</summary><div id="sabit"></div></details>' +
    '<div class="not" id="denge"></div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var V=' + veri + ';' +
    'function el(t){return document.createElement(t);}' +
    'function kutu(k,s,a,i){var d=el("div"),l=el("label"),x=el("input");l.textContent=a.b;x.type="number";x.step="any";x.min="0";x.id="k"+s+"_"+i;x.value=a.d;x.oninput=denge;d.appendChild(l);d.appendChild(x);k.appendChild(d);}' +
    'function kur(){document.getElementById("tarih").value=V.bugun;var b=document.getElementById("bugun"),f=document.getElementById("sabit");' +
    'V.t.forEach(function(t,s){var g=t.a.filter(function(a){return a.g;}),h=t.a.filter(function(a){return !a.g;});' +
    'if(g.length){var h3=el("h3");h3.textContent=t.s+" – bugün";b.appendChild(h3);var z=el("div");z.className="izgara";b.appendChild(z);t.a.forEach(function(a,i){if(a.g)kutu(z,s,a,i);});}' +
    'if(h.length){var h4=el("h3");h4.textContent=t.s+(t.dt?" (son kayıt: "+t.dt+")":"");f.appendChild(h4);var y=el("div");y.className="izgara";f.appendChild(y);t.a.forEach(function(a,i){if(!a.g)kutu(y,s,a,i);});}});denge();}' +
    // Hayvan sayısı mutabakatı: dünkü toplam + doğan + gelen − çıkan ile bugünkü grup toplamı karşılaştırılır.
    'function deger(s,i){var v=parseFloat(document.getElementById("k"+s+"_"+i).value);return isNaN(v)?0:v;}' +
    'function denge(){var hs=-1,cs=-1;V.t.forEach(function(t,s){if(t.s=="HAYVAN SAYISI")hs=s;if(t.s=="SÜRÜDEN ÇIKANLAR")cs=s;});if(hs<0)return;' +
    'var top=0,dun=0,gelen=0,cik=0;V.t[hs].a.forEach(function(a,i){top+=deger(hs,i);if(!a.g)dun+=(parseFloat(a.d)||0);else gelen+=deger(hs,i);});' +
    'if(cs>=0)V.t[cs].a.forEach(function(a,i){if(/^SATIN ALINAN/.test(a.b))gelen+=deger(cs,i);else if(!/^(ÖLÜ DOĞUM|ATIK)/.test(a.b))cik+=deger(cs,i);});' +
    'var beklenen=dun+gelen-cik,m=document.getElementById("denge");' +
    'm.textContent="Hayvan sayısı kontrolü: son kayıt "+dun.toLocaleString("tr-TR")+" + bugün gelen/doğan "+gelen+" − çıkan "+cik+" = "+beklenen.toLocaleString("tr-TR")+" baş; formdaki toplam "+top.toLocaleString("tr-TR")+" baş."+(Math.round(top)==Math.round(beklenen)?"":" Fark varsa ilgili hayvan grubunu yukarıdaki bölümden düzeltin.");' +
    'm.style.color=Math.round(top)==Math.round(beklenen)?"#1f6b3a":"#b26a00";}' +
    'function kaydet(){var d={tarih:document.getElementById("tarih").value,s:{}};if(!d.tarih){alert("Tarih seçin.");return;}' +
    'V.t.forEach(function(t,s){var o={};t.a.forEach(function(a,i){o[a.c]=document.getElementById("k"+s+"_"+i).value.trim();});d.s[t.s]=o;});' +
    'var r=document.getElementById("sonuc");r.style.color="#333";r.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){r.style.color="#1f6b3a";r.textContent=m;document.getElementById("btn").disabled=false;})' +
    '.withFailureHandler(function(e){r.style.color="#b00020";r.textContent=e.message;document.getElementById("btn").disabled=false;}).grKaydet(d);}' +
    'kur();</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(760).setHeight(740), 'Günlük rapor gir');
}

function grKaydet(d) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), t = vmTarih_(d.tarih), ozet = [];
  if (t > new Date()) throw new Error('İleri bir tarihe kayıt yapılamaz.');
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    GR_SAYFALAR_.forEach(function (ad) {
      var sh = ss.getSheetByName(ad), o = d.s[ad];
      if (!sh || !o) return;
      var dolu = Object.keys(o).filter(function (c) { return o[c] !== ''; });
      if (!dolu.length) return;
      // Bugüne ait sütunların hepsi boş ya da sıfırsa (ör. sürüden çıkan yok) o sayfaya satır açılmaz.
      if ((ad === 'SÜRÜDEN ÇIKANLAR' || ad === 'SÜT') && !dolu.some(function (c) { return Number(o[c]) !== 0; })) return;
      var r = vmAyniTarih_(sh, t), yeni = !r;
      if (!r) { r = vmBosSatir_(sh); sh.getRange(r, 1).setValue(t); }
      dolu.forEach(function (c) { sh.getRange(r, +c).setValue(Number(String(o[c]).replace(',', '.'))); });
      ozet.push(ad + (yeni ? '' : ' (güncellendi)'));
    });
  } finally { lock.releaseLock(); }
  if (!ozet.length) throw new Error('Hiçbir sayı yazılmadı.');
  return 'Kaydedildi: ' + Utilities.formatDate(t, Session.getScriptTimeZone(), 'dd.MM.yyyy') + ' – ' + ozet.join(', ') + '.';
}
