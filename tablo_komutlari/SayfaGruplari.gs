/**
 * Tarım icmali – sayfa grupları.
 * Açıklama sayfasındaki grup başlığına (ör. "4. MALİYET VE SONUÇ") tıklanınca yalnızca o grubun
 * sayfaları görünür; "TÜMÜNÜ GÖSTER" satırına tıklanınca bütün sayfalar açılır.
 * Basit tetikleyici: yalnızca bu dosyada çalışır, dışarıya veri göndermez.
 * Not: Gizleme dosyayı açan herkes için geçerlidir; dosya her açıldığında tüm sayfalar yeniden görünür.
 */
var SG_REHBER_ = 'Açıklama';
var SG_GRUPLAR_ = {
  '1. GENEL': ['ÖZET 2027', 'TARLA HARİTASI', 'PARSEL'],
  '2. GÜNLÜK FAALİYET': ['ŞEKER SÜT', 'ASLIM', 'TAŞAĞIL', 'FİDANLIK', 'AYLIK FAALİYET RAPORU'],
  '3. ÜRÜN TAKİBİ': ['ÜRÜN GELİŞİM', 'TARLA BAZINDA ÜRÜN', 'ÜRÜN SATIŞ', 'ÜRÜN STOK HAREKETİ', 'ÜRÜN STOK DURUMU'],
  '4. MALİYET VE SONUÇ': ['ÜRÜN MALİYET', 'MALİYET ÖZETİ', 'EK GELİRLER', 'ÜRETİM SONUÇ', 'ÜRETİM ÖZETİ'],
  '5. DEPO': ['GİRDİ STOK HAREKETİ', 'GİRDİ STOK DURUMU']
};
var SG_TUMU_ = 'TÜMÜNÜ GÖSTER';

function onSelectionChange(e) {
  try {
    var r = e.range, sh = r.getSheet();
    if (sh.getName() !== SG_REHBER_ || r.getColumn() !== 1 || r.getNumRows() !== 1) return;
    var metin = String(r.getDisplayValue()).replace(/^▶\s*/, '').trim();
    if (metin === SG_TUMU_) sgGoster_(sh.getParent(), null);
    else if (SG_GRUPLAR_[metin]) sgGoster_(sh.getParent(), SG_GRUPLAR_[metin]);
  } catch (err) { /* seçimi engellemesin */ }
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

/** Dosya açılırken tüm sayfaları görünür yapar (başka kullanıcı gizli bırakmış olabilir). onOpen içinden çağrılır. */
function sgAcilis_() {
  try { sgGoster_(SpreadsheetApp.getActiveSpreadsheet(), null); } catch (err) { /* açılışı engellemesin */ }
}
