import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/sap_maliyet.dart';

void main() {
  test('SAP maliyet: ay içi tutar ardışık iki ay sonu toplamının farkıdır (sentetik)', () {
    Map<String, dynamic> g(String yer, String durum, int n, double gider) =>
        {'yer': yer, 'mlyt': 'D', 'durum': durum, 'n': n, 'gider': gider, 'sutMik': gider / 10};
    final v = SapMaliyet.json({
      'uretimYeri': {'9001': 'Örnek çiftlik'},
      'aylar': [
        {'yil': 2040, 'ay': 2, 'gruplar': [g('9001', 'YH', 10, 1500), g('9001', 'KS', 2, 300)]},
        {'yil': 2040, 'ay': 1, 'gruplar': [g('9001', 'YH', 9, 1000), g('9001', 'KS', 2, 300)]},
      ],
    });
    expect(v.aylar.first.ay, 1);
    expect(v.ayIci(v.aylar.first, '9001'), isNull);
    final d = v.ayIci(v.aylar.last, '9001')!;
    expect(d['gider'], 500);
    expect(d['sutMik'], 50);
    expect(v.aylar.last.hayvan('9001'), 10);
    expect(v.aylar.last.hayvan('9001', sadeceAktif: false), 12);
    expect(v.yerAdi('9001'), 'Örnek çiftlik');
  });
}
