// Rapor verisi ve hesaplar.
//
// Veri, Apps Script bağlantısından JSON olarak gelir (bkz. apps_script/Kod.gs).
// Hesap kuralları, Google E-Tablosundaki haftalık rapor sayfasıyla aynıdır:
//  - Personel/taşeron/sağılan: dönemin son özet günündeki değer.
//  - Süt, doğan buzağı, kesim-satış, buzağı ölümü, kesilen dana: dönem toplamı.
//  - ESK-Taşağıl besi hayvanları ve kesilen danaları çiftlikler toplamına
//    dahil değildir; personel ve taşeron toplamına dahildir.
//  - Haftalık süt, sağmal ve satılan süt Fethiye + Erentepe günlük
//    kayıtlarından (Hayvan_Günlük) hesaplanır.

import 'kaynak_envanteri.dart';
import 'esk_rapor.dart';
import 'mali.dart';
import 'bakim_onarim.dart';
import 'uretim_karlilik.dart';
import 'urun_takip.dart';
import 'stok_suru.dart';
import 'esk_kaynak.dart';
import 'arac_masraf.dart';
import 'gecmis_ozet.dart';
import 'hasat_durumu.dart';
import 'ciftlik_rapor_tam.dart';
import 'kritik.dart';
import 'uretim_yili.dart' show TarimIslemAy;

export 'bakim_onarim.dart';
export 'mali.dart';

/// Türkçe yazılmış ya da sayı olarak gelen değeri okur ("12.648" → 12648,
/// "22,4" → 22.4). Boş veya okunamayan değer için null döner.
double? sayiOku(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  var s = v.toString().trim().replaceAll(' ', '');
  if (s.isEmpty) return null;
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^-?\d{1,3}(\.\d{3})+$').hasMatch(s)) {
    s = s.replaceAll('.', '');
  }
  return double.tryParse(s);
}

/// "2026-11-05" → 5 Kasım 2026 (yerel, saatsiz).
DateTime? tarihOku(Object? v) {
  if (v == null) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(v.toString().trim());
  if (m == null) return null;
  return DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

/// "2026-11-05" ya da "05.11.2026" → tarih. Kontrol Paneli tarihleri metin
/// olarak gelebildiği için işlerde bu esnek okuyucu kullanılır.
DateTime? tarihEsnek(Object? v) {
  final iso = tarihOku(v);
  if (iso != null) return iso;
  if (v == null) return null;
  final m = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})')
      .firstMatch(v.toString().trim());
  if (m == null) return null;
  return DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
}

DateTime gunu(DateTime d) => DateTime(d.year, d.month, d.day);

