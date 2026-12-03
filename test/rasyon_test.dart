// Sentetik veri: gerçek dosya değildir.
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/ciftlik_rapor_tam.dart';
import 'package:yonetim_raporu/veri/rasyon.dart';

Map<String, dynamic> _ay(String c, int ay, double fiyatArpa) => {
      'ad': 'ornek $c $ay rasyon',
      'ciftlik': c,
      'yil': 2026,
      'ay': ay,
      'gruplar': [
        {
          'ad': 'Sağmal',
          'hayvan': 100,
          'yemlenen': 95,
          'kalemler': [
            {'ad': 'MISIR SILAJ', 'anahtar': 'mısır silajı', 'miktar': 20, 'gunlukKg': 1900, 'fiyat': 4, 'gunlukTl': 7600, 'basTl': 80},
            {'ad': 'ARPA', 'anahtar': 'arpa', 'miktar': 2, 'gunlukKg': 190, 'fiyat': fiyatArpa, 'gunlukTl': 190 * fiyatArpa, 'basTl': 2 * fiyatArpa},
          ],
          'gunlukKg': 2090,
          'gunlukTl': 7600 + 190 * fiyatArpa,
          'basKg': 22,
          'basTl': 80 + 2 * fiyatArpa,
        }
      ],
    };

void main() {
  test('hammadde anahtarı farklı yazımları birleştirir', () {
    expect(rasyonAnahtari('SÜT 19 80 YEMİ '), rasyonAnahtari('SÜT 1980'));
    expect(rasyonAnahtari('SAP BALYASI'), 'saman');
    expect(rasyonAnahtari('MISIR SILAJ'), 'mısır silajı');
    expect(rasyonAnahtari('SODA - TAMPONLAYICI(TURUNCU BEYAZ)'), 'tamponlayıcı');
  });

  test('aylık tahmin, sıralama, fiyat tutarsızlığı ve muhasebe karşılaştırması', () {
    final r = Rasyonlar.json({
      'aylar': [_ay('Pan-Gev', 11, 15.4), _ay('Şekersüt', 11, 2), _ay('Şekersüt', 10, 2)],
      'hatalar': [],
    });
    expect(r.ciftlikler, ['Şekersüt', 'Pan-Gev']);
    final o = r.ciftlik('Şekersüt').first;
    final a = o.detay!;
    expect(o.gunlukTl, 7980);
    expect(a.ay, 11);
    expect(a.gunlukTl, 7980);
    expect(a.aylikTl, 7980 * 30);
    expect(a.basGunlukTl, closeTo(79.8, 0.001));
    expect(fiyatTutarsizliklari(r).single, contains('Pan-Gev 15,40 TL'));
    final muh = CiftlikRaporTam(yem: const [CrTuketim(2026, 11, '1613', 'MISIR SİLAJI', 'İNEK', 50000, 200000)]);
    final k = rasyonKarsilastir(a, muhasebe: muh);
    expect(k.first.karsi, 50000);
    expect(k.first.rasyon, 2090 * 30);
    final h = hammaddeMutabakati(a, muhasebeYemi(muh, 'Şekersüt', 2026, 11));
    expect(h.firstWhere((x) => x.$1 == 'MISIR SILAJ').$3, 50000);
  });
  test('hafif özet (ayrıntısız) ile fiyat karşılaştırması', () {
    final r = Rasyonlar.json({
      'zaman': '02.12.2026 05:00',
      'aylar': [
        {'ad': 'a', 'ciftlik': 'Pan-Gev', 'yil': 2026, 'ay': 11, 'hayvan': 100, 'gunlukKg': 2000, 'gunlukTl': 5000, 'fiyatlar': {'arpa': ['ARPA', 15.4]}},
        {'ad': 'b', 'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 11, 'hayvan': 200, 'gunlukKg': 4000, 'gunlukTl': 9000, 'fiyatlar': {'arpa': ['ARPA', 2]}},
      ],
    });
    final o = r.ciftlik('Şekersüt').single;
    expect(o.detay, isNull);
    expect(o.basGunlukTl, 45);
    expect(o.aylikTl, 9000 * 30);
    expect(r.zaman, '02.12.2026 05:00');
    expect(fiyatTutarsizliklari(r).single, contains('Pan-Gev 15,40 TL'));
  });

  test('yalnızca 2025 ve sonrası; yıllara ayrılır', () {
    final r = Rasyonlar.json({
      'aylar': [
        {'ad': 'x', 'ciftlik': 'Aslım', 'yil': 2024, 'ay': 5, 'hayvan': 10, 'gunlukKg': 1, 'gunlukTl': 1},
        {'ad': 'a', 'ciftlik': 'Aslım', 'yil': 2025, 'ay': 1, 'hayvan': 100, 'gunlukKg': 1000, 'gunlukTl': 1000},
        {'ad': 'b', 'ciftlik': 'Aslım', 'yil': 2026, 'ay': 2, 'hayvan': 200, 'gunlukKg': 2000, 'gunlukTl': 2800},
      ],
    });
    final muh = CiftlikRaporTam(duranVarlik: const [CrTuketim(2026, 2, '1605', 'ARPA', 'KG', 60000, 600000)]);
    final y = rasyonYillari(r.ciftlik('Aslım'), muh);
    expect(y.map((e) => e.yil), [2026, 2025]);
    expect(y.first.planKg, 2000 * 28);
    expect(y.first.gercekKg, 60000);
    expect(y.first.gercekTl, 600000);
    expect(y.first.basGunlukTl, closeTo(600000 / (200 * 28), 0.0001));
    expect(y.last.gercekTl, 0);
    expect(y.last.aySayisi, 1);
  });

  test('maliyet muhasebe ortalama fiyatıyla; dosya fiyatı kullanılmaz; önceki ay ve diğer çiftlik yedeği', () {
    final a = RsAy.json(_ay('Şekersüt', 11, 2));
    final muh = CiftlikRaporTam(
      yem: const [CrTuketim(2026, 10, '1613', 'MISIR SİLAJI', 'İNEK', 100000, 212000)],
      duranVarlik: const [CrTuketim(2026, 11, '1614', 'ARPA(HAMMADDE)', 'KG', 1000, 10470)],
    );
    final m = rasyonMaliyeti(a, muh);
    expect(m.fiyatlar['mısır silajı']!.fiyat, closeTo(2.12, 0.0001));
    expect(m.fiyatlar['mısır silajı']!.kaynak, contains('son kayıt'));
    expect(m.fiyatlar['arpa']!.kaynak, contains('Pan-Gev'));
    expect(m.gunlukTl, closeTo(1900 * 2.12 + 190 * 10.47, 0.01));
    expect(rasyonMaliyeti(a, null).gunlukTl, 0);
  });

  test('vardiya yükleme ve ahır dağıtımı', () {
    final a = RsAy.json({
      'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 12,
      'gruplar': [
        {'ad': 'Sağmal Yüksek Verim', 'gunlukKg': 10422, 'kalemler': []},
      ],
      'vardiyalar': [
        {'sayfa': 'YEM RASYONLAR 1. VARDİYA', 'no': 1, 'tarih': '02.12.2026', 'gruplar': [
          {'ad': 'Sağmal Yüksek Verim', 'ogun': 2, 'toplamKg': 5211,
            'kalemler': [{'ad': 'YONCA', 'anahtar': 'yonca', 'miktar': 3, 'ogunOrani': 0.5, 'kg': 376, 'yukleme': 376}],
            'ahirlar': [{'ad': 'AHIR 5 SOL', 'hayvan': 86, 'kg': 1844, 'yuzde': 1.03, 'kalan': 3368}]},
        ]},
      ],
    });
    expect(a.vardiyalar.single.gruplar.single.hayvan, 86);
    expect(a.vardiyalar.single.gruplar.single.kalemler.single.yukleme, 376);
    expect(rsGrupAnahtari('Sağmal Yüksek Verim '), rsGrupAnahtari(a.gruplar.single.ad));
  });
}
