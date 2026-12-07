import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/kapanis.dart';

// Sentetik veri.
void main() {
  test('aylık kapsam: kayıtlı, gecikmiş ve süresi içindeki aylar', () {
    final k = aylikKapsam(
        baslik: 'X', kaynak: 'Y', sorumlu: 'Z', yil: 2030, mevcut: {1, 2, 3, 4, 5, 6, 7, 8, 9}, bugun: DateTime(2030, 12, 7));
    // Ekim süresi 10 Kasım'da doldu → gecikti; Kasım'ın süresi 10 Aralık → süre içinde; Aralık bitmedi.
    expect(k.durum, KDurum.gecikti);
    expect(k.aciklama, contains('Kayıtlı: Ocak–Eylül'));
    expect(k.aciklama, contains('Gecikti: Ekim'));
    expect(k.aciklama, contains('Kayıt süresi içinde: Kasım'));
    expect(k.aciklama, isNot(contains('Aralık')));
  });

  test('bütün aylar kayıtlıysa tamamlandı', () {
    final k = aylikKapsam(baslik: 'X', kaynak: 'Y', sorumlu: 'Z', yil: 2030, mevcut: {for (var i = 1; i <= 12; i++) i}, bugun: DateTime(2031, 2, 1));
    expect(k.durum, KDurum.tamam);
  });
}
