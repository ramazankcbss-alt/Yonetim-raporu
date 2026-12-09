/**
 * Tarım icmali – sayfa grupları.
 * Açıklama sayfasının üstündeki renkli düğmelere (TÜMÜ, GENEL, GÜNLÜK FAALİYET, ÜRÜN TAKİBİ, MALİYET VE SONUÇ, DEPO)
 * veya renkli grup başlıklarına tıklanınca yalnızca o grubun sayfaları görünür; TÜMÜ'ne tıklanınca bütün sayfalar açılır.
 * Basit tetikleyici: yalnızca bu dosyada çalışır, dışarıya veri göndermez.
 * Not: Gizleme dosyayı açan herkes için geçerlidir; dosya her açıldığında tüm sayfalar yeniden görünür.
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
    var ad = sgAd_(r.getDisplayValue());
    if (SG_TUMU_.indexOf(ad) >= 0) sgGoster_(sh.getParent(), null);
    else if (SG_GRUPLAR_[ad]) sgGoster_(sh.getParent(), SG_GRUPLAR_[ad]);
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
