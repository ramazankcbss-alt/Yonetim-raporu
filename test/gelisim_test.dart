// Sentetik veri: Yönetici Gelişimi değerlendirmesi.
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/gelisim.dart';
import 'package:yonetim_raporu/veri/kritik.dart';

void main() {
  final bugun = DateTime(2030, 6, 20); // Perşembe
  const mastit = KGosterge(ad: 'Mastit', siklik: '', kaynak: '', deger: '40', alt: 'Haziran', durum: KDurum.uyari);
  const sagmal = KGosterge(ad: 'Sağmal sayısı', siklik: '', kaynak: '', deger: '100', alt: '', durum: KDurum.izleniyor, hedef: 110);
  const kritik = KritikSonuc([mastit, sagmal], []);
  Boyut b(GelisimDegerlendirme d, String ad) => d.boyutlar.firstWhere((x) => x.ad == ad);

  test('kayıt yokken boyutlar zayıf, teknik takip mastit ve hedef önerir', () {
    final d = gelisimDegerlendir(kayitlar: const [], kritik: kritik, bugun: bugun);
    expect(d.boyutlar.length, boyutlar.length);
    expect(b(d, 'Karar ve uygulama').duzey, Duzey.zayif);
    expect(b(d, 'Tarla kontrolleri').duzey, Duzey.zayif);
    expect(b(d, 'Personel memnuniyeti').duzey, Duzey.veriYok);
    expect(d.teknik.first.baslik, contains('Mastit'));
    expect(d.teknik.any((o) => o.baslik.contains('hedef')), isTrue);
    expect(d.teknik.any((o) => o.baslik == 'Mastit: uzman görüşü alın'), isTrue);
    expect(d.gruplar.length, 4);
  });

  test('saha, koordinasyon, karar ve haftalık rapor düzeni', () {
    final kayitlar = [
      GelisimKaydi(tarih: DateTime(2030, 6, 18), tur: 'Karar', konu: 'Mastit için sağım hijyeni denetimi', takip: DateTime(2030, 6, 25)),
      GelisimKaydi(tarih: DateTime(2030, 6, 1), tur: 'Karar', konu: 'Düve tohumlama takvimi', takip: DateTime(2030, 6, 10)),
      GelisimKaydi(tarih: DateTime(2030, 5, 1), tur: 'Açık konu', konu: 'Süt fiyat farkı'),
      for (final g in [3, 10, 17]) GelisimKaydi(tarih: DateTime(2030, 6, g), tur: 'Tarla kontrolü', konu: 'Parsel', durum: 'Tamamlandı'),
      GelisimKaydi(tarih: DateTime(2030, 6, 10), tur: 'Saha ziyareti', konu: 'Çiftlik A', durum: 'Tamamlandı'),
      GelisimKaydi(tarih: DateTime(2030, 6, 5), tur: 'Koordinasyon toplantısı', konu: 'Koordinasyon', durum: 'Tamamlandı'),
      GelisimKaydi(tarih: DateTime(2030, 6, 19), tur: 'Koordinasyon toplantısı', konu: 'Koordinasyon', durum: 'Tamamlandı'),
    ];
    final raporlar = [
      for (var i = 0; i < 6; i++) HaftalikRaporDosyasi(2030, 20 + i, DateTime(2030, 6, 17).subtract(Duration(days: 7 * i))),
    ];
    final d = gelisimDegerlendir(kayitlar: kayitlar, kritik: kritik, bugun: bugun, haftalikRaporlar: raporlar);
    expect(d.teknik.any((o) => o.baslik.startsWith('Mastit: uyarıda')), isFalse);
    expect(d.teknik.any((o) => o.baslik.contains('Düve tohumlama takvimi')), isTrue);
    expect(b(d, 'Tarla kontrolleri').duzey, Duzey.iyi);
    expect(b(d, 'Ekip çalışması').duzey, Duzey.guclu);
    expect(b(d, 'Dikkat ve özen').duzey, Duzey.gelisiyor);
    expect(d.haftalikRaporSayisi, 6);
    expect(b(d, 'Üst yönetime raporlama').duzey, Duzey.iyi);
    expect(d.gozArdi.first.$1, 'Süt fiyat farkı');
  });

  test('özel dosya satırı okunur', () {
    final k = GelisimKaydi.oku(['2030-06-18', 'Karar', 'Konu', 'Açıklama', '25.06.2030', 'Uygulanıyor', '', 5])!;
    expect(k.satir, 5);
    expect(k.takip, DateTime(2030, 6, 25));
    expect(k.acik, isTrue);
  });

  test('öz eleştiri grup analizi, öz puan ve anket', () {
    final kayitlar = [
      GelisimKaydi(tarih: DateTime(2030, 6, 15), tur: 'Öz değerlendirme', konu: 'Öz', durum: 'Tamamlandı', etiket: 'Öz gelişim=4; Saha varlığı=5'),
      for (final g in [2, 9])
        GelisimKaydi(
            tarih: DateTime(2030, 6, g),
            tur: 'Öz eleştiri',
            konu: 'Ekip yöneticileri · Sabır',
            durum: 'Tamamlandı',
            etiket: 'Grup=Ekip yöneticileri; Yön=Geliştirilecek; Alan=Sabır ve öfke yönetimi'),
      GelisimKaydi(
          tarih: DateTime(2030, 6, 12),
          tur: 'Öz eleştiri',
          konu: 'Üst yönetim',
          durum: 'Tamamlandı',
          etiket: 'Grup=Üst yönetim; Yön=Olumlu; Alan=İletişim'),
      GelisimKaydi(
          tarih: DateTime(2030, 6, 13),
          tur: 'Öz eleştiri',
          konu: 'Ekip',
          durum: 'Tamamlandı',
          etiket: 'Grup=Ekip yöneticileri; Yön=Geliştirilecek; Alan=Katılımcılık (otoriter tutumdan kaçınma)'),
    ];
    final anket = AnketOzet(url: 'x', sorular: anketSorulari, donemler: const [AnketDonem('2030-Ç2', 6, [4, 4, 4, 4, 4, 4, 4, 4])]);
    final d = gelisimDegerlendir(kayitlar: kayitlar, kritik: kritik, bugun: bugun, anket: anket);
    final ekip = d.gruplar.firstWhere((g) => g.grup == 'Ekip yöneticileri');
    expect(ekip.gelistirilecek, 3);
    expect(ekip.oneAlanlar.first, ('Sabır ve öfke yönetimi', 2));
    expect(ekip.oneriler.first, contains('nedenini sorun'));
    expect(d.gruplar.firstWhere((g) => g.grup == 'Üst yönetim').olumlu, 1);
    expect(b(d, 'Personel memnuniyeti').duzey, Duzey.iyi);
    expect(b(d, 'İletişim ve samimiyet').duzey, Duzey.iyi);
    expect(b(d, 'Öz gelişim').oz, 4);
    expect(b(d, 'Çiftlik ziyaretleri').oz, 5); // eski ad eşleşir
  });

  test('haftalık çiftlik turu, sezon parsel kapsamı ve uzman görüşü', () {
    const saha = SahaKapsami('2029-2030', {'Aslım': ['P1', 'P2'], 'Taşağıl': ['P3']});
    GelisimKaydi z(DateTime t, String c, String bolum) =>
        GelisimKaydi(tarih: t, tur: 'Çiftlik ziyareti', konu: c, durum: 'Tamamlandı', etiket: 'Çiftlik=$c; Bölüm=$bolum');
    final kayitlar = [
      for (final p in [DateTime(2030, 6, 10), DateTime(2030, 6, 3), DateTime(2030, 5, 27), DateTime(2030, 5, 20)]) ...[
        z(p, 'Şekersüt', 'Her ikisi'),
        z(p.add(const Duration(days: 1)), 'Pan-Gev', 'Hayvancılık'),
        z(p.add(const Duration(days: 2)), 'Aslım', 'Tarım'),
      ],
      z(DateTime(2030, 6, 18), 'Şekersüt', 'Her ikisi'),
      GelisimKaydi(tarih: DateTime(2030, 6, 1), tur: 'Tarla kontrolü', konu: 'Aslım', durum: 'Tamamlandı', etiket: 'Çiftlik=Aslım; Parseller=P1|P2'),
      GelisimKaydi(tarih: DateTime(2030, 6, 10), tur: 'Uzman görüşü', konu: 'Veteriner', durum: 'Tamamlandı', etiket: 'Uzman=Veteriner hekim; Gösterge=Mastit'),
      GelisimKaydi(tarih: DateTime(2030, 6, 5), tur: 'Koordinasyon toplantısı', konu: 'Koordinasyon', durum: 'Tamamlandı'),
    ];
    final d = gelisimDegerlendir(kayitlar: kayitlar, kritik: kritik, bugun: bugun, saha: saha);
    expect(b(d, 'Çiftlik ziyaretleri').duzey, Duzey.gelisiyor); // 6 birimin 3'ü her hafta
    expect(b(d, 'Çiftlik ziyaretleri').olcumler.first.$2, '1 / 6');
    expect(b(d, 'Tarla kontrolleri').duzey, Duzey.iyi); // 2 / 3 parsel
    expect(b(d, 'Uzman görüşü ve dış ilişkiler').duzey, Duzey.iyi);
    expect(d.teknik.any((o) => o.baslik == 'Mastit: uzman görüşü alın'), isFalse);
    expect(d.rutin.where((r) => r.baslik.endsWith('ziyareti')).length, 6);
    expect(d.rutin.firstWhere((r) => r.baslik.startsWith('Çiftlikler koordinasyon')).tamam, isFalse); // 12 gün önce
    expect(d.rutin.last.aciklama, '2 / 3 ekili parsel kontrol edildi');
  });

  test('rutin işaretleme: görev, rapor kaydı ve iptal edilen işaret', () {
    final kayitlar = [
      GelisimKaydi(tarih: DateTime(2030, 6, 1), tur: 'Haftalık görev', konu: 'Sağımhane hijyen kontrolü', satir: 2),
      GelisimKaydi(tarih: DateTime(2030, 6, 1), tur: 'Haftalık görev', konu: 'Eski görev', durum: 'İptal', satir: 3),
      GelisimKaydi(
          tarih: DateTime(2030, 6, 18), tur: 'Görev tamamlandı', konu: 'Sağımhane hijyen kontrolü', durum: 'Tamamlandı', etiket: 'Görev=Sağımhane hijyen kontrolü', satir: 4),
      GelisimKaydi(tarih: DateTime(2030, 6, 17), tur: 'Haftalık faaliyet raporu', konu: 'Rapor', durum: 'Tamamlandı', satir: 5),
      GelisimKaydi(
          tarih: DateTime(2030, 6, 18), tur: 'Çiftlik ziyareti', konu: 'Aslım', durum: 'İptal', etiket: 'Çiftlik=Aslım; Bölüm=Hayvancılık', satir: 6),
    ];
    final d = gelisimDegerlendir(kayitlar: kayitlar, bugun: bugun);
    final g = d.rutin.where((r) => r.tur == RutinTur.gorev).toList();
    expect(g.length, 1);
    expect(g.first.tamam, isTrue);
    expect(g.first.kayitlar.single.satir, 4);
    expect(d.rutin.firstWhere((r) => r.tur == RutinTur.rapor).tamam, isTrue);
    final aslim = d.rutin.firstWhere((r) => r.baslik == 'Aslım – Hayvancılık ziyareti');
    expect(aslim.tamam, isFalse);
    expect(aslim.etiket, 'Çiftlik=Aslım; Bölüm=Hayvancılık');
  });

  test('kurumsal gelişmeler: rol düzeyinde boyut ve öneri', () {
    GelisimKaydi g(int gun, String taraf, String konu, String etki) => GelisimKaydi(
        tarih: DateTime(2030, 6, gun), tur: 'Kurumsal gelişme', konu: '$konu · $taraf', durum: 'Tamamlandı', sonuc: 'Karar', etiket: 'Taraf=$taraf; Konu=$konu; Etki=$etki');
    final kayitlar = [
      g(2, 'Üst yönetim', 'Bilgi akışı', 'Olumsuz'),
      g(5, 'Üst yönetim', 'Güven ve ilişki', 'Olumsuz'),
      g(9, 'Ekip yöneticileri', 'Uyum ve risk', 'Olumlu'),
      g(12, 'Ekip yöneticileri', 'Güven ve ilişki', 'Olumlu'),
      g(15, 'Ekip / personel', 'Güven ve ilişki', 'Olumlu'),
    ];
    final d = gelisimDegerlendir(kayitlar: kayitlar, bugun: bugun);
    Boyut k(String ad) => d.kurumsal.firstWhere((x) => x.ad == ad);
    expect(d.kurumsal.length, kurumsalBoyutlar.length);
    expect(k('Üst yönetimle güven').duzey, Duzey.zayif);
    expect(k('Ekip içinde kabul').duzey, Duzey.guclu);
    expect(k('Uyum ve risk yönetimi').duzey, Duzey.guclu);
    expect(k('Birimler arası ilişki').duzey, Duzey.veriYok);
    expect(d.kurumsalKonular.firstWhere((x) => x.konu == 'Bilgi akışı').oneri, contains('karar beklenen konular'));
    expect(d.kurumsalKayitlar.first.alan('Taraf'), 'Ekip / personel');
  });
}
