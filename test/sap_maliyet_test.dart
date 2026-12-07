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
}
