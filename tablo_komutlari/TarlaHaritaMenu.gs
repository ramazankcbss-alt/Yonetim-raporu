/**
 * TARIM GÜNLÜK İCMAL dosyası için "Tarla Haritası" menüsü (Uzantılar › Apps Script'e yapıştırılır).
 *
 * Harita, Yönetim Raporu uygulamasındaki Tarla Haritaları ekranının aynısıdır: parsel seçilir, ürün / tohum / dekar
 * belirlenir, parsel bölünür veya birleştirilir. Kayıtlar uygulamanın Sezon_Parselleri sayfasına yazılır; uygulama ve
 * bu dosya aynı kaydı görür. Bu dosyada harita verisi tutulmaz.
 *
 * Bağlantı: uygulamada Paylaşım › yeni paylaşım (Tarla Haritaları açık, gerekiyorsa "Düzenleyebilir") ile alınan
 * bağlantı bir kez "Harita bağlantısını tanımla" ile girilir. Bağlantı kodda değil, dosyanın belge ayarlarında saklanır.
 * KVKK: Panel yalnızca şirket hesabıyla açılır; kişi adı, telefon vb. okunmaz ve yazılmaz.
 */
var TH_ANAHTAR_ = 'TARLA_HARITA_BAGLANTISI';

/** Menü: aynı projedeki VetMenu.gs'in onOpen'ı çağırır (iki dosya birlikte kullanılır). */
function thMenu_() {
  SpreadsheetApp.getUi().createMenu('Tarla Haritası')
    .addItem('Haritayı aç', 'tarlaHaritasiAc')
    .addSeparator()
    .addItem('Harita bağlantısını tanımla', 'tarlaHaritaBaglantisi')
    .addToUi();
}

function tarlaHaritasiAc() {
  var ui = SpreadsheetApp.getUi();
  var link = PropertiesService.getDocumentProperties().getProperty(TH_ANAHTAR_);
  if (!link) {
    ui.alert('Tarla Haritası', 'Harita bağlantısı tanımlı değil. Önce "Harita bağlantısını tanımla" ile uygulamadaki paylaşım bağlantısını girin.', ui.ButtonSet.OK);
    return;
  }
  var html = '<div style="font-family:sans-serif;font-size:14px;line-height:1.5">' +
    '<p>Harita yeni sekmede açılır. Parsele dokunup ürün, tohum ve dekarı belirleyin; kayıt uygulamaya da yansır.</p>' +
    '<p><a id="ac" target="_blank" style="display:inline-block;background:#3D7A55;color:#fff;padding:10px 16px;border-radius:8px;text-decoration:none">Haritayı aç</a></p>' +
    '<p style="color:#64748b;font-size:12px">Şirket Google hesabıyla açılır. Açılmazsa tarayıcının açılır pencere engelini kaldırın.</p></div>' +
    '<script>var a=document.getElementById("ac");a.href=' + JSON.stringify(link) + ';' +
    'a.onclick=function(){setTimeout(function(){google.script.host.close();},300);};' +
    'var w=window.open(a.href,"_blank");if(w){google.script.host.close();}</script>';
  ui.showModalDialog(HtmlService.createHtmlOutput(html).setWidth(380).setHeight(200), 'Tarla Haritası');
}

function tarlaHaritaBaglantisi() {
  var ui = SpreadsheetApp.getUi();
  var c = ui.prompt('Harita bağlantısı', 'Uygulamadaki Paylaşım ekranından alınan Tarla Haritası bağlantısını yapıştırın:', ui.ButtonSet.OK_CANCEL);
  if (c.getSelectedButton() !== ui.Button.OK) return;
  var link = String(c.getResponseText() || '').trim();
  if (!/^https:\/\/[^\s?#]+\?panel=tarla&anahtar=[\w-]+$/.test(link)) {
    ui.alert('Bağlantı geçersiz', 'Bağlantı uygulamanın Paylaşım ekranındaki Tarla Haritası bağlantısı olmalıdır.', ui.ButtonSet.OK);
    return;
  }
  PropertiesService.getDocumentProperties().setProperty(TH_ANAHTAR_, link);
  ui.alert('Kaydedildi', 'Harita, "Tarla Haritası › Haritayı aç" ile açılır.', ui.ButtonSet.OK);
}
