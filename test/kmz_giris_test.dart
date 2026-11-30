import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/model.dart';
import 'package:yonetim_raporu/veri/tarla.dart';

// Sentetik veri: haritada yapılan dekar / tohum düzeltmesi o sezonun parselinde geçerlidir.
void main() {
  const kare = [(1.0, 1.0), (2.0, 1.0), (2.0, 2.0), (1.0, 2.0)];
  final kmz = TarlaSezonu(sezon: '2025-2026', kaynak: 'KMZ', tarih: '', ciftlikler: [
    TarlaCiftlik(ad: 'Örnek', parseller: [
      TarlaParsel(ad: 'A', tip: 'ekili', urunler: const [('Şeker pancarı', 300)], koord: kare),
      TarlaParsel(ad: 'B', tip: 'ekili', urunler: const [('Arpa', 120)], koord: kare),
    ]),
  ]);

  test('dekar ve tohum düzeltmesi KMZ parseline uygulanır', () {
    final s = kmzUzerine(kmz, const [
      SezonParsel(sezon: '2025-2026', ciftlik: 'Örnek', parsel: 'A', urun: 'Şeker pancarı#Örnek tohum', alan: 230, durum: 'Aktif'),
      SezonParsel(sezon: '2026-2027', ciftlik: 'Örnek', parsel: 'B', urun: 'Buğday', alan: 50, durum: 'Aktif'),
    ]);
    final c = s.ciftlikler.first;
    expect(c.parseller[0].urunler, [('Şeker pancarı', 230.0)]);
    expect(c.parseller[0].cesit(0), 'Örnek tohum');
    expect(c.parseller[0].urunYazi, contains('230 da'));
    // Başka sezonun kaydı bu haritayı değiştirmez.
    expect(c.parseller[1].urunler, [('Arpa', 120.0)]);
    expect(c.urunToplami.values.fold<double>(0, (a, b) => a + b), 350);
  });

  test('son düzeltme kaydı geçerli; geri alma kaydı düzeltmeyi kaldırır', () {
    const d = EkimDuzeltme(sezon: '2025-2026', ciftlik: 'Örnek', urun: 'Arpa', secim: 'Excel doğru', deger: 10, durum: 'Aktif');
    expect(aktifDuzeltme(const [d], '2025-2026', 'Örnek', 'Arpa')?.secim, 'Excel doğru');
    const g = EkimDuzeltme(sezon: '2025-2026', ciftlik: 'Örnek', urun: 'Arpa', secim: '', durum: 'Geri alındı');
    expect(aktifDuzeltme(const [d, g], '2025-2026', 'Örnek', 'Arpa'), isNull);
  });

  test('Parsel_Adları haritadaki adı değiştirir ve girişler yeni adla eşleşir', () {
    const adlar = [ParselAdi(ciftlik: 'Örnek', eski: 'B', yeni: 'B köşe parseli')];
    final ss = tarlaSezonlari([kmz], const [
      SezonParsel(sezon: '2025-2026', ciftlik: 'Örnek', parsel: 'B köşe parseli', urun: 'Arpa', alan: 99, durum: 'Aktif'),
    ], adlar: adlar);
    final p = ss.firstWhere((x) => x.sezon == '2025-2026').ciftlikler.first.parseller[1];
    expect(p.ad, 'B köşe parseli');
    expect(p.urunler, [('Arpa', 99.0)]);
  });

  test('üst üste çizim notu gösterilmez, diğer notlar kalır', () {
    expect(kmzNotuTemizle('Aynı yerde "Örnek" çizimi de var.'), '');
    expect(kmzNotuTemizle('İşaret "A", alan çizimleri "B" yazıyor (iki üst üste çizim).'), '');
    expect(kmzNotuTemizle('Ürün teyit edilmeli.'), 'Ürün teyit edilmeli.');
  });

  test('dekarı girilmemiş ürün düzeltmesinde haritadaki alan korunur', () {
    final s = kmzUzerine(kmz, const [
      SezonParsel(sezon: '2025-2026', ciftlik: 'Örnek', parsel: 'B', urun: 'Buğday', durum: 'Aktif'),
    ]);
    expect(s.ciftlikler.first.parseller[1].urunler, [('Buğday', 120.0)]);
  });
}
