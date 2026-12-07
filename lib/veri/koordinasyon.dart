/// Ortak Veri Merkezi: bölümler arası koordinasyon katmanı (06.12.2026).
///
/// Her bölüm kendi kaynak dosyasından okuduğu temel göstergeleri standart bir "olgu" (gösterge · çiftlik · yıl · ay ·
/// değer · kaynak bölüm) olarak merkeze bildirir. Diğer bölümler bu olguları okuyarak kendi analizlerinde kullanır.
///
/// Kurallar:
/// * Her göstergenin tek bir resmi kaynağı vardır (ör. hayvan varlığı = SAP / Sürü Envanteri). Diğer bölümlerin aynı
///   gösterge için verdiği değerler kontrol değeridir; resmi değerden toleranstan fazla saparsa çelişki olarak
///   Veri Kalitesi'ne bildirilir. Hiçbir bölüm çelişkiyi kendi başına "düzeltmez".
/// * Bölümler birbirinin verisini yalnızca okur; değiştiremez.
/// * Ortak anahtarlar: çiftlik (Şekersüt, Pan-Gev, Aslım, Taşağıl), yıl ve ay.
/// * Hesaplar cihazda yapılır, veri dışarıya gönderilmez.
///
/// KVKK: merkeze yalnızca çiftlik ve ay bazında toplam sayı ve tutarlar girer. Kişi adı, küpe numarası, personel,
/// ücret ayrıntısı, tedarikçi ve fatura numarası merkeze alınmaz.
library;

import '../bicim.dart';
import 'bakim_onarim.dart';
import 'ciftlik_rapor.dart';
import 'ciftlik_rapor_tam.dart';
import 'hastalik.dart';
import 'maliyet_takip.dart';
import 'model.dart' show GunlukSatir, Suru;
import 'rasyon.dart';
import 'stok_suru.dart' show SuruHareketleri;
import 'suru_envanteri.dart';

/// Merkeze veri bildiren bölümler (kaynak dosyalarıyla).
enum Bolum {
  suruEnvanteri('Sürü Envanteri', 'SAP envanter dökümleri ve ölüm raporları'),
  rasyonYem('Rasyon ve Yem', 'Aylık rasyon ve YEM TÜKETİMİ dosyaları'),
  ciftlikSonuclari('Çiftlik Sonuçları', '2026 Yılı Çiftlik Raporları – gelir tabloları ve satılan mamul maliyeti'),
  maliyetTakip('Maliyet Takip', 'ÇİFTLİKLER : MALİYET TAKİP 2026'),
  muhasebe('Muhasebe gider ve yem kayıtları', '2026 Yılı Çiftlik Raporları – gider raporu ve yem tüketim detayı'),
  gunlukRapor('Günlük raporlar', 'Canlı Hayvan Güncel Özet ve şube günlük raporları'),
  saglikVeteriner('Sağlık ve Veteriner', 'SAĞLIK RAPORLARI hastalık arşivi'),
  makineBakim('Makine ve Bakım', 'Bakım Onarım Kayıtları (onaylı)'),
  suruHareketleri('Sürü Hareketleri', 'SÜRÜ HAREKETLERİ tablosu (aylık doğum, kesim, ölüm)');

  const Bolum(this.ad, this.kaynak);
  final String ad, kaynak;
}

/// Ortak gösterge tanımı: adı, birimi, resmi kaynağı ve çelişki toleransı (oran).
class Gosterge {
  const Gosterge(this.anahtar, this.ad, this.birim, this.resmi, {this.tolerans = 0.05, this.ondalik = 0, this.esas = ''});
  final String anahtar, ad, birim;
  final Bolum resmi;
  final double tolerans;
  final int ondalik;

  /// Resmi kaynağın dayanağı (karar ya da kural).
  final String esas;
}

/// Gösterge anahtarları.
abstract final class G {
  static const hayvan = 'hayvan';
  static const sutLitre = 'sut_litre';
  static const sutMaliyet = 'sut_maliyet';
  static const sutFiyat = 'sut_fiyat';
  static const yemTl = 'yem_tl';
  static const yemKg = 'yem_kg';
  static const vaka = 'saglik_vaka';
  static const olum = 'olum';
  static const sagmal = 'sagmal';
  static const bakimTl = 'bakim_tl';
  static const bakimKayit = 'bakim_kayit';
  static const enerjiTl = 'enerji_tl';
  static const ilacTl = 'ilac_tl';
  static const dogum = 'dogum';
  static const kesim = 'kesim';
}

/// Merkezdeki göstergeler ve resmi kaynakları.
const ortakGostergeler = <Gosterge>[
  Gosterge(G.hayvan, 'Hayvan varlığı (ay sonu)', 'baş', Bolum.suruEnvanteri,
      tolerans: 0.03, esas: 'SAP hayvan varlığının tek resmi kaynağıdır (04.12.2026 kararı); diğerleri kontrol kaynağıdır.'),
  Gosterge(G.sutLitre, 'Üretilen süt (aylık)', 'L', Bolum.ciftlikSonuclari,
      tolerans: 0.05, esas: 'Muhasebenin satılan mamul maliyetindeki üretim miktarı; günlük raporların ay toplamı kontrol.'),
  Gosterge(G.sutMaliyet, 'Süt litre maliyeti', '₺/L', Bolum.ciftlikSonuclari,
      tolerans: 0.03, ondalik: 2, esas: 'Muhasebe birim maliyeti; Maliyet Takip tablosu kontrol.'),
  Gosterge(G.sutFiyat, 'Süt satış fiyatı', '₺/L', Bolum.ciftlikSonuclari,
      tolerans: 0.03, ondalik: 2, esas: 'Muhasebe satış tutarı ÷ satış miktarı; Maliyet Takip tablosu kontrol.'),
  Gosterge(G.yemTl, 'Aylık yem gideri', '₺', Bolum.muhasebe,
      tolerans: 0.10, esas: 'Muhasebe yem tüketim kaydı (03.12.2026 kararı: fiyat muhasebeden); Maliyet Takip kontrol.'),
  Gosterge(G.yemKg, 'Aylık yem tüketimi', 'kg', Bolum.rasyonYem,
      tolerans: 0.10, esas: 'YEM TÜKETİMİ dosyalarının miktarı (03.12.2026 kararı); muhasebe miktarı kontrol.'),
  Gosterge(G.vaka, 'Hastalık vakası', 'vaka', Bolum.saglikVeteriner, esas: 'SAĞLIK RAPORLARI hastalık arşivi.'),
  Gosterge(G.olum, 'Ölüm', 'baş', Bolum.suruEnvanteri,
      tolerans: 0.15, esas: 'SAP ölüm raporu; şube günlük raporları kontrol.'),
  Gosterge(G.sagmal, 'Sağmal hayvan (ay ortalaması)', 'baş', Bolum.gunlukRapor, esas: 'Şube günlük raporları.'),
  Gosterge(G.bakimTl, 'Makine ve araç bakım onarım gideri', '₺', Bolum.muhasebe, esas: 'Muhasebe gider raporu.'),
  Gosterge(G.bakimKayit, 'Bakım onarım kaydı', 'kayıt', Bolum.makineBakim, esas: 'Bakım onarım formeninin onayladığı kayıtlar.'),
  Gosterge(G.enerjiTl, 'Enerji, su ve işletme yakıtı gideri', '₺', Bolum.muhasebe, esas: 'Muhasebe gider raporu.'),
  Gosterge(G.ilacTl, 'Hayvan sağlığı (veteriner ilacı) gideri', '₺', Bolum.muhasebe, esas: 'Muhasebe gider raporu.'),
  Gosterge(G.dogum, 'Doğum (aylık)', 'baş', Bolum.suruEnvanteri,
      tolerans: 0, esas: 'SAP geçmiş envanter raporundaki doğum tarihleri; şube günlük raporları, Sürü Hareketleri ve veteriner doğum kayıtları kontrol.'),
  Gosterge(G.kesim, 'Kesim (aylık)', 'baş', Bolum.suruEnvanteri,
      tolerans: 0, esas: 'SAP geçmiş envanter raporundaki çıkış tarihleri; şube günlük raporları ve Sürü Hareketleri kontrol.'),
];

