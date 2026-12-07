import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/sap_maliyet.dart';

void main() {
  test('SAP maliyet: ay içi tutar ardışık iki ay sonu toplamının farkıdır (sentetik)', () {
    Map<String, dynamic> g(String yer, String durum, int n, double gider) =>
        {'yer': yer, 'mlyt': 'D', 'durum': durum, 'n': n, 'gider': gider, 'sutMik': gider / 10};
    final v = SapMaliyet.json({
      'uretimYeri': {'1613': 'Örnek çiftlik'},
      'aylar': [
        {'yil': 2040, 'ay': 2, 'gruplar': [g('1613', 'YH', 10, 1500), g('1613', 'KS', 2, 300)]},
        {'yil': 2040, 'ay': 1, 'gruplar': [g('1613', 'YH', 9, 1000), g('1613', 'KS', 2, 300), g('2302', 'YH', 5, 50)]},
      ],
    });
    expect(v.aylar.first.ay, 1);
    expect(v.ayIci(v.aylar.first, '1613'), isNull);
    final d = v.ayIci(v.aylar.last, '1613')!;
    expect(d['gider'], 500);
    expect(d['sutMik'], 50);
    expect(v.aylar.last.hayvan('1613'), 10);
    expect(v.aylar.last.hayvan('1613', sadeceAktif: false), 12);
    expect(v.yerAdi('1613'), 'Örnek çiftlik');
    expect(v.aylar.first.yerler.contains('2302'), isFalse);
  });

  test('SAP maliyet: ay içinde kesilen hayvanlar ve çiftlikteki hayvanların birikmiş maliyeti (sentetik)', () {
    Map<String, dynamic> g(String durum, String mlyt, int n, double gider, double gelir, double kg, double sure) =>
        {'yer': '1605', 'mlyt': mlyt, 'durum': durum, 'n': n, 'gider': gider, 'gelir': gelir, 'kar': gelir - gider, 'kg': kg, 'sure': sure};
    final v = SapMaliyet.json({
      'aylar': [
        {'yil': 2040, 'ay': 1, 'gruplar': [g('KS', 'B', 10, 1000, 1200, 5000, 100), g('YH', 'B', 20, 600, 0, 0, 80)]},
        {'yil': 2040, 'ay': 2, 'gruplar': [g('KS', 'B', 14, 1500, 1700, 7000, 150), g('YH', 'B', 16, 500, 0, 0, 70), g('OL', 'B', 1, 40, 0, 0, 2)]},
      ],
    });
    final ks = v.cikan(v.aylar.last, '1605', 'KS')!;
    expect(ks.n, 4);
    expect(ks.basina('gider'), 125);
    expect(ks.basina('kar'), 0);
    expect(ks.bolu('gider', 'kg'), 0.25);
    expect(ks.basina('sure'), 12.5);
    expect(v.cikan(v.aylar.last, '1605', 'OL')!.n, 1);
    expect(v.cikan(v.aylar.first, '1605', 'KS'), isNull);
    final ak = v.aktif(v.aylar.last, '1605', mlyt: 'B');
    expect(ak.n, 16);
    expect(ak.t['gider'], 500);
  });
}