bool ayniGun(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Haftanın Pazartesi'si.
DateTime haftaBasi(DateTime d) {
  final g = gunu(d);
  return g.subtract(Duration(days: g.weekday - DateTime.monday));
}

/// ISO 8601 hafta numarası.
int isoHafta(DateTime d) {
  final g = gunu(d);
  final persembe = g.add(Duration(days: DateTime.thursday - g.weekday));
  final yilBasi = DateTime(persembe.year, 1, 1);
  return (persembe.difference(yilBasi).inDays ~/ 7) + 1;
}

bool _arada(DateTime t, DateTime bas, DateTime son) =>
    !t.isBefore(gunu(bas)) && !t.isAfter(gunu(son));

List<Object?> _liste(Object? v) => v is List ? v : const [];

String _metin(Object? v) => (v ?? '').toString().trim();

double _s(List r, int i) => i < r.length ? (sayiOku(r[i]) ?? 0) : 0;

// ---------------------------------------------------------------------------
// Ham satırlar
// ---------------------------------------------------------------------------

/// Veteriner Kontrol Paneli erişim kodu (Veteriner_Kodları sayfası).
class VetKod {
  const VetKod({required this.kod, required this.etiket, this.olusturma = '', this.durum = '', this.sonGiris = ''});
  final String kod, etiket, olusturma, durum, sonGiris;
  bool get aktif => durum == 'Aktif';

  static VetKod? oku(Object? v) {
    final r = _liste(v);
    if (r.length < 4 || _metin(r[0]).isEmpty) return null;
    return VetKod(
        kod: _metin(r[0]),
        etiket: _metin(r[1]),
        olusturma: _metin(r[2]),
        durum: _metin(r[3]),
        sonGiris: r.length > 4 ? _metin(r[4]) : '');
  }
}

/// Veterinerin panelden gönderdiği değerlendirme (Veteriner_Bildirimleri).
class VetBildirim {
  const VetBildirim({
    required this.satir,
    required this.tarih,
    required this.etiket,
    required this.bolum,
    required this.konu,
    required this.degerlendirme,
    required this.aciklama,
    required this.durum,
    required this.kod,
    this.yanit = '',
  });
  final int satir;
  final String tarih, etiket, bolum, konu, degerlendirme, aciklama, durum, kod, yanit;
  bool get yeni => durum == 'Yeni';

  static VetBildirim? oku(Object? v) {
    if (v is! Map) return null;
    String m(String k) => _metin(v[k]);
    final satir = int.tryParse(m('satir'));
    if (satir == null) return null;
    return VetBildirim(
      satir: satir,
      tarih: m('tarih'),
      etiket: m('etiket'),
      bolum: m('bolum'),
      konu: m('konu'),
      degerlendirme: m('degerlendirme'),
      aciklama: m('aciklama'),
      durum: m('durum'),
      kod: m('kod'),
      yanit: m('yanit'),
    );
  }
}

/// Drive_Bulgular: günlük Drive incelemesinde bulunan rapor kapsamındaki bilgi.
class DriveBulgu {
  const DriveBulgu({
    required this.tarih,
    required this.dosya,
    required this.konu,
    required this.ciftlik,
    required this.bulgu,
    this.veriGunu,
    required this.durum,
    required this.baglanti,
  });

  final DateTime tarih;
  final String dosya, konu, ciftlik, bulgu, durum, baglanti;
  final DateTime? veriGunu;

  bool get eklendi => durum.toLowerCase().contains('eklendi');
  bool get onayBekliyor => durum.toLowerCase().contains('onay');

  /// Bulgunun ait olduğu gün (veri günü yoksa inceleme günü).
  DateTime get gun => veriGunu ?? tarih;

  static DriveBulgu? oku(Object? v) {
    final r = _liste(v);
    final t = r.isEmpty ? null : tarihOku(r[0]);
    if (t == null || r.length < 5 || _metin(r[4]).isEmpty) return null;
    return DriveBulgu(
      tarih: t,
      dosya: _metin(r[1]),
      konu: _metin(r[2]),
      ciftlik: _metin(r[3]),
      bulgu: _metin(r[4]),
      veriGunu: r.length > 5 ? tarihOku(r[5]) : null,
      durum: r.length > 6 ? _metin(r[6]) : '',
      baglanti: r.length > 7 ? _metin(r[7]) : '',
    );
  }
}

final _oranSatiri = RegExp(r'/\s*(topl|hay)', caseSensitive: false);

/// Hayvan_Detay: işletme günlük raporundaki bir gösterge (sıfırdan farklı).
class DetaySatir {
  const DetaySatir(this.tarih, this.isletme, this.bolum, this.gosterge, this.deger);

  final DateTime tarih;
  final String isletme, bolum, gosterge;
  final double deger;

  static DetaySatir? oku(Object? v) {
    final r = _liste(v);
    if (r.length < 5) return null;
    final t = tarihOku(r[0]);
    final d = sayiOku(r[4]);
    if (t == null || d == null || _metin(r[1]).isEmpty || _metin(r[3]).isEmpty) {
      return null;
    }
    // Oran satırları (ör. "sag.hay/ topl.hay.", "Ölüm/Hayvan Sayısı") gösterilmez.
    if (_oranSatiri.hasMatch(_metin(r[3]))) return null;
    return DetaySatir(t, _metin(r[1]), _metin(r[2]), _metin(r[3]), d);
  }
}

/// Hayvan_Özet: bir günün bir işletmesi.
class OzetSatir {
  const OzetSatir({
    required this.tarih,
    required this.isletme,
    this.personel = 0,
    this.taseron = 0,
    this.hayvan = 0,
    this.sagilan = 0,
    this.sut = 0,
    this.dogan = 0,
    this.kesimSatis = 0,
    this.buzagiOlum = 0,
    this.kesilenDana = 0,
    this.inekOlum = 0,
    this.gencKesim = 0,
    this.gencOlum = 0,
    this.yavruAtma = 0,
    this.olenDana = 0,
    this.alinan = 0,
    this.satilanDana = 0,
  });

  final DateTime tarih;
  final String isletme;
  final double personel, taseron, hayvan, sagilan, sut;
  final double dogan, kesimSatis, buzagiOlum, kesilenDana;

  /// Hayvan_Özet L–R: İnek Ölüm, Genç Kesim/Satış, Genç Ölüm,
  /// Yavru Atma/Ölü Doğum, Ölen Dana, Dışarıdan Alınan, Satılan/Transfer Dana.
  final double inekOlum, gencKesim, gencOlum, yavruAtma, olenDana, alinan,
      satilanDana;

  static OzetSatir? oku(Object? v) {
    final r = _liste(v);
    final t = r.isEmpty ? null : tarihOku(r[0]);
    if (t == null || r.length < 2 || _metin(r[1]).isEmpty) return null;
    return OzetSatir(
      tarih: t,
      isletme: _metin(r[1]),
      personel: _s(r, 2),
      taseron: _s(r, 3),
      hayvan: _s(r, 4),
      sagilan: _s(r, 5),
      sut: _s(r, 6),
      dogan: _s(r, 7),
      kesimSatis: _s(r, 8),
      buzagiOlum: _s(r, 9),
      kesilenDana: _s(r, 10),
      inekOlum: _s(r, 11),
      gencKesim: _s(r, 12),
      gencOlum: _s(r, 13),
      yavruAtma: _s(r, 14),
      olenDana: _s(r, 15),
      alinan: _s(r, 16),
      satilanDana: _s(r, 17),
    );
  }
}

/// Bir sürünün (Fethiye ya da Erentepe) bir günü.
class Suru {
  const Suru({
    this.toplam = 0,
    this.sagmal = 0,
    this.kuruGebe = 0,
    this.erkek = 0,
    this.sut = 0,
    this.satilan = 0,
  });

  final double toplam, sagmal, kuruGebe, erkek, sut, satilan;

  double get ortalama => sagmal > 0 ? sut / sagmal : 0;

  bool get bos => toplam == 0 && sagmal == 0 && sut == 0;
}

/// Hayvan_Günlük: bir günün Fethiye ve Erentepe değerleri.
class GunlukSatir {
  const GunlukSatir({
    required this.tarih,
    required this.fethiye,
    required this.erentepe,
  });

  final DateTime tarih;
  final Suru fethiye, erentepe;

  double get toplamHayvan => fethiye.toplam + erentepe.toplam;
  double get sagmal => fethiye.sagmal + erentepe.sagmal;
  double get sut => fethiye.sut + erentepe.sut;
  double get satilan => fethiye.satilan + erentepe.satilan;

  static GunlukSatir? oku(Object? v) {
    final r = _liste(v);
    final t = r.isEmpty ? null : tarihOku(r[0]);
    if (t == null) return null;
    Suru suru(int i) => Suru(
          toplam: _s(r, i),
          sagmal: _s(r, i + 1),
          kuruGebe: _s(r, i + 2),
          erkek: _s(r, i + 3),
          sut: _s(r, i + 4),
          satilan: _s(r, i + 5),
        );
    return GunlukSatir(tarih: t, fethiye: suru(1), erentepe: suru(7));
  }
}

class TarimKaydi {
  const TarimKaydi(
      {required this.tarih,
      required this.ciftlik,
      required this.faaliyet,
      this.kaynak = ''});

  final DateTime tarih;
  final String ciftlik;
  final String faaliyet;

  /// 'Form': formen bildirimi (kontrol edilip onaylandı);
  /// 'Form-Bekliyor': formen bildirimi, kontrol bekliyor; boş: tarım icmali.
  final String kaynak;
  bool get formdan => kaynak.startsWith('Form');
  bool get kontrolBekliyor => kaynak == 'Form-Bekliyor';

  static TarimKaydi? oku(Object? v) {
    final r = _liste(v);
    final t = r.isEmpty ? null : tarihOku(r[0]);
    if (t == null || r.length < 3) return null;
    final c = _metin(r[1]);
    final f = _metin(r[2]);
    if (c.isEmpty || f.isEmpty) return null;
    return TarimKaydi(
        tarih: t, ciftlik: c, faaliyet: f, kaynak: r.length > 3 ? _metin(r[3]) : '');
  }

  /// Faaliyet hayvancılığa mı ait? Değilse ziraat (bitkisel) sayılır.
  bool get hayvancilik => faaliyetHayvancilik(faaliyet);
}

/// Bir tarım faaliyetini kabaca hayvancılık/ziraat olarak ayırır. Metinde
/// açık bir hayvancılık ipucu yoksa ziraat (bitkisel üretim) kabul edilir.
/// ("süt" bilerek kullanılmadı: "Şekersüt" çiftlik adıyla karışmasın.)
bool faaliyetHayvancilik(String faaliyet) {
  final s = faaliyet
      .toLowerCase()
      .replaceAll('̇', '') // "İ" → "i" sonrası kalan birleşik nokta
      .replaceAll('ı', 'i')
      .replaceAll('ğ', 'g')
      .replaceAll('ş', 's')
      .replaceAll('ö', 'o')
      .replaceAll('ü', 'u')
      .replaceAll('ç', 'c');
  const anahtar = [
    'sagim', 'sagmal', 'buzag', 'inek', 'duve', 'dana', 'boga', 'besi',
    'kesim', 'asilama', 'tohumlama', 'suni tohum', 'dogum', 'veteriner',
    'mastitis', 'kupe', 'ahir', 'agil', 'padok', 'tirnak', 'rasyon', 'hayvan',
  ];
  return anahtar.any(s.contains);
}

/// ÇKS'de bildirilen parsel ('ÇKS_Parseller' sayfası). Kişisel bilgi içermez.
class CksParsel {
  const CksParsel({this.sezon = '', required this.ciftlik, this.mevki = '', this.ada = '', this.parsel = '',
      this.urun = '', this.alan, this.eslesen = '', this.belge = '', this.tarih = ''});
  final String sezon, ciftlik, mevki, ada, parsel, urun, eslesen, belge, tarih;
  final double? alan;

  String get adaParsel => [if (ada.isNotEmpty) 'Ada $ada', if (parsel.isNotEmpty) 'Parsel $parsel'].join(' / ');

  static CksParsel? oku(Object? v) {
    final r = _liste(v);
    String m(int i) => i < r.length ? _metin(r[i]) : '';
    if (r.length < 2 || m(1).isEmpty) return null;
    return CksParsel(
      sezon: m(0), ciftlik: m(1), mevki: m(2), ada: m(3), parsel: m(4), urun: m(5),
      alan: r.length > 6 ? sayiOku(r[6]) : null, eslesen: m(7), belge: m(8), tarih: m(9));
  }
}

/// Parsel_Adları: haritadaki (KMZ) parsel adı yerine uygulamada ve tablolarda kullanılan ad.
class ParselAdi {
  const ParselAdi({required this.ciftlik, required this.eski, required this.yeni});
  final String ciftlik, eski, yeni;

  static ParselAdi? oku(Object? v) {
    final r = _liste(v);
    String m(int i) => i < r.length ? _metin(r[i]).trim() : '';
    if (m(0).isEmpty || m(1).isEmpty || m(2).isEmpty || m(1) == m(2)) return null;
    return ParselAdi(ciftlik: m(0), eski: m(1), yeni: m(2));
  }
}

/// Tarla Haritası karşılaştırmasında uygulamadan yapılan düzeltme.
class EkimDuzeltme {
  const EkimDuzeltme({this.sezon = '', required this.ciftlik, required this.urun, required this.secim, this.deger,
      this.aciklama = '', this.tarih = '', this.durum = ''});
  final String sezon, ciftlik, urun, secim, aciklama, tarih, durum;
  final double? deger;
  bool get aktif => durum == 'Aktif';

  static EkimDuzeltme? oku(Object? v) {
    final r = _liste(v);
    String m(int i) => i < r.length ? _metin(r[i]) : '';
    if (r.length < 4 || m(1).isEmpty) return null;
    return EkimDuzeltme(
        sezon: m(0), ciftlik: m(1), urun: m(2), secim: m(3), deger: r.length > 4 ? sayiOku(r[4]) : null,
        aciklama: m(5), tarih: m(6), durum: m(7));
  }
}

/// Yeni sezon parsel girişi (Tarla Haritası'nda ürün/dekar değiştirme).
/// Sezon_Parselleri: Sezon, Çiftlik, Parsel, Ürün, Alan (da), Tarih, Durum. KVKK: kişi adı yok.
class SezonParsel {
  const SezonParsel({required this.sezon, required this.ciftlik, required this.parsel, this.urun = '', this.alan,
      this.tarih = '', this.durum = ''});
  final String sezon, ciftlik, parsel, urun, tarih, durum;
  final double? alan;
  bool get aktif => durum == 'Aktif';

  static SezonParsel? oku(Object? v) {
    final r = _liste(v);
    String m(int i) => i < r.length ? _metin(r[i]) : '';
    if (r.length < 3 || m(0).isEmpty || m(2).isEmpty) return null;
    return SezonParsel(
        sezon: m(0), ciftlik: m(1), parsel: m(2), urun: m(3), alan: r.length > 4 ? sayiOku(r[4]) : null,
        tarih: m(5), durum: m(6));
  }
}

/// Paylaşım linkiyle açılmış uygulama: yalnızca Tarla Haritası ([yetki]: 'gor' ya da 'duzenle').
class Paylasim {
  const Paylasim({required this.kapsam, required this.yetki, this.etiket = '', this.menuler = const ['tarla'], this.maliDetay = false});
  final String kapsam, yetki, etiket;

  /// Bu paylaşımda açık menüler (sunucu yalnızca bunların verisini gönderir).
  final List<String> menuler;
  final bool maliDetay;
  bool get duzenler => yetki == 'duzenle';
  bool acik(String m) => menuler.contains(m);

  static Paylasim? oku(Object? v) => v is Map
      ? Paylasim(
          kapsam: '${v['kapsam'] ?? 'tarla'}', yetki: '${v['yetki'] ?? 'gor'}', etiket: '${v['etiket'] ?? ''}',
          menuler: v['menuler'] is List ? [for (final m in v['menuler'] as List) '$m'] : const ['tarla'],
          maliDetay: v['maliDetay'] == true)
      : null;
}

/// Uygulama sahibinin açtığı paylaşım (Tarla Haritası).
class PaylasimKaydi {
  const PaylasimKaydi(
      {required this.id, required this.etiket, required this.yetki, required this.acik, this.olusturma = '',
      this.degisiklik = '', this.link = '', this.menuler = const ['ziraat', 'hayvan', 'tarla'], this.maliDetay = false,
      this.bitis = '', this.suresiDoldu = false, this.sonErisim = '', this.erisimSayisi = 0});

  /// Süreli paylaşım: bitiş günü (yyyy-MM-dd; boşsa süresiz).
  final String bitis;
  final bool suresiDoldu;

  /// Erişim kaydı: son açılış zamanı ve açılış sayısı (kişi bilgisi tutulmaz).
  final String sonErisim;
  final int erisimSayisi;

  /// Link şu anda çalışıyor mu (açık ve süresi dolmamış).
  bool get calisiyor => acik && !suresiDoldu;
  final String id, etiket, yetki, olusturma, degisiklik, link;
  final bool acik;

  /// Paylaşımda görünen menüler (paylasimMenuAdlari anahtarları).
  final List<String> menuler;

  /// Mali Raporlar: true = fatura bazında detaylı, false = yalnızca toplamlar.
  final bool maliDetay;
  bool get duzenler => yetki == 'duzenle';

  static PaylasimKaydi? oku(Object? v) => v is Map && v['id'] != null
      ? PaylasimKaydi(
          id: '${v['id']}', etiket: '${v['etiket'] ?? ''}', yetki: '${v['yetki'] ?? 'gor'}', acik: v['acik'] == true,
          olusturma: '${v['olusturma'] ?? ''}', degisiklik: '${v['degisiklik'] ?? ''}', link: '${v['link'] ?? ''}',
          menuler: v['menuler'] is List ? [for (final m in v['menuler'] as List) '$m'] : const ['ziraat', 'hayvan', 'tarla'],
          maliDetay: v['maliDetay'] == true,
          bitis: '${v['bitis'] ?? ''}', suresiDoldu: v['suresiDoldu'] == true, sonErisim: '${v['sonErisim'] ?? ''}',
          erisimSayisi: v['erisimSayisi'] is num ? (v['erisimSayisi'] as num).toInt() : 0)
      : null;
}

/// Tarla Haritası'nda yeniden çizilen ya da yeni eklenen parsel sınırı (sezondan bağımsız).
class ParselSinir {
  const ParselSinir({required this.ciftlik, required this.parsel, this.koord = const [], this.tarih = '', this.durum = ''});
  final String ciftlik, parsel, tarih, durum;

  /// (boylam, enlem) noktaları.
  final List<(double, double)> koord;
  bool get aktif => durum == 'Aktif';

  static List<(double, double)> koordOku(String t) => [
        for (final n in t.trim().split(RegExp(r'\s+')))
          if (n.split(',') case [final a, final b])
            if (double.tryParse(a) case final x?)
              if (double.tryParse(b) case final y?) (x, y),
      ];

  static String koordYaz(List<(double, double)> k) =>
      k.map((c) => '${c.$1.toStringAsFixed(6)},${c.$2.toStringAsFixed(6)}').join(' ');

  static ParselSinir? oku(Object? v) {
    final r = _liste(v);
    String m(int i) => i < r.length ? _metin(r[i]) : '';
    if (r.length < 3 || m(0).isEmpty || m(1).isEmpty) return null;
    return ParselSinir(ciftlik: m(0), parsel: m(1), koord: koordOku(m(2)), tarih: m(3), durum: m(4));
  }
}

/// Ekim Planı dosyası: bir yılın çiftlik/ürün planı.
class EkimPlanSatir {
  const EkimPlanSatir({required this.yil, required this.ciftlik, required this.urun, required this.plan});
  final String yil, ciftlik, urun;
  final double plan;

  static EkimPlanSatir? oku(Object? v) {
    final r = _liste(v);
    if (r.length < 4) return null;
    final p = sayiOku(r[3]);
    if (p == null || _metin(r[0]).isEmpty) return null;
    return EkimPlanSatir(yil: _metin(r[0]), ciftlik: _metin(r[1]), urun: _metin(r[2]), plan: p);
  }
}

/// Tarımsal Faaliyet › PARSEL: resmî (tapu/kayıt) parsel ve ekili ürün.
class ResmiParsel {
  const ResmiParsel({required this.ciftlik, this.ilce = '', this.koy = '', this.ada = '', this.parsel = '', this.alan, this.urun = ''});
  final String ciftlik, ilce, koy, ada, parsel, urun;
  final double? alan;

  String get adaParsel => 'Ada $ada / Parsel $parsel';

  static ResmiParsel? oku(Object? v) {
    final r = _liste(v);
    String m(int i) => i < r.length ? _metin(r[i]) : '';
    if (r.length < 5 || m(0).isEmpty) return null;
    return ResmiParsel(
        ciftlik: m(0), ilce: m(1), koy: m(2), ada: m(3), parsel: m(4), alan: r.length > 5 ? sayiOku(r[5]) : null, urun: m(6));
  }
}

class EkimSatir {
  const EkimSatir(
      {required this.ciftlik, required this.urun, this.plan, this.ekilen});

  final String ciftlik, urun;
  final double? plan, ekilen;

  double? get oran => (plan ?? 0) > 0 && ekilen != null
      ? (ekilen! / plan!).clamp(0.0, 1.5).toDouble()
      : null;

  static EkimSatir? oku(Object? v) {
    final r = _liste(v);
    if (r.length < 2 || _metin(r[0]).isEmpty) return null;
    return EkimSatir(
      ciftlik: _metin(r[0]),
      urun: _metin(r[1]),
      plan: r.length > 2 ? sayiOku(r[2]) : null,
      ekilen: r.length > 3 ? sayiOku(r[3]) : null,
    );
  }
}

class HasatSatir {
  const HasatSatir({
    required this.urun,
    required this.ciftlik,
    this.alan,
    this.toplam,
    this.verim,
    this.tarih,
  });

  final String urun, ciftlik;
  final double? alan, toplam, verim;
  final DateTime? tarih;

  static HasatSatir? oku(Object? v) {
    final r = _liste(v);
    if (r.length < 2 || _metin(r[0]).isEmpty) return null;
    final alan = r.length > 2 ? sayiOku(r[2]) : null;
    final toplam = r.length > 3 ? sayiOku(r[3]) : null;
    var verim = r.length > 4 ? sayiOku(r[4]) : null;
    if (verim == null && (alan ?? 0) > 0 && toplam != null) {
      verim = toplam / alan!;
    }
    return HasatSatir(
      urun: _metin(r[0]),
      ciftlik: _metin(r[1]),
      alan: alan,
      toplam: toplam,
      verim: verim,
      tarih: r.length > 5 ? tarihOku(r[5]) : null,
    );
  }
}

class BesiSatir {
  const BesiSatir(
      {required this.isletme, this.yerli = 0, this.erkek = 0, this.inek = 0});

  final String isletme;
  final double yerli, erkek, inek;

  static BesiSatir? oku(Object? v) {
    final r = _liste(v);
    if (r.isEmpty || _metin(r[0]).isEmpty) return null;
    return BesiSatir(
        isletme: _metin(r[0]), yerli: _s(r, 1), erkek: _s(r, 2), inek: _s(r, 3));
  }
}

/// Kontrol Paneli'ndeki tek bir iş / takip kalemi.
/// Sütunlar: No, Konu, Çiftlik/Birim, Kaynak, Açılış, Durum,
/// Son değişiklik, Son durum, Sorumlu.
class Is {
  const Is({
    required this.no,
    required this.konu,
    this.ciftlik = '',
    this.kaynak = '',
    this.acilis,
    this.durum = '',
    this.sonDegisiklik,
    this.sonDurum = '',
    this.sorumlu = '',
  });

  final int no;
  final String konu, ciftlik, kaynak, durum, sonDurum, sorumlu;
  final DateTime? acilis, sonDegisiklik;

  bool get bekliyor => durum == 'Bekliyor';
  bool get devam => durum == 'Devam ediyor';
  bool get tamam => durum == 'Tamamlandı';

  /// Bekleyen ve açılışından bu yana 14 günü geçmiş iş.
  bool gecikmis(DateTime bugun) =>
      bekliyor &&
      acilis != null &&
      gunu(bugun).difference(gunu(acilis!)).inDays > 14;

  static Is? oku(Object? v) {
    final r = _liste(v);
    if (r.length < 2) return null;
    final no = sayiOku(r[0]);
    final konu = _metin(r[1]);
    if (no == null || konu.isEmpty) return null;
    return Is(
      no: no.round(),
      konu: konu,
      ciftlik: r.length > 2 ? _metin(r[2]) : '',
      kaynak: r.length > 3 ? _metin(r[3]) : '',
      acilis: r.length > 4 ? tarihEsnek(r[4]) : null,
      durum: r.length > 5 ? _metin(r[5]) : '',
      sonDegisiklik: r.length > 6 ? tarihEsnek(r[6]) : null,
      sonDurum: r.length > 7 ? _metin(r[7]) : '',
      sorumlu: r.length > 8 ? _metin(r[8]) : '',
    );
  }
}

/// İş Akışı tablosundaki bir kalem: siparişten finansa kadar ilerleyen bir iş
/// ya da Arıza-Bakım / İnsan Kaynakları / Diğer bölümünden bir kayıt.
class AkisKaydi {
  const AkisKaydi({
    required this.no,
    required this.baslik,
    this.bolum = '',
    this.durum = '',
    this.firma = '',
    this.tutar = '',
    this.anahtar = '',
    this.acilis,
    this.sonGuncelleme,
    this.kaynak = '',
    this.sonrakiAdim = '',
    this.detay = '',
  });

  final int no;
  final String baslik, bolum, durum, firma, tutar, anahtar, kaynak;
  final String sonrakiAdim, detay;
  final DateTime? acilis, sonGuncelleme;

  /// Satınalma hattındaki aşama sırası; hat dışı bölümler için -1.
  static const List<String> hat = [
    'Sipariş',
    'Satınalma',
    'Malzeme Tedarik',
    'Muhasebe',
    'Finans',
    'Tamamlandı',
  ];

  int get asama => hat.indexOf(bolum);
  bool get hatta => asama >= 0;
  bool get tamam => bolum == 'Tamamlandı';
  bool get finansta => bolum == 'Finans';

  static AkisKaydi? oku(Object? v) {
    final r = _liste(v);
    if (r.length < 2) return null;
    final no = sayiOku(r[0]);
    final baslik = _metin(r[1]);
    if (no == null || baslik.isEmpty) return null;
    return AkisKaydi(
      no: no.round(),
      baslik: baslik,
      bolum: r.length > 2 ? _metin(r[2]) : '',
      durum: r.length > 3 ? _metin(r[3]) : '',
      firma: r.length > 4 ? _metin(r[4]) : '',
      tutar: r.length > 5 ? _metin(r[5]) : '',
      anahtar: r.length > 6 ? _metin(r[6]) : '',
      acilis: r.length > 7 ? tarihEsnek(r[7]) : null,
      sonGuncelleme: r.length > 8 ? tarihEsnek(r[8]) : null,
      kaynak: r.length > 9 ? _metin(r[9]) : '',
      sonrakiAdim: r.length > 10 ? _metin(r[10]) : '',
      detay: r.length > 11 ? _metin(r[11]) : '',
    );
  }
}

/// Belge Havuzu / Arşiv kaydı: gelen bir mailin ya da belgenin kataloğu.
class ArsivKaydi {
  const ArsivKaydi({
    required this.konu,
    this.tarih,
    this.kategori = '',
    this.gonderen = '',
    this.ozet = '',
    this.ekler = '',
    this.periyot = '',
    this.kisiler = '',
  });

  final DateTime? tarih;
  final String konu, kategori, gonderen, ozet, ekler, periyot;

  /// Yazışmada adı/e-postası geçen personel (I sütunu, virgülle).
  final String kisiler;

  bool get ekliMi => ekler.trim().isNotEmpty;
  bool get aylikMi => periyot.trim().isNotEmpty;

  /// Serbest metin aramasında taranan birleşik alan (küçük harf).
  String get aranabilir =>
      [konu, kategori, gonderen, ozet, ekler, periyot, kisiler]
          .join(' ')
          .toLowerCase();

  static ArsivKaydi? oku(Object? v) {
    final r = _liste(v);
    if (r.length < 3) return null;
    final konu = _metin(r[2]);
    if (konu.isEmpty) return null;
    return ArsivKaydi(
      tarih: tarihEsnek(r[0]),
      kategori: _metin(r[1]),
      konu: konu,
      gonderen: r.length > 3 ? _metin(r[3]) : '',
      ozet: r.length > 4 ? _metin(r[4]) : '',
      ekler: r.length > 5 ? _metin(r[5]) : '',
      periyot: r.length > 6 ? _metin(r[6]) : '',
      kisiler: r.length > 8 ? _metin(r[8]) : '',
    );
  }
}

/// Personel / Puantaj kaydı (özet/katalog — kişi bazlı rakam tutulmaz).
class PersonelKaydi {
  const PersonelKaydi({
    required this.konu,
    this.donem = '',
    this.tur = '',
    this.gonderen = '',
    this.ozet = '',
    this.belge = '',
    this.tarih,
  });

  final String donem, tur, konu, gonderen, ozet, belge;
  final DateTime? tarih;

  bool get belgeliMi => belge.trim().isNotEmpty;

  static PersonelKaydi? oku(Object? v) {
    final r = _liste(v);
    if (r.length < 3) return null;
    final konu = _metin(r[2]);
    if (konu.isEmpty) return null;
    return PersonelKaydi(
      donem: _metin(r[0]),
      tur: _metin(r[1]),
      konu: konu,
      gonderen: r.length > 3 ? _metin(r[3]) : '',
      ozet: r.length > 4 ? _metin(r[4]) : '',
      belge: r.length > 5 ? _metin(r[5]) : '',
      tarih: r.length > 6 ? tarihEsnek(r[6]) : null,
    );
  }
}

/// Takip edilen çalışan ('Kişiler' sayfası).
/// Sütunlar: Ad Soyad, Görev/Birim, Telefon, E-posta, Eşleşme anahtarları, Not.
class Kisi {
  const Kisi({
    required this.ad,
    this.birim = '',
    this.telefon = '',
    this.eposta = '',
    this.anahtarlar = const [],
    this.not = '',
  });

  final String ad, birim, telefon, eposta, not;

  /// İş kayıtlarında bu kişiyi yakalayan sözcükler (küçük harf). Boşsa ad.
  final List<String> anahtarlar;

  bool get telefonVar => whatsappNumarasi != null;

  /// Görev makamı sırası (küçük olan üstte): yönetim önce, güvenlik en sonda.
  int get makam => makamSirasi(birim);
  bool get epostaVar => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(eposta);

  /// WhatsApp için uluslararası numara (90…); okunamazsa null.
  String? get whatsappNumarasi {
    var d = telefon.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.isEmpty) return null;
    if (d.startsWith('00')) d = d.substring(2);
    if (d.startsWith('0')) d = '90${d.substring(1)}';
    if (d.length == 10 && d.startsWith('5')) d = '90$d';
    return d.length >= 11 ? d : null;
  }

  List<String> get _arananlar =>
      anahtarlar.isEmpty ? [trKucuk(ad)] : anahtarlar;

  /// Verilen metinlerden biri kişinin anahtarlarından birini içeriyor mu?
  bool eslesir(Iterable<String> metinler) {
    final birlesik = trKucuk(metinler.join(' | '));
    return _arananlar.any((a) => a.isNotEmpty && birlesik.contains(a));
  }

  /// Kontrol Paneli'nde bu kişiyle ilgili işler (sorumlu, konu, son durum).
  bool isEslesir(Is i) => eslesir([i.sorumlu, i.konu, i.sonDurum]);

  /// İş Akışı'nda bu kişiyle ilgili kayıtlar.
  bool akisEslesir(AkisKaydi k) =>
      eslesir([k.firma, k.durum, k.sonrakiAdim, k.detay, k.baslik]);

  static Kisi? oku(Object? v) {
    final r = _liste(v);
    if (r.isEmpty) return null;
    final ad = _metin(r[0]);
    if (ad.isEmpty) return null;
    final ham = r.length > 4 ? _metin(r[4]) : '';
    return Kisi(
      ad: ad,
      birim: r.length > 1 ? _metin(r[1]) : '',
      telefon: r.length > 2 ? _metin(r[2]) : '',
      eposta: r.length > 3 ? _metin(r[3]) : '',
      anahtarlar: [
        for (final p in ham.split(','))
          if (trKucuk(p).isNotEmpty) trKucuk(p)
      ],
      not: r.length > 5 ? _metin(r[5]) : '',
    );
  }
}

