import 'maliyet_takip.dart';

/// Üretim yılı kuralı (07.12.2026 kararı): tarımda gelir ve gider takvim tarihine göre değil,
/// ürünün hasat (üretim) yılına göre hesaplanır.
/// * Ürünü belli kayıt: ürünün hasat yılı (Maliyet Takip dosyası = o yılın sezonu; ör. 2026 dosyası
///   Ağustos 2025 – Eylül 2026 masraflarını 2026 hasadına yazar).
/// * Fatura ve hesap pusulası: hasat yılının 1 Haziranı – ertesi yılın 31 Mayısı (ör. Ocak 2027'de
///   ödenen 2026 pancarı 2026'ya yazılır).
/// * Ürünü yazılmamış genel tarım gideri (işçilik, amortisman, diğer): o ay hangi sezonların tarlası
///   işleniyorsa (Maliyet Takip'te o ay doğrudan maliyeti olan ekilişler) ekili dekarları oranında bölünür.
///   O ay işlenen tarla kaydı yoksa gider, yazıldığı dosyanın sezonunda kalır.
library;

int faturaUretimYili(DateTime t) => t.month >= 6 ? t.year : t.year - 1;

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
List<MtOrtak> sezonOrtakPayi(int yil, Map<int, MaliyetTakip> sezonlar) {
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
    final dekar = {for (final s in sezonlar.entries) s.key: islenenDekar(s.value, e.key)};
    final top = dekar.values.fold(0.0, (a, b) => a + b);
    final pay = top > 0 ? (dekar[yil] ?? 0) / top : (dosyaYili == yil ? 1.0 : 0.0);
    if (pay == 0) continue;
    double? c(double? x) => x == null ? null : x * pay;
    out.add(MtOrtak(o.yil, o.ay, c(o.iscilik), c(o.amortisman), c(o.diger)));
  }
  out.sort((a, b) => a.yil != b.yil ? a.yil.compareTo(b.yil) : a.ay.compareTo(b.ay));
  return out;
}
