// Kritik Göstergeler hesabı: aynı rapor verisi için bir kez yapılır ve bütün ekranlar (Kritik Göstergeler,
// Yönetici Gelişimi) aynı sonucu kullanır. Böylece iki ekran farklı zamanda hesaplanıp farklı rakam göstermez.
// KVKK: yalnızca çiftlik toplamları; sonuç cihazda kalır, gönderilmez.
import '../ekranlar/urun_karlilik.dart' show maliyetTakipVerisi;
import '../veri/ciftlik_rapor.dart';
import '../veri/hastalik.dart';
import '../veri/kritik.dart';
import '../veri/model.dart';
import '../veri/sureme.dart';
import 'veri_servisi.dart';

class KritikServisi {
  KritikServisi._();

  static Future<({KritikSonuc sonuc, DateTime zaman})>? _f;
  static RaporVerisi? _v;

  /// Ortak sonuç. Rapor verisi değişmedikçe yeniden hesaplanmaz; [yenile] ile yeniden hesaplanır.
  static Future<({KritikSonuc sonuc, DateTime zaman})> hazirla(RaporVerisi yedek, {bool yenile = false}) {
    final v = VeriDeposu.ben.veri ?? yedek;
    if (!yenile && _f != null && identical(v, _v)) return _f!;
    _v = v;
    final f = _hesapla(v);
    _f = f;
    f.then<void>((_) {}, onError: (Object _) {
      if (identical(_f, f)) _f = null;
    });
    return f;
  }

  static Future<({KritikSonuc sonuc, DateTime zaman})> _hesapla(RaporVerisi v) async {
    final rF = CiftlikRaporu.yukle().then<CiftlikRaporu?>((x) => x).catchError((Object _) => null);
    final hF = hastalikYukle(v.gecmis, saglik: v.saglikKayit).catchError((Object _) => <HastalikKaydi>[]);
    final r = await rF, h = await hF;
    final simdi = DateTime.now();
    return (
      sonuc: kritikHesapla(
        gunluk: v.gunluk,
        sureme: SuremeArsiv.yukle(),
        hastalik: h,
        suru: v.suruHareketleri,
        sayimlar: v.stokSayimlari.isNotEmpty ? v.stokSayimlari : [if (!v.stokSayimi.bos) v.stokSayimi],
        girisler: v.takipGirisi,
        bugun: simdi,
        muhasebe: r,
        mt: maliyetTakipVerisi(),
      ),
      zaman: simdi,
    );
  }
}