/// Çiftlik personel listesindeki bir çalışan ('Personel_Listesi' sayfası).
/// Sütunlar: Ad Soyad, Görev, Birim, Telefon, Sicil No.
class PersonelKisi {
  const PersonelKisi({
    required this.ad,
    this.gorev = '',
    this.birim = '',
    this.telefon = '',
    this.sicil = '',
  });

  final String ad, gorev, birim, telefon, sicil;

  String get aranabilir => trKucuk('$ad $gorev $birim');

  static PersonelKisi? oku(Object? v) {
    final r = _liste(v);
    if (r.isEmpty) return null;
    final ad = _metin(r[0]);
    if (ad.isEmpty) return null;
    return PersonelKisi(
      ad: ad,
      gorev: r.length > 1 ? _metin(r[1]) : '',
      birim: r.length > 2 ? _metin(r[2]) : '',
      telefon: r.length > 3 ? _metin(r[3]) : '',
      sicil: r.length > 4 ? _metin(r[4]) : '',
    );
  }
}

/// Görev/ünvan metninden makam sırası: 0 en üst.
int makamSirasi(String gorev) {
  final g = trKucuk(gorev);
  bool var_(List<String> l) => l.any(g.contains);
  if (var_(['genel müdür', 'grup müdür', 'direktör'])) return 0;
  if (var_(['yön.yrd', 'yön. yrd', 'müdür yardımcı', 'müdür yrd'])) return 2;
  if (var_(['müdür'])) return 1;
  if (var_(['sorumlu veteriner', 'hekim', 'mühendis', 'uzman', 'zooteknist',
    'veteriner'])) {
    return var_(['tekniker']) ? 4 : 3;
  }
  if (var_(['formen', 'usta', 'tekniker', 'raporlama', 'kalite'])) return 4;
  if (var_(['operatör'])) return 5;
  if (var_(['güvenlik'])) return 7;
  return 6;
}

