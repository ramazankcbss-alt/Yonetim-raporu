// Sentetik veri: süt maliyeti sapma nedenleri (yem fiyat / miktar ayrıştırması, amortisman, işçilik).
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/ciftlik_rapor.dart';
import 'package:yonetim_raporu/veri/ciftlik_rapor_tam.dart';
import 'package:yonetim_raporu/veri/maliyet_takip.dart';
import 'package:yonetim_raporu/veri/sapma_neden.dart';
import 'package:yonetim_raporu/veri/stok_suru.dart';

BirimAy _b(String urun, int ay, double litre, double yem, double direkt) => BirimAy(
    urun: urun, yil: 2026, ayNo: ay, miktar: litre, toplam: yem + direkt, bilesen: {'Hammadde (yem)': yem, 'Direkt işçilik': direkt},
    satisMiktar: 0, satisTl: 0, tutarsiz: false);

void main() {
  // Ay 1-2: 100 inek (90 sağmal + 10 kuru), günde 10 kg pelet (10 ₺/kg), 30 L/sağmal/gün.
  // Ay 3: pelet 12 ₺/kg ve günde 11 kg; verim aynı.
  final mt = MaliyetTakip(
    kaynak: 'ÇİFTLİKLER : MALİYET TAKİP 2026', hayvan: const [], ortak: const [], ekilis: const [], sut: const [], karkas: const [],
    canli: const [],
    yem: [
      const MtYem('Şekersüt anaç', 'SÜT YEMİ PELET', 1, 100.0 * 31 * 10, 100.0 * 31 * 10 * 10),
      const MtYem('Şekersüt anaç', 'SÜT YEMİ PELET', 2, 100.0 * 28 * 10, 100.0 * 28 * 10 * 10),
      const MtYem('Şekersüt anaç', 'SÜT YEMİ PELET', 3, 100.0 * 31 * 11, 100.0 * 31 * 11 * 12),
    ],
    yemGenel: const {}, refHatalari: const [], ozetRef: 0, toplamPangevKopya: 0, tasagilKopya: false, sutTabloDisi: const [], yemToplamsiz: const [],
  );
  final suru = SuruHareketleri(veri: {
    'Şekersüt': {
      2026: {'SAĞMAL': [90, 90, 90, ...List<double?>.filled(9, null)], 'KURU': [10, 10, 10, ...List<double?>.filled(9, null)]},
    },
  });
  final muhasebe = CiftlikRaporu(baslik: '', kaynak: '', donem: '', gelir: const [], aylik: const [], tarim: const [], tesvik: const {}, birim: [
    _b(kSekersut, 1, 90.0 * 31 * 30, 100.0 * 31 * 10 * 10, 50000),
    _b(kSekersut, 2, 90.0 * 28 * 30, 100.0 * 28 * 10 * 10, 50000),
    _b(kSekersut, 3, 90.0 * 31 * 30, 100.0 * 31 * 11 * 12, 150000),
  ]);
  const c = SutCiftligi('Şekersüt', '1613', 'Şekersüt anaç', kSekersut);

  test('yem artışı fiyat ve miktar etkisine ayrılır', () {
    final y = yemAyristir(c, 2026, 3, mt, muhasebe, suru)!;
    const litre = 90 * 31 * 30.0;
    expect(y.bazTlL, closeTo(100 * 10 * 10 / (90 * 30), 1e-9));
    expect(y.fiyatEtkisi, closeTo(100 * 31 * 11 * 2 / litre, 1e-9)); // 2 ₺/kg zam, Mart miktarıyla
    expect(y.miktarEtkisi, closeTo(100 * 31 * 1 * 10 / litre, 1e-9)); // 1 kg/anaç/gün fazla, eski fiyatla
    expect(y.kgAnacBaz, closeTo(10, 1e-9));
    expect(y.kgAnacEyl, closeTo(11, 1e-9));
    expect(y.verim, closeTo(30, 1e-9));
  });

  test('amortisman benzer oranda artınca olası muhasebe kaydı; personel toplamı sabitken direkt işçilik artışı dağıtım farkı', () {
    final gider = <CrGider>[
      for (var a = 1; a <= 3; a++) ...[
        CrGider(2026, a, '1613', '41.Amortismanlar', '7306060252 AMORTİSMAN- BİNALAR', a == 3 ? 165 : 100),
        CrGider(2026, a, '1613', '41.Amortismanlar', '7306060253 AMORTİSMAN-TESİS MAKİNA VE CİHAZLAR', a == 3 ? 33 : 20),
        CrGider(2026, a, '1613', '41.Amortismanlar', '7306060254 AMORTİSMAN- TAŞITLAR', a == 3 ? 66 : 40),
        CrGider(2026, a, '1613', '41.Amortismanlar', '7306060255 AMORTİSMAN- DEMİRBAŞLAR', a == 3 ? 82.5 : 50),
        CrGider(2026, a, '1613', '2.İşçi Ücret ve Giderleri', '', 1000),
        CrGider(2026, a, '1613', '27.Sigorta Giderleri', '7304040080 CANLI HAYVAN SİGORTA GİDERLERİ', a == 3 ? 300 : 100),
      ],
      const CrGider(2025, 3, '1613', '27.Sigorta Giderleri', '7304040080 CANLI HAYVAN SİGORTA GİDERLERİ', 100),
    ];
    final l = sutMaliyetNedenleri(c: c, yil: 2026, ay: 3, muhasebe: muhasebe, suru: suru, mt: mt, tam: CiftlikRaporTam(gider: gider));
    final am = l.firstWhere((b) => b.baslik == 'Amortisman');
    expect(am.tur, NedenTuru.muhasebeKaydi);
    expect(am.olasi, isTrue);
    final is_ = l.firstWhere((b) => b.baslik == 'İşçilik');
    expect(is_.tur, NedenTuru.dagitimFarki);
    expect(l.first.baslik, 'Hammadde (yem)');
    final ge = l.firstWhere((b) => b.baslik == 'Genel üretim giderleri');
    expect(ge.tur, NedenTuru.gercek);
    expect(ge.not, contains('3,0 kat'));
  });

  test('personel gideri azalmışken direkt işçilik artışı da dağıtım farkı; personel taşıma araç bölümünde', () {
    final gider = <CrGider>[
      for (var a = 1; a <= 3; a++) ...[
        CrGider(2026, a, '1613', '2.İşçi Ücret ve Giderleri', '', a == 3 ? 850 : 1000),
        CrGider(2026, a, '1613', '2.İşçi Ücret ve Giderleri', '7303033010 PERSONEL TAŞIMA GİDERLERİ', a == 3 ? 200 : 100),
      ],
    ];
    final l = sutMaliyetNedenleri(c: c, yil: 2026, ay: 3, muhasebe: muhasebe, suru: suru, mt: mt, tam: CiftlikRaporTam(gider: gider));
    final is_ = l.firstWhere((b) => b.baslik == 'İşçilik');
    expect(is_.tur, NedenTuru.dagitimFarki);
    expect(is_.not, contains('azaldığı'));
    final ar = l.firstWhere((b) => b.baslik == 'Araç kaynaklı');
    expect(ar.satirlar.first.etiket, contains('taşıma'));
  });
}
