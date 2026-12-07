// Ortak Veri Merkezi'ni bölümlerin verilerinden kurar ve aynı rapor verisi için bir kez hazırlar.
// Bölümler aynı anda yüklenir; yüklenemeyen bölüm merkezi durdurmaz, durumu "bağlanamadı" olarak görünür.
import '../veri/ciftlik_rapor.dart';
import '../veri/dosyalar.dart';
import '../veri/hastalik.dart';
import '../veri/koordinasyon.dart';
import '../veri/maliyet_takip.dart';
import '../veri/model.dart';
import '../veri/rasyon.dart';
import '../veri/suru_envanteri.dart';
import 'veri_servisi.dart';

class KoordinasyonServisi {
  KoordinasyonServisi._();

  static Future<OrtakVeriMerkezi>? _f;
  static RaporVerisi? _v;

  /// Merkez (aynı rapor verisi için önbellekten). [yenile] ile bölümler yeniden okunur.
  static Future<OrtakVeriMerkezi> hazirla({bool yenile = false}) {
    final v = VeriDeposu.ben.veri;
    if (!yenile && _f != null && identical(v, _v)) return _f!;
    _v = v;
    final f = _kur(v);
    _f = f;
    // Hata olursa bir sonraki çağrıda yeniden denenir.
    f.catchError((Object _) {
      if (identical(_f, f)) _f = null;
      return OrtakVeriMerkezi(const []);
    });
    return f;
  }

  static Future<OrtakVeriMerkezi> _kur(RaporVerisi? v) async {
    final hatalar = <Bolum, String>{};
    Future<T?> dene<T>(List<Bolum> b, Future<T> Function() f) async {
      try {
        return await f();
      } catch (e) {
        for (final x in b) {
          hatalar[x] = '$e';
        }
        return null;
      }
    }

    final suruF = dene([Bolum.suruEnvanteri], () async => SuruEnvanteri.json(await VeriDeposu.ben.suruEnvanteri()));
    final rasyonF = dene([Bolum.rasyonYem], () async => Rasyonlar.json(await VeriDeposu.ben.rasyon()));
    final raporF = dene([Bolum.ciftlikSonuclari], CiftlikRaporu.yukle);
    final hastalikF = dene([Bolum.saglikVeteriner], () => hastalikYukle(v?.gecmis ?? const []));
    final suru = await suruF, rasyon = await rasyonF, rapor = await raporF, hastalik = await hastalikF;

    MaliyetTakip? mt = rapor?.mt;
    if (mt == null) {
      final m = UygulamaDosyalari.metin('maliyet_takip_2026');
      try {
        if (m != null) mt = MaliyetTakip.coz(m);
      } catch (e) {
        hatalar[Bolum.maliyetTakip] = '$e';
      }
    }
    if (v == null) {
      hatalar[Bolum.gunlukRapor] = 'Rapor verisi henüz alınmadı.';
      hatalar[Bolum.muhasebe] = 'Rapor verisi henüz alınmadı.';
      hatalar[Bolum.makineBakim] = 'Rapor verisi henüz alınmadı.';
      hatalar[Bolum.suruHareketleri] = 'Rapor verisi henüz alınmadı.';
    }
    return OrtakVeriMerkezi.kur(
      suru: suru,
      rasyon: rasyon,
      rapor: rapor,
      mt: mt,
      muhasebe: v?.ciftlikRaporTam,
      gunluk: v?.gunluk ?? const [],
      hastalik: hastalik,
      bakim: v?.bakimOnarim,
      suruHareketleri: v?.suruHareketleri,
      hatalar: hatalar,
    );
  }
}