Gosterge gostergeTanimi(String anahtar) => ortakGostergeler.firstWhere((g) => g.anahtar == anahtar);

/// Merkezde kullanılan çiftlik adları (sabit sıra).
const ortakCiftlikler = ['Şekersüt', 'Pan-Gev', 'Aslım', 'Taşağıl'];

String _katla(String t) => t
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c')
    .replaceAll('i̇', 'i');

/// Bölümlerin farklı yazdığı çiftlik adlarını ortak ada çevirir (Fethiye şubesi = Şekersüt, Erentepe = Pan-Gev).
/// Tanınmayan ad için null.
String? koordinasyonCiftligi(String ad) {
  final s = _katla(ad);
  if (s.contains('seker') || s.contains('fethiye') || s.contains('1613')) return 'Şekersüt';
  if (s.contains('pangev') || s.contains('pan-gev') || s.contains('pan gev') || s.contains('erentepe') || s.contains('1614')) {
    return 'Pan-Gev';
  }
  if (s.contains('aslim') || s.contains('1605')) return 'Aslım';
  if (s.contains('tasagil') || s.contains('esk') || s.contains('1604')) return 'Taşağıl';
  return null;
}

/// Bir bölümün merkeze bildirdiği tek değer.
class Olgu {
  const Olgu(this.gosterge, this.ciftlik, this.yil, this.ay, this.deger, this.bolum, {this.not = ''});
  final String gosterge, ciftlik;
  final int yil, ay;
  final double deger;
  final Bolum bolum;

  /// Değerin dayanağı (ör. "SAP dökümü 31.10.2026", "28 günlük rapor").
  final String not;

  int get ayNo => yil * 12 + ay;
}

/// Ay anahtarı.
typedef OrtakAy = ({int yil, int ay});

String ayAdi(OrtakAy a) => '${raporAylari[(a.ay - 1).clamp(0, 11)]} ${a.yil}';

/// Resmi kaynakla kontrol kaynağı arasındaki fark.
class Celiski {
  const Celiski(this.gosterge, this.resmi, this.diger);
  final Gosterge gosterge;
  final Olgu resmi, diger;
  String get ciftlik => resmi.ciftlik;
  OrtakAy get donem => (yil: resmi.yil, ay: resmi.ay);
  double get fark => diger.deger - resmi.deger;
  double get oran => resmi.deger == 0 ? 0 : fark / resmi.deger;

  String get aciklama =>
      '${gosterge.ad}: ${diger.bolum.ad} ${sayi(diger.deger, ondalik: gosterge.ondalik)} ${gosterge.birim}, '
      'resmi kaynak (${resmi.bolum.ad}) ${sayi(resmi.deger, ondalik: gosterge.ondalik)} ${gosterge.birim} '
      '(fark ${oran >= 0 ? '+' : '−'}%${sayi(oran.abs() * 100, ondalik: 1)}).';
}

/// Bir bölümün merkeze bağlanma durumu.
class BolumDurumu {
  const BolumDurumu(this.bolum, {this.olguSayisi = 0, this.hata, this.gostergeler = const {}});
  final Bolum bolum;
  final int olguSayisi;
  final String? hata;
  final Set<String> gostergeler;
  bool get bagli => hata == null && olguSayisi > 0;
}

/// Bölümlerin ortak veri merkezi.
class OrtakVeriMerkezi {
  OrtakVeriMerkezi(Iterable<Olgu> olgular,
      {Map<Bolum, String> hatalar = const {}, Map<String, BirimAy> sutAylari = const {}, DateTime? bugun})
      : olgular = List.unmodifiable(olgular),
        _sut = sutAylari,
        acikAyNo = _ayNo(bugun ?? DateTime.now()) {
    for (final o in this.olgular) {
      (_dizin['${o.gosterge}|${o.ciftlik}|${o.yil}|${o.ay}'] ??= []).add(o);
    }
    for (final b in Bolum.values) {
      final l = [for (final o in this.olgular) if (o.bolum == b) o];
      durum[b] = BolumDurumu(b,
          olguSayisi: l.length,
          hata: hatalar[b] ?? (l.isEmpty ? 'Bu bölümden veri alınamadı.' : null),
          gostergeler: {for (final o in l) o.gosterge});
    }
  }

  final List<Olgu> olgular;

  /// İçinde bulunulan (henüz kapanmamış) ay. Açık ayın verisi eksik olduğundan çelişki aranmaz ve varsayılan
  /// analiz ayı olarak seçilmez.
  final int acikAyNo;
  static int _ayNo(DateTime t) => t.year * 12 + t.month;
  bool kapali(OrtakAy a) => a.yil * 12 + a.ay < acikAyNo;

  final _dizin = <String, List<Olgu>>{};
  final durum = <Bolum, BolumDurumu>{};

  /// "Çiftlik|yıl|ay" → muhasebenin aylık süt maliyeti (bileşen ayrıntısıyla).
  final Map<String, BirimAy> _sut;

  bool get bos => olgular.isEmpty;