/// Türkçe küçük harfe çevirir (İ→i, I→ı) ve boşlukları sadeleştirir.
String trKucuk(String s) => s
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

// ---------------------------------------------------------------------------
// ESK (Et ve Süt Kurumu) – Taşağıl bakım besleme
// ---------------------------------------------------------------------------

/// 'ESK_Aylık' sayfasının bir satırı (bir ay).
class EskAy {
  const EskAy({
    required this.ay,
    this.gelen,
    this.hayvanGun,
    this.ortBas,
    this.kesim,
    this.disKesim,
    this.olen,
    this.bakim,
    this.kira,
    this.sap,
    this.sapMaliyet,
    this.gider,
    this.karZarar,
    this.durum = '',
    this.not = '',
  });

  final String ay, durum, not;
  final double? gelen, hayvanGun, ortBas, kesim, disKesim, olen;
  final double? bakim, kira, sap, sapMaliyet, gider, karZarar;

  /// "Ekim 2026" → 2026 (bulunamazsa 0).
  int get yil {
    final m = RegExp(r'(\d{4})').firstMatch(ay);
    return m == null ? 0 : int.parse(m[1]!);
  }

  bool get tahmini => trKucuk(durum).contains('tahmin');
  bool get devamEdiyor => trKucuk(durum).contains('devam');
  double get gelir => (bakim ?? 0) + (kira ?? 0) + (sap ?? 0);

