// Sentetik veri: Yönetici Gelişimi değerlendirmesi.
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/gelisim.dart';
import 'package:yonetim_raporu/veri/kritik.dart';

void main() {
  final bugun = DateTime(2030, 6, 20);
  const mastit = KGosterge(
      ad: 'Mastit', siklik: '', kaynak: '', deger: '40', alt: 'Haziran', durum: KDurum.uyari);
  const sagmal = KGosterge(
      ad: 'Sağmal sayısı', siklik: '', kaynak: '', deger: '100', alt: '', durum: KDurum.izleniyor, hedef: 110);
  const kritik = KritikSonuc([mastit, sagmal], []);

  test('kayıt yokken zayıf alanlar ve temel öneriler', () {
    final d = gelisimDegerlendir(kayitlar: const [], kritik: kritik, bugun: bugun);
    expect(d.alanlar.firstWhere((a) => a.ad == 'Karar ve uygulama').duzey, Duzey.zayif);
    expect(d.alanlar.firstWhere((a) => a.ad == 'Hedef yönetimi').duzey, Duzey.gelisiyor);
    expect(d.oneriler.first.baslik, contains('Mastit'));
    expect(d.oneriler.any((o) => o.baslik.contains('Üst yönetime')), isTrue);
  });

  test('kararlar, gecikme, ilişkiler ve göz ardı edilenler', () {
    final kayitlar = [
      GelisimKaydi(tarih: DateTime(2030, 6, 18), tur: 'Karar', konu: 'Mastit için sağım hijyeni denetimi', takip: DateTime(2030, 6, 25)),
      GelisimKaydi(tarih: DateTime(2030, 6, 1), tur: 'Karar', konu: 'Düve tohumlama takvimi', takip: DateTime(2030, 6, 10)),
      GelisimKaydi(tarih: DateTime(2030, 5, 1), tur: 'Açık konu', konu: 'Süt fiyat farkı'),
      GelisimKaydi(tarih: DateTime(2030, 6, 5), tur: 'Üst yönetime öneri', konu: 'Sürü yenileme', durum: 'Onaylandı'),
      GelisimKaydi(tarih: DateTime(2030, 6, 10), tur: 'Saha ziyareti', konu: 'Şekersüt', durum: 'Tamamlandı'),
    ];
    final d = gelisimDegerlendir(kayitlar: kayitlar, kritik: kritik, bugun: bugun);
    // Mastit kararı var → mastit önerisi yok
    expect(d.oneriler.any((o) => o.baslik.startsWith('Mastit')), isFalse);
    // Takip tarihi geçen karar önerilir
    expect(d.oneriler.any((o) => o.baslik.contains('Düve tohumlama takvimi')), isTrue);
    expect(d.alanlar.firstWhere((a) => a.ad == 'Üst yönetimle ilişki').duzey, Duzey.guclu);
    expect(d.alanlar.firstWhere((a) => a.ad == 'Saha varlığı').duzey, Duzey.gelisiyor);
    expect(d.gozArdi.first.$1, 'Süt fiyat farkı');
    expect(d.haftalar.length, 8);
    expect(d.haftalar.last.karar, 1);
  });

  test('özel dosya satırı okunur', () {
    final k = GelisimKaydi.oku(['2030-06-18', 'Karar', 'Konu', 'Açıklama', '25.06.2030', 'Uygulanıyor', '', 5])!;
    expect(k.satir, 5);
    expect(k.takip, DateTime(2030, 6, 25));
    expect(k.acik, isTrue);
  });

  test('öz değerlendirme farkı, tekrarlayan eleştiri, talep yanıtı ve anket', () {
    final kayitlar = [
      GelisimKaydi(tarih: DateTime(2030, 6, 15), tur: 'Öz değerlendirme', konu: 'Öz değerlendirme – Haziran 2030', durum: 'Tamamlandı',
          etiket: 'Saha varlığı=5; Ekip ve yetki devri=2'),
      GelisimKaydi(tarih: DateTime(2030, 5, 1), tur: 'Alınan geri bildirim', konu: 'Geç raporlama', etiket: 'Üst yönetim · Geliştirilecek'),
      GelisimKaydi(tarih: DateTime(2030, 6, 1), tur: 'Alınan geri bildirim', konu: 'geç raporlama ', etiket: 'Üst yönetim · Geliştirilecek'),
      GelisimKaydi(tarih: DateTime(2030, 6, 2), tur: 'Üst yönetim talebi', konu: 'Maliyet raporu', takip: DateTime(2030, 6, 5), durum: 'Tamamlandı', etiket: 'Yanıt: 04.06.2030'),
      GelisimKaydi(tarih: DateTime(2030, 6, 3), tur: 'Üst yönetim talebi', konu: 'Bütçe', takip: DateTime(2030, 6, 6), durum: 'Tamamlandı', etiket: 'Yanıt: 09.06.2030'),
    ];
    const anket = AnketOzet(url: 'x', sorular: ['a', 'b', 'c', 'd', 'e'], donemler: [AnketDonem('2030-Ç2', 6, [4, 4, 4, 4, 4])]);
    final d = gelisimDegerlendir(kayitlar: kayitlar, kritik: kritik, bugun: bugun, anket: anket);
    // Saha: kendine 5, kayıt yok → zayıf → fark önerisi
    expect(d.oneriler.any((o) => o.baslik.startsWith('Saha varlığı: algı')), isTrue);
    expect(d.ozKarsilastirma.firstWhere((x) => x.$1 == 'Saha varlığı').$2, 5);
    expect(d.oneriler.any((o) => o.baslik.contains('Tekrarlayan eleştiri')), isTrue);
    final talep = d.alanlar.firstWhere((a) => a.ad == 'Üst yönetim taleplerine yanıt');
    expect(talep.durum, contains('%50'));
    expect(d.alanlar.firstWhere((a) => a.ad == 'Ekip algısı (anket)').duzey, Duzey.iyi);
  });
}