  /// Bir gösterge için bütün bölümlerin değerleri (resmi kaynak önce).
  List<Olgu> hepsi(String g, String ciftlik, int yil, int ay) {
    final l = [...?_dizin['$g|$ciftlik|$yil|$ay']];
    final r = gostergeTanimi(g).resmi;
    l.sort((a, b) => (a.bolum == r ? 0 : 1).compareTo(b.bolum == r ? 0 : 1));
    return l;
  }

  /// Resmi kaynağın değeri (yoksa null).
  Olgu? resmi(String g, String ciftlik, int yil, int ay) {
    final r = gostergeTanimi(g).resmi;
    return _dizin['$g|$ciftlik|$yil|$ay']?.where((o) => o.bolum == r).firstOrNull;
  }

  /// Kullanılacak değer: resmi kaynak; yoksa kontrol kaynaklarından ilki (kaynağı olguda yazılıdır).
  Olgu? deger(String g, String ciftlik, int yil, int ay) => hepsi(g, ciftlik, yil, ay).firstOrNull;

  /// Belirli bir bölümün değeri.
  Olgu? bolumDegeri(String g, Bolum b, String ciftlik, int yil, int ay) =>
      _dizin['$g|$ciftlik|$yil|$ay']?.where((o) => o.bolum == b).firstOrNull;

  BirimAy? sutAyi(String ciftlik, int yil, int ay) => _sut['$ciftlik|$yil|$ay'];

  /// Verisi olan çiftlikler (sabit sıra).
  List<String> get ciftlikler => [for (final c in ortakCiftlikler) if (olgular.any((o) => o.ciftlik == c)) c];

