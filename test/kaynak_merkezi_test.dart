// Sentetik veri: Kaynak Merkezi genel analizi.
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/kaynak_merkezi.dart';

void main() {
  test('Türkçe sayı ve sayısal sütun özeti', () {
    expect(kmSayi('1.234,5'), 1234.5);
    expect(kmSayi('%9,2'), 9.2);
    expect(kmSayi('16.271.214'), 16271214);
    expect(kmSayi('ASLIM'), isNull);
    const s = KmSayfa('Tonaj', [
      ['', 'Dekar', 'Verim'],
      ['A', '100', '8.000'],
      ['B', '200', '9.000'],
      ['C', '•••', '10.000'],
    ], baslikSatiri: 0);
    final a = kmSayfaAnalizi(s);
    expect(a.sutun, 3);
    final dekar = a.sayisal.firstWhere((x) => x.ad == 'Dekar');
    expect(dekar.toplam, 300);
    expect(a.sayisal.firstWhere((x) => x.ad == 'Verim').ortalama, 9000);
  });

  test('metin değerleri ve durum', () {
    final l = kmMetinDegerleri('Toplam hayvan: 46\nKöreltilmemiş 12 adet\nAçıklama satırı');
    expect(l.first, ('Toplam hayvan', '46'));
    expect(l.length, 2);
    final d = KmDosya.json({'id': '1', 'ad': 'x.pdf', 'tur': 'application/pdf', 'klasor': 'K', 'durum': 'islenmedi'});
    expect(d.okunabilir, isFalse); // kapsam: yalnızca Excel / E-Tablo
    expect(d.turAdi, 'PDF');
    final e = KmDosya.json({'id': '2', 'ad': 'tonaj.xlsx', 'tur': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'klasor': 'K', 'durum': 'islenmedi'});
    expect(e.dahilEdilebilir && e.okunabilir, isTrue);
    final t = KmDosya.json({'id': '3', 'ad': 'SPERMA TEKLİF.xlsx', 'tur': 'application/vnd.ms-excel', 'klasor': 'K', 'durum': 'islenmedi'});
    expect(t.okunabilir, isFalse);
  });
}
