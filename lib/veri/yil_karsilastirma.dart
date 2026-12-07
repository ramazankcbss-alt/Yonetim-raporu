import 'stok_suru.dart';

/// Yıllara göre karşılaştırma (Yıllar ekranı): her çiftlik için yılların aynı dönemi (Ocak–[ay]) yan yana.
/// Kaynak: Sürü Hareketleri (tam veri, yıl ayıklaması uygulanmadan). Yalnızca adet; oran ya da tahmin yok.
class YilSatiri {
  const YilSatiri(this.yil, this.suru, this.dogum, this.kesim, this.olen);
  final int yil;

  /// Dönem sonu tüm sürü (baş); dönem sonu ayı kayıtlı değilse null.
  final double? suru;
  final double dogum, kesim, olen;
}

class CiftlikKarsilastirma {
  const CiftlikKarsilastirma(this.ciftlik, this.ay, this.satirlar);
  final String ciftlik;

  /// Karşılaştırılan dönem: Ocak–[ay] (en son yılın son kayıtlı ayı).
  final int ay;
  final List<YilSatiri> satirlar;
}

List<CiftlikKarsilastirma> yillaraGoreKarsilastir(SuruHareketleri s, List<int> yillar) {
  final out = <CiftlikKarsilastirma>[];
  for (final c in s.ciftlikler) {
    // Son dolu ay: tüm sürünün sıfırdan büyük yazıldığı son ay (formülle sıfır yazılmış aylar sayılmaz).
    int son(int y) {
      for (var m = 12; m >= 1; m--) {
        if ((s.deger(c, y, m, 'TÜM SÜRÜ') ?? 0) > 0) return m;
      }
      return 0;
    }

    final dolu = [for (final y in yillar) if (son(y) > 0) y]..sort();
    if (dolu.length < 2) continue;
    final ay = son(dolu.last);
    double top(int y, double Function(int m) f) {
      var t = 0.0;
      for (var m = 1; m <= ay; m++) {
        t += f(m);
      }
      return t;
    }

    out.add(CiftlikKarsilastirma(c, ay, [
      for (final y in dolu)
        YilSatiri(y, s.deger(c, y, ay, 'TÜM SÜRÜ'), top(y, (m) => s.deger(c, y, m, 'DOĞUM') ?? 0),
            top(y, (m) => s.kesim(c, y, m)), top(y, (m) => s.olen(c, y, m))),
    ]));
  }
  return out;
}
