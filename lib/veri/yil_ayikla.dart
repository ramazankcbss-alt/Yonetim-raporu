/// Yıl ayıklama (07.12.2026 kararı): uygulama hangi yıl seçildiyse yalnızca o yıla ait kayıtları gösterir;
/// yıllar birbirine karışmaz. Karşılaştırma yalnızca Yıllar ekranındaki "Yıllara göre karşılaştırma" bölümündedir.
///
/// Sunucudan gelen veri (JSON) ekranlara verilmeden önce ayıklanır:
/// * Listede tarihi (yil, tarih, gun, donem, ay anahtarı ya da satırın ilk hücresi) başka yıla ait olan kayıt çıkarılır.
/// * Anahtarı yıl ("2025") ya da yıl-ay ("2025-11") olan haritalarda yalnızca seçili yılın anahtarı kalır.
/// * Tarihi olmayan kayıtlar (tanımlar, kişi listesi, parsel çizimleri, dosya bilgileri) olduğu gibi kalır.
/// Kaynak dosyalara dokunulmaz; ayıklama yalnızca uygulamanın gösterimidir.
library;

/// Ayıklanmayan üst düzey alanlar: tarla sezonları (kendi sezon seçimi var), dosya ve kaynak bilgileri, tanımlar.
const yilAyiklanmayan = {
  'dosyalar', 'kaynakTarihleri', 'gelenDosyalar', 'kaynakEnvanteri', 'kaynakTablolari', 'paylasim', 'paylasimlar',
  'kisiler', 'personelListesi', 'vetKodlari', 'vetPanelAcik', 'parselAdi', 'parselSinir', 'sezonParsel', 'sezonParselSiniri',
  'tarlaSezonlari', 'ekim', 'hasat', 'cks', 'ekimPlani', 'ekimDuzeltme', 'resmiParsel', 'dersler', 'hasatDurumu',
  'uretimYeri', 'tarimIslem', 'yilDosyalari', 'acilisDevri', 'ayKapanis', 'hatalar', 'zaman', 'surum', 'ok',
};

final _yilAnahtari = RegExp(r'^(20\d\d)$');
final _yilAyAnahtari = RegExp(r'^(20\d\d)-(\d{1,2})$');
final _tarihGGAAYYYY = RegExp(r'^\s*\d{1,2}[./]\d{1,2}[./](20\d\d)');
final _tarihISO = RegExp(r'^\s*(20\d\d)-\d{2}-\d{2}');

/// Bir değerin (tarih metni ya da yıl sayısı) yılı.
int? metinYili(Object? x) {
  if (x is num) return x >= 2000 && x < 2100 ? x.toInt() : null;
  if (x is! String) return null;
  final s = x.trim();
  if (_yilAnahtari.firstMatch(s) case final m?) return int.parse(m.group(1)!);
  if (_tarihISO.firstMatch(s) case final m?) return int.parse(m.group(1)!);
  if (_tarihGGAAYYYY.firstMatch(s) case final m?) return int.parse(m.group(1)!);
  if (_yilAyAnahtari.firstMatch(s) case final m?) return int.parse(m.group(1)!);
  return null;
}

/// Kaydın yılı: yil → tarih → gun → donem alanlarından ilk bulunan.
int? kayitYili(Map<String, dynamic> m) {
  for (final k in const ['yil', 'tarih', 'gun', 'donem', 'ay']) {
    if (!m.containsKey(k)) continue;
    final v = m[k];
    // "ay" yalnızca "2026-10" biçimindeyse yıl taşır; tek başına ay numarası (10) yıl değildir.
    if (k == 'ay' && v is! String) continue;
    final y = metinYili(v);
    if (y != null) return y;
  }
  return null;
}

/// JSON'u seçili yıla göre ayıklar ([yil] null ise olduğu gibi döner).
Map<String, dynamic> yilAyikla(Map<String, dynamic> j, int? yil, {Set<String> haric = yilAyiklanmayan}) {
  if (yil == null) return j;
  return {
    for (final e in j.entries)
      if (!_baskaYilAnahtari(e.key, yil)) e.key: haric.contains(e.key) ? e.value : _ayikla(e.value, yil),
    // Yıla bağlı kaynak seçimi için (ör. 2027'den itibaren üretim sonucu yıllık tarım icmalinden gelir).
    '_secilenYil': yil,
  };
}

bool _baskaYilAnahtari(String k, int yil) {
  if (_yilAnahtari.firstMatch(k) case final m?) return int.parse(m.group(1)!) != yil;
  if (_yilAyAnahtari.firstMatch(k) case final m?) return int.parse(m.group(1)!) != yil;
  return false;
}

/// Tablo satırı ([tarih, …]) ise ilk hücredeki tarihin yılı.
int? satirYili(List r) {
  if (r.isEmpty || r.first is! String) return null;
  final s = r.first as String;
  if (_tarihISO.firstMatch(s) case final m?) return int.parse(m.group(1)!);
  if (_tarihGGAAYYYY.firstMatch(s) case final m?) return int.parse(m.group(1)!);
  return null;
}

Object? _ayikla(Object? x, int yil) {
  if (x is List) {
    return [
      for (final e in x)
        if (!(e is Map<String, dynamic> && (kayitYili(e) ?? yil) != yil) && !(e is List && (satirYili(e) ?? yil) != yil))
          _ayikla(e, yil),
    ];
  }
  if (x is Map<String, dynamic>) {
    return {
      for (final e in x.entries)
        if (!_baskaYilAnahtari(e.key, yil)) e.key: _ayikla(e.value, yil),
    };
  }
  return x;
}