  static EskAy? oku(Object? v) {
    final r = _liste(v);
    if (r.isEmpty) return null;
    final ay = _metin(r[0]);
    if (ay.isEmpty) return null;
    double? n(int i) => i < r.length ? sayiOku(r[i]) : null;
    return EskAy(
      ay: ay,
      gelen: n(1),
      hayvanGun: n(2),
      ortBas: n(3),
      kesim: n(4),
      disKesim: n(5),
      olen: n(6),
      bakim: n(7),
      kira: n(8),
      sap: n(9),
      sapMaliyet: n(10),
      gider: n(11),
      karZarar: n(12),
      durum: r.length > 13 ? _metin(r[13]) : '',
      not: r.length > 14 ? _metin(r[14]) : '',
    );
  }
}

/// 'ESK_Bilgi' sayfasının bir satırı: Bölüm, Başlık, Değer, Açıklama.
/// Bölüm: Özet, Fiyat, Başabaş, Senaryo, Alım, Fatura, Öneri, Eksik.
/// Bilgi Bankası'ndaki tek bir geçmiş kayıt (yıl × çiftlik × gösterge).
class GecmisVeri {
  const GecmisVeri({
    required this.yil,
    this.ay = '',
    required this.alan,
    this.konu = '',
    required this.gosterge,
    this.deger = '',
    this.sayi,
    this.birim = '',
    this.kaynak = '',
    this.not = '',
  });

  final String yil, ay, alan, konu, gosterge, deger, birim, kaynak, not;
  final double? sayi;

  /// Sıralama için yılın son 4 hanesi ("2021-2025" → 2025).
  int get yilNo {
    final m = RegExp(r'(20\d\d)(?!.*20\d\d)').firstMatch(yil);
    return m == null ? 0 : int.parse(m.group(1)!);
  }

  static GecmisVeri? oku(Object? v) {
    final r = _liste(v);
    if (r.length < 6) return null;
    String m(int i) => i < r.length ? _metin(r[i]) : '';
    if (m(2).isEmpty || m(4).isEmpty) return null;
    final ham = r[5];
    double? sayi;
    if (ham is num) {
      sayi = ham.toDouble();
    } else {
      final t = _metin(ham);
      if (RegExp(r'^-?\d+([.,]\d+)?$').hasMatch(t)) {
        sayi = double.tryParse(t.replaceAll(',', '.'));
      }
    }
    return GecmisVeri(
      yil: m(0),
      ay: m(1),
      alan: m(2),
      konu: m(3),
      gosterge: m(4),
      deger: _metin(ham),
      sayi: sayi,
      birim: m(6),
      kaynak: m(7),
      not: m(8),
    );
  }
}

/// Geçmişten çıkarılan ders / tespit.
class Ders {
  const Ders({
    required this.yil,
    this.alan = '',
    this.konu = '',
    required this.neOldu,
    this.sonuc = '',
    this.kaynak = '',
  });

  final String yil, alan, konu, neOldu, sonuc, kaynak;

  static Ders? oku(Object? v) {
    final r = _liste(v);
    if (r.length < 4) return null;
    String m(int i) => i < r.length ? _metin(r[i]) : '';
    if (m(3).isEmpty) return null;
    return Ders(
        yil: m(0), alan: m(1), konu: m(2), neOldu: m(3), sonuc: m(4), kaynak: m(5));
  }
}

class EskBilgi {
  const EskBilgi({
    required this.bolum,
    required this.baslik,
    this.deger = '',
    this.sayi,
    this.aciklama = '',
  });

  final String bolum, baslik, deger, aciklama;

  /// Değer sayıysa (TL, baş) burada; yazıysa null.
  final double? sayi;

  static EskBilgi? oku(Object? v) {
    final r = _liste(v);
    if (r.length < 2) return null;
    final bolum = _metin(r[0]);
    final baslik = _metin(r[1]);
    if (bolum.isEmpty || baslik.isEmpty) return null;
    final ham = r.length > 2 ? r[2] : null;
    return EskBilgi(
      bolum: bolum,
      baslik: baslik,
      deger: _metin(ham),
      sayi: ham is num ? ham.toDouble() : null,
      aciklama: r.length > 3 ? _metin(r[3]) : '',
    );
  }
}

// ---------------------------------------------------------------------------
// Tüm veri
// ---------------------------------------------------------------------------

class RaporVerisi {
  RaporVerisi({
    required List<OzetSatir> ozet,
    required List<GunlukSatir> gunluk,
    required List<TarimKaydi> tarim,
    this.ekim = const [],
    this.hasat = const [],
    this.cks = const [],
    this.ekimPlani = const [],
    this.tarimIslem = const [],
    this.yilDosyalari = const {},
    this.acilisDevri = const [],
    this.saglikKayit = const [],
    this.ayKapanis = const [],
    this.ekimDuzeltme = const [],
    this.resmiParsel = const [],
    this.sezonParsel = const [],
    this.sezonParselSiniri = 60,
    this.tarlaSezonlari = const [],
    this.parselSinir = const [],
    this.parselAdi = const [],
    this.paylasim,
    this.paylasimlar = const [],
    this.besi = const [],
    this.isler = const [],
    this.akis = const [],
    this.arsiv = const [],
    this.personel = const [],
    this.kisiler = const [],
    this.personelListesi = const [],
    this.eskAylik = const [],
    this.eskBilgi = const [],
    this.gecmis = const [],
    this.dersler = const [],
    List<BakimOnarimKaydi> bakimOnarim = const [],
    this.detay = const [],
    this.bulgular = const [],
    this.vetKodlari = const [],
    this.vetPanelAcik = false,
    this.mali = const MaliVeri(),
    this.tarimsalUretim = const TarimsalUretim(),
    this.urunTeslimat = const UrunTeslimat(),
    this.kaynakTarihleri = const [],
    this.suruHareketleri = const SuruHareketleri(),
    this.stokSayimi = const StokSayimi(),
    this.stokSayimlari = const [],
    this.takipGirisi = const [],
    this.gelenDosyalar = const [],
    this.eskKaynak = const EskKaynak(),
    this.eskEk = const EskEk(),
    this.gecmisOzet = const GecmisOzet(),
    this.hasatDurumu = const [],
    this.ciftlikRaporTam = const CiftlikRaporTam(),
    this.maliyetTakipDetay = const MaliyetTakipDetay(),
    this.kaynakEnvanteri = const KaynakEnvanterOzet(),
    this.kaynakTablolari = const KaynakTablolari(),
    this.aracMasraf = const AracMasraflari(),
    this.vetBildirimleri = const [],
    this.olusturma,
  })  : bakimOnarim = BakimOnarimOzeti(bakimOnarim),
        ozet = List.unmodifiable(
            [...ozet]..sort((a, b) => a.tarih.compareTo(b.tarih))),
        gunluk = List.unmodifiable(
            [...gunluk]..sort((a, b) => a.tarih.compareTo(b.tarih))),
        tarim = List.unmodifiable([...tarim]
          ..sort((a, b) {
            final c = a.tarih.compareTo(b.tarih);
            return c != 0 ? c : a.ciftlik.compareTo(b.ciftlik);
          }));

  final List<OzetSatir> ozet;
  final List<GunlukSatir> gunluk;
  final List<TarimKaydi> tarim;
  final List<EkimSatir> ekim;
  final List<HasatSatir> hasat;

  /// ÇKS'de bildirilen parseller.
  final List<CksParsel> cks;
  final List<EkimPlanSatir> ekimPlani;

  /// Tarım günlük icmali › aylık işlem özeti (üretim yılı dağıtım anahtarı; kişi bilgisi yok).
  final List<TarimIslemAy> tarimIslem;

  /// Yeni yıl kaynak dosyalarının durumu: 'maliyet_takip_2027' → {bulundu, hata}.
  final Map<String, dynamic> yilDosyalari;

  /// Onaylanan yıl açılış devri satırları: Yıl, Kalem, Çiftlik / yer, Değer, Birim, Kaynak, Durum, Onay tarihi.
  final List<List<Object?>> acilisDevri;

  /// Yıl veteriner dosyalarından (2027 ŞEKERSÜT VETERİNER HEKİM UYGULAMALARI …) sayılar: [yıl, ay, gün, çiftlik, hayvan grubu, hastalık, sonuç, adet].
  final List<List<Object?>> saglikKayit;

  /// Aylık kilit satırları: Yıl, Ay, Çiftlik, Gösterge, Değer, Kaynak, Kapanış tarihi.
  final List<List<Object?>> ayKapanis;
  final List<EkimDuzeltme> ekimDuzeltme;
  final List<ResmiParsel> resmiParsel;
  final List<SezonParsel> sezonParsel;

  /// Parsel_Sınırları: yeniden çizilen / yeni eklenen parsel sınırları.
  final List<ParselSinir> parselSinir;

  /// Parsel_Adları: haritadaki parsel adlarının yerine kullanılan adlar.
  final List<ParselAdi> parselAdi;

  /// Paylaşım linkiyle açıldıysa paylaşımın kapsamı ve yetkisi (sahibin uygulamasında null).
  final Paylasim? paylasim;

  /// Sahibin açtığı paylaşımlar.
  final List<PaylasimKaydi> paylasimlar;

  /// Sunucunun Sezon_Parselleri "Ürün" alanında sakladığı en çok karakter (eski sürüm: 60).
  final int sezonParselSiniri;

