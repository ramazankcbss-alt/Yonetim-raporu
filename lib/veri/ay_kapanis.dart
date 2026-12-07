/// Aylık kilit (07.12.2026 kararı): kayıt süresi dolan ve bütün kalemleri mutabık olan ay kapatılır; resmi kaynağın
/// kapanıştaki rakamları saklanır. Kaynakta sonradan değişiklik olursa kapanış rakamıyla karşılaştırılıp uyarı verilir;
/// rakam uygulamada düzeltilmez, kaynağında düzeltilir.
/// KVKK: yalnızca çiftlik, gösterge ve sayı / tutar.
library;

import 'mutabakat.dart';

class KapanisKaydi {
  const KapanisKaydi(this.yil, this.ay, this.ciftlik, this.gosterge, this.deger, this.kaynak, this.tarih);
  final int yil, ay;
  final String ciftlik, gosterge, kaynak, tarih;
  final double deger;

  /// Sunucu satırı: Yıl, Ay, Çiftlik, Gösterge, Değer, Kaynak, Kapanış tarihi.
  static KapanisKaydi? oku(List<Object?> r) {
    if (r.length < 5) return null;
    final y = int.tryParse('${r[0]}'), a = int.tryParse('${r[1]}');
    final d = r[4] is num ? (r[4] as num).toDouble() : double.tryParse('${r[4]}'.replaceAll(',', '.'));
    if (y == null || a == null || d == null) return null;
    return KapanisKaydi(y, a, '${r[2]}', '${r[3]}', d, r.length > 5 ? '${r[5]}' : '', r.length > 6 ? '${r[6]}' : '');
  }
}

List<KapanisKaydi> ayKapanislari(List<List<Object?>> satirlar) => [for (final r in satirlar) if (KapanisKaydi.oku(r) case final k?) k];

/// Ayın kapanış kayıtları (boşsa ay kapatılmamış).
List<KapanisKaydi> ayinKapanisi(List<KapanisKaydi> l, int yil, int ay) => [for (final k in l) if (k.yil == yil && k.ay == ay) k];

/// Kapatılacak satırlar: resmi kaynağı olan kalemler [çiftlik, gösterge, değer, kaynak].
List<List<Object>> kapanisSatirlari(MutabakatAyi s) => [
      for (final k in s.kalemler)
        if (k.resmi != null) [k.ciftlik, k.gosterge.anahtar, k.resmi!.deger, k.resmi!.bolum.ad],
    ];

class KapanisDegisimi {
  const KapanisDegisimi(this.kayit, this.simdi, this.ad);
  final KapanisKaydi kayit;

  /// Kaynağın bugünkü değeri (kayıt kaldırılmışsa null).
  final double? simdi;
  final String ad;
}

/// Kapanmış ayda resmi kaynağı sonradan değişen kalemler.
List<KapanisDegisimi> kapanisDegisimleri(List<KapanisKaydi> kapanis, MutabakatAyi s) {
  final out = <KapanisDegisimi>[];
  for (final k in kapanis) {
    final m = s.kalemler.where((x) => x.ciftlik == k.ciftlik && x.gosterge.anahtar == k.gosterge).firstOrNull;
    final simdi = m?.resmi?.deger;
    if (simdi == null || m == null || !mutabik(m.gosterge, k.deger, simdi)) {
      out.add(KapanisDegisimi(k, simdi, m?.gosterge.ad ?? k.gosterge));
    }
  }
  return out;
}