  /// Çiftliğin verisi olan ayları, en yeni önce. [gostergeler] verilirse yalnızca bunlardan biri olan aylar.
  List<OrtakAy> aylar(String ciftlik, {Set<String>? gostergeler}) {
    final s = <int>{
      for (final o in olgular)
        if (o.ciftlik == ciftlik && (gostergeler == null || gostergeler.contains(o.gosterge))) o.ayNo,
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    return [for (final n in s) (yil: (n - 1) ~/ 12, ay: (n - 1) % 12 + 1)];
  }

  /// Önceki ay.
  static OrtakAy onceki(OrtakAy a) => a.ay == 1 ? (yil: a.yil - 1, ay: 12) : (yil: a.yil, ay: a.ay - 1);

  /// Resmi kaynak ile kontrol kaynakları arasındaki toleransı aşan farklar (en yeni ve en büyük önce).
  List<Celiski> celiskiler({String? ciftlik}) {
    final l = <Celiski>[];
    for (final e in _dizin.values) {
      final ilk = e.first;
      if (ciftlik != null && ilk.ciftlik != ciftlik) continue;
      if (ilk.ayNo >= acikAyNo) continue; // açık ay: veri eksik
      final g = gostergeTanimi(ilk.gosterge);
      final r = e.where((o) => o.bolum == g.resmi).firstOrNull;
      if (r == null || r.deger == 0) continue;
      for (final o in e) {
        if (o.bolum == g.resmi) continue;
        final c = Celiski(g, r, o);
        if (c.oran.abs() > g.tolerans) l.add(c);
      }
    }
    l.sort((a, b) {
      final t = b.resmi.ayNo.compareTo(a.resmi.ayNo);
      return t != 0 ? t : b.oran.abs().compareTo(a.oran.abs());
    });
    return l;
  }

  // -------------------------------------------------------------------------------------------------------------------
  // Kurulum: bölüm verilerinden olgular.

  /// Bölümlerin verilerinden merkezi kurar. Yüklenemeyen bölüm null verilir, hatası [hatalar]'a yazılır.
  static OrtakVeriMerkezi kur({
    SuruEnvanteri? suru,
    Rasyonlar? rasyon,
    CiftlikRaporu? rapor,
    MaliyetTakip? mt,
    CiftlikRaporTam? muhasebe,
    List<GunlukSatir> gunluk = const [],
    List<HastalikKaydi>? hastalik,
    BakimOnarimOzeti? bakim,
    SuruHareketleri? suruHareketleri,
    Map<Bolum, String> hatalar = const {},
    DateTime? bugun,
  }) {
    final l = <Olgu>[];
    final sut = <String, BirimAy>{};
    if (suru != null) l.addAll(suruOlgulari(suru));
    if (rasyon != null) l.addAll(rasyonOlgulari(rasyon));
    if (rapor != null) {
      for (final b in rapor.birim) {
        final c = b.urun.startsWith('Süt') ? koordinasyonCiftligi(b.urun) : null;
        if (c == null || b.tutarsiz || b.miktar <= 0) continue;
        sut['$c|${b.yil}|${b.ayNo}'] = b;
        l.add(Olgu(G.sutLitre, c, b.yil, b.ayNo, b.miktar, Bolum.ciftlikSonuclari, not: 'Satılan mamul maliyeti üretim miktarı'));
        l.add(Olgu(G.sutMaliyet, c, b.yil, b.ayNo, b.birimMaliyet, Bolum.ciftlikSonuclari));
        if (b.fiyat case final f?) l.add(Olgu(G.sutFiyat, c, b.yil, b.ayNo, f, Bolum.ciftlikSonuclari));
      }
    }
    final mtv = mt ?? rapor?.mt;
    if (mtv != null) l.addAll(maliyetTakipOlgulari(mtv));
    if (muhasebe != null && !muhasebe.bos) l.addAll(muhasebeOlgulari(muhasebe));
    l.addAll(gunlukOlgulari(gunluk));
    if (hastalik != null) l.addAll(hastalikOlgulari(hastalik));
    if (bakim != null) l.addAll(bakimOlgulari(bakim));
    if (suruHareketleri != null) l.addAll(suruHareketleriOlgulari(suruHareketleri));
    return OrtakVeriMerkezi(l, hatalar: hatalar, sutAylari: sut, bugun: bugun);
  }
}

/// Sürü Envanteri: SAP ay sonu hayvan varlığı ve ölüm; şube günlük raporlarının ay sonu mevcudu ve ölümü (kontrol).
List<Olgu> suruOlgulari(SuruEnvanteri s) {
  final l = <Olgu>[];
  // Yalnızca ay sonu tarihli dökümler ay sonu varlığı sayılır (04.12.2026 kararı: aylık geçmiş envanter raporu ayın
  // son günü için alınır). Ay içindeki ara dökümler (ör. 04.12) o ayın kapanış sayısı değildir.
  final son = <String, SuruDokumu>{};
  for (final d in s.dokumler) {
    final t = d.tarih, c = koordinasyonCiftligi(d.ciftlik);
    if (t == null || c == null || d.toplam <= 0) continue;
    if (t.day != DateTime(t.year, t.month + 1, 0).day) continue;
    final k = '$c|${t.year}|${t.month}';
    final o = son[k];
    if (o == null || o.tarih!.isBefore(t)) son[k] = d;
  }
  for (final e in son.entries) {
    final p = e.key.split('|');
    l.add(Olgu(G.hayvan, p[0], int.parse(p[1]), int.parse(p[2]), e.value.toplam.toDouble(), Bolum.suruEnvanteri,
        not: 'SAP dökümü ${tarihKisa(e.value.tarih!)}'));
  }
  (int, int)? ay(String k) {
    final p = k.split('-');
    if (p.length < 2) return null;
    final y = int.tryParse(p[0]), a = int.tryParse(p[1]);
    return y == null || a == null ? null : (y, a);
  }

  for (final cf in s.olum.entries) {
    final c = koordinasyonCiftligi(cf.key);
    if (c == null) continue;
    for (final a in cf.value.entries) {
      if (ay(a.key) case (final y, final m)?) l.add(Olgu(G.olum, c, y, m, a.value.olum, Bolum.suruEnvanteri, not: 'SAP ölüm raporu'));
    }
  }
  for (final cf in s.gunluk.entries) {
    final c = koordinasyonCiftligi(cf.key);
    if (c == null) continue;
    for (final a in cf.value.entries) {
      final d = a.value;
      if (ay(a.key) case (final y, final m)?) {
        if ((d['son'] ?? 0) > 0) l.add(Olgu(G.hayvan, c, y, m, d['son']!, Bolum.gunlukRapor, not: 'Şube günlük raporu ay sonu mevcudu'));
        if (d.containsKey('olum')) l.add(Olgu(G.olum, c, y, m, d['olum']!, Bolum.gunlukRapor, not: 'Şube günlük raporları'));
        if (d.containsKey('dogum')) l.add(Olgu(G.dogum, c, y, m, d['dogum']!, Bolum.gunlukRapor, not: 'Şube günlük raporları'));
        if (d.containsKey('kesim')) l.add(Olgu(G.kesim, c, y, m, d['kesim']!, Bolum.gunlukRapor, not: 'Şube günlük raporları'));
      }
    }
  }
  // SAP: en güncel geçmiş envanter raporunun aylık doğum ve kesim sayıları (tarihsiz çıkışlar sayılmaz).
  final sapG = <String, SuruDokumu>{};
  for (final d in s.dokumler) {
    final c = koordinasyonCiftligi(d.ciftlik);
    if (c == null || !d.gecmis || d.aylik.isEmpty || d.tarih == null) continue;
    final o = sapG[c];
    if (o == null || o.tarih!.isBefore(d.tarih!)) sapG[c] = d;
  }
  for (final e in sapG.entries) {
    for (final a in e.value.aylik.entries) {
      if (ay(a.key) case (final y, final m)?) {
        final not = 'SAP geçmiş envanter raporu ${tarihKisa(e.value.tarih!)}';
        l.add(Olgu(G.dogum, e.key, y, m, a.value['dogum'] ?? 0, Bolum.suruEnvanteri, not: not));
        l.add(Olgu(G.kesim, e.key, y, m, a.value['kesim'] ?? 0, Bolum.suruEnvanteri, not: not));
      }
    }
  }
  for (final cf in s.vetDogum.entries) {
    final c = koordinasyonCiftligi(cf.key);
    if (c == null) continue;
    for (final a in cf.value.entries) {
      if (ay(a.key) case (final y, final m)?) l.add(Olgu(G.dogum, c, y, m, a.value, Bolum.saglikVeteriner, not: 'Veteriner doğum kayıtları'));
    }
  }
  return l;
}

/// Sürü Hareketleri (aylık tablo): doğum, kesim ve ölüm sayıları. Hayvan sayıları ay ortalaması olduğundan alınmaz.
List<Olgu> suruHareketleriOlgulari(SuruHareketleri sh) {
  final l = <Olgu>[];
  for (final ck in sh.veri.keys) {
    final c = koordinasyonCiftligi(ck);
    if (c == null) continue;
    for (final y in sh.veri[ck]!.keys) {
      final kalemler = sh.kalemler(ck, y);
      for (var m = 1; m <= 12; m++) {
        double? topla(bool Function(String) f) {
          double? t;
          for (final k in kalemler) {
            if (!f(k)) continue;
            final x = sh.deger(ck, y, m, k);
            if (x != null) t = (t ?? 0) + x;
          }
          return t;
        }

        if (sh.deger(ck, y, m, 'TÜM SÜRÜ') == null) continue;
        const not = 'SÜRÜ HAREKETLERİ tablosu';
        if (topla((k) => k == 'DOĞUM') case final v?) l.add(Olgu(G.dogum, c, y, m, v, Bolum.suruHareketleri, not: not));
        if (topla((k) => k.contains('KESİM') || k.startsWith('KESİLEN')) case final v?) {
          l.add(Olgu(G.kesim, c, y, m, v, Bolum.suruHareketleri, not: not));
        }
        if (topla((k) => k.startsWith('ÖLEN')) case final v?) l.add(Olgu(G.olum, c, y, m, v, Bolum.suruHareketleri, not: not));
      }
    }
  }
  return l;
}

/// Rasyon ve Yem: rasyon dosyasındaki hayvan sayısı (kontrol) ve YEM TÜKETİMİ dosyasının aylık miktarı (resmi).
List<Olgu> rasyonOlgulari(Rasyonlar r) {
  final l = <Olgu>[];
  for (final a in r.aylar) {
    final c = koordinasyonCiftligi(a.ciftlik);
    if (c == null || a.hayvan <= 0) continue;
    l.add(Olgu(G.hayvan, c, a.yil, a.ay, a.hayvan, Bolum.rasyonYem, not: 'Rasyon dosyasındaki grupların toplamı'));
  }
  for (final t in r.tuketimler) {
    final c = koordinasyonCiftligi(t.ciftlik), kg = t.sistemKg > 0 ? t.sistemKg : t.rasyonKg;
    if (c == null || kg <= 0) continue;
    l.add(Olgu(G.yemKg, c, t.yil, t.ay, kg, Bolum.rasyonYem,
        not: t.sistemKg > 0 ? 'YEM TÜKETİMİ dosyası (fire ve sayım farkı dahil)' : 'YEM TÜKETİMİ dosyası (rasyona göre)'));
  }
  return l;
}

/// Maliyet Takip: hayvan sayısı ve yem gideri (kontrol), süt litre maliyeti ve satış fiyatı (kontrol).
List<Olgu> maliyetTakipOlgulari(MaliyetTakip mt) {
  final l = <Olgu>[];
  for (final h in mt.hayvan) {
    final c = koordinasyonCiftligi(h.ciftlik);
    if (c == null) continue;
    if ((h.hayvan ?? 0) > 0) l.add(Olgu(G.hayvan, c, h.yil, h.ay, h.hayvan!, Bolum.maliyetTakip, not: 'MALİYET ÖZET HAYVANCILIK'));
    if ((h.yem ?? 0) > 0) l.add(Olgu(G.yemTl, c, h.yil, h.ay, h.yem!, Bolum.maliyetTakip, not: 'MALİYET ÖZET HAYVANCILIK'));
  }
  for (final s in mt.sut) {
    final c = koordinasyonCiftligi(s.ciftlik);
    if (c == null || s.maliyet <= 0) continue;
    l.add(Olgu(G.sutMaliyet, c, s.yil, s.ay, s.maliyet, Bolum.maliyetTakip, not: 'SÜT MALİYETİ sayfası'));
    if ((s.satis ?? 0) > 0) l.add(Olgu(G.sutFiyat, c, s.yil, s.ay, s.satis!, Bolum.maliyetTakip, not: 'SÜT MALİYETİ sayfası'));
  }
  return l;
}

/// Muhasebe: yem tüketim tutarı ve miktarı; bakım onarım, enerji ve hayvan sağlığı giderleri (ücret ayrıntısı alınmaz).
List<Olgu> muhasebeOlgulari(CiftlikRaporTam r) {
  final l = <Olgu>[];
  final aylar = <(int, int)>{for (final t in [...r.yem, ...r.duranVarlik]) (t.yil, t.ay)};
  for (final c in ortakCiftlikler) {
    for (final (y, a) in aylar) {
      final m = muhasebeAyi(r, c, y, a);
      if (m == null) continue;
      if (m.tl > 0) l.add(Olgu(G.yemTl, c, y, a, m.tl, Bolum.muhasebe, not: 'Besi-düve ve duran varlık yem tüketimi'));
      if (m.kg > 0) l.add(Olgu(G.yemKg, c, y, a, m.kg, Bolum.muhasebe, not: 'Besi-düve ve duran varlık yem tüketimi'));
    }
  }
  final gider = <String, double>{};
  for (final g in r.gider) {
    final c = koordinasyonCiftligi(g.uy);
    if (c == null) continue;
    final grup = _katla(g.grup);
    final k = grup.contains('bakim onarim')
        ? G.bakimTl
        : grup.contains('enerji') || grup.contains('yakit')
            ? G.enerjiTl
            : grup.contains('hayvan sagligi')
                ? G.ilacTl
                : null;
    if (k == null) continue;
    final a = '$k|$c|${g.yil}|${g.ay}';
    gider[a] = (gider[a] ?? 0) + g.tutar;
  }
  for (final e in gider.entries) {
    final p = e.key.split('|');
    l.add(Olgu(p[0], p[1], int.parse(p[2]), int.parse(p[3]), e.value, Bolum.muhasebe, not: 'Muhasebe gider raporu'));
  }
  return l;
}

/// Günlük raporlar: aylık süt toplamı (yalnızca ayın en az %90'ı raporlanmışsa) ve ortalama sağmal sayısı.
List<Olgu> gunlukOlgulari(List<GunlukSatir> gunluk) {
  final ay = <String, List<(DateTime, Suru)>>{};
  for (final g in gunluk) {
    for (final (c, s) in [('Şekersüt', g.fethiye), ('Pan-Gev', g.erentepe)]) {
      if (s.sut <= 0 && s.sagmal <= 0) continue;
      (ay['$c|${g.tarih.year}|${g.tarih.month}'] ??= []).add((g.tarih, s));
    }
  }
  final l = <Olgu>[];
  for (final e in ay.entries) {
    final p = e.key.split('|');
    final y = int.parse(p[1]), a = int.parse(p[2]);
    final gunler = {for (final x in e.value) x.$1.day}.length;
    final ayGun = DateTime(y, a + 1, 0).day;
    final sagmal = [for (final x in e.value) if (x.$2.sagmal > 0) x.$2.sagmal];
    if (sagmal.isNotEmpty) {
      l.add(Olgu(G.sagmal, p[0], y, a, sagmal.reduce((t, v) => t + v) / sagmal.length, Bolum.gunlukRapor, not: '$gunler günlük rapor'));
    }
    if (gunler >= ayGun * 0.9) {
      final sut = e.value.fold(0.0, (t, x) => t + x.$2.sut) * ayGun / gunler;
      l.add(Olgu(G.sutLitre, p[0], y, a, sut, Bolum.gunlukRapor,
          not: gunler == ayGun ? '$gunler günlük raporun toplamı' : '$gunler günlük raporun toplamı, $ayGun güne oranlandı'));
    }
  }
  return l;
}

/// Sağlık ve Veteriner: aylık hastalık vakası.
List<Olgu> hastalikOlgulari(List<HastalikKaydi> l) {
  final m = <String, double>{};
  for (final h in l) {
    final c = koordinasyonCiftligi(h.ciftlik);
    if (c == null || h.adet <= 0) continue;
    final k = '$c|${h.yil}|${h.ay}';
    m[k] = (m[k] ?? 0) + h.adet;
  }
  return [
    for (final e in m.entries)
      if (e.key.split('|') case [final c, final y, final a])
        Olgu(G.vaka, c, int.parse(y), int.parse(a), e.value, Bolum.saglikVeteriner, not: 'Hastalık arşivi'),
  ];
}

/// Makine ve Bakım: onaylı bakım onarım kaydı sayısı.
List<Olgu> bakimOlgulari(BakimOnarimOzeti b) {
  final m = <String, double>{};
  for (final x in b.onayli) {
    final t = x.tarih, c = koordinasyonCiftligi(x.ciftlik);
    if (t == null || c == null) continue;
    final k = '$c|${t.year}|${t.month}';
    m[k] = (m[k] ?? 0) + 1;
  }
  return [
    for (final e in m.entries)
      if (e.key.split('|') case [final c, final y, final a])
        Olgu(G.bakimKayit, c, int.parse(y), int.parse(a), e.value, Bolum.makineBakim, not: 'Onaylı kayıt'),
  ];
}

// =====================================================================================================================
// Bölümler arası analizler.

/// Analiz satırı: etiket, değer ve verinin alındığı bölüm.
class KSatir {
  const KSatir(this.etiket, this.deger, this.bolumler, {this.vurgu = false});
  final String etiket, deger;
  final List<Bolum> bolumler;
  final bool vurgu;
}

/// Birden çok bölümün verisiyle yapılan analiz.
class KoordineliAnaliz {
  const KoordineliAnaliz(this.baslik, this.ciftlik, this.donem, this.satirlar, this.bulgular, {this.eksikler = const []});
  final String baslik, ciftlik;
  final OrtakAy donem;
  final List<KSatir> satirlar;