  /// Tarla Haritası'nda "Yeni sezon ekle" ile açılan sezonlar (ör. 2027-2028).
  final List<String> tarlaSezonlari;
  final List<BesiSatir> besi;
  final List<Is> isler;
  final List<AkisKaydi> akis;
  final List<ArsivKaydi> arsiv;
  final List<PersonelKaydi> personel;
  final List<Kisi> kisiler;
  final List<PersonelKisi> personelListesi;
  final List<EskAy> eskAylik;
  final List<EskBilgi> eskBilgi;
  final List<GecmisVeri> gecmis;
  final List<Ders> dersler;
  final BakimOnarimOzeti bakimOnarim;

  /// İşletme günlük raporlarının tüm göstergeleri (Hayvan_Detay).
  final List<DetaySatir> detay;

  /// Günlük Drive incelemesinin bulguları.
  final List<DriveBulgu> bulgular;

  /// Veteriner Kontrol Paneli: erişim kodları ve gelen değerlendirmeler.
  final List<VetKod> vetKodlari;

  /// Veteriner Kontrol Paneli erişime açık mı (sunucudaki VET_PANEL özelliği).
  final bool vetPanelAcik;

  /// Mali Raporlar: gelen faturalar, açık bakiyeler, kontrol bulguları.
  final MaliVeri mali;

  /// Tarımsal Faaliyet › ÇİFTLİK BAZINDA: üretim, satış, maliyet, net kazanç.
  final TarimsalUretim tarimsalUretim;

  /// Ürün teslimat / satış hareketleri (günlük toplamlar).
  final UrunTeslimat urunTeslimat;

  /// Veri kalitesi: kaynak dosyaların ve uygulamadaki kopyaların son değişiklik tarihleri.
  final List<KaynakTarihi> kaynakTarihleri;

  /// Sürü hareketleri (hayvan sayısının asıl kaynağı) ve en yeni stok sayımı.
  final SuruHareketleri suruHareketleri;
  final StokSayimi stokSayimi;

  /// Kritik Göstergeler: son dolu stok sayımları (dönem sırasıyla) ve Takip_Girişleri satırları.
  final List<StokSayimi> stokSayimlari;
  final List<TakipGirisi> takipGirisi;

  /// "Gelen Dosyalar" klasöründe işlenmeyi bekleyen dosyalar (ad, tür, tarih).
  final List<GelenDosya> gelenDosyalar;

  /// ESK kaynak tabloları (bakım hizmet tablosu, parti listesi, yem girişi) – yalnızca toplamlar.
  final EskKaynak eskKaynak;

  /// ESK ek kaynaklar (kesim/ölüm listeleri, kasaplık partileri, balya, gübre, nakliye, gelir tablosu).
  final EskEk eskEk;

  /// Geçmiş yıl özetleri (kesim/alım 2021–2026, değerlendirme raporu göstergeleri).
  final GecmisOzet gecmisOzet;

  /// Hasadı tamamlanan ürünler (sezon × ürün).
  final List<HasatKaydi> hasatDurumu;

  /// Çiftlik Raporları E-Tablo kopyasının tamamından gelen gider ve tüketim ayrıntıları.
  final CiftlikRaporTam ciftlikRaporTam;

  /// Maliyet Takip › İlaç aşı ve diğer malzemeler, malzeme bazında.
  final MaliyetTakipDetay maliyetTakipDetay;

  /// Kaynak envanteri özeti (kullanılmayan / KVKK hariç / okunamayan sayfalar).
  final KaynakEnvanterOzet kaynakEnvanteri;

  /// Ayrı analize bağlanmamış kaynak sayfaları (menü bazında, bütün hücreleriyle).
  final KaynakTablolari kaynakTablolari;

  /// Araç masrafları (muhasebe listesi; araç adı × ay × iş alanı).
  final AracMasraflari aracMasraf;
  final List<VetBildirim> vetBildirimleri;

  /// Dönemdeki bulgular (veri gününe göre), yeniden eskiye.
  List<DriveBulgu> bulgularDonem(DateTime bas, DateTime son) => [
        for (final b in bulgular)
          if (!gunu(b.gun).isBefore(gunu(bas)) && !gunu(b.gun).isAfter(gunu(son))) b
      ]..sort((a, b) => b.gun.compareTo(a.gun));
  final DateTime? olusturma;

  factory RaporVerisi.json(Map<String, dynamic> j) {
    List<T> oku<T extends Object>(String alan, T? Function(Object?) f) =>
        _liste(j[alan]).map(f).whereType<T>().toList();
    // Seçili yılın yıllık tarım icmalinde karşılığı varsa (2027 ve sonrası) eski dosyanın yerine o kullanılır.
    Object? yillik(String alan) {
      final y = j['_secilenYil'], m = j[alan];
      return y != null && m is Map && m.containsKey('$y') ? m['$y'] : null;
    }
    final parselYil = yillik('resmiParselYillik');
    return RaporVerisi(
      ozet: oku('hayvanOzet', OzetSatir.oku),
      gunluk: oku('hayvanGunluk', GunlukSatir.oku),
      detay: oku('hayvanDetay', DetaySatir.oku),
      bulgular: oku('driveBulgular', DriveBulgu.oku),
      mali: MaliVeri.json(j['mali']),
      tarimsalUretim: TarimsalUretim.json(yillik('tarimsalUretimYillik') ?? j['tarimsalUretim']),
      urunTeslimat: UrunTeslimat.json(j['urunTeslimat']),
      suruHareketleri: SuruHareketleri.json(j['suruHareketleri']),
      stokSayimi: StokSayimi.json(j['stokSayimi']),
      stokSayimlari: [for (final x in _liste(j['stokSayimlari'])) StokSayimi.json(x)]..removeWhere((x) => x.bos),
      takipGirisi: oku('takipGirisi', TakipGirisi.oku),
      eskKaynak: EskKaynak.json(j['eskKaynak']),
      eskEk: EskEk.json(j['eskEk']),
      gecmisOzet: GecmisOzet.json(j['gecmisOzet']),
      hasatDurumu: HasatKaydi.liste(j['hasatDurumu']),
      ciftlikRaporTam: CiftlikRaporTam.json(j['ciftlikRaporTam']),
      maliyetTakipDetay: MaliyetTakipDetay.json(j['maliyetTakipDetay']),
      kaynakEnvanteri: KaynakEnvanterOzet.json(j['kaynakEnvanteri']),
      kaynakTablolari: KaynakTablolari.json(j['kaynakTablolari']),
      aracMasraf: AracMasraflari.json(j['aracMasraf']),
      gelenDosyalar: (j['gelenDosyalar'] is List ? j['gelenDosyalar'] as List : const [])
          .map(GelenDosya.oku)
          .whereType<GelenDosya>()
          .toList(),
      kaynakTarihleri: (j['veriKalitesi'] is List ? j['veriKalitesi'] as List : const [])
          .map(KaynakTarihi.oku)
          .whereType<KaynakTarihi>()
          .toList(),
      vetPanelAcik: j['veteriner'] is Map && (j['veteriner'] as Map)['acik'] == true,
      vetKodlari: _liste(j['veteriner'] is Map ? (j['veteriner'] as Map)['kodlar'] : null)
          .map(VetKod.oku)
          .whereType<VetKod>()
          .toList(),
      vetBildirimleri: _liste(j['veteriner'] is Map ? (j['veteriner'] as Map)['bildirimler'] : null)
          .map(VetBildirim.oku)
          .whereType<VetBildirim>()
          .toList(),
      tarim: oku('tarim', TarimKaydi.oku),
      ekim: oku('ekim', EkimSatir.oku),
      hasat: oku('hasat', HasatSatir.oku),
      cks: _cksAdlari(oku('cks', CksParsel.oku), oku('parselAdi', ParselAdi.oku)),
      ekimPlani: oku('ekimPlani', EkimPlanSatir.oku),
      tarimIslem: oku('tarimIslem', TarimIslemAy.oku),
      acilisDevri: [for (final r in _liste(j['acilisDevri'])) if (r is List) [...r]],
      saglikKayit: [for (final r in _liste(j['saglikKayit'])) if (r is List) [...r]],
      ayKapanis: [for (final r in _liste(j['ayKapanis'])) if (r is List) [...r]],
      yilDosyalari: j['yilDosyalari'] is Map<String, dynamic> ? j['yilDosyalari'] as Map<String, dynamic> : const {},
      ekimDuzeltme: oku('ekimDuzeltme', EkimDuzeltme.oku),
      resmiParsel: parselYil is List
          ? parselYil.map(ResmiParsel.oku).whereType<ResmiParsel>().toList()
          : oku('resmiParsel', ResmiParsel.oku),
      sezonParsel: oku('sezonParsel', SezonParsel.oku),
      sezonParselSiniri: sayiOku(j['sezonParselSiniri'])?.round() ?? 60,
      tarlaSezonlari: [for (final x in _liste(j['tarlaSezonlari'])) if (x is String) x],
      parselSinir: oku('parselSinir', ParselSinir.oku),
      parselAdi: oku('parselAdi', ParselAdi.oku),
      paylasim: Paylasim.oku(j['paylasim']),
      paylasimlar: oku('paylasimlar', PaylasimKaydi.oku),
      besi: oku('besi', BesiSatir.oku),
      isler: oku('isler', Is.oku),
      akis: oku('isakisi', AkisKaydi.oku),
      arsiv: oku('arsiv', ArsivKaydi.oku),
      personel: oku('personel', PersonelKaydi.oku),
      kisiler: oku('kisiler', Kisi.oku),
      personelListesi: oku('personelListesi', PersonelKisi.oku),
      eskAylik: oku('eskAylik', EskAy.oku),
      eskBilgi: oku('eskBilgi', EskBilgi.oku),
      gecmis: oku('gecmis', GecmisVeri.oku),
      dersler: oku('dersler', Ders.oku),
      bakimOnarim: oku('bakimOnarim', BakimOnarimKaydi.oku),
      olusturma: DateTime.tryParse(_metin(j['olusturma'])),
    );
  }

