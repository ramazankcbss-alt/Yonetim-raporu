// Sentetik veri: gerçek dosya değildir.
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/ciftlik_rapor_tam.dart';
import 'package:yonetim_raporu/veri/model.dart' show DetaySatir;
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

  test('ahır yerleşkesi: bölme eşleme ve yem yükü (örnek veri)', () {
    final kutular = <RsKutu>[
      (ad: 'YARI AÇIK AHIR 7 - SOL', r: 0, c: 0, rs: 10, cs: 1),
      (ad: 'AHIR 8 SOL 1-2', r: 0, c: 2, rs: 6, cs: 1),
      (ad: 'AHIR 8 SOL 3', r: 6, c: 2, rs: 4, cs: 1),
      (ad: 'YARI AÇIK 7 SAĞ', r: 12, c: 0, rs: 10, cs: 1),
      (ad: 'AHIR 9 sol', r: 12, c: 2, rs: 10, cs: 1),
      (ad: 'PADOKS', r: 12, c: 4, rs: 6, cs: 1),
      (ad: 'ESKİ AÇIK SAĞ', r: 12, c: 6, rs: 6, cs: 1),
      (ad: '', r: 20, c: 6, rs: 2, cs: 1),
    ];
    expect(rsAhirEsle('AHIR 7 SOL', kutular), 0); // kapalı 7 yok → yarı açık sağmal bölmesi
    expect(rsAhirEsle('AHIR 8 SOL 3', kutular), 2);
    expect(rsAhirEsle('AHIR 8 SOL 1-2', kutular), 1);
    expect(rsAhirEsle('AHIR 8 SOL 2', kutular), 1); // 1-2 bölmesinin içinde
    expect(rsAhirEsle('AÇIK AHIR 7 SAĞ 3', kutular), 3);
    expect(rsAhirEsle('AHIR 9 SOL 4', kutular), 4);
    expect(rsAhirEsle('PADOKS SAĞ 1', kutular), 5);
    expect(rsAhirEsle('AÇIK AHIR 9 SOL', kutular), 4); // açık 9 ayrı çizilmemiş: aynı numaralı ahır bölmesi
    expect(rsAhirEsle('AÇIK AHIR 6 SOL', kutular), -1); // 6 numaralı bölme yok: tahmin edilmez
    expect(rsAhirEsle('PADOSK SOL', kutular), 5);
    expect(rsCins('Sağmal Yüksek Verim'), 'Sağmal');
    expect(rsCins('DÜVE-1 '), 'Düve');
    expect(rsCins('İTHAL DANA'), 'Besi');
    expect(rsCins('7 AYDAN ÖNCE'), 'Buzağı');
    expect(rsAhirEsle('DOĞUMHANE YANI', kutular), -1);

    final a = RsAy.json({
      'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 12,
      'gruplar': [
        {'ad': 'Grup A', 'ogun': 2, 'hayvan': 30, 'basKg': 40, 'gunlukKg': 1200,
          'kalemler': [{'ad': 'MISIR SILAJ', 'anahtar': 'mısır silajı', 'miktar': 20, 'gunlukKg': 600},
            {'ad': 'ARPA', 'anahtar': 'arpa', 'miktar': 20, 'gunlukKg': 600}],
          'ahirlar': [{'ad': 'AHIR 7 SOL', 'hayvan': 20, 'yemlenen': 20, 'gunlukKg': 800, 'ogundeKg': 400},
            {'ad': 'AÇIK AHIR 6 SOL', 'hayvan': 10, 'yemlenen': 10, 'gunlukKg': 400, 'ogundeKg': 200}]},
      ],
      'yerleske': {'sayfa': 'AHIR YERLEŞKESİ', 'satir': 22, 'sutun': 7,
        'kutular': [for (final k in kutular) {'ad': k.ad, 'r': k.r, 'c': k.c, 'rs': k.rs, 'cs': k.cs}],
        'notlar': [{'ad': 'YÜKSEK', 'r': 10, 'c': 0}],
        'silaj': [{'ad': 'silaj çukuru 1', 'miktar': 12, 'tur': 'MISIR'}, {'ad': 'silaj çukuru 2', 'miktar': 5, 'tur': 'POSA'}]},
    });
    final muh = CiftlikRaporTam(
      yem: const [CrTuketim(2026, 12, '1613', 'MISIR SİLAJI', 'KG', 1000, 2000), CrTuketim(2026, 12, '1613', 'ARPA', 'KG', 1000, 10000)],
    );
    final y = rsYerleskeYuku(a, rasyonMaliyeti(a, muh));
    expect(y.bolmeler[0]!.single.gunlukKg, 800);
    expect(y.bolmeler[0]!.single.gunlukTl, closeTo(800 * (20 * 2 + 20 * 10) / 40, 0.01));
    expect(y.eslenmeyen.single.ahir, 'AÇIK AHIR 6 SOL');
    expect(y.eslenenKg, 800);
    expect(a.yerleske!.notlar.single.ad, 'YÜKSEK');
    expect(rsSilajYetmeGunu(a), closeTo(12 * 1000 / 600, 0.001));
  });

  test('yem tüketimi dosyası: maliyet = aylık kg × muhasebe fiyatı (örnek veri)', () {
    expect(rasyonAnahtari('SAP'), 'saman');
    expect(rasyonAnahtari('P.POSASI'), rasyonAnahtari('DÖKME YAS PANCAR KÜSPESI'));
    expect(rasyonAnahtari('ENERJİ +'), rasyonAnahtari('YEM PELET ENERJİ'));
    expect(rasyonAnahtari('SÜT 19 YEMİ PELET'), rasyonAnahtari('SÜT 1980'));
    expect(rasyonAnahtari('CLOSE UP PREMİX'), rasyonAnahtari('KATKI YEM PREMİX CLOSE UP'));
    expect(rasyonAnahtari('B.GELİŞTİRME'), rasyonAnahtari('YEM PELET BESİ GELİŞTİRME'));
    expect(rasyonAnahtari('MAMA'), rasyonAnahtari('MAMA BUZAĞI'));
    expect(rasyonAnahtari('mTOZU'), 'mermer tozu');

    final r = Rasyonlar.json({
      'aylar': [
        {'tur': 'tuketim', 'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 9, 'rasyonKg': 1000, 'sistemKg': 1100, 'hayvan': 10},
        {'tur': 'rasyon', 'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 9, 'gruplar': []},
      ],
    });
    expect(r.aylar.length, 1);
    expect(r.tuketimler.single.sistemKg, 1100);

    final a = YtAy.json({
      'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 9,
      'bloklar': [
        {'tur': 'rasyon', 'gun': 30, 'gruplar': [
          {'ad': 'GRUP A', 'hayvan': 10, 'kalemler': [{'ad': 'SAP', 'basKg': 2, 'gunlukKg': 20, 'aylikKg': 600}]},
        ]},
        {'tur': 'sistem', 'gun': 30, 'gruplar': [
          {'ad': 'GRUP A', 'hayvan': 10, 'kalemler': [{'ad': 'SAP', 'basKg': 2, 'gunlukKg': 22, 'aylikKg': 660},
            {'ad': 'MELAS', 'basKg': 0.1, 'gunlukKg': 1, 'aylikKg': 30}]},
        ]},
      ],
      'uyarilar': ['örnek uyarı'],
    });
    expect(a.esas!.tur, 'sistem');
    final muh = CiftlikRaporTam(yem: const [CrTuketim(2026, 9, '1613', 'SAP BALYASI', 'KG', 1000, 3000)]);
    final m = yemTuketimMaliyeti(a, muh);
    expect(m.blokTl(a.sistem), closeTo(660 * 3, 0.001));
    expect(m.blokTl(a.rasyon), closeTo(600 * 3, 0.001));
    expect(m.fiyatsiz, ['MELAS']);
    expect(m.muhasebe['saman']!.$1, 1000);
    expect(m.basGunlukTl(a.sistem!.gruplar.single), closeTo(660 * 3 / 10 / 30, 0.0001));
  });

  test('ahır yerleşkesi: bina kenarındaki taraf yazıları iç bölmeleri adlandırır (örnek şema)', () {
    final k = <RsKutu>[
      (ad: 'AHIR 8 SAĞ', r: 0, c: 0, rs: 10, cs: 1), // kenar yazısı
      (ad: 'GEBE DÜVELER', r: 0, c: 1, rs: 10, cs: 1),
      (ad: 'GEBE DÜVELER', r: 0, c: 2, rs: 10, cs: 1),
      (ad: 'AHIR 8 SOL', r: 0, c: 3, rs: 10, cs: 1), // kenar yazısı
      (ad: 'AHIR 9 sol', r: 0, c: 5, rs: 10, cs: 1), // kendi içinde yazılı bölme
      (ad: 'AHIR 9 sağ', r: 0, c: 6, rs: 10, cs: 1),
      (ad: 'SAĞIMHANE', r: 0, c: 7, rs: 5, cs: 2),
      (ad: 'YARI AÇIK 7 SAĞ', r: 12, c: 0, rs: 10, cs: 1),
      (ad: '', r: 12, c: 1, rs: 4, cs: 1),
      (ad: 'DÜVELER', r: 16, c: 1, rs: 6, cs: 1),
      (ad: 'DÜVELER', r: 12, c: 2, rs: 10, cs: 1),
      (ad: 'YARI AÇIK 7 SOL', r: 12, c: 3, rs: 10, cs: 1),
    ];
    final b = rsBolmeler(k);
    RsBolme bul(String ad) => b.firstWhere((x) => x.ad == ad);
    expect(bul('AHIR 8 SAĞ').c, 1);
    expect(bul('AHIR 8 SOL').c, 2);
    expect(bul('AHIR 8 SAĞ').icerik, ['GEBE DÜVELER']);
    expect(bul('YARI AÇIK 7 SAĞ').parcalar.length, 2);
    expect(bul('YARI AÇIK 7 SAĞ').rs, 10);
    expect(bul('YARI AÇIK 7 SOL').c, 2);
    expect(bul('AHIR 9 sağ').c, 6); // sağımhane yanındaki bölme kendi başına kalır
    expect(bul('SAĞIMHANE').c, 7);
    expect(b.where((x) => x.ad == 'GEBE DÜVELER' || x.ad == 'DÜVELER'), isEmpty);
    final kutu = [for (final x in b) x.kutu];
    expect(kutu[rsAhirEsle('AÇIK AHIR 7 SAĞ 2', kutu)].ad, 'YARI AÇIK 7 SAĞ');
    expect(kutu[rsAhirEsle('AHIR 8 SOL 2', kutu)].ad, 'AHIR 8 SOL');
  });

  test('hayvan sayıları: şube raporunun dişi / erkek blokları ile karşılaştırma (örnek veri)', () {
    final t = DateTime(2026, 12, 2);
    DetaySatir d(String b, String g, double v) => DetaySatir(t, 'Fethiye Şube', b, g, v);
    final detay = [
      d('hayvan sayisi', 'sagılan hay.say.', 100),
      d('hayvan sayisi', 'yuksek verim', 60),
      d('hayvan sayisi', 'orta verim', 30),
      d('hayvan sayisi', 'antibiyotik', 10),
      d('', 'sut emen buzagi', 5),
      d('', 'sutten kesilen buzagi', 7),
      d('', 'disi dana', 8),
      d('', 'gebe duve', 12),
      d('', 'kuru gebe inek', 9),
      d('', 'sagilan hayvan sayisi', 100),
      d('', 'toplam', 141),
      d('', 'sut emen buzagi', 4),
      d('', 'holstein dana', 20),
      d('', 'dısardan alınan (ithal)', 50),
      d('', 'Toplam', 74),
      d('', 'genel toplam', 215),
    ];
    final a = RsAy.json({
      'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 12,
      'gruplar': [
        {'ad': 'Sağmal Yüksek Verim', 'hayvan': 70, 'kalemler': []},
        {'ad': 'Orta verim', 'hayvan': 30, 'kalemler': []},
        {'ad': ' (CLOSE UP)', 'hayvan': 9, 'kalemler': []},
        {'ad': 'DÜVE-1', 'hayvan': 20, 'kalemler': []},
        {'ad': 'İTHAL BESİ', 'hayvan': 50, 'kalemler': []},
        {'ad': 'BÜYÜK BESİ', 'hayvan': 20, 'kalemler': []},
      ],
    });
    final k = rsSuruDetay(a, detay)!;
    double rapor(String o) => k.satirlar.firstWhere((x) => x.olcu == o).rapor;
    double ras(String o) => k.satirlar.firstWhere((x) => x.olcu == o).rasyon;
    expect(rapor('Sağmal (sağılan)'), 100);
    expect(ras('Sağmal (sağılan)'), 100);
    expect(rapor('Kuru gebe (close up)'), 9);
    expect(rapor('Düve'), 20);
    expect(ras('Düve'), 20);
    expect(rapor('İthal besi'), 50);
    expect(rapor('Holstein dana (yerli besi)'), 20);
    expect(ras('Holstein dana (yerli besi)'), 20);
    expect(rapor('Sütten kesilen buzağı'), 7);
    expect(rapor('Süt emen buzağı'), 9);
    expect(rapor('Toplam'), 215);
    expect(rapor('· Yüksek verim'), 60);
  });

  test('Yem tüketimi küpe eşleştirmesi (yalnızca sayılar) ve SAP sınıf adı', () {
    final a = YtAy.json({
      'ad': 'Deneme', 'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 9, 'bloklar': [],
      'kupe': {
        'sapTarih': '2026-09-30', 'sapToplam': 10, 'grupsuzToplam': 2, 'grupsuz': {'BUZAĞI|E|Y|HOLSTEIN': 2},
        'gruplar': [
          {'ad': 'BESİ 1', 'liste': 5, 'bulunan': 4, 'cikmis': 1, 'bulunamayan': 0, 'mukerrer': 0,
            'sinif': {'DANA|D|Y|HOLSTEIN': 3, 'DANA|E|Y|HOLSTEIN': 1}},
          {'ad': 'GEBE DÜVE', 'liste': 4, 'bulunan': 4, 'sinif': {'DÜVE|D|Y|HOLSTEIN': 4}},
        ],
      },
    });
    final k = a.kupe!;
    expect(k.liste, 9);
    expect(k.bulunan, 8);
    expect(k.cikmis, 1);
    expect(k.gruplar.first.sirali.first.key, 'DANA|D|Y|HOLSTEIN');
    expect(ytSinifAdi('DANA|D|Y|HOLSTEIN'), 'Dana · dişi · yerli · Holstein');
    expect(ytSinifAdi('TOSUN|E|İ|—'), 'Tosun · erkek · ithal');
    expect(ytSinifAdi('BUZAĞI|D|Y|HOLSTEIN'), 'Buzağı · dişi · yerli · Holstein');
  });

  test('Veteriner konum kısaltmaları', () {
    expect(veterinerKonumu('A-5 SOL'), 'ahir 5 sol');
    expect(veterinerKonumu('A-6 SAĞ'), 'ahir 6 sag');
    expect(veterinerKonumu('A.A. 4 SOL 3'), 'yari acik 4 sol 3');
    expect(veterinerKonumu('A2 SOL1 TOPALLAR'), 'ahir 2 sol 1 topallar');
    expect(veterinerKonumu('AHIR 6 SOL'), 'ahir 6 sol');
    expect(veterinerKonumu('FRESH'), 'fresh');
  });

  test('Sürü sağlığı: dönem uyumu ve yanlış gruptaki hayvanın yem farkı', () {
    final a = YtAy.json({
      'ad': 'Deneme', 'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 9,
      'bloklar': [
        {'tur': 'rasyon', 'gruplar': [
          {'ad': 'CLOSE UP', 'hayvan': 10, 'kalemler': [{'ad': 'Yonca', 'basKg': 4, 'gunlukKg': 40, 'aylikKg': 1200}]},
          {'ad': 'BESİ 1', 'hayvan': 20, 'kalemler': [{'ad': 'Yonca', 'basKg': 1.5, 'gunlukKg': 30, 'aylikKg': 900}]},
        ]},
      ],
      'kupe': {
        'sapYok': true,
        'gruplar': [{'ad': 'CLOSE UP', 'liste': 10}, {'ad': 'BESİ 1', 'liste': 20}],
        'saglik': {
          'tarih': '2026-09-30', 'gebelikSuresi': 279, 'gebelikOrnek': 40, 'kayitli': 25, 'kayitsiz': 5,
          'donem': [
            {'ad': 'close', 'etiket': 'Close-up', 'toplam': 3, 'uygun': 2, 'beklenen': ['CLOSE UP'], 'gruplar': {'CLOSE UP': 2, 'BESİ 1': 1}},
          ],
          'vaka': {'Metrit / döl yolu': {'CLOSE UP': 1}},
          'geb': {'BESİ 1': [3, 1]},
        },
      },
    });
    final s = a.kupe!.saglik!;
    expect(s.donemler.single.uygunMu('BESİ 1'), isFalse);
    expect(s.geb['BESİ 1'], (3.0, 1.0));
    final f = ytBeslenmeFarki(a, 'CLOSE UP', 'BESİ 1')!;
    expect(f.values.fold<double>(0, (t, x) => t + x), closeTo(2.5, 1e-9));
    expect(ytSinif('GEBE DÜVE'), 'gebeduve');
    expect(ytSinif('BESİ 3 DÜVE'), 'besi');
  });

  test('Metabolik profil raporu: grup ortalaması ve referans dışı sayısı', () {
    final r = Rasyonlar.json({
      'aylar': [],
      'hatalar': [],
      'metabolik': [
        {
          'tarih': '13.11.2026', 'ciftlik': 'Şekersüt', 'numune': 6,
          'referans': [{'kod': 'ggt', 'ad': 'GGT', 'birim': 'U/L', 'alt': 6.0, 'ust': 17.4}, {'kod': 'nefa', 'ad': 'NEFA', 'birim': 'mmol/l', 'alt': null, 'ust': 0.4}],
          'gruplar': [{'harf': 'K', 'n': 6, 'ort': {'ggt': 37.5}, 'olculen': {'ggt': 6}, 'yuksek': {'ggt': 6}, 'dusuk': {}}],
        },
        {'hata': 'okunamadı'},
      ],
    });
    expect(r.metabolik.length, 1);
    final g = r.metabolik.single.gruplar.single;
    expect(g.disari('ggt'), 6);
    expect(r.metabolik.single.referans.last.aralik, '< 0,4');
    expect(r.metabolik.single.referans.first.aralik, '6–17,4');
  });

  test('Tüketim özeti: günlük sağlık olayları, dönem uyumu ve grup-SAP özeti', () {
    final r = Rasyonlar.json({
      'hatalar': [],
      'aylar': [
        {
          'tur': 'tuketim', 'ciftlik': 'Şekersüt', 'yil': 2026, 'ay': 11, 'ad': 'x', 'saglik': true,
          'saglikGun': {'2026-11-05': {'vaka|Mastit / meme|SAĞMAL': 2, 'dogum|SAĞMAL': 1}},
          'donemler': [{'ad': 'fresh', 'etiket': 'Taze', 'toplam': 23, 'uygun': 16, 'beklenen': ['SAĞMAL'], 'gruplar': {'SAĞMAL': 16, 'GEBE DÜVE': 6}}],
          'kupeGruplar': [{'ad': 'BESİ 1', 'liste': 197, 'bulunan': 190, 'sinif': {'DANA|D|Y|HOLSTEIN': 60}}],
          'sapTarih': '2026-11-30',
        },
      ],
    });
    final t = r.tuketimler.single;
    expect(t.saglikVar, isTrue);
    expect(t.saglikGun['2026-11-05']!['vaka|Mastit / meme|SAĞMAL'], 2);
    expect(t.donemler.single.uygunMu('GEBE DÜVE'), isFalse);
    expect(t.kupeGruplar.single.sinif['DANA|D|Y|HOLSTEIN'], 60);
  });

  test('sürü performansı ve laktasyon yemi okunur (sentetik)', () {
    final r = Rasyonlar.json({
      'ok': true, 'hatalar': [], 'eksik': 0, 'dosyaSayisi': 0,
      'performans': {'Çiftlik A': {'2026-03': {'dogum': 10, 'gc_retensiyo': 1, 'sp_t': 240, 'sp_n': 2}}},
      'aylar': [
        {'ad': 't', 'tur': 'tuketim', 'ciftlik': 'Çiftlik A', 'yil': 2026, 'ay': 3, 'sagmalKg': {'misir': 1000}, 'sagmalBas': 50, 'gun': 31},
      ],
    });
    expect(r.performans['Çiftlik A']!['2026-03']!['sp_t'], 240);
    expect(r.tuketimler.single.sagmalKg['misir'], 1000);
    expect(r.tuketimler.single.sagmalBas, 50);
  });

  test('şartname: rasyon miktarı × 1 kg içerik = baş başı günlük asgari alım', () {
    final r = Rasyonlar.json({
      'aylar': [],
      'hatalar': [],
      'eksik': 0,
      'dosyaSayisi': 0,
      'sartname': [
        {
          'ad': 'Örnek premiks şartnamesi',
          'anahtar': 'süt premiksi',
          'tablolar': [
            {
              'baslik': 'Örnek premiks',
              'kalemler': [
                {'ad': 'Vitamini E', 'birim': 'IU/kg', 'deger': '1000', 'sayi': 1000},
                {'ad': 'Selenit', 'birim': 'mg/kg', 'deger': '20', 'sayi': 20},
                {'ad': 'Kalsit', 'birim': 'g/kg', 'deger': 'qps', 'sayi': null},
              ],
            },
            {
              'baslik': '',
              'kalemler': [
                {'ad': 'Ek ürün nem', 'birim': '', 'deger': 'maksimum %1', 'sayi': null},
              ],
            },
          ],
        },
        {
          'ad': 'Örnek katkı şartnamesi',
          'anahtar': 'toksin bağlayıcı',
          'tablolar': [
            {
              'baslik': '',
              'kalemler': [
                {'ad': 'Vitamin E', 'birim': 'IU/kg', 'deger': '500', 'sayi': 500},
                {'ad': 'Metiyonin', 'birim': 'g/kg', 'deger': '200', 'sayi': 200},
              ],
            },
          ],
        },
      ],
    });
    expect(r.sartnameler.length, 2);
    expect(r.sartname('süt premiksi')!.kgBasina.length, 2);
    final g = RsGrup.json({
      'ad': 'Sağmal',
      'kalemler': [
        {'ad': 'PREMİKS', 'anahtar': 'süt premiksi', 'miktar': 0.1},
        {'ad': 'TOKSİN', 'anahtar': 'toksin bağlayıcı', 'miktar': 0.05},
        {'ad': 'TUZ', 'anahtar': 'tuz', 'miktar': 0.05},
        {'ad': 'SİLAJ', 'anahtar': 'mısır silajı', 'miktar': 20},
      ],
    });
    final b = RsBesinAlimi(r.sartnameler, g);
    expect(b.urunler.length, 2);
    expect(b.urunler.first.satirlar.first.gunluk, (100.0, 'IU'));
    expect(b.urunler.first.satirlar[1].gunluk, (2.0, 'mg'));
    expect(b.urunler[1].satirlar[1].gunluk, (10.0, 'g'));
    expect(b.toplam.single.gunluk, (125.0, 'IU'));
    expect(b.madde(RegExp(r'vitamin[i]?\s*e\b', caseSensitive: false)), (125.0, 'IU'));
    expect(b.sartnamesiz, ['TUZ']);
  });
}
