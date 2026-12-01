// Sentetik veri.
import 'package:flutter_test/flutter_test.dart';
import 'package:yonetim_raporu/veri/esk_kaynak.dart';
import 'package:yonetim_raporu/veri/model.dart' show EskAy;

void main() {
  test('aylık giriş–çıkış ve giriş mutabakatı', () {
    final e = EskEk.json({
      'kasaplik': [
        {'parti': 1, 'tarih': '30.10.2026', 'adet': 50, 'netKg': 20000, 'arac': 2},
      ],
      'kasaplikAylik': [
        {'yil': 2026, 'ay': 10, 'adet': 25, 'netKg': 10000, 'arac': 1},
        {'yil': 2026, 'ay': 11, 'adet': 25, 'netKg': 11000, 'arac': 1},
      ],
      'kesim': [
        {'yil': 2026, 'ay': 11, 'adet': 20, 'kg': 10000, 'kgAdet': 20},
      ],
      'olum': [
        {'yil': 2026, 'ay': 11, 'adet': 2},
      ],
    });
    final l = e.girisCikis();
    expect(l.first.ad, 'Kasım 2026');
    expect(l.first.girisAdet, 25);
    expect(l.first.ortGiris, 440);
    expect(l.first.ortCikis, 500);
    expect(l.first.olen, 2);
    expect(l.last.girisKg, 10000);
    final m = e.mutabakat(const EskKaynak(), const [EskAy(ay: 'Kasım 2026 (1–29)', gelen: 30)]);
    expect(m.single.kaynak, 25);
    expect(m.single.rapor, 30);
  });

  test('sunucu ay bazında göndermezse partiler tarih ayına yazılır', () {
    final e = EskEk.json({
      'kasaplik': [
        {'parti': 1, 'tarih': '30.10.2026', 'adet': 50, 'netKg': 20000},
      ],
    });
    expect(e.girisCikis().single.ad, 'Ekim 2026');
  });
}
