/// Rasyon ve Yem Tüketimi: çiftliklerin aylık rasyon dosyalarından (Drive › RASYON) grup bazında rasyon, hayvan sayısı, günlük
/// yem miktarı ve maliyeti; muhasebe yem tüketimi, Maliyet Takip ve Sürü Envanteri ile karşılaştırma.
/// Rasyon dosyası ayın planlanan rasyonunu gösterir: aylık değerler "günlük × ayın gün sayısı" tahminidir.
library;

import 'ciftlik_rapor_tam.dart';
import 'maliyet_takip.dart';
import 'suru_envanteri.dart';

double _n(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

/// Rasyon verisinin alındığı ilk yıl (karar: yalnızca 2025 ve sonrası; eski yıllar gösterilmez).
const rsIlkYil = 2025;

const rsAyAdlari = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

/// Çiftlik → muhasebe üretim yeri kodu.
const rsUretimYeri = {'Şekersüt': '1613', 'Pan-Gev': '1614', 'Aslım': '1605', 'Taşağıl': '1604'};

String _ascii(String t) => t
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c')
    .replaceAll(RegExp(r'[().,+\-_/]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Hammadde adının karşılaştırma anahtarı (sunucudaki rsAnahtar_ ile aynı kurallar; muhasebe malzeme adlarına da uygulanır).
String rasyonAnahtari(String ad) {
  final a = _ascii(ad);
  const es = [
    (r'^yonca', 'yonca'), (r'^(sap balya|saman)', 'saman'), (r'4 ?lu karisim', '4lü karışım'),
    (r'karisim silaj', 'karışım silajı'), (r'misir sila', 'mısır silajı'), (r'^arpa', 'arpa'),
    (r'^misir$|dane misir|kirma misir', 'mısır (dane)'), (r'pancar posa', 'pancar posası'),
    (r'^enerji', 'enerji plus'), (r'^soya', 'soya küspesi'), (r'sut ?19 ?80', 'süt yemi 19/80'),
    (r'besi gelistirme', 'besi geliştirme yemi'), (r'buzagi baslangic|yem buzagi', 'buzağı başlangıç yemi'),
    (r'sut premi', 'süt premiksi'), (r'besi premi', 'besi premiksi'),
    (r'tamponlayici|soda', 'tamponlayıcı'), (r'mermer tozu|^m tozu', 'mermer tozu'), (r'by ?pass', 'by-pass yağ'),
    (r'toksin', 'toksin bağlayıcı'), (r'tirnak', 'tırnak güçlendirici'), (r'karaciger', 'karaciğer koruyucu'),
    (r'rumen', 'rumen düzenleyici'), (r'sedatif', 'sedatif'), (r'magnezyum', 'magnezyum klorür'), (r'melas', 'melas'),
    (r'kepek', 'buğday kepeği'), (r'^tuz', 'tuz'), (r'biocehm|biochem', 'biochem'), (r'nutri ?lab', 'nutri lab'),
  ];
  for (final (d, k) in es) {
    if (RegExp(d).hasMatch(a)) return k;
  }
  return ad.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

class RsKalem {
  RsKalem.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        anahtar = '${j['anahtar'] ?? ''}',
        miktar = _n(j['miktar']),
        gunlukKg = _n(j['gunlukKg']),
        fiyat = _n(j['fiyat']),
        fiyatKaynak = '${j['fiyatKaynak'] ?? ''}',
        gunlukTl = _n(j['gunlukTl']),
        basTl = _n(j['basTl']);
  final String ad, anahtar, fiyatKaynak;
  final double miktar, gunlukKg, fiyat, gunlukTl, basTl;
}

class RsGrup {
  RsGrup.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        sayfa = '${j['sayfa'] ?? ''}',
        ogun = _n(j['ogun']),
        hayvan = _n(j['hayvan']),
        yemlenen = _n(j['yemlenen']),
        km = _n(j['km']),
        basKg = _n(j['basKg']),
        basTl = _n(j['basTl']),
        gunlukKg = _n(j['gunlukKg']),
        gunlukTl = _n(j['gunlukTl']),
        kalemler = [for (final x in (j['kalemler'] as List? ?? const [])) if (x is Map<String, dynamic>) RsKalem.json(x)];
  final String ad, sayfa;
  final double ogun, hayvan, yemlenen, km, basKg, basTl, gunlukKg, gunlukTl;
  final List<RsKalem> kalemler;
}

class RsAy {
  RsAy.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        ciftlik = '${j['ciftlik'] ?? ''}',
        yil = _n(j['yil']).toInt(),
        ay = _n(j['ay']).toInt(),
        fiyatListesi = j['fiyatListesi'] == true,
        gruplar = [for (final x in (j['gruplar'] as List? ?? const [])) if (x is Map<String, dynamic>) RsGrup.json(x)],
        uyarilar = [for (final x in (j['uyarilar'] as List? ?? const [])) '$x'];
  final String ad, ciftlik;
  final int yil, ay;
  final bool fiyatListesi;
  final List<RsGrup> gruplar;
  final List<String> uyarilar;

  String get donem => '${rsAyAdlari[(ay - 1).clamp(0, 11)]} $yil';
  int get gunSayisi => DateTime(yil, ay + 1, 0).day;
  double get hayvan => gruplar.fold(0.0, (t, g) => t + g.hayvan);
  double get gunlukKg => gruplar.fold(0.0, (t, g) => t + g.gunlukKg);
  double get gunlukTl => gruplar.fold(0.0, (t, g) => t + g.gunlukTl);
  double get aylikTl => gunlukTl * gunSayisi;
  double get aylikKg => gunlukKg * gunSayisi;
  double? get basGunlukTl => hayvan == 0 ? null : gunlukTl / hayvan;

  /// Hammadde anahtarı → (görünen ad, günlük kg, günlük TL, birim fiyat).
  Map<String, (String, double, double, double)> get hammaddeler {
    final m = <String, (String, double, double, double)>{};
    for (final g in gruplar) {
      for (final k in g.kalemler) {
        final o = m[k.anahtar];
        m[k.anahtar] = (o?.$1 ?? k.ad, (o?.$2 ?? 0) + k.gunlukKg, (o?.$3 ?? 0) + k.gunlukTl, k.fiyat > 0 ? k.fiyat : (o?.$4 ?? 0));
      }
    }
    return m;
  }
}

/// Liste için ay özeti (ayrıntı seçilince ayrıca yüklenir). Eski sunucu tam ayı gönderirse [detay] doludur.
class RsOzet {
  RsOzet.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        ciftlik = '${j['ciftlik'] ?? ''}',
        yil = _n(j['yil']).toInt(),
        ay = _n(j['ay']).toInt(),
        detay = j['gruplar'] is List ? RsAy.json(j) : null,
        _hayvan = _n(j['hayvan']),
        _gunlukKg = _n(j['gunlukKg']),
        _gunlukTl = _n(j['gunlukTl']),
        grupSayisi = _n(j['grupSayisi']).toInt(),
        fiyatlar = {
          if (j['fiyatlar'] is Map)
            for (final e in (j['fiyatlar'] as Map).entries)
              if (e.value is List && (e.value as List).length >= 2) '${e.key}': ('${(e.value as List)[0]}'.trim(), _n((e.value as List)[1])),
        };
  final String ad, ciftlik;
  final int yil, ay, grupSayisi;
  final RsAy? detay;
  final double _hayvan, _gunlukKg, _gunlukTl;

  /// Hammadde anahtarı → (görünen ad, birim fiyat).
  final Map<String, (String, double)> fiyatlar;

  String get donem => '${rsAyAdlari[(ay - 1).clamp(0, 11)]} $yil';
  int get gunSayisi => DateTime(yil, ay + 1, 0).day;
  double get hayvan => detay?.hayvan ?? _hayvan;
  double get gunlukKg => detay?.gunlukKg ?? _gunlukKg;
  double get gunlukTl => detay?.gunlukTl ?? _gunlukTl;
  double get aylikTl => gunlukTl * gunSayisi;
  double? get basGunlukTl => hayvan == 0 ? null : gunlukTl / hayvan;
  Map<String, (String, double)> get birimFiyatlar =>
      detay == null ? fiyatlar : {for (final e in detay!.hammaddeler.entries) if (e.value.$4 > 0) e.key: (e.value.$1, e.value.$4)};
}

class Rasyonlar {
  Rasyonlar({required this.aylar, required this.hatalar, this.atlanan = const [], required this.eksik, required this.dosyaSayisi, this.zaman = '', this.hazirlaniyor = false});
  factory Rasyonlar.json(Map<String, dynamic> j) => Rasyonlar(
        zaman: '${j['zaman'] ?? ''}',
        hazirlaniyor: j['hazirlaniyor'] == true,
        aylar: [
          for (final x in (j['aylar'] as List? ?? const []))
            if (x is Map<String, dynamic>) RsOzet.json(x),
        ].where((a) => a.yil >= rsIlkYil).toList(),
        hatalar: [for (final x in (j['hatalar'] as List? ?? const [])) if (x is Map) '${x['ad']}: ${x['hata']}'],
        atlanan: [for (final x in (j['atlanan'] as List? ?? const [])) if (x is Map) ('${x['ad']}'.trim(), '${x['neden'] ?? ''}')],
        eksik: _n(j['eksik']).toInt(),
        dosyaSayisi: _n(j['dosyaSayisi']).toInt(),
      );
  final List<RsOzet> aylar;
  final List<String> hatalar;

  /// Özetin hazırlandığı zaman (gg.aa.yyyy ss:dd).
  final String zaman;

  /// Sunucuda arka planda okuma sürüyor (sonuç birazdan güncellenecek).
  final bool hazirlaniyor;

  /// Aylık rasyon dosyası olarak tanınmayan dosyalar: (ad, neden).
  final List<(String, String)> atlanan;
  final int eksik, dosyaSayisi;

  List<String> get ciftlikler {
    final l = {for (final a in aylar) a.ciftlik}.toList();
    const sira = ['Şekersüt', 'Pan-Gev', 'Aslım', 'Taşağıl'];
    int s(String c) => sira.contains(c) ? sira.indexOf(c) : 9;
    l.sort((a, b) => s(a) != s(b) ? s(a) - s(b) : a.compareTo(b));
    return l;
  }

  /// Çiftliğin ayları, en yeni önce.
  List<RsOzet> ciftlik(String c) =>
      aylar.where((a) => a.ciftlik == c).toList()..sort((a, b) => (b.yil * 12 + b.ay).compareTo(a.yil * 12 + a.ay));
}

/// Bir çiftliğin bir yıllık rasyon özeti.
class RsYil {
  RsYil(this.yil, this.aylar);
  final int yil;
  final List<RsOzet> aylar;
  int get aySayisi => aylar.length;
  double get toplamTl => aylar.fold(0.0, (t, a) => t + a.aylikTl);
  double get toplamKg => aylar.fold(0.0, (t, a) => t + a.gunlukKg * a.gunSayisi);
  double get ortHayvan => aylar.isEmpty ? 0 : aylar.fold(0.0, (t, a) => t + a.hayvan) / aylar.length;

  /// Hayvan-gün ağırlıklı baş başı günlük maliyet.
  double? get basGunlukTl {
    final hg = aylar.fold(0.0, (t, a) => t + a.hayvan * a.gunSayisi);
    return hg == 0 ? null : toplamTl / hg;
  }
}

/// Çiftliğin yılları, en yeni önce.
List<RsYil> rasyonYillari(List<RsOzet> aylar) {
  final y = {for (final a in aylar) a.yil}.toList()..sort((a, b) => b.compareTo(a));
  return [for (final x in y) RsYil(x, aylar.where((a) => a.yil == x).toList())];
}

/// Bir karşılaştırma satırı: ölçü, rasyon değeri, karşı kaynak değeri.
class RsKarsilastirma {
  const RsKarsilastirma(this.olcu, this.rasyon, this.karsi, {this.birim = ''});
  final String olcu, birim;
  final double rasyon;
  final double? karsi;
  double? get fark => karsi == null ? null : rasyon - karsi!;
  double? get oran => karsi == null || karsi == 0 ? null : (rasyon - karsi!) / karsi! * 100;
}

/// Muhasebe (Çiftlik Raporları) yem tüketimi: üretim yeri ve ay için besi-düve + duran varlık (sağmal) tüketimi.
List<CrTuketim> muhasebeYemi(CiftlikRaporTam r, String ciftlik, int yil, int ay) {
  final uy = rsUretimYeri[ciftlik];
  if (uy == null) return const [];
  return [
    for (final t in [...r.yem, ...r.duranVarlik])
      if (t.yil == yil && t.ay == ay && (t.uy == uy || t.uy.startsWith('$uy ') || t.uy.startsWith('$uy-'))) t,
  ];
}

/// Hammadde bazında rasyon (aylık tahmini kg) ile muhasebe tüketimi (kg).
List<(String, double, double?, double?)> hammaddeMutabakati(RsAy a, List<CrTuketim> muh) {
  final m = <String, (double, double)>{};
  for (final t in muh) {
    final k = rasyonAnahtari(t.malzeme);
    final o = m[k];
    m[k] = ((o?.$1 ?? 0) + t.miktar, (o?.$2 ?? 0) + t.tutar);
  }
  final h = a.hammaddeler;
  final anahtarlar = {...h.keys, ...m.keys}.toList()..sort();
  return [
    for (final k in anahtarlar)
      (h[k]?.$1 ?? muh.firstWhere((t) => rasyonAnahtari(t.malzeme) == k).malzeme, (h[k]?.$2 ?? 0) * a.gunSayisi, m[k]?.$1, m[k]?.$2),
  ];
}

/// Rasyonun Maliyet Takip, muhasebe ve Sürü Envanteri ile karşılaştırması (bir çiftlik, bir ay).
List<RsKarsilastirma> rasyonKarsilastir(RsAy a, {MaliyetTakip? mt, CiftlikRaporTam? muhasebe, SuruEnvanteri? suru}) {
  final l = <RsKarsilastirma>[];
  final h = mt?.hayvan.where((x) => x.ciftlik == a.ciftlik && x.yil == a.yil && x.ay == a.ay).firstOrNull;
  if (h != null) {
    l.add(RsKarsilastirma('Aylık yem gideri — Maliyet Takip', a.aylikTl, h.yem, birim: 'TL'));
    l.add(RsKarsilastirma('Hayvan sayısı — Maliyet Takip', a.hayvan, h.hayvan, birim: 'baş'));
  }
  if (muhasebe != null) {
    final m = muhasebeYemi(muhasebe, a.ciftlik, a.yil, a.ay);
    if (m.isNotEmpty) {
      // Duran varlık satırlarında "ek" ölçü birimidir; kilogram dışındaki birimler (adet, litre…) kg toplamına katılmaz.
      final kgDisi = RegExp(r'^(adt|adet|ad|lt|l|litre|pk|paket|st|ton)$', caseSensitive: false);
      final kg = m.where((t) => !kgDisi.hasMatch(t.ek.trim()));
      l.add(RsKarsilastirma('Aylık yem tüketimi — muhasebe', a.aylikKg, kg.fold<double>(0, (t, x) => t + x.miktar), birim: 'kg'));
      l.add(RsKarsilastirma('Aylık yem tutarı — muhasebe', a.aylikTl, m.fold<double>(0, (t, x) => t + x.tutar), birim: 'TL'));
    }
  }
  if (suru != null) {
    final d = suru.ciftlik(a.ciftlik).where((x) => x.tarih != null && x.tarih!.year == a.yil && x.tarih!.month == a.ay).firstOrNull;
    if (d != null) l.add(RsKarsilastirma('Hayvan sayısı — SAP envanteri (${d.tarih!.day}.${d.tarih!.month})', a.hayvan, d.toplam.toDouble(), birim: 'baş'));
  }
  return l;
}

/// Aynı ayda aynı hammaddenin çiftlikler arasında farklı birim fiyatla hesaplanması (≥ %25 fark).
List<String> fiyatTutarsizliklari(Rasyonlar r) {
  final l = <String>[];
  final donemler = {for (final a in r.aylar) a.yil * 100 + a.ay};
  for (final d in donemler) {
    final aylar = r.aylar.where((a) => a.yil * 100 + a.ay == d).toList();
    if (aylar.length < 2) continue;
    final f = <String, List<(String, double, String)>>{};
    for (final a in aylar) {
      a.birimFiyatlar.forEach((k, v) {
        if (v.$2 > 0) f.putIfAbsent(k, () => []).add((a.ciftlik, v.$2, v.$1));
      });
    }
    f.forEach((k, v) {
      if (v.length < 2) return;
      final mn = v.map((x) => x.$2).reduce((a, b) => a < b ? a : b), mx = v.map((x) => x.$2).reduce((a, b) => a > b ? a : b);
      if (mn > 0 && mx / mn >= 1.25) {
        l.add('${aylar.first.donem} — ${v.first.$3}: ${v.map((x) => '${x.$1} ${x.$2.toStringAsFixed(2).replaceAll('.', ',')} TL').join(', ')}');
      }
    });
  }
  return l;
}
