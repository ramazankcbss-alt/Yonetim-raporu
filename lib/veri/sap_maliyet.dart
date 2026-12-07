/// SAP Çiftlik Maliyet Raporu (05 – Mali Raporlar › Çiftlikler Maliyet Raporu SAP).
/// Her ay sonu dökümü hayvan bazında birikimli tutarlardır; sunucu yalnızca üretim yeri × maliyet tipi × durum
/// toplamlarını gönderir. Ay içi tutar = bu ay sonu toplamı − önceki ay sonu toplamı.
/// KVKK: küpe, parti ve belge numarası sunucuda da okunmaz; burada yalnızca toplamlar vardır.
library;

double _n(Object? x) => x is num ? x.toDouble() : double.tryParse('$x') ?? 0;

class SmGrup {
  SmGrup.json(Map<String, dynamic> j)
      : yer = '${j['yer'] ?? ''}',
        mlyt = '${j['mlyt'] ?? ''}',
        durum = '${j['durum'] ?? ''}',
        n = _n(j['n']).toInt(),
        t = {for (final k in smAlanlar) k: _n(j[k])};
  final String yer, mlyt, durum;
  final int n;
  final Map<String, double> t;

  /// Çiftlikte bulunan hayvan (kesim, ölüm ve imha dışındaki durumlar).
  bool get aktif => !const {'KS', 'OL', 'IM'}.contains(durum);
}

class SmAy {
  SmAy.json(Map<String, dynamic> j)
      : yil = _n(j['yil']).toInt(),
        ay = _n(j['ay']).toInt(),
        tarih = '${j['tarih'] ?? ''}',
        kaynak = '${j['kaynak'] ?? ''}',
        satir = _n(j['satir']).toInt(),
        hata = j['hata'] == null ? null : '${j['hata']}',
        gruplar = [
          for (final g in (j['gruplar'] as List? ?? const []))
            if (g is Map<String, dynamic> && smUretimYerleri.contains('${g['yer']}')) SmGrup.json(g)
        ];
  final int yil, ay, satir;
  final String tarih, kaynak;
  final String? hata;
  final List<SmGrup> gruplar;

  int get anahtar => yil * 12 + ay;
  Iterable<String> get yerler => gruplar.map((g) => g.yer);

  /// Üretim yerinin (isteğe bağlı süzgeçle) toplamları.
  Map<String, double> toplam(String yer, {bool Function(SmGrup)? suz}) {
    final o = {for (final k in smAlanlar) k: 0.0};
    for (final g in gruplar) {
      if (g.yer != yer || (suz != null && !suz(g))) continue;
      for (final k in smAlanlar) {
        o[k] = o[k]! + g.t[k]!;
      }
    }
    return o;
  }

  int hayvan(String yer, {bool sadeceAktif = true}) =>
      gruplar.where((g) => g.yer == yer && (!sadeceAktif || g.aktif)).fold(0, (t, g) => t + g.n);
}

class SapMaliyet {
  SapMaliyet.json(Map<String, dynamic> j)
      : zaman = '${j['zaman'] ?? ''}',
        kalan = _n(j['kalan']).toInt(),
        hatalar = [for (final h in (j['hatalar'] as List? ?? const [])) '$h'],
        uretimYeri = {for (final e in ((j['uretimYeri'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
        aylar = [for (final a in (j['aylar'] as List? ?? const [])) if (a is Map<String, dynamic>) SmAy.json(a)]
          ..sort((a, b) => a.anahtar.compareTo(b.anahtar));
  final String zaman;
  final int kalan;
  final List<String> hatalar;
  final Map<String, String> uretimYeri;
  final List<SmAy> aylar;

  bool get bos => aylar.isEmpty;
  String yerAdi(String kod) => uretimYeri[kod] ?? (kod.isEmpty ? 'Belirtilmemiş' : 'Üretim yeri $kod');

  /// Bir önceki ayın dökümü (yalnızca hemen önceki ay; arada eksik ay varsa null).
  SmAy? onceki(SmAy a) => aylar.where((x) => x.anahtar == a.anahtar - 1 && x.hata == null).firstOrNull;

  /// Ay içi tutarlar: ay sonu toplamı − önceki ay sonu toplamı (önceki ay yoksa null).
  Map<String, double>? ayIci(SmAy a, String yer, {bool Function(SmGrup)? suz}) {
    final o = onceki(a);
    if (o == null) return null;
    final b = a.toplam(yer, suz: suz), c = o.toplam(yer, suz: suz);
    return {for (final k in smAlanlar) k: b[k]! - c[k]!};
  }
}

/// Toplanan alanlar (sunucudaki SM_TOPLA_ ile aynı).
const smAlanlar = [
  'gelir', 'gider', 'kar', 'sas', 'kyr', 'rasyonMik', 'rasyonTut', 'munferit', 'sutMik', 'sutTut', 'kesimhane', 'kg',
  'yavru', 'dIsc', 'eIsc', 'amort', 'enerji', 'genel', 'bakim', 'diger', 'sure',
];

/// Ekranda gösterilen kalemler: (alan, ad, tutar mı).
const smKalemler = <(String, String, bool)>[
  ('gider', 'Toplam gider', true),
  ('sas', 'Hayvan alış bedeli (SAS)', true),
  ('kyr', 'Kayan ortalama fiyat (hayvan stok değeri)', true),
  ('rasyonTut', 'Rasyon (yem)', true),
  ('munferit', 'Münferit tüketim', true),
  ('dIsc', 'Direkt işçilik', true),
  ('eIsc', 'Endirekt işçilik', true),
  ('amort', 'Amortisman', true),
  ('enerji', 'Enerji', true),
  ('genel', 'Genel üretim', true),
  ('bakim', 'Bakım onarım', true),
  ('gelir', 'Toplam gelir', true),
  ('sutTut', 'Süt tutarı', true),
  ('kesimhane', 'Kesimhane alım tutarı', true),
  ('yavru', 'Yavru tutarı', true),
  ('kar', 'Kâr tutarı', true),
  ('rasyonMik', 'Rasyon miktarı', false),
  ('sutMik', 'Süt miktarı', false),
];

/// Kapsamdaki üretim yerleri (kullanıcı kararı, 07.12.2026): Taşağıl, Aslım, Tarım, Şekersüt, Pan-Gev. Diğer kodlar gösterilmez.
const smUretimYerleri = {'1604', '1605', '1611', '1613', '1614'};

/// SAP maliyet tipi kodları.
const smMaliyetTipi = {'A': 'Duran varlık', 'B': 'Besi', 'D': 'Damızlık', 'Y': 'Yavru', 'X': 'Besi – YOY'};
