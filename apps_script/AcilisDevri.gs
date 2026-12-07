/**
 * Yıl açılış devri (07.12.2026 kararı): önceki yılın 31 Aralık kapanışında kaynakların verdiği rakamlar, uygulamadan
 * onaylandığında uygulamanın kendi tablosundaki "Açılış_Devri" sayfasına yazılır ve yeni yılın başlangıç değeri olur.
 * Sütunlar: Yıl | Kalem | Çiftlik / yer | Değer | Birim | Kaynak | Durum | Onay tarihi.
 * Aynı yıl yeniden onaylanırsa o yılın satırları yenilenir. Kaynak dosyalara yazılmaz.
 * KVKK: yalnızca toplu sayı ve tutar; kişi, tedarikçi ve onaylayan adı yazılmaz.
 */
var ACILIS_SAYFA_ = 'Açılış_Devri';

function acilisKaydet_(g) {
  var yil = parseInt(g.yil, 10), satirlar;
  try { satirlar = JSON.parse(String(g.kalemler || '[]')); } catch (e) { return { ok: false, hata: 'Kalem listesi okunamadı.' }; }
  if (!(yil >= 2027) || !satirlar.length) return { ok: false, hata: 'Açılış yalnızca 2027 ve sonrası için kaydedilir.' };
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName(ACILIS_SAYFA_);
  if (!sh) {
    sh = ss.insertSheet(ACILIS_SAYFA_);
    sh.getRange(1, 1, 1, 8).setValues([['Yıl', 'Kalem', 'Çiftlik / yer', 'Değer', 'Birim', 'Kaynak', 'Durum', 'Onay tarihi']]);
  }
  var son = sh.getLastRow();
  if (son > 1) {
    var v = sh.getRange(2, 1, son - 1, 1).getValues();
    for (var i = v.length - 1; i >= 0; i--) if (parseInt(v[i][0], 10) === yil) sh.deleteRow(i + 2);
  }
  var tarih = Utilities.formatDate(new Date(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm');
  var yaz = satirlar.map(function (r) {
    return [yil, String(r[0] || ''), String(r[1] || ''), Number(r[2]) || 0, String(r[3] || ''), String(r[4] || ''), String(r[5] || ''), tarih];
  });
  sh.getRange(sh.getLastRow() + 1, 1, yaz.length, 8).setValues(yaz);
  return { ok: true, mesaj: '31.12.' + (yil - 1) + ' açılış değerleri kaydedildi (' + yaz.length + ' kalem).' };
}

/**
 * Aylık kilit (07.12.2026 kararı): kayıt süresi (izleyen ayın 10'u) dolan ve bütün kalemleri mutabık olan ay uygulamadan
 * kapatılır; resmi kaynağın o anki rakamları "Ay_Kapanış" sayfasına yazılır. Kaynakta sonradan değişiklik olursa uygulama
 * kapanış rakamıyla karşılaştırıp uyarır; rakamı kendisi düzeltmez.
 * Sütunlar: Yıl | Ay | Çiftlik | Gösterge | Değer | Kaynak | Kapanış tarihi. Aynı ay yeniden kapatılırsa satırları yenilenir.
 * KVKK: yalnızca çiftlik, gösterge ve sayı / tutar.
 */
var AY_KAPANIS_SAYFA_ = 'Ay_Kapanış';

function ayKapat_(g) {
  var yil = parseInt(g.yil, 10), ay = parseInt(g.ay, 10), satirlar;
  try { satirlar = JSON.parse(String(g.kalemler || '[]')); } catch (e) { return { ok: false, hata: 'Kalem listesi okunamadı.' }; }
  if (!(yil >= 2026) || !(ay >= 1 && ay <= 12) || !satirlar.length) return { ok: false, hata: 'Kapatılacak kalem yok.' };
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName(AY_KAPANIS_SAYFA_);
  if (!sh) {
    sh = ss.insertSheet(AY_KAPANIS_SAYFA_);
    sh.getRange(1, 1, 1, 7).setValues([['Yıl', 'Ay', 'Çiftlik', 'Gösterge', 'Değer', 'Kaynak', 'Kapanış tarihi']]);
  }
  var son = sh.getLastRow();
  if (son > 1) {
    var v = sh.getRange(2, 1, son - 1, 2).getValues();
    for (var i = v.length - 1; i >= 0; i--) if (parseInt(v[i][0], 10) === yil && parseInt(v[i][1], 10) === ay) sh.deleteRow(i + 2);
  }
  var tarih = Utilities.formatDate(new Date(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm');
  var yaz = satirlar.map(function (r) { return [yil, ay, String(r[0] || ''), String(r[1] || ''), Number(r[2]) || 0, String(r[3] || ''), tarih]; });
  sh.getRange(sh.getLastRow() + 1, 1, yaz.length, 7).setValues(yaz);
  return { ok: true, mesaj: ay + '/' + yil + ' ayı kapatıldı (' + yaz.length + ' kalem).' };
}
