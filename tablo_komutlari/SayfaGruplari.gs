/**
 * Tarım icmali – sayfa grupları.
 * Açıklama sayfasının üstündeki renkli düğmelere (TÜMÜ, GENEL, GÜNLÜK FAALİYET, ÜRÜN TAKİBİ, MALİYET VE SONUÇ, DEPO)
 * veya renkli grup başlıklarına tıklanınca rehberde yalnızca o grubun sayfaları listelenir; TÜMÜ'ne tıklanınca hepsi listelenir.
 * Sekmeler gizlenmez (hız için); açılışta önceden gizlenmiş sekme kalmışsa açılır.
 * Basit tetikleyici: yalnızca bu dosyada çalışır, dışarıya veri göndermez.
 * Not: Süzme dosyayı açan herkes için geçerlidir; dosya her açıldığında rehber yeniden tümünü gösterir.
 */
var SG_REHBER_ = 'Açıklama';
var SG_GRUPLAR_ = {
  'GENEL': ['ÖZET 2027', 'TARLA HARİTASI', 'PARSEL'],
  'GÜNLÜK FAALİYET': ['ŞEKER SÜT', 'ASLIM', 'TAŞAĞIL', 'FİDANLIK', 'AYLIK FAALİYET RAPORU'],
  'ÜRÜN TAKİBİ': ['ÜRÜN GELİŞİM', 'TARLA BAZINDA ÜRÜN', 'ÜRÜN SATIŞ', 'ÜRÜN STOK HAREKETİ', 'ÜRÜN STOK DURUMU'],
  'MALİYET VE SONUÇ': ['ÜRÜN MALİYET', 'MALİYET ÖZETİ', 'EK GELİRLER', 'ÜRETİM SONUÇ', 'ÜRETİM ÖZETİ'],
  'DEPO': ['GİRDİ STOK HAREKETİ', 'GİRDİ STOK DURUMU']
};
var SG_TUMU_ = ['TÜMÜ', 'TÜMÜNÜ GÖSTER'];

/** Hücre metni → grup adı: "▶ 2. GÜNLÜK FAALİYET" → "GÜNLÜK FAALİYET". */
function sgAd_(x) {
  return String(x).replace(/^[▶\s]+/, '').replace(/^\d+\.\s*/, '').trim().toLocaleUpperCase('tr-TR');
}

function onSelectionChange(e) {
  try {
    var r = e.range, sh = r.getSheet();
    if (sh.getName() !== SG_REHBER_ || r.getNumRows() !== 1) return;
    var ad = sgAd_(r.getDisplayValue()), tumu = SG_TUMU_.indexOf(ad) >= 0;
    if (!tumu && !SG_GRUPLAR_[ad]) return;
    // Yalnızca rehber süzülür (tek işlem, hızlı). Sekmeler gizlenmez: Google'da her sekme ayrı işlem olduğundan yavaştı.
    sgSatirlar_(sh, tumu ? null : ad);
    sgBasaGit_(sh, tumu ? null : ad);
  } catch (err) { /* seçimi engellemesin */ }
}

/** İmleci seçilen grubun başlığına (TÜMÜ'nde ilk bölüme) taşır; görünüm oraya kayar ve aynı kutuya yeniden tıklanabilir.
 *  Başlığın B hücresi seçilir: o hücrede grup adı yazmadığından seçim yeniden süzme yapmaz. */
function sgBasaGit_(sh, grup) {
  var n = Math.min(sh.getLastRow(), 60), v = sh.getRange(1, 1, n, 1).getDisplayValues(), satir = 3;
  for (var i = 2; i < n; i++) {
    var ad = sgAd_(v[i][0]);
    if (ad === 'AÇIKLAMALAR') break;
    if (SG_GRUPLAR_[ad] && (!grup || ad === grup)) { satir = i + 1; break; }
  }
  sh.getRange(satir, 2).activate();
}

