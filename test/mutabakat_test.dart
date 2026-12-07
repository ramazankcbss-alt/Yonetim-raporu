import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/koordinasyon.dart';
import 'package:yonetim_raporu/veri/mutabakat.dart';

void main() {
  // Sentetik değerler (gerçek veri değildir).
  final m = OrtakVeriMerkezi([
    const Olgu(G.hayvan, 'Şekersüt', 2040, 3, 100, Bolum.suruEnvanteri),
    const Olgu(G.hayvan, 'Şekersüt', 2040, 3, 101, Bolum.gunlukRapor),
    const Olgu(G.dogum, 'Şekersüt', 2040, 3, 7, Bolum.suruEnvanteri),
    const Olgu(G.dogum, 'Şekersüt', 2040, 3, 7, Bolum.suruHareketleri),
    const Olgu(G.kesim, 'Şekersüt', 2040, 3, 2, Bolum.gunlukRapor),
    const Olgu(G.yemTl, 'Şekersüt', 2040, 3, 1000000, Bolum.muhasebe),
    const Olgu(G.yemTl, 'Şekersüt', 2040, 3, 1000400, Bolum.maliyetTakip),
    const Olgu(G.sutLitre, 'Şekersüt', 2040, 3, 5000, Bolum.ciftlikSonuclari),
  ], bugun: DateTime(2040, 6, 1));

  test('mutabakat: sayıda 1 baş fark "fark var", aynı sayı "mutabık", tutarda binde 1 yuvarlama kabul', () {
    final s = mutabakatHesapla(m, (yil: 2040, ay: 3), bugun: DateTime(2040, 6, 1));
    MKalem k(String g) => s.kalemler.firstWhere((x) => x.gosterge.anahtar == g);
    expect(k(G.hayvan).durum, MDurum.fark);
    expect(k(G.hayvan).farkli.single.bolum, Bolum.gunlukRapor);
    expect(k(G.dogum).durum, MDurum.mutabik);
    expect(k(G.kesim).durum, MDurum.bekleniyor);
    expect(k(G.yemTl).durum, MDurum.mutabik);
    expect(k(G.sutLitre).durum, MDurum.tekKaynak);
    expect(s.kayitSuresi, isFalse);
    expect(s.hazir, isFalse);
  });

  test('mutabakat: izleyen ayın 10una kadar SAP kayıt süresi', () {
    final s = mutabakatHesapla(m, (yil: 2040, ay: 3), bugun: DateTime(2040, 4, 9));
    expect(s.kayitSuresi, isTrue);
    expect(kayitSonGunu((yil: 2040, ay: 12)), DateTime(2041, 1, 10));
  });
}
