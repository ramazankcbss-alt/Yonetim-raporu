// Ortak Veri Merkezi testleri. Yalnızca test için yapay örnek veri; gerçek şirket rakamı içermez.
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/ciftlik_rapor.dart';
import 'package:yonetim_raporu/veri/ciftlik_rapor_tam.dart';
import 'package:yonetim_raporu/veri/genel_soru.dart';
import 'package:yonetim_raporu/veri/hastalik.dart';
import 'package:yonetim_raporu/veri/koordinasyon.dart';
import 'package:yonetim_raporu/veri/model.dart';
import 'package:yonetim_raporu/veri/rasyon.dart';
import 'package:yonetim_raporu/veri/suru_envanteri.dart';

SuruEnvanteri _suru() => SuruEnvanteri(
      dokumler: [
        SuruDokumu.json({'ad': 'env eylül', 'ciftlik': 'Şekersüt', 'tarih': '2030-09-30', 'toplam': 1000}),
        SuruDokumu.json({'ad': 'env ağustos', 'ciftlik': 'Şekersüt', 'tarih': '2030-08-31', 'toplam': 1000}),
        // Aynı ayın daha eski dökümü kullanılmaz.
        SuruDokumu.json({'ad': 'env eylül ara', 'ciftlik': 'Şekersüt', 'tarih': '2030-09-15', 'toplam': 900}),
        // Ay içi ara döküm ay sonu sayılmaz.
        SuruDokumu.json({'ad': 'env ekim ara', 'ciftlik': 'Şekersüt', 'tarih': '2030-10-04', 'toplam': 1500}),
      ],
      olum: {
        'Şekersüt': {'2030-09': OlumAyi.json({'n': 6, 'olum': 6})},
      },
      gunluk: {
        'Şekersüt': {
          '2030-09': {'son': 1100, 'olum': 6},
        },
      },
      hatalar: const [],
      eksik: 0,
      dosyaSayisi: 3,
    );

Rasyonlar _rasyon() => Rasyonlar(
      aylar: [
        RsOzet.json({'tur': 'rasyon', 'ciftlik': 'Şekersüt', 'yil': 2030, 'ay': 9, 'hayvan': 1200}),
      ],
      tuketimler: [
        RsOzet.json({'tur': 'tuketim', 'ciftlik': 'Şekersüt', 'yil': 2030, 'ay': 9, 'sistemKg': 600000}),
        RsOzet.json({'tur': 'tuketim', 'ciftlik': 'Şekersüt', 'yil': 2030, 'ay': 8, 'sistemKg': 620000}),
      ],
      hatalar: const [],
      eksik: 0,
      dosyaSayisi: 3,
    );

BirimAy _sut(int ay, double miktar, double toplam, double yem, double amortisman) => BirimAy(
      urun: 'Süt – Şekersüt',
      yil: 2030,
      ayNo: ay,
      miktar: miktar,
      toplam: toplam,
      bilesen: {'Hammadde (yem)': yem, 'Amortisman': amortisman, 'Direkt işçilik': toplam - yem - amortisman},
      satisMiktar: miktar,
      satisTl: miktar * 30,
      tutarsiz: false,
    );

CiftlikRaporu _rapor() => CiftlikRaporu(
      baslik: 'Örnek',
      kaynak: 'Örnek dosya',
      donem: 'Ocak–Eylül 2030',
      gelir: const [],
      aylik: const [],
      birim: [
        _sut(8, 300000, 9000000, 4500000, 1500000), // 30 ₺/L
        _sut(9, 300000, 10800000, 4500000, 3000000), // 36 ₺/L; amortisman +5 ₺/L
      ],
      tarim: const [],
      tesvik: const {},
    );

const _muhasebe = CiftlikRaporTam(
  sayfalar: [CrSayfa('x', 1, 1)],
  duranVarlik: [
    CrTuketim(2030, 9, '1613', 'MISIR SILAJI', 'KG', 500000, 1000000),
    CrTuketim(2030, 9, '1613', 'SÜT 19 YEMİ PELET', 'KG', 100000, 2000000),
  ],
  gider: [
    CrGider(2030, 8, '1613', '6.Enerji Su ve İşletme Yakıtları', 'ELEKTRİK GİDERLERİ', 300000),
    CrGider(2030, 9, '1613', '6.Enerji Su ve İşletme Yakıtları', 'ELEKTRİK GİDERLERİ', 900000),
    CrGider(2030, 9, '1613', '11.Makine Bakım Onarım Giderleri', 'MAKİNE TESİS.B. ONA. GİDERLERİ', 50000),
    // Ücret satırları merkeze alınmaz.
    CrGider(2030, 9, '1613', '2.İşçi Ücret ve Giderleri', 'NORMAL ÇALIŞMA ÜCRETİ', 700000),
  ],
);

List<GunlukSatir> _gunluk() => [
      for (var g = 1; g <= 30; g++)
        GunlukSatir(
          tarih: DateTime(2030, 9, g),
          fethiye: const Suru(toplam: 1000, sagmal: 400, sut: 10000),
          erentepe: const Suru(),
        ),
    ];