/** adlar: gösterilecek sayfalar (null = tümü). Rehber sayfası her zaman görünür. */
function sgGoster_(ss, adlar) {
  var sayfalar = ss.getSheets();
  // Önce gösterilecekleri aç, sonra diğerlerini gizle (en az bir sayfa hep görünür kalmalı).
  sayfalar.forEach(function (s) {
    var ad = s.getName();
    if ((!adlar || ad === SG_REHBER_ || adlar.indexOf(ad) >= 0) && s.isSheetHidden()) s.showSheet();
  });
  if (!adlar) return;
  sayfalar.forEach(function (s) {
    var ad = s.getName();
    if (ad !== SG_REHBER_ && adlar.indexOf(ad) < 0 && !s.isSheetHidden()) s.hideSheet();
  });
}

var SG_ETIKET_SUTUN_ = 8;   // H: gizli grup etiketi (süzgeç bu sütuna göre çalışır)
var SG_HEPSI_ = 'HEPSİ';

/** Rehber satırlarına grup etiketi yazar: grup adı, HEPSİ (her zaman görünür) veya '-' (yalnızca TÜMÜ'nde görünür). */
function sgEtiketle_(sh) {
  var son = sh.getLastRow();
  if (son < 3) return 0;
  var sayfaGrup = {};
  Object.keys(SG_GRUPLAR_).forEach(function (g) { SG_GRUPLAR_[g].forEach(function (n) { sayfaGrup[n.toLocaleUpperCase('tr-TR')] = g; }); });
  var v = sh.getRange(1, 1, son, 1).getDisplayValues(), bolum = '-', rehber = true, et = [[SG_HEPSI_]];
  for (var i = 2; i < son; i++) {
    var a = String(v[i][0]).trim(), au = a.toLocaleUpperCase('tr-TR'), g;
    if (au === 'AÇIKLAMALAR') { rehber = false; et.push([SG_HEPSI_]); continue; }
    if (rehber) {
      if (SG_GRUPLAR_[sgAd_(a)]) bolum = sgAd_(a);
      else if (a && !sayfaGrup[au]) bolum = '-';   // grubu olmayan satır (ör. Listeler)
      g = bolum;
    } else g = sayfaGrup[au] || SG_HEPSI_;          // açıklamalarda yalnızca sayfa adı satırları gruba bağlıdır
    et.push([g]);
  }
  sh.getRange(2, SG_ETIKET_SUTUN_, et.length, 1).setValues(et);
  if (!sh.isColumnHiddenByUser(SG_ETIKET_SUTUN_)) sh.hideColumns(SG_ETIKET_SUTUN_);
  return son;
}

/** Rehber satırlarını süzer: seçili grup + HEPSİ görünür (grup = null → tümü). Tek süzgeç işlemiyle yapılır. */
function sgSatirlar_(sh, grup) {
  var f = sh.getFilter();
  if (!f) {
    var son = sgEtiketle_(sh);
    if (!son) return;
    sh.showRows(3, son - 2);   // önceki sürümün elle gizlediği satırlar
    f = sh.getRange(2, SG_ETIKET_SUTUN_, son - 1, 1).createFilter();
  }
  if (!grup) { f.removeColumnFilterCriteria(SG_ETIKET_SUTUN_); return; }
  var gizle = Object.keys(SG_GRUPLAR_).filter(function (g) { return g !== grup; }).concat(['-']);
  f.setColumnFilterCriteria(SG_ETIKET_SUTUN_, SpreadsheetApp.newFilterCriteria().setHiddenValues(gizle).build());
}

/** Dosya açılırken tüm sayfaları görünür yapar (başka kullanıcı gizli bırakmış olabilir). onOpen içinden çağrılır. */
function sgAcilis_() {
  try {
    var ss = SpreadsheetApp.getActiveSpreadsheet();
    sgGoster_(ss, null);
    var sh = ss.getSheetByName(SG_REHBER_);
    if (sh) {
      if (sh.getFilter()) sh.getFilter().remove();
      if (sh.getLastRow() > 2) sh.showRows(3, sh.getLastRow() - 2);
      sgSatirlar_(sh, null);   // etiketleri yeniler ve süzgeci kurar
    }
  } catch (err) { /* açılışı engellemesin */ }
}
