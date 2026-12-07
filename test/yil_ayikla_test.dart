import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/stok_suru.dart';
import 'package:yonetim_raporu/veri/yil_ayikla.dart';
import 'package:yonetim_raporu/veri/yil_karsilastirma.dart';

// Sentetik veri; gerçek kayıt içermez.
void main() {
  test('yilAyikla yalnızca seçili yılın kayıtlarını bırakır', () {
    final j = <String, dynamic>{
      'kayitlar': [
        {'tarih': '05.03.2025', 'x': 1},
        {'tarih': '2026-04-01', 'x': 2},
        {'yil': 2026, 'ay': 5, 'x': 3},
        {'ad': 'tanım', 'x': 4},
      ],
      'aylik': {'2025-11': 1, '2026-01': 2, 'toplam': 3},
      '2025': {'a': 1},
      '2026': {'a': 2},
      'satirlar': [
        ['12.01.2025', 1],
        ['12.01.2026', 2],
        ['başlık', 0],
      ],
      'dosyalar': [{'tarih': '01.01.2025'}],
    };
    final a = yilAyikla(j, 2026);
    expect([for (final m in a['kayitlar']) m['x']], [2, 3, 4]);
    expect(a['aylik'], {'2026-01': 2, 'toplam': 3});
    expect(a.containsKey('2025'), isFalse);
    expect(a['2026'], {'a': 2});
    expect((a['satirlar'] as List).length, 2);
    expect(a['dosyalar'], j['dosyalar']);
    expect(identical(yilAyikla(j, null), j), isTrue);
  });

  test('kayitYili: tek başına ay numarası yıl sayılmaz', () {
    expect(kayitYili({'ay': 10}), isNull);
    expect(kayitYili({'ay': '2026-10'}), 2026);
    expect(kayitYili({'donem': '15/11/2025'}), 2025);
  });

  test('yıllara göre karşılaştırma aynı dönemi toplar', () {
    List<double?> s(List<double> v) => [...v, ...List<double?>.filled(12 - v.length, null)];
    final h = SuruHareketleri(veri: {
      'A': {
        2025: {'TÜM SÜRÜ': s([100, 110, 120, 130]), 'DOĞUM': s([5, 5, 5, 5]), 'ÖLEN BUZAĞI': s([1, 0, 1, 0])},
        2026: {'TÜM SÜRÜ': s([140, 150]), 'DOĞUM': s([6, 7]), 'ÖLEN BUZAĞI': s([0, 2])},
      },
    });
    final k = yillaraGoreKarsilastir(h, [2025, 2026, 2027]);
    expect(k.single.ay, 2);
    expect([for (final r in k.single.satirlar) r.yil], [2025, 2026]);
    expect(k.single.satirlar.first.suru, 110);
    expect(k.single.satirlar.first.dogum, 10);
    expect(k.single.satirlar.first.olen, 1);
    expect(k.single.satirlar.last.dogum, 13);
  });
}
