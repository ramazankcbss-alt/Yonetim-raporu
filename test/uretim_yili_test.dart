import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/maliyet_takip.dart';
import 'package:yonetim_raporu/veri/uretim_yili.dart';

// Sentetik veri; gerçek kayıt içermez.
MaliyetTakip _mt(List<MtOrtak> ortak, List<MtEkilis> ekilis) => MaliyetTakip(
      kaynak: 'test', hayvan: const [], ortak: ortak, ekilis: ekilis, sut: const [], karkas: const [], canli: const [], yem: const [],
      yemGenel: const {}, refHatalari: const [], ozetRef: 0, toplamPangevKopya: 0, tasagilKopya: false, sutTabloDisi: const [],
      yemToplamsiz: const [],
    );

void main() {
  test('fatura üretim yılı: Haziran–Mayıs penceresi', () {
    expect(faturaUretimYili(DateTime(2027, 1, 15)), 2026); // 2026 pancarının 2027'de yatan bedeli
    expect(faturaUretimYili(DateTime(2026, 6, 1)), 2026);
    expect(faturaUretimYili(DateTime(2026, 5, 31)), 2025);
  });

  test('genel gider o ay işlenen sezonların dekarı oranında bölünür', () {
    // Kasım 2026: 2026 sezonunda 300 da pancar hasadı, 2027 sezonunda 100 da mısır hazırlığı.
    final s2026 = _mt([const MtOrtak(2026, 11, 400, 0, 0), const MtOrtak(2026, 6, 50, 0, 0)], [
      const MtEkilis('A', 'Pancar', 300, {'2026-11': 10, '2026-06': 5}, 15),
    ]);
    final s2027 = _mt([const MtOrtak(2026, 11, 400, 0, 0)], [
      const MtEkilis('A', 'Mısır', 100, {'2026-11': 7}, 7),
    ]);
    final p26 = sezonOrtakPayi(2026, {2026: s2026, 2027: s2027});
    final p27 = sezonOrtakPayi(2027, {2026: s2026, 2027: s2027});
    expect(p26.firstWhere((o) => o.ay == 11).toplam, 300);
    expect(p27.single.toplam, 100);
    expect(p26.firstWhere((o) => o.ay == 6).toplam, 50); // yalnızca 2026 sezonu işleniyor
  });

  test('tek sezon dosyası varken genel gider değişmez', () {
    final s = _mt([const MtOrtak(2025, 8, 70, 10, 20)], const []);
    expect(sezonOrtakPayi(2026, {2026: s}).single.toplam, 100);
  });

  test('icmal işlemlerinin hasat yılı', () {
    expect(islemHasatYili(const TarimIslemAy('2026-11', 'A', 'BUĞDAY', 'ekim', 1)), 2027);
    expect(islemHasatYili(const TarimIslemAy('2026-11', 'A', 'ŞEKER PANCARI', 'hasat', 1)), 2026);
    expect(islemHasatYili(const TarimIslemAy('2026-11', 'A', '', 'bakim', 1)), 2027); // tarla hazırlığı
    expect(islemHasatYili(const TarimIslemAy('2026-05', 'A', 'BUĞDAY', 'bakim', 1)), 2026);
    expect(islemHasatYili(const TarimIslemAy('2026-09', 'A', 'MISIR SİLAJI', 'bakim', 1)), 2026);
  });

  test('genel gider icmal işlem sayısına göre bölünür', () {
    final s = _mt([const MtOrtak(2026, 11, 1000, 0, 0)], const []);
    final islem = islemAgirliklari(const [
      TarimIslemAy('2026-11', 'A', 'ŞEKER PANCARI', 'hasat', 3),
      TarimIslemAy('2026-11', 'A', 'BUĞDAY', 'ekim', 7),
    ]);
    expect(sezonOrtakPayi(2026, {2026: s}, islem: islem).single.toplam, 300);
    expect(sezonOrtakPayi(2027, {2026: s}, islem: islem).single.toplam, 700);
  });
}
