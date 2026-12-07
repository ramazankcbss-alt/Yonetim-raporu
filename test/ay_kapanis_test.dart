import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/ay_kapanis.dart';
import 'package:yonetim_raporu/veri/koordinasyon.dart';
import 'package:yonetim_raporu/veri/mutabakat.dart';

// Sentetik veri.
void main() {
  const g = Gosterge('hayvan', 'Hayvan mevcudu', 'baş', Bolum.suruEnvanteri);
  MutabakatAyi ay(double deger) => MutabakatAyi((yil: 2030, ay: 1), [
        MKalem(g, 'A', Olgu('hayvan', 'A', 2030, 1, deger, Bolum.suruEnvanteri), const [], MDurum.mutabik, ''),
      ], kayitSuresi: false);

  test('kapanış satırları ve değişim', () {
    final s = ay(100);
    expect(kapanisSatirlari(s).single, ['A', 'hayvan', 100.0, Bolum.suruEnvanteri.ad]);
    final k = ayKapanislari([
      [2030, 1, 'A', 'hayvan', 100, 'SAP', '01.02.2030 10:00'],
      [2030, 2, 'A', 'hayvan', 90, 'SAP', ''],
    ]);
    expect(ayinKapanisi(k, 2030, 1).length, 1);
    expect(kapanisDegisimleri(ayinKapanisi(k, 2030, 1), s), isEmpty);
    final d = kapanisDegisimleri(ayinKapanisi(k, 2030, 1), ay(101));
    expect(d.single.simdi, 101);
  });
}
