/// Üretim yılı kuralı (07.12.2026 kararı): tarımda gelir ve gider takvim tarihine göre değil,
/// ürünün hasat (üretim) yılına göre hesaplanır.
/// * Ürünü belli kayıt: ürünün hasat yılı (Maliyet Takip dosyası = o yılın sezonu; ör. 2026 dosyası
///   Ağustos 2025 – Eylül 2026 masraflarını 2026 hasadına yazar).
/// * Fatura ve hesap pusulası: hasat yılının 1 Haziranı – ertesi yılın 31 Mayısı (ör. Ocak 2027'de
///   ödenen 2026 pancarı 2026'ya yazılır).
/// * Ürünü yazılmamış genel tarım gideri (işçilik, amortisman, diğer): Tarım günlük icmalinde o ay yapılan
///   işlemlerin ait olduğu hasat yıllarına, işlem sayısı oranında bölünür (icmal satırlarının çoğunda dekar
///   yazılmadığından anahtar işlem sayısıdır). İcmal kaydı olmayan ayda, Maliyet Takip'te o ay doğrudan maliyeti
///   olan ekilişlerin dekarı kullanılır; o da yoksa gider yazıldığı dosyanın sezonunda kalır.
library;

import 'maliyet_takip.dart';

int faturaUretimYili(DateTime t) => t.month >= 6 ? t.year : t.year - 1;

/// Tarım günlük icmali › aylık işlem özeti satırı: [ay 'yyyy-MM', çiftlik, ürün, sınıf, işlem sayısı].
class TarimIslemAy {
  const TarimIslemAy(this.ay, this.ciftlik, this.urun, this.sinif, this.adet);
  final String ay, ciftlik, urun, sinif;
  final int adet;

  int get yil => int.parse(ay.substring(0, 4));
  int get ayNo => int.parse(ay.substring(5, 7));

  static TarimIslemAy? oku(Object? v) {
    if (v is! List || v.length < 5 || !RegExp(r'^20\d\d-\d\d$').hasMatch('${v[0]}')) return null;
    return TarimIslemAy('${v[0]}', '${v[1]}', '${v[2]}', '${v[3]}', (v[4] as num?)?.toInt() ?? 0);
  }
}

final _kislik = RegExp(r'BUĞDAY|ARPA|TRİTİKALE|ÇAVDAR|YULAF|FİĞ', caseSensitive: false);

/// Bir icmal işleminin hasat yılı:
/// * Hasat işlemi (söküm, hasat, biçim, yükleme…): işlemin yılı.
/// * Kışlık hububat (buğday, arpa, tritikale…), Ağustos ve sonrası: ertesi yılın hasadı (güz ekimi ve hazırlığı).
/// * Yonca: Ağustos ve sonrası ekim ertesi yıla; bakım ve biçim işlem yılına.
/// * Diğer ürünler ve ürünü yazılmamış işler, Ekim ve sonrası: ertesi yılın hasadı (ör. mısır tarlası hazırlığı).
int islemHasatYili(TarimIslemAy x) {
  if (x.sinif == 'hasat') return x.yil;
  final u = x.urun.toUpperCase();
  if (_kislik.hasMatch(u)) return x.ayNo >= 8 ? x.yil + 1 : x.yil;
  if (u.contains('YONCA')) return x.sinif == 'ekim' && x.ayNo >= 8 ? x.yil + 1 : x.yil;
  return x.ayNo >= 10 ? x.yil + 1 : x.yil;
}

/// Ay ('yyyy-MM') → hasat yılı → işlem sayısı.
Map<String, Map<int, double>> islemAgirliklari(List<TarimIslemAy> l) {
  final m = <String, Map<int, double>>{};
  for (final x in l) {
    final h = m.putIfAbsent(x.ay, () => {});
    final y = islemHasatYili(x);
    h[y] = (h[y] ?? 0) + x.adet;
  }
  return m;
}

String _ay(int y, int a) => '$y-${a.toString().padLeft(2, '0')}';

/// [ay] ayında [mt] sezonunda işlenen ekili alan (dekar).
double islenenDekar(MaliyetTakip mt, String ay) {
  var t = 0.0;
  for (final e in mt.ekilis) {
    if ((e.aylik[ay] ?? 0) > 0) t += e.dekar ?? 0;
  }
  return t;
}

/// Sezonlar (hasat yılı → Maliyet Takip dosyası) arasında genel tarım giderlerinin [yil] sezonuna düşen kısmı.
/// Aynı ay birden çok dosyada yazılıysa en yeni sezon dosyasındaki tutar esas alınır (bir kez sayılır).
List<MtOrtak> sezonOrtakPayi(int yil, Map<int, MaliyetTakip> sezonlar, {Map<String, Map<int, double>> islem = const {}}) {
  final kaynak = <String, (int, MtOrtak)>{};
  for (final s in sezonlar.entries) {
    for (final o in s.value.ortak) {
      final k = _ay(o.yil, o.ay);
      final eski = kaynak[k];
      if (eski == null || s.key > eski.$1) kaynak[k] = (s.key, o);
    }
  }
  final out = <MtOrtak>[];
  for (final e in kaynak.entries) {
    final (dosyaYili, o) = e.value;
    final icmal = islem[e.key] ?? const <int, double>{};
    final dekar = icmal.isNotEmpty ? icmal : {for (final s in sezonlar.entries) s.key: islenenDekar(s.value, e.key)};
    final top = dekar.values.fold(0.0, (a, b) => a + b);
    final pay = top > 0 ? (dekar[yil] ?? 0) / top : (dosyaYili == yil ? 1.0 : 0.0);
    if (pay == 0) continue;
    double? c(double? x) => x == null ? null : x * pay;
    out.add(MtOrtak(o.yil, o.ay, c(o.iscilik), c(o.amortisman), c(o.diger)));
  }
  out.sort((a, b) => a.yil != b.yil ? a.yil.compareTo(b.yil) : a.ay.compareTo(b.ay));
  return out;
}
