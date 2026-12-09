/**
 * Tarım yönetim dosyası – "Sayfa Grupları" menüsü.
 * Menüden bir grup seçilince alttaki sekmelerde yalnızca o grubun sayfaları (ve Açıklama) kalır; "Tüm sayfalar" hepsini açar.
 * Hız için tüm sekmeler tek istekte değiştirilir (Hizmetler › Google Sheets API). Hizmet eklenmemişse sekmeler tek tek değiştirilir.
 * Menü, aynı projedeki KayitGir (VetMenu) onOpen'ı içinden sgAcilis_() ile kurulur.
 * Yalnızca bu dosyada çalışır, dışarıya veri göndermez. Dosya her açılışta baştan başlar (tüm sekmeler açık).
 */
var SG_REHBER_ = 'Açıklama';
var SG_GRUPLAR_ = {
  'GENEL': ['ÖZET 2027', 'TARLA HARİTASI', 'PARSEL'],
  'GÜNLÜK FAALİYET': ['ŞEKER SÜT', 'ASLIM', 'TAŞAĞIL', 'FİDANLIK', 'AYLIK FAALİYET RAPORU'],
  'ÜRÜN TAKİBİ': ['ÜRÜN GELİŞİM', 'TARLA BAZINDA ÜRÜN', 'ÜRÜN SATIŞ', 'ÜRÜN STOK HAREKETİ', 'ÜRÜN STOK DURUMU'],
  'MALİYET VE SONUÇ': ['ÜRÜN MALİYET', 'MALİYET ÖZETİ', 'EK GELİRLER', 'ÜRETİM SONUÇ', 'ÜRETİM ÖZETİ'],
  'DEPO': ['GİRDİ STOK HAREKETİ', 'GİRDİ STOK DURUMU']
};

/** KayitGir onOpen'ı çağırır: dosya her açılışta baştan başlar (tüm sekmeler açık, Açıklama sayfası, rehber bölümleri açık). */
function sgAcilis_() {
  try {
    var ss = SpreadsheetApp.getActiveSpreadsheet(), rehber = ss.getSheetByName(SG_REHBER_);
    ss.getSheets().forEach(function (s) { if (s.isSheetHidden()) s.showSheet(); });
    if (rehber) { rehber.activate(); rehber.expandAllRowGroups(); rehber.setActiveSelection('A1'); }
  } catch (err) { /* yalnızca görüntüleme yetkisi olanlarda değişiklik yapılamaz; menü yine kurulur */ }
  SpreadsheetApp.getUi().createMenu('Sayfa Grupları')
    .addItem('Tüm sayfalar', 'sgTumu')
    .addSeparator()
    .addItem('Genel', 'sgGenel')
    .addItem('Günlük faaliyet', 'sgGunluk')
    .addItem('Ürün takibi', 'sgUrun')
    .addItem('Maliyet ve sonuç', 'sgMaliyet')
    .addItem('Depo', 'sgDepo')
    .addToUi();
}

function sgTumu() { sgUygula_(null); }
function sgGenel() { sgUygula_('GENEL'); }
function sgGunluk() { sgUygula_('GÜNLÜK FAALİYET'); }
function sgUrun() { sgUygula_('ÜRÜN TAKİBİ'); }
function sgMaliyet() { sgUygula_('MALİYET VE SONUÇ'); }
function sgDepo() { sgUygula_('DEPO'); }

/** grup = null → tüm sayfalar. Seçilen grubun ilk sayfası açılır. */
function sgUygula_(grup) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sayfalar = ss.getSheets();
  var acik = grup ? [SG_REHBER_].concat(SG_GRUPLAR_[grup]) : null;
  function gorunsun(s) { return !acik || acik.indexOf(s.getName()) >= 0; }
  var hedef = ss.getSheetByName(grup ? SG_GRUPLAR_[grup][0] : SG_REHBER_) || ss.getSheetByName(SG_REHBER_);
  var degisen = sayfalar.filter(function (s) { return s.isSheetHidden() === gorunsun(s); });
  if (typeof Sheets !== 'undefined') {
    // Tek istek: hızlı.
    if (degisen.length) Sheets.Spreadsheets.batchUpdate({
      requests: degisen.map(function (s) {
        return { updateSheetProperties: { properties: { sheetId: s.getSheetId(), hidden: !gorunsun(s) }, fields: 'hidden' } };
      })
    }, ss.getId());
    SpreadsheetApp.flush();
    if (hedef) hedef.activate();
    return;
  }
  // Yedek yol: sekmeler tek tek (yavaş). Önce açılacaklar, sonra hedefe geç, sonra gizlenecekler.
  degisen.forEach(function (s) { if (gorunsun(s)) s.showSheet(); });
  if (hedef) hedef.activate();
  degisen.forEach(function (s) { if (!gorunsun(s)) s.hideSheet(); });
}