  bool get bos => ozet.isEmpty && gunluk.isEmpty && tarim.isEmpty;

  /// Canlı hayvan verisi olan günler (özet veya günlük), yeniden eskiye.
  List<DateTime> get gunler {
    final s = <DateTime>{
      for (final o in ozet) o.tarih,
      for (final g in gunluk) g.tarih,
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    return s;
  }

  /// Varsayılan gün: son özet günü (yoksa son günlük kayıt).
  DateTime? get sonGun {
    if (ozet.isNotEmpty) return ozet.last.tarih;
    if (gunluk.isNotEmpty) return gunluk.last.tarih;
    if (tarim.isNotEmpty) return tarim.last.tarih;
    return null;
  }

  /// Verisi olan haftaların Pazartesi'leri, yeniden eskiye.
  List<DateTime> get haftalar {
    final s = <DateTime>{
      for (final o in ozet) haftaBasi(o.tarih),
      for (final g in gunluk) haftaBasi(g.tarih),
      for (final t in tarim) haftaBasi(t.tarih),
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    return s;
  }

  GunlukSatir? gunlukBul(DateTime d) {
    for (final g in gunluk) {
      if (ayniGun(g.tarih, d)) return g;
    }
    return null;
  }

  /// d gününden önceki son günlük kayıt.
  GunlukSatir? oncekiGunluk(DateTime d) {
    GunlukSatir? s;
    for (final g in gunluk) {
      if (g.tarih.isBefore(gunu(d))) s = g;
    }
    return s;
  }

  List<GunlukSatir> gunlukDonem(DateTime bas, DateTime son) =>
      [for (final g in gunluk) if (_arada(g.tarih, bas, son)) g];

  List<TarimKaydi> tarimDonem(DateTime bas, DateTime son) =>
      [for (final t in tarim) if (_arada(t.tarih, bas, son)) t];

  /// Her çiftliğin [son] gününe kadarki (isteğe bağlı [bas]'tan sonraki)
  /// son kaydı. Sıra: bilinen çiftlikler, sonra diğerleri.
  List<TarimKaydi> sonFaaliyetler(DateTime son, {DateTime? bas}) {
    final m = <String, TarimKaydi>{};
    for (final t in tarim) {
      if (t.tarih.isAfter(gunu(son))) continue;
      if (bas != null && t.tarih.isBefore(gunu(bas))) continue;
      m[t.ciftlik] = t; // tarih sıralı; son yazılan en yenisi
    }
    final sira = [
      for (final c in ciftlikSirasi)
        if (m.containsKey(c)) m[c]!,
      for (final e in m.entries)
        if (!ciftlikSirasi.contains(e.key)) e.value,
    ];
    return sira;
  }
}

const ciftlikSirasi = ['Şekersüt', 'Aslım', 'Taşağıl', 'Fidanlık'];

// ---------------------------------------------------------------------------
// İşletme bazlı canlı hayvan özeti (E-Tablodaki "HAFTALIK CANLI HAYVAN ÖZETİ")
// ---------------------------------------------------------------------------

const eskBesi = 'ESK-Taşağıl Çiftliği Besi Danası';
const digerAdi = 'Diğer (Güvenlik, Çumpaş, Konya Merkez, Yönetici)';
const anaIsletmeler = [
  'Fethiye Şube',
  'Fethiye Şube Holstein Besi',
  'Pankent Çiftliği',
  'Erentepe Şube',
  'Aslım Çiftliği Besi Danası',
  eskBesi,
];

class IsletmeSatiri {
  const IsletmeSatiri({
    required this.ad,
    this.personel = 0,
    this.taseron = 0,
    this.hayvan = 0,
    this.sagilan = 0,
    this.sut = 0,
    this.sagilanGun = 0,
    this.dogan = 0,
    this.kesimSatis = 0,
    this.buzagiOlum = 0,
    this.kesilenDana = 0,
    this.inekOlum = 0,
    this.gencOlum = 0,
    this.yavruAtma = 0,
    this.olenDana = 0,
  });

  final String ad;

  /// Dönemin son özet gününden.
  final double personel, taseron, hayvan, sagilan;

  /// Dönem toplamları.
  final double sut, sagilanGun, dogan, kesimSatis, buzagiOlum, kesilenDana;
  final double inekOlum, gencOlum, yavruAtma, olenDana;

  /// Buzağı ölümü + yavru atma/ölü doğum + inek ölüm + genç ölüm + ölen dana.
  double get kayip => buzagiOlum + yavruAtma + inekOlum + gencOlum + olenDana;

  /// Süt / (dönemdeki günlerin sağılan hayvan toplamı).
  double get ortVerim => sagilanGun > 0 ? sut / sagilanGun : 0;
}

class CanliHayvanOzeti {
  const CanliHayvanOzeti({
    required this.ozetGunu,
    required this.satirlar,
    required this.toplam,
  });

  /// Dönemdeki son özet günü; dönemde özet yoksa null.
  final DateTime? ozetGunu;

  /// Ana işletmeler + "Diğer".
  final List<IsletmeSatiri> satirlar;

  /// Çiftlikler toplamı (ESK-Taşağıl hayvan ve kesilen dana hariç).
  final IsletmeSatiri toplam;

  IsletmeSatiri? bul(String ad) {
    for (final s in satirlar) {
      if (s.ad == ad) return s;
    }
    return null;
  }
}

CanliHayvanOzeti canliHayvanOzeti(RaporVerisi v, DateTime bas, DateTime son) {
  final donem = [for (final o in v.ozet) if (_arada(o.tarih, bas, son)) o];
  DateTime? gun;
  for (final o in donem) {
    if (gun == null || o.tarih.isAfter(gun)) gun = o.tarih;
  }

  IsletmeSatiri hesapla(String ad, bool Function(String) uyar) {
    double p = 0, t = 0, h = 0, s = 0;
    double sut = 0, sg = 0, d = 0, ks = 0, bo = 0, kd = 0;
    double io = 0, go = 0, ya = 0, od = 0;
    for (final o in donem) {
      if (!uyar(o.isletme)) continue;
      if (gun != null && ayniGun(o.tarih, gun)) {
        p += o.personel;
        t += o.taseron;
        h += o.hayvan;
        s += o.sagilan;
      }
      sut += o.sut;
      sg += o.sagilan;
      d += o.dogan;
      ks += o.kesimSatis;
      bo += o.buzagiOlum;
      kd += o.kesilenDana;
      io += o.inekOlum;
      go += o.gencOlum;
      ya += o.yavruAtma;
      od += o.olenDana;
    }
    return IsletmeSatiri(
      ad: ad,
      personel: p,
      taseron: t,
      hayvan: h,
      sagilan: s,
      sut: sut,
      sagilanGun: sg,
      dogan: d,
      kesimSatis: ks,
      buzagiOlum: bo,
      kesilenDana: kd,
      inekOlum: io,
      gencOlum: go,
      yavruAtma: ya,
      olenDana: od,
    );
  }

  final satirlar = [
    for (final a in anaIsletmeler) hesapla(a, (x) => x == a),
    hesapla(digerAdi, (x) => !anaIsletmeler.contains(x)),
  ];

  double top(double Function(IsletmeSatiri) f, {bool eskHaric = false}) =>
      satirlar
          .where((s) => !(eskHaric && s.ad == eskBesi))
          .fold(0.0, (a, s) => a + f(s));

  final toplam = IsletmeSatiri(
    ad: 'ÇİFTLİKLER TOPLAM',
    personel: top((s) => s.personel),
    taseron: top((s) => s.taseron),
    // E-Tabloda: ana işletmelerden ESK hariç (Diğer'in hayvanı yok).
    hayvan: satirlar
        .where((s) => s.ad != eskBesi && s.ad != digerAdi)
        .fold(0.0, (a, s) => a + s.hayvan),
    sagilan: top((s) => s.sagilan),
    sut: top((s) => s.sut),
    sagilanGun: top((s) => s.sagilanGun),
    dogan: top((s) => s.dogan),
    kesimSatis: top((s) => s.kesimSatis),
    buzagiOlum: top((s) => s.buzagiOlum),
    kesilenDana: top((s) => s.kesilenDana, eskHaric: true),
    inekOlum: top((s) => s.inekOlum),
    gencOlum: top((s) => s.gencOlum),
    yavruAtma: top((s) => s.yavruAtma),
    olenDana: top((s) => s.olenDana, eskHaric: true),
  );

  return CanliHayvanOzeti(ozetGunu: gun, satirlar: satirlar, toplam: toplam);
}

// ---------------------------------------------------------------------------
// Gösterge kartları
// ---------------------------------------------------------------------------

class Gostergeler {
  const Gostergeler({
    this.toplamHayvan,
    this.sagilan,
    this.sut,
    this.ortVerim,
    this.satilan,
    this.personel,
    this.taseron,
    this.dogan,
    this.kesilenDana,
    this.olenBuzagi,
    this.kesimSatis,
    this.eskBesiHayvan,
    this.eskKesilen,
    this.eskPersonel,
    this.eskTaseron,
    this.yavruAtma,
    this.inekOlum,
    this.gencOlum,
    this.olenDana,
    this.eskOlenDana,
    this.eskGelen,
    this.eskSonKesim,
    this.eskSonGelen,
  });

  final double? toplamHayvan, sagilan, sut, ortVerim, satilan;
  final double? personel, taseron, dogan, kesilenDana, olenBuzagi, kesimSatis;
  final double? eskBesiHayvan, eskKesilen, eskPersonel, eskTaseron;
  final double? yavruAtma, inekOlum, gencOlum, olenDana, eskOlenDana;

  /// ESK-Taşağıl'a dışarıdan gelen hayvan (gün / hafta toplamı).
  final double? eskGelen;

  /// Seçilen güne (haftada son güne) kadarki son kesim ve son gelen hayvan.
  final EskHareket? eskSonKesim, eskSonGelen;

  /// Çiftliklerimizdeki toplam hayvan kaybı (ESK-Taşağıl hariç).
  double? get kayip => olenBuzagi == null
      ? null
      : olenBuzagi! +
          (yavruAtma ?? 0) +
          (inekOlum ?? 0) +
          (gencOlum ?? 0) +
          (olenDana ?? 0);

  /// Kayıp kartının alt yazısı: sıfır olmayan kalemler.
  String? get kayipAyrinti {
    if (olenBuzagi == null) return null;
    final p = <String>[
      if ((yavruAtma ?? 0) > 0) 'Yavru atma/ölü doğum ${yavruAtma!.round()}',
      if (olenBuzagi! > 0) 'Buzağı ${olenBuzagi!.round()}',
      if ((inekOlum ?? 0) > 0) 'İnek ${inekOlum!.round()}',
      if ((gencOlum ?? 0) > 0) 'Genç ${gencOlum!.round()}',
      if ((olenDana ?? 0) > 0) 'Dana ${olenDana!.round()}',
    ];
    return p.isEmpty ? 'Kayıp yok' : p.join(' · ');
  }

  /// Personel ve taşeron: ESK-Taşağıl hariç, yalnızca çiftliklerimiz.
  double? get ciftlikPersonel =>
      personel == null ? null : personel! - (eskPersonel ?? 0);
  double? get ciftlikTaseron =>
      taseron == null ? null : taseron! - (eskTaseron ?? 0);

  /// ESK-Taşağıl için gösterilecek veri var mı.
  bool get eskVar =>
      eskBesiHayvan != null || eskKesilen != null || eskGelen != null;
}

/// Tek bir günün göstergeleri.
Gostergeler gunlukGostergeler(RaporVerisi v, DateTime d) {
  final oz = canliHayvanOzeti(v, d, d);
  final g = v.gunlukBul(d);
  final esk = oz.bul(eskBesi);
  final ozVar = oz.ozetGunu != null;
  final sut = ozVar ? oz.toplam.sut : g?.sut;
  final sag = ozVar ? oz.toplam.sagilan : g?.sagmal;
  final eskSon = eskSonHareketler(v, d);
  // Gün sonu sayısı (gelen hayvanlar dahil) günlük rapordan; yoksa özetten.
  final eskHayvan = eskGunSonuHayvan(v, d) ?? (ozVar ? esk?.hayvan : null);
  return Gostergeler(
    toplamHayvan: ozVar ? oz.toplam.hayvan : g?.toplamHayvan,
    sagilan: sag,
    sut: sut,
    ortVerim: (sag ?? 0) > 0 && sut != null ? sut / sag! : null,
    satilan: g?.satilan,
    personel: ozVar ? oz.toplam.personel : null,
    taseron: ozVar ? oz.toplam.taseron : null,
    dogan: ozVar ? oz.toplam.dogan : null,
    kesilenDana: ozVar ? oz.toplam.kesilenDana : null,
    olenBuzagi: ozVar ? oz.toplam.buzagiOlum : null,
    kesimSatis: ozVar ? oz.toplam.kesimSatis : null,
    eskBesiHayvan: eskHayvan,
    eskKesilen: ozVar ? esk?.kesilenDana : null,
    eskPersonel: ozVar ? esk?.personel : null,
    eskTaseron: ozVar ? esk?.taseron : null,
    yavruAtma: ozVar ? oz.toplam.yavruAtma : null,
    inekOlum: ozVar ? oz.toplam.inekOlum : null,
    gencOlum: ozVar ? oz.toplam.gencOlum : null,
    olenDana: ozVar ? oz.toplam.olenDana : null,
    eskOlenDana: ozVar ? esk?.olenDana : null,
    eskGelen: ozVar || eskGunSonuHayvan(v, d) != null
        ? eskGelenToplam(v, d, d)
        : null,
    eskSonKesim: eskSon.kesim,
    eskSonGelen: eskSon.gelen,
  );
}

/// Pazartesi [bas] ile başlayan haftanın göstergeleri (E-Tablodaki üst kartlar).
Gostergeler haftalikGostergeler(RaporVerisi v, DateTime bas) =>
    donemGostergeler(v, bas, gunu(bas).add(const Duration(days: 6)));

/// [bas]–[son] dönemi (hafta, ay) göstergeleri: süt ve olaylar dönem toplamı,
/// hayvan ve sağılan dönemin son veri günü.
Gostergeler donemGostergeler(RaporVerisi v, DateTime bas, DateTime son) {
  final oz = canliHayvanOzeti(v, bas, son);
  final gunler = v.gunlukDonem(bas, son);
  final esk = oz.bul(eskBesi);
  final ozVar = oz.ozetGunu != null;
  final sonG = gunler.isEmpty ? null : gunler.last;
  final sut =
      gunler.isEmpty ? null : gunler.fold<double>(0, (a, g) => a + g.sut);
  final sagGun = gunler.fold(0.0, (a, g) => a + g.sagmal);
  final eskSon = eskSonHareketler(v, son);
  return Gostergeler(
    toplamHayvan: sonG?.toplamHayvan ?? (ozVar ? oz.toplam.hayvan : null),
    sagilan: sonG?.sagmal ?? (ozVar ? oz.toplam.sagilan : null),
    sut: sut,
    ortVerim: sagGun > 0 && sut != null ? sut / sagGun : null,
    satilan:
        gunler.isEmpty ? null : gunler.fold<double>(0, (a, g) => a + g.satilan),
    personel: ozVar ? oz.toplam.personel : null,
    taseron: ozVar ? oz.toplam.taseron : null,
    dogan: ozVar ? oz.toplam.dogan : null,
    kesilenDana: ozVar ? oz.toplam.kesilenDana : null,
    olenBuzagi: ozVar ? oz.toplam.buzagiOlum : null,
    kesimSatis: ozVar ? oz.toplam.kesimSatis : null,
    eskBesiHayvan: ozVar ? esk?.hayvan : null,
    eskKesilen: ozVar ? esk?.kesilenDana : null,
    eskPersonel: ozVar ? esk?.personel : null,
    eskTaseron: ozVar ? esk?.taseron : null,
    yavruAtma: ozVar ? oz.toplam.yavruAtma : null,
    inekOlum: ozVar ? oz.toplam.inekOlum : null,
    gencOlum: ozVar ? oz.toplam.gencOlum : null,
    olenDana: ozVar ? oz.toplam.olenDana : null,
    eskOlenDana: ozVar ? esk?.olenDana : null,
    eskGelen: ozVar ? eskGelenToplam(v, bas, son) : null,
    eskSonKesim: eskSon.kesim,
    eskSonGelen: eskSon.gelen,
  );
}

/// Ekim alanları toplamı: (plan, ekilen).
(double, double) ekimToplami(List<EkimSatir> ekim) => (
      ekim.fold(0.0, (a, e) => a + (e.plan ?? 0)),
      ekim.fold(0.0, (a, e) => a + (e.ekilen ?? 0)),
    );


/// Bir kaynak dosyanın (ve varsa uygulamadaki kopyasının) son değişiklik zamanı. Yalnızca tarih; içerik yok.
class KaynakTarihi {
  const KaynakTarihi(this.ad, this.kaynak, this.kopya, {this.canli = false});
  final String ad;
  final DateTime? kaynak, kopya;

  /// Uygulama kaynağı doğrudan okuyor (kopya yok).
  final bool canli;

  /// Kaynak, uygulamadaki kopyadan sonra değişmiş.
  bool get eski => !canli && kaynak != null && kopya != null && kaynak!.isAfter(kopya!.add(const Duration(minutes: 5)));

  static KaynakTarihi? oku(Object? x) {
    if (x is! Map) return null;
    DateTime? t(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
    return KaynakTarihi('${x['ad'] ?? ''}', t(x['kaynak']), t(x['kopya']), canli: x['canli'] == true);
  }
}


/// Gelen Dosyalar klasöründeki bir dosya (yalnızca ad, tür ve tarih).
class GelenDosya {
  const GelenDosya(this.ad, this.tur, this.eklenme, this.guncelleme);
  final String ad, tur;
  final DateTime? eklenme, guncelleme;

  static GelenDosya? oku(Object? x) {
    if (x is! Map) return null;
    DateTime? t(Object? v) => v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
    return GelenDosya('${x['ad'] ?? ''}', '${x['tur'] ?? ''}', t(x['eklenme']), t(x['guncelleme']));
  }
}

/// ÇKS'deki eşleşen parsel adları, Parsel_Adları'ndaki yeni adlara çevrilir.
List<CksParsel> _cksAdlari(List<CksParsel> l, List<ParselAdi> adlar) {
  if (adlar.isEmpty) return l;
  String cevir(String cf, String e) {
    for (final a in adlar) {
      if (a.ciftlik.toLowerCase() == cf.toLowerCase() && a.eski.toLowerCase() == e.trim().toLowerCase()) return a.yeni;
    }
    return e.trim();
  }
  return [
    for (final x in l)
      x.eslesen.isEmpty
          ? x
          : CksParsel(
              sezon: x.sezon, ciftlik: x.ciftlik, mevki: x.mevki, ada: x.ada, parsel: x.parsel, urun: x.urun, alan: x.alan,
              eslesen: x.eslesen.split(',').map((e) => cevir(x.ciftlik, e)).join(','), belge: x.belge, tarih: x.tarih)
  ];
}
