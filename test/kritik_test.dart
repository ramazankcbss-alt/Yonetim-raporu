// Sentetik veri: Kritik Göstergeler ve çapraz kontroller.
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/hastalik.dart';
import 'package:yonetim_raporu/veri/kritik.dart';
import 'package:yonetim_raporu/veri/model.dart';
import 'package:yonetim_raporu/veri/stok_suru.dart';
import 'package:yonetim_raporu/veri/sureme.dart';

void main() {
  final bugun = DateTime(2030, 3, 20); // Çarşamba
  // 2–15 Mart (iki tam hafta): Fethiye 1.000 sağılır, 900 satılır; ikinci hafta 850 satılır.
  final gunluk = [
    for (var d = 2; d <= 15; d++)
      GunlukSatir(
        tarih: DateTime(2030, 3, d),
        fethiye: Suru(sagmal: 50, sut: 1000, satilan: d <= 8 ? 900 : 850),
        erentepe: const Suru(sagmal: 10, sut: 100, satilan: 100),
      ),
  ];
  final sureme = SuremeArsiv(
    dogum: [],
    tohumlama: [
      SuremeSatir(DateTime(2030, 2, 10), 'Şekersüt', 'Gözlem', {'adet': 40}, alt: 'İnek|1. tohumlama'),
      SuremeSatir(DateTime(2030, 2, 11), 'Şekersüt', 'Gözlem', {'adet': 60}, alt: 'İnek|3. ve üzeri'),
    ],
    boga: [],
    senk: [],
    gebelik: [
      SuremeSatir(DateTime(2030, 3, 5), 'Şekersüt', 'Gebe', {'adet': 30}, alt: 'İnek'),
      SuremeSatir(DateTime(2030, 3, 5), 'Şekersüt', 'Boş', {'adet': 10}, alt: 'İnek'),
    ],
    asi: [],
    gelen: [],
    satis: [],
    sut: [],
    diger: [],
    suru: [
      SuremeSatir(DateTime(2030, 1, 1), 'Şekersüt', 'Sürü durumu', {'sagmal': 60, 'uygun_duve': 5}),
      SuremeSatir(DateTime(2030, 3, 14), 'Şekersüt', 'Sürü durumu', {'sagmal': 50, 'uygun_duve': 20}),
    ],
    olusturma: '',
  );
  final hastalik = [
    for (var a = 1; a <= 2; a++) HastalikKaydi(2030, a, 'Şekersüt', 'İnek', 'Mastit', 'Tedavi (kalım)', 10, gun: 5),
    const HastalikKaydi(2030, 3, 'Şekersüt', 'İnek', 'Mastit', 'Tedavi (kalım)', 20, gun: 10),
  ];
  final sayim = StokSayimi(donemNo: 203002, sayfalar: {
    '1613': [
      const StokKalemi(kod: '1', ad: 'SPERMA HOLSTEIN', stok: 200, sayim: 100, anacTuketim: 80, gencTuketim: 20),
      const StokKalemi(kod: '2', ad: 'FATROXIMIN MASTİT', stok: 100, sayim: 50, anacTuketim: 50),
      const StokKalemi(kod: '3', ad: 'KAN ALMA TÜPÜ', stok: 300, sayim: 100, anacTuketim: 0),
      const StokKalemi(kod: '4', ad: 'MISIR SILAJI', sayim: 1000000),
    ],
  });

  KritikSonuc hesapla({List<TakipGirisi> girisler = const []}) => kritikHesapla(
        gunluk: gunluk,
        sureme: sureme,
        hastalik: hastalik,
        suru: const SuruHareketleri(),
        sayimlar: [sayim],
        girisler: girisler,
        bugun: bugun,
      );

  test('satılamayan süt haftalık oran ve hedef', () {
    final s = hesapla().gostergeler.firstWhere((g) => g.ad == 'Satılamayan süt');
    // Son tam hafta 11–17 Mart (5 günlük veri): 5 × 150 / 5 × 1100 = %13,6; önceki hafta %10,4
    expect(s.deger, '%13,6');
    expect(s.durum, KDurum.uyari); // önceki haftadan %10'dan fazla kötü
    final h = hesapla(girisler: [TakipGirisi(tarih: DateTime(2030, 1, 1), gosterge: 'Hedef: Satılamayan süt (%)', deger: 15)])
        .gostergeler
        .firstWhere((g) => g.ad == 'Satılamayan süt');
    expect(h.durum, KDurum.hedefte);
  });

  test('mastit, gebelik ve tekrarlayan tohumlama', () {
    final g = hesapla().gostergeler;
    expect(g.firstWhere((x) => x.ad == 'Mastit').deger, '20');
    expect(g.firstWhere((x) => x.ad == 'Mastit').durum, KDurum.uyari);
    expect(g.firstWhere((x) => x.ad == 'Gebelik oranı').deger, '%75,0');
    expect(g.firstWhere((x) => x.ad == 'Tekrarlayan tohumlama').deger, '%60,0');
    expect(g.firstWhere((x) => x.ad == 'Sağmal sayısı').deger, '50');
  });

  test('çapraz kontroller', () {
    final k = hesapla().kontroller;
    // 100 doz sperma; Şubat'ta 100 tohumlama kayıtlı → tutarlı
    expect(k.firstWhere((x) => x.ad.startsWith('Harcanan sperma')).durum, KDurum.hedefte);
    // Şubat: 50 tüp, 10 vaka → vaka başına 5
    final m = k.firstWhere((x) => x.ad.startsWith('Mastit ilacı'));
    expect(m.satirlar.single.$2, contains('vaka başına 5,0'));
    // Kan alma tüpü: 300 − 100 − 0 = 200 açıklanmayan
    final d = k.firstWhere((x) => x.ad.startsWith('Stok'));
    expect(d.durum, KDurum.uyari);
    expect(d.satirlar.single.$1, contains('KAN ALMA'));
    // Tek sayım: ardışık sayım kontrolü bekliyor
    expect(k.firstWhere((x) => x.ad.startsWith('Ardışık')).durum, KDurum.veriYok);
  });

  test('Takip_Girişleri satırı okunur', () {
    final t = TakipGirisi.oku(['05.03.2030', 'Şekersüt', 'Somatik hücre (bin/ml)', '250', 'bin/ml', 'deneme'])!;
    expect(t.deger, 250);
    expect(t.tarih, DateTime(2030, 3, 5));
  });
}