OrtakVeriMerkezi _merkez({List<HastalikKaydi>? hastalik}) => OrtakVeriMerkezi.kur(
      suru: _suru(),
      rasyon: _rasyon(),
      rapor: _rapor(),
      muhasebe: _muhasebe,
      gunluk: _gunluk(),
      hastalik: hastalik ??
          const [
            HastalikKaydi(2030, 8, 'Şekersüt', 'İnek', 'Mastitis', 'Tedavi (kalım)', 20),
            HastalikKaydi(2030, 9, 'Fethiye', 'İnek', 'Mastitis', 'Tedavi (kalım)', 40),
          ],
      bugun: DateTime(2030, 10, 5),
    );

void main() {
  test('çiftlik adları ortak ada çevrilir', () {
    expect(koordinasyonCiftligi('Fethiye Şube'), 'Şekersüt');
    expect(koordinasyonCiftligi('ŞEKER SÜT'), 'Şekersüt');
    expect(koordinasyonCiftligi('Erentepe'), 'Pan-Gev');
    expect(koordinasyonCiftligi('PANGEV'), 'Pan-Gev');
    expect(koordinasyonCiftligi('1605'), 'Aslım');
    expect(koordinasyonCiftligi('ESK-Taşağıl'), 'Taşağıl');
    expect(koordinasyonCiftligi('Merkez'), isNull);
  });

  test('her gösterge resmi kaynaktan okunur, diğerleri kontrol değeridir', () {
    final m = _merkez();
    final h = m.deger(G.hayvan, 'Şekersüt', 2030, 9)!;
    expect(h.bolum, Bolum.suruEnvanteri);
    expect(h.deger, 1000); // ayın son SAP dökümü
    expect(m.hepsi(G.hayvan, 'Şekersüt', 2030, 9).map((o) => o.bolum),
        containsAll([Bolum.suruEnvanteri, Bolum.rasyonYem, Bolum.gunlukRapor]));
    expect(m.deger(G.yemKg, 'Şekersüt', 2030, 9)!.bolum, Bolum.rasyonYem);
    expect(m.deger(G.yemTl, 'Şekersüt', 2030, 9)!.bolum, Bolum.muhasebe);
    expect(m.deger(G.sutMaliyet, 'Şekersüt', 2030, 9)!.deger, closeTo(36, 0.001));
  });

  test('ücret ayrıntısı merkeze alınmaz', () {
    final m = _merkez();
    expect(m.olgular.where((o) => o.bolum == Bolum.muhasebe).map((o) => o.gosterge).toSet(),
        isNot(contains(anyOf('iscilik', 'ucret'))));
    expect(m.deger(G.enerjiTl, 'Şekersüt', 2030, 9)!.deger, 900000);
    expect(m.deger(G.bakimTl, 'Şekersüt', 2030, 9)!.deger, 50000);
  });

  test('resmi kaynaktan toleranstan fazla sapan değer çelişki olur', () {
    final c = _merkez().celiskiler();
    // Rasyon 1.200 ve şube raporu 1.100 baş; SAP 1.000 baş.
    final hayvan = c.where((x) => x.gosterge.anahtar == G.hayvan).toList();
    expect(hayvan.map((x) => x.diger.bolum), containsAll([Bolum.rasyonYem, Bolum.gunlukRapor]));
    expect(hayvan.first.oran, closeTo(0.2, 0.001));
    // Muhasebe yem miktarı (600.000 kg) YEM TÜKETİMİ ile aynı: çelişki yok.
    expect(c.where((x) => x.gosterge.anahtar == G.yemKg), isEmpty);
    // Günlük raporların süt toplamı (300.000 L) muhasebe ile aynı.
    expect(c.where((x) => x.gosterge.anahtar == G.sutLitre), isEmpty);
  });

  test('Rasyon ve Yem, Sürü Envanteri sayısıyla hayvan başı yem hesaplar', () {
    final a = rasyonEnvanterAnalizi(_merkez(), 'Şekersüt', (yil: 2030, ay: 9));
    final yem = a.satirlar.firstWhere((s) => s.etiket.startsWith('Hayvan başı günlük yem ('));
    expect(yem.deger, '20,0 kg'); // 600.000 kg / 1.000 baş / 30 gün
    expect(yem.bolumler, containsAll([Bolum.rasyonYem, Bolum.suruEnvanteri]));
    expect(a.bulgular.join(' '), contains('Rasyon dosyasındaki hayvan sayısı SAP'));
  });

  test('Sağlık ve Beslenme üç bölümü birlikte değerlendirir', () {
    final a = saglikBeslenmeAnalizi(_merkez(), 'Şekersüt', (yil: 2030, ay: 9));
    expect(a.bolumler, containsAll([Bolum.saglikVeteriner, Bolum.suruEnvanteri, Bolum.rasyonYem]));
    final vaka = a.satirlar.firstWhere((s) => s.etiket == '100 hayvanda vaka');
    expect(vaka.deger, '4,0');
    expect(a.bulgular.join(' '), contains('100 hayvanda vaka'));
  });

  test('vaka artışı ile hayvan başı yem düşüşü birlikte işaretlenir', () {
    final a = saglikBeslenmeAnalizi(_merkez(), 'Şekersüt', (yil: 2030, ay: 9));
    // Ağustos: 620.000 kg / 1.000 / 31 = 20,0; Eylül: 20,0 → değişim yok; uyarı çıkmaz.
    expect(a.bulgular.where((b) => b.startsWith('Dikkat')), isEmpty);
  });

  test('Çiftlik Sonuçları süt maliyetini kalem kalem ve diğer bölümlerle açıklar', () {
    final a = sutMaliyetAnalizi(_merkez(), 'Şekersüt', (yil: 2030, ay: 9));
    final metin = a.bulgular.join(' ');
    expect(metin, contains('satış fiyatını'));
    expect(metin, contains('Amortisman'));
    expect(metin, contains('Enerji gideri')); // 300.000 → 900.000 ₺
    expect(a.bolumler, containsAll([Bolum.ciftlikSonuclari, Bolum.muhasebe, Bolum.gunlukRapor]));
  });

  test('bağlanamayan bölüm durumda görünür, diğerleri çalışır', () {
    final m = OrtakVeriMerkezi.kur(suru: _suru(), hatalar: const {Bolum.rasyonYem: 'Sunucu cevap vermedi'});
    expect(m.durum[Bolum.suruEnvanteri]!.bagli, isTrue);
    expect(m.durum[Bolum.rasyonYem]!.bagli, isFalse);
    expect(m.durum[Bolum.rasyonYem]!.hata, 'Sunucu cevap vermedi');
    final a = rasyonEnvanterAnalizi(m, 'Şekersüt', (yil: 2030, ay: 9));
    expect(a.eksikler.join(' '), contains('yem tüketim kaydı yok'));
  });

  test('ara döküm ay sonu sayılmaz, açık ayda çelişki aranmaz', () {
    final m = _merkez();
    expect(m.resmi(G.hayvan, 'Şekersüt', 2030, 10), isNull);
    expect(m.resmi(G.hayvan, 'Şekersüt', 2030, 9)!.deger, 1000);
    final m2 = OrtakVeriMerkezi.kur(suru: _suru(), rasyon: _rasyon(), bugun: DateTime(2030, 9, 10));
    expect(m2.celiskiler(), isEmpty); // Eylül henüz açık
    expect(varsayilanAy(_merkez(), 'Şekersüt', rasyonGostergeleri), (yil: 2030, ay: 9));
  });

  test('açık ayda veri olsa da varsayılan ay son kapanmış aydır', () {
    final m = OrtakVeriMerkezi.kur(
      suru: _suru(),
      rasyon: Rasyonlar(
        aylar: [
          RsOzet.json({'tur': 'rasyon', 'ciftlik': 'Şekersüt', 'yil': 2030, 'ay': 10, 'hayvan': 1200}),
        ],
        tuketimler: const [],
        hatalar: const [],
        eksik: 0,
        dosyaSayisi: 1,
      ),
      hastalik: const [
        HastalikKaydi(2030, 10, 'Şekersüt', 'İnek', 'Mastitis', 'Tedavi (kalım)', 5),
        HastalikKaydi(2030, 9, 'Şekersüt', 'İnek', 'Mastitis', 'Tedavi (kalım)', 5),
      ],
      bugun: DateTime(2030, 10, 6),
    );
    expect(m.kapali((yil: 2030, ay: 9)), isTrue);
    expect(m.kapali((yil: 2030, ay: 10)), isFalse);
    expect(varsayilanAy(m, 'Şekersüt', {...sutGostergeleri, ...saglikGostergeleri}), (yil: 2030, ay: 9));
    expect(varsayilanAy(m, 'Şekersüt', rasyonGostergeleri), (yil: 2030, ay: 9));
  });

  test('çelişki özeti gösterge ve kaynağa göre gruplar', () {
    final o = celiskiOzeti(_merkez().celiskiler());
    expect(o.first.gosterge.anahtar, G.hayvan);
    expect(o.map((x) => x.bolum), contains(Bolum.rasyonYem));
  });

  test('Soru Sor koordinatörü bölümler arası değerlendirmeyi ekler', () {
    final v = RaporVerisi(ozet: const [], gunluk: _gunluk(), tarim: const []);
    final y = genelCevapla(v, 'Eylül 2030 Şekersüt süt maliyeti neden satış fiyatından yüksek?',
        bugun: DateTime(2030, 10, 5), merkez: _merkez());
    final b = y.bolumler.where((x) => x.baslik.startsWith('Bölümler arası değerlendirme')).toList();
    expect(b, isNotEmpty);
    expect(b.first.kaynak, contains('Ortak Veri Merkezi'));
    // Merkez verilmezse koordinatör çalışmaz.
    final y2 = genelCevapla(v, 'Eylül 2030 Şekersüt süt maliyeti neden satış fiyatından yüksek?', bugun: DateTime(2030, 10, 5));
    expect(y2.bolumler.where((x) => x.baslik.startsWith('Bölümler arası')), isEmpty);
  });
}