  /// Bölümler arası değerlendirmeden çıkan bulgular (veriden hesaplanır).
  final List<String> bulgular;

  /// Analiz için gerekip bulunamayan veriler.
  final List<String> eksikler;

  bool get bos => satirlar.isEmpty;
  Set<Bolum> get bolumler => {for (final s in satirlar) ...s.bolumler};
}

String _d(Olgu? o, {int ondalik = 0, String birim = ''}) => o == null ? '—' : '${sayi(o.deger, ondalik: ondalik)}$birim';
double? _bol(double? a, double? b) => a == null || b == null || b == 0 ? null : a / b;
String _y(double oran) => '${oran >= 0 ? '+' : '−'}%${sayi(oran.abs() * 100, ondalik: 1)}';

/// Rasyon ve Yem ← Sürü Envanteri: hayvan başı yem, SAP'taki hayvan varlığıyla.
KoordineliAnaliz rasyonEnvanterAnalizi(OrtakVeriMerkezi m, String c, OrtakAy d) {
  final gun = DateTime(d.yil, d.ay + 1, 0).day;
  final sap = m.resmi(G.hayvan, c, d.yil, d.ay);
  final rs = m.bolumDegeri(G.hayvan, Bolum.rasyonYem, c, d.yil, d.ay);
  final kg = m.deger(G.yemKg, c, d.yil, d.ay);
  final tl = m.deger(G.yemTl, c, d.yil, d.ay);
  final s = <KSatir>[];
  final b = <String>[], eksik = <String>[];
  if (sap != null) s.add(KSatir('Hayvan varlığı (SAP, ay sonu)', '${_d(sap)} baş', const [Bolum.suruEnvanteri]));
  if (rs != null) s.add(KSatir('Rasyon dosyasındaki hayvan', '${_d(rs)} baş', const [Bolum.rasyonYem]));
  if (kg != null) s.add(KSatir('Aylık yem tüketimi', '${_d(kg)} kg', [kg.bolum]));
  if (tl != null) s.add(KSatir('Aylık yem gideri', '${_d(tl)} ₺', [tl.bolum]));
  final h = sap?.deger;
  if (h != null && kg != null) {
    s.add(KSatir('Hayvan başı günlük yem (SAP sayısıyla)', '${sayi(kg.deger / h / gun, ondalik: 1)} kg', [kg.bolum, Bolum.suruEnvanteri],
        vurgu: true));
  }
  if (h != null && tl != null) {
    s.add(KSatir('Hayvan başı günlük yem gideri (SAP sayısıyla)', '${sayi(tl.deger / h / gun, ondalik: 2)} ₺', [tl.bolum, Bolum.suruEnvanteri],
        vurgu: true));
  }
  if (sap == null) eksik.add('${ayAdi(d)} SAP envanter dökümü bulunamadı; hayvan başı değerler SAP sayısıyla hesaplanamadı.');
  if (kg == null && tl == null) eksik.add('${ayAdi(d)} için yem tüketim kaydı yok.');
  if (sap != null && rs != null && sap.deger > 0) {
    final o = (rs.deger - sap.deger) / sap.deger;
    if (o.abs() > 0.03) {
      b.add('Rasyon dosyasındaki hayvan sayısı SAP\'tan ${_y(o)} farklı. Rasyon hayvan başına göre hesaplandığından, bu fark '
          'yem planının sürünün gerçek büyüklüğüne göre ${o > 0 ? 'fazla' : 'eksik'} hazırlandığına işaret edebilir.');
    }
  }
  // Önceki ayla hayvan başı yem karşılaştırması.
  final p = OrtakVeriMerkezi.onceki(d);
  final sap0 = m.resmi(G.hayvan, c, p.yil, p.ay), kg0 = m.deger(G.yemKg, c, p.yil, p.ay);
  if (h != null && kg != null && sap0 != null && kg0 != null && sap0.deger > 0 && kg0.deger > 0) {
    final simdi = kg.deger / h / gun, once = kg0.deger / sap0.deger / DateTime(p.yil, p.ay + 1, 0).day;
    final o = (simdi - once) / once;
    if (o.abs() > 0.05) {
      b.add('Hayvan başı günlük yem ${ayAdi(p)} ayına göre ${_y(o)} (${sayi(once, ondalik: 1)} → ${sayi(simdi, ondalik: 1)} kg). '
          'Hayvan sayısı ${_y((h - sap0.deger) / sap0.deger)}, toplam yem ${_y((kg.deger - kg0.deger) / kg0.deger)} değişti.');
    }
  }
  return KoordineliAnaliz('Rasyon ve Yem ← Sürü Envanteri', c, d, s, b, eksikler: eksik);
}

/// Sağlık ve Beslenme ← Sağlık ve Veteriner, Rasyon ve Yem, Sürü Envanteri (ve günlük raporlar).
KoordineliAnaliz saglikBeslenmeAnalizi(OrtakVeriMerkezi m, String c, OrtakAy d) {
  final gun = DateTime(d.yil, d.ay + 1, 0).day;
  final p = OrtakVeriMerkezi.onceki(d);
  final gunP = DateTime(p.yil, p.ay + 1, 0).day;
  Olgu? v(String g, OrtakAy a) => m.deger(g, c, a.yil, a.ay);
  final hayvan = m.resmi(G.hayvan, c, d.yil, d.ay), hayvanP = m.resmi(G.hayvan, c, p.yil, p.ay);
  final vaka = v(G.vaka, d), vakaP = v(G.vaka, p);
  final olum = v(G.olum, d), olumP = v(G.olum, p);
  final kg = v(G.yemKg, d), kgP = v(G.yemKg, p);
  final sut = v(G.sutLitre, d), sutP = v(G.sutLitre, p);
  final sagmal = v(G.sagmal, d), sagmalP = v(G.sagmal, p);

  final vaka100 = _bol(vaka?.deger, hayvan?.deger), vaka100P = _bol(vakaP?.deger, hayvanP?.deger);
  final yemBas = _bol(kg?.deger, hayvan == null ? null : hayvan.deger * gun), yemBasP = _bol(kgP?.deger, hayvanP == null ? null : hayvanP.deger * gunP);
  final sutBas = _bol(sut?.deger, sagmal == null ? null : sagmal.deger * gun), sutBasP = _bol(sutP?.deger, sagmalP == null ? null : sagmalP.deger * gunP);
  final olum100 = _bol(olum?.deger, hayvan?.deger);

  final s = <KSatir>[
    if (hayvan != null) KSatir('Hayvan varlığı (SAP)', '${_d(hayvan)} baş', const [Bolum.suruEnvanteri]),
    if (vaka != null) KSatir('Hastalık vakası', '${_d(vaka)} vaka', const [Bolum.saglikVeteriner]),
    if (vaka100 != null)
      KSatir('100 hayvanda vaka', sayi(vaka100 * 100, ondalik: 1), const [Bolum.saglikVeteriner, Bolum.suruEnvanteri], vurgu: true),
    if (olum != null) KSatir('Ölüm', '${_d(olum)} baş', [olum.bolum]),
    if (olum100 != null) KSatir('100 hayvanda ölüm', sayi(olum100 * 100, ondalik: 2), [olum!.bolum, Bolum.suruEnvanteri]),
    if (yemBas != null)
      KSatir('Hayvan başı günlük yem', '${sayi(yemBas, ondalik: 1)} kg', [kg!.bolum, Bolum.suruEnvanteri], vurgu: true),
    if (sutBas != null) KSatir('Sağmal başı günlük süt', '${sayi(sutBas, ondalik: 1)} L', [sut!.bolum, Bolum.gunlukRapor], vurgu: true),
  ];
  final b = <String>[], eksik = <String>[];
  if (hayvan == null) eksik.add('${ayAdi(d)} SAP envanter dökümü yok (oranlar hesaplanamadı).');
  if (vaka == null) eksik.add('${ayAdi(d)} için hastalık arşivinde kayıt yok.');
  if (kg == null) eksik.add('${ayAdi(d)} yem tüketim kaydı yok.');

  double? deg(double? a, double? b) => a == null || b == null || b == 0 ? null : (a - b) / b;
  final dVaka = deg(vaka100, vaka100P), dYem = deg(yemBas, yemBasP), dSut = deg(sutBas, sutBasP);
  if (dVaka != null && dVaka.abs() > 0.2) {
    b.add('100 hayvanda vaka ${ayAdi(p)} ayına göre ${_y(dVaka)} (${sayi(vaka100P! * 100, ondalik: 1)} → ${sayi(vaka100! * 100, ondalik: 1)}).');
  }
  final dOlum = deg(olum100, _bol(olumP?.deger, hayvanP?.deger));
  if (dOlum != null && dOlum > 0.3) b.add('100 hayvanda ölüm ${ayAdi(p)} ayına göre ${_y(dOlum)}.');
  if (dYem != null && dYem.abs() > 0.05) b.add('Hayvan başı günlük yem ${ayAdi(p)} ayına göre ${_y(dYem)}.');
  if (dSut != null && dSut.abs() > 0.05) b.add('Sağmal başı günlük süt ${ayAdi(p)} ayına göre ${_y(dSut)}.');
  if (dVaka != null && dVaka > 0.2 && dYem != null && dYem < -0.05) {
    b.add('Dikkat: Vaka artışı ile hayvan başı yem düşüşü aynı ayda görüldü. Rasyonun ilgili gruplara tam verilip verilmediği '
        '(yemleme, sağmal ve geçiş grupları) kontrol edilmelidir.');
  }
  if (dVaka != null && dVaka > 0.2 && dSut != null && dSut < -0.05) {
    b.add('Dikkat: Vaka artışı ile sağmal başı süt düşüşü aynı ayda görüldü; süt kaybının bir kısmı sağlık sorunlarından kaynaklanıyor olabilir.');
  }
  if (dYem != null && dYem < -0.05 && dSut != null && dSut < -0.05 && (dVaka == null || dVaka <= 0.2)) {
    b.add('Hayvan başı yem ve sağmal başı süt birlikte düştü; vaka artışı görülmediğinden önce yem tüketimi ve rasyon uygulaması incelenmelidir.');
  }
  return KoordineliAnaliz('Sağlık ve Beslenme ← Veteriner, Rasyon, Envanter', c, d, s, b, eksikler: eksik);
}

/// Çiftlik Sonuçları ← Yem, Bakım, Mali: süt litre maliyetinin kalem kırılımı ve önceki aya göre değişimi.
KoordineliAnaliz sutMaliyetAnalizi(OrtakVeriMerkezi m, String c, OrtakAy d) {
  final b = m.sutAyi(c, d.yil, d.ay);
  final p = OrtakVeriMerkezi.onceki(d);
  final b0 = m.sutAyi(c, p.yil, p.ay);
  final s = <KSatir>[], bul = <String>[], eksik = <String>[];
  if (b == null) {
    eksik.add('${ayAdi(d)} için muhasebede $c süt maliyeti kaydı yok.');
    return KoordineliAnaliz('Çiftlik Sonuçları ← Yem, Bakım, Mali', c, d, s, bul, eksikler: eksik);
  }
  s.add(KSatir('Üretilen süt', '${sayi(b.miktar)} L', const [Bolum.ciftlikSonuclari]));
  s.add(KSatir('Litre maliyeti', '${sayi(b.birimMaliyet, ondalik: 2)} ₺', const [Bolum.ciftlikSonuclari], vurgu: true));
  if (b.fiyat case final f?) {
    s.add(KSatir('Satış fiyatı', '${sayi(f, ondalik: 2)} ₺', const [Bolum.ciftlikSonuclari], vurgu: true));
    final fark = f - b.birimMaliyet;
    s.add(KSatir(fark >= 0 ? 'Litre başı kâr' : 'Litre başı zarar', '${sayi(fark.abs(), ondalik: 2)} ₺', const [Bolum.ciftlikSonuclari],
        vurgu: true));
  }
  for (final e in b.bilesen.entries) {
    if (e.value == 0) continue;
    s.add(KSatir('  ${e.key} (litre başı)', '${sayi(b.bilesenBirim(e.key), ondalik: 2)} ₺', const [Bolum.ciftlikSonuclari]));
  }
  // Kontrol kaynakları: Maliyet Takip ve günlük raporlar.
  for (final o in m.hepsi(G.sutMaliyet, c, d.yil, d.ay).skip(1)) {
    s.add(KSatir('Litre maliyeti (${o.bolum.ad})', '${sayi(o.deger, ondalik: 2)} ₺', [o.bolum]));
  }
  final gl = m.bolumDegeri(G.sutLitre, Bolum.gunlukRapor, c, d.yil, d.ay);
  if (gl != null) s.add(KSatir('Üretilen süt (günlük raporlar)', '${sayi(gl.deger)} L', const [Bolum.gunlukRapor]));
  // Diğer bölümlerden çiftlik geneli giderler (yalnızca süt değil, bütün çiftlik).
  final yem = m.deger(G.yemTl, c, d.yil, d.ay), bakim = m.deger(G.bakimTl, c, d.yil, d.ay);
  final enerji = m.deger(G.enerjiTl, c, d.yil, d.ay), ilac = m.deger(G.ilacTl, c, d.yil, d.ay);
  final kayit = m.deger(G.bakimKayit, c, d.yil, d.ay);
  if (yem != null) s.add(KSatir('Çiftlik geneli yem gideri', '${sayi(yem.deger)} ₺', [yem.bolum]));
  if (bakim != null) s.add(KSatir('Çiftlik geneli bakım onarım gideri', '${sayi(bakim.deger)} ₺', [bakim.bolum]));
  if (kayit != null) s.add(KSatir('Onaylı bakım onarım kaydı', '${sayi(kayit.deger)} kayıt', [kayit.bolum]));
  if (enerji != null) s.add(KSatir('Çiftlik geneli enerji gideri', '${sayi(enerji.deger)} ₺', [enerji.bolum]));
  if (ilac != null) s.add(KSatir('Çiftlik geneli veteriner ilacı gideri', '${sayi(ilac.deger)} ₺', [ilac.bolum]));

  if (b.fiyat case final f? when f < b.birimMaliyet) {
    bul.add('${ayAdi(d)} ayında litre maliyeti satış fiyatını ${sayi(b.birimMaliyet - f, ondalik: 2)} ₺ aşıyor '
        '(aylık yaklaşık ${sayi((b.birimMaliyet - f) * b.miktar)} ₺).');
  }
  if (b0 != null && b0.miktar > 0) {
    final deg = b.birimMaliyet - b0.birimMaliyet;
    if (deg.abs() >= 0.01) {
      final kalemler = [
        for (final k in {...b.bilesen.keys, ...b0.bilesen.keys}) (k, b.bilesenBirim(k) - b0.bilesenBirim(k)),
      ]..sort((x, y) => y.$2.abs().compareTo(x.$2.abs()));
      final ilk = [for (final k in kalemler.take(3)) if (k.$2.abs() >= 0.05) '${k.$1} ${k.$2 >= 0 ? '+' : '−'}${sayi(k.$2.abs(), ondalik: 2)} ₺'];
      bul.add('Litre maliyeti ${ayAdi(p)} ayına göre ${deg >= 0 ? '+' : '−'}${sayi(deg.abs(), ondalik: 2)} ₺'
          '${ilk.isEmpty ? '' : '; en çok değişen kalemler: ${ilk.join(', ')}'}.');
      final mDeg = (b.miktar - b0.miktar) / b0.miktar;
      if (mDeg.abs() > 0.05) bul.add('Üretilen süt ${_y(mDeg)} değişti; sabit giderler (amortisman, işçilik) litreye bu oranda farklı yansır.');
    }
  }
  // Çiftlik geneli giderlerde önceki aya göre sıçrama.
  for (final (g, ad) in [(G.bakimTl, 'Bakım onarım gideri'), (G.enerjiTl, 'Enerji gideri'), (G.ilacTl, 'Veteriner ilacı gideri'), (G.yemTl, 'Yem gideri')]) {
    final a = m.deger(g, c, d.yil, d.ay), o = m.deger(g, c, p.yil, p.ay);
    if (a == null || o == null || o.deger <= 0) continue;
    final x = (a.deger - o.deger) / o.deger;
    if (x > 0.3) bul.add('$ad ${ayAdi(p)} ayına göre ${_y(x)} (${sayi(o.deger)} → ${sayi(a.deger)} ₺).');
  }
  if (gl != null && b.miktar > 0) {
    final x = (gl.deger - b.miktar) / b.miktar;
    if (x.abs() > 0.05) {
      bul.add('Günlük raporlardaki süt toplamı muhasebe üretim miktarından ${_y(x)} farklı; litre maliyetinin paydası doğrulanmalıdır.');
    }
  }
  return KoordineliAnaliz('Çiftlik Sonuçları ← Yem, Bakım, Mali', c, d, s, bul, eksikler: eksik);
}

/// Bir çiftlik ve ay için bütün bölümler arası analizler.
List<KoordineliAnaliz> tumAnalizler(OrtakVeriMerkezi m, String c, OrtakAy d) => [
      if (c == 'Şekersüt' || c == 'Pan-Gev') sutMaliyetAnalizi(m, c, d),
      rasyonEnvanterAnalizi(m, c, d),
      saglikBeslenmeAnalizi(m, c, d),
    ];

/// Analiz için varsayılan ay: ilgili göstergelerin birlikte bulunduğu en yeni ay.
OrtakAy? varsayilanAy(OrtakVeriMerkezi m, String c, Set<String> gostergeler) {
  final tum = m.aylar(c, gostergeler: gostergeler);
  if (tum.isEmpty) return null;
  // Kapanmış aylar tercih edilir; yalnızca açık ayın verisi varsa o ay gösterilir.
  final kapali = [for (final a in tum) if (m.kapali(a)) a];
  final l = kapali.isEmpty ? tum : kapali;
  // Birden çok göstergesi olan en yeni ay tercih edilir.
  for (final a in l) {
    final n = gostergeler.where((g) => m.deger(g, c, a.yil, a.ay) != null).length;
    if (n >= 2 || gostergeler.length == 1) return a;
  }
  return l.first;
}

const rasyonGostergeleri = {G.hayvan, G.yemKg, G.yemTl};
const saglikGostergeleri = {G.vaka, G.hayvan, G.yemKg};
const sutGostergeleri = {G.sutMaliyet, G.sutLitre};


/// Çelişkilerin gösterge ve kontrol kaynağına göre özeti (en çok tekrar eden önce).
List<({Gosterge gosterge, Bolum bolum, int adet, double ortalamaOran})> celiskiOzeti(List<Celiski> l) {
  final m = <String, List<Celiski>>{};
  for (final c in l) {
    (m['${c.gosterge.anahtar}|${c.diger.bolum.name}'] ??= []).add(c);
  }
  final r = [
    for (final e in m.values)
      (
        gosterge: e.first.gosterge,
        bolum: e.first.diger.bolum,
        adet: e.length,
        ortalamaOran: e.fold(0.0, (t, c) => t + c.oran) / e.length,
      ),
  ]..sort((a, b) => b.adet.compareTo(a.adet));
  return r;
}
