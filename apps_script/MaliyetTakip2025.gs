/**
 * Maliyet Takip 2025 (2025 hasadı) › tarım bölümü → maliyet_takip_2025.json (07.12.2026 kararı: üretim yılı esası).
 * Kaynak: "ÇİFTLİKLER : MALİYET TAKİP 2025" › "MALİYET ÖZET TARIM" sayfası (salt okunur; kaynağa yazılmaz).
 * Sayfada her blok "<BLOK ADI> | ₺ | EKİM2024 … ARALIK | TOPLAM" başlığıyla başlar; altında İŞÇİLİK / AMORTİSMAN / DİĞER
 * (ortak gider) ve "ÜRÜN (… dekar)" ekiliş satırları bulunur. Ay başlığında yıl yoksa dosyanın yılı (2025) esas alınır.
 * Blokların ortak giderleri ay bazında toplanır. Hayvancılık, süt ve yem verisi 2026 dosyasında zaten 2025 aylarıyla
 * bulunduğundan burada okunmaz. KVKK: yalnızca ürün, dekar ve tutar; kişi bilgisi yok.
 */
var MT2025_KAYNAK_ = '18_x2OGW5Lb-cHt-JeQbbWYCByxfti5OqGAMG3oyRYdw';
var MT2025_AYLAR_ = ['OCAK', 'ŞUBAT', 'MART', 'NİSAN', 'MAYIS', 'HAZİRAN', 'TEMMUZ', 'AĞUSTOS', 'EYLÜL', 'EKİM', 'KASIM', 'ARALIK'];

function mt2025Id_() {
  var pr = PropertiesService.getScriptProperties(), id = pr.getProperty('MT2025_ID');
  if (id) { try { DriveApp.getFileById(id); return id; } catch (e) {} }
  var klasor = DriveApp.getFileById(UYGULAMA_DOSYALARI_.maliyet_takip_2026).getParents().next();
  var f = klasor.createFile('maliyet_takip_2025.json', '{}', 'application/json');
  pr.setProperty('MT2025_ID', f.getId());
  return f.getId();
}

function mt2025Ay_(h) {
  var s = String(h == null ? '' : h).toLocaleUpperCase('tr').replace(/\s+/g, '');
  for (var i = 0; i < 12; i++) {
    if (s.indexOf(MT2025_AYLAR_[i]) === 0) {
      var y = s.slice(MT2025_AYLAR_[i].length).match(/^(20\d\d)$/);
      return [y ? +y[1] : 2025, i + 1];
    }
  }
  if (h instanceof Date) return [h.getFullYear(), h.getMonth() + 1];
  return null;
}

function mt2025Uret_() {
  var t = SpreadsheetApp.openById(MT2025_KAYNAK_).getSheetByName('MALİYET ÖZET TARIM');
  if (!t) return { hata: 'MALİYET ÖZET TARIM sayfası bulunamadı.' };
  var v = t.getDataRange().getValues(), donem = null, blok = null, ortak = {}, ekilis = [];
  var URUN = { 'YONCA': 'Yonca', 'ARPA': 'Arpa', 'BUĞDAY': 'Buğday', 'TRİTİKALE': 'Tritikale', 'PANCAR': 'Şeker pancarı', 'MISIR SİLAJI': 'Mısır silajı', 'PATATES': 'Patates' };
  v.forEach(function (r) {
    if (String(r[1]).trim() === '₺') {
      donem = r.map(function (h, j) { return j >= 2 ? mt2025Ay_(h) : null; });
      var b = mtUst_(r[0]).replace(/\s*TARIM\s*$/, '').trim();
      // "PANAGRO TARIM" bloğu Aslım, Taşağıl ve Fidanlık tarlalarını birlikte içerir (kaynakta ayrılmamıştır;
      // Şekersüt o dönemde ayrı şirket olduğu için ayrı bloktadır). Ad, tek çiftliğe eşlenmeyecek biçimde yazılır.
      blok = b === 'ŞEKERSÜT' ? 'Şekersüt' : b === 'PANAGRO' ? 'Panagro Tarım (birleşik)' : (b.charAt(0) + b.slice(1).toLocaleLowerCase('tr'));
      return;
    }
    if (!donem || !r[1]) return;
    var ad = String(r[1]).trim(), ust = mtUst_(ad);
    var kalem = { 'İŞÇİLİK': 'iscilik', 'AMORTİSMAN': 'amortisman', 'DİĞER': 'diger' }[ust];
    if (kalem) {
      donem.forEach(function (ya, j) {
        if (!ya) return;
        var x = mtDeger_(r[j]);
        if (!mtSayiMi_(x) || !x) return;
        var k = ya[0] + '-' + ya[1], o = ortak[k] || (ortak[k] = { yil: ya[0], ay: ya[1], iscilik: 0, amortisman: 0, diger: 0 });
        o[kalem] += x;
      });
      return;
    }
    if (ust === 'TOPLAM' || ad.indexOf('(') < 0) return;
    var p = ad.indexOf('('), urun = ad.slice(0, p).trim(), dek = mtDeger_(ad.slice(p + 1).replace(/dekar/i, '').replace(')', '').trim());
    var aylik = {}, top = 0;
    donem.forEach(function (ya, j) {
      if (!ya) return;
      var x = mtDeger_(r[j]);
      if (mtSayiMi_(x) && x) { aylik[ya[0] + '-' + ('0' + ya[1]).slice(-2)] = x; top += x; }
    });
    ekilis.push({ ciftlik: blok, urun: URUN[mtUst_(urun)] || urun, dekar: mtSayiMi_(dek) ? dek : null, aylik: aylik, toplam: Math.round(top * 100) / 100 });
  });
  var o = {
    kaynak: 'ÇİFTLİKLER : MALİYET TAKİP 2025', uretim: 'sunucu (canlı, tam okuma; yalnızca tarım)',
    hayvancilik: [], tarim_ortak: Object.keys(ortak).map(function (k) { return ortak[k]; }), tarim_ekilis: ekilis,
    sut_litre: [], karkas: [], canli: [], yem: [], yem_genel: [],
    kontrol: { ref_hatalari: [], ozet_ref: 0, toplam_2025_pangev_kopya: 0, tasagil_2026_ocak_2025_kopya: false, sut_tablo_disi_hucre: [],
      yem_toplama_alinmayan: [], tarim_ortak_toplam_yazili: null },
    kaynakGuncelleme: Utilities.formatDate(DriveApp.getFileById(MT2025_KAYNAK_).getLastUpdated(), 'Europe/Istanbul', 'dd.MM.yyyy HH:mm')
  };
  var id = mt2025Id_();
  DriveApp.getFileById(id).setContent(JSON.stringify(o));
  try { CacheService.getScriptCache().remove('dosya_maliyet_takip_2025_' + id + '_n'); } catch (e) {}
  return { ekilis: ekilis.length, ortakAy: o.tarim_ortak.length };
}

/** Kaynak değiştiyse yeniden üretir. */
function mt2025Guncelle_() {
  var pr = PropertiesService.getScriptProperties(), imza = String(DriveApp.getFileById(MT2025_KAYNAK_).getLastUpdated().getTime());
  if (pr.getProperty('mt2025Uretim') === imza && pr.getProperty('MT2025_ID')) return { durum: 'güncel' };
  var r = mt2025Uret_();
  if (!r.hata) pr.setProperty('mt2025Uretim', imza);
  return r;
}

/** Editörden elle çalıştırmak için. */
function maliyetTakip2025Oku() { Logger.log(JSON.stringify(mt2025Uret_())); }
