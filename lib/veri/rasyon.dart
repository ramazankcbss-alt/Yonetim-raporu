/// Rasyon ve Yem Tüketimi: çiftliklerin aylık rasyon dosyalarından (Drive › RASYON) grup bazında rasyon, hayvan sayısı, günlük
/// yem miktarı ve maliyeti; muhasebe yem tüketimi, Maliyet Takip ve Sürü Envanteri ile karşılaştırma.
/// Rasyon dosyası ayın planlanan rasyonunu gösterir: aylık değerler "günlük × ayın gün sayısı" tahminidir.
library;

import 'ciftlik_rapor_tam.dart';
import 'maliyet_takip.dart';
import 'model.dart' show DetaySatir, GunlukSatir, Suru;
import 'suru_envanteri.dart';

double _n(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

/// Rasyon verisinin alındığı ilk yıl (karar: yalnızca 2025 ve sonrası; eski yıllar gösterilmez).
const rsIlkYil = 2025;

const rsAyAdlari = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

/// Çiftlik → muhasebe üretim yeri kodu.
const rsUretimYeri = {'Şekersüt': '1613', 'Pan-Gev': '1614', 'Aslım': '1605', 'Taşağıl': '1604'};

String _ascii(String t) => t
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c')
    .replaceAll(RegExp(r'[().,+\-_/]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Hammadde adının karşılaştırma anahtarı (sunucudaki rsAnahtar_ ile aynı kurallar; muhasebe malzeme adlarına da uygulanır).
String rasyonAnahtari(String ad) {
  final a = _ascii(ad);
  const es = [
    (r'^yonca', 'yonca'), (r'misir sap', 'mısır sapı'), (r'^(sap|saman)( |$)|sap balya', 'saman'), (r'4 ?lu karisim', '4lü karışım'),
    (r'karisim silaj', 'karışım silajı'), (r'misir sila', 'mısır silajı'), (r'^arpa', 'arpa'),
    (r'^misir$|dane misir|kirma misir', 'mısır (dane)'), (r'pancar (posa|kuspe)|^p ?posa', 'pancar posası'),
    (r'enerji', 'enerji plus'), (r'^soya', 'soya küspesi'), (r'close ?up', 'close up premiksi'), (r'sut ?19', 'süt yemi 19/80'),
    (r'b(esi)? ?gelistirme', 'besi geliştirme yemi'), (r'b(esi)? ?bitirme', 'besi bitirme yemi'),
    (r'buzagi baslangic|^b ?baslangic|yem buzagi', 'buzağı başlangıç yemi'), (r'mama', 'buzağı maması'),
    (r'sut (yemi )?premi', 'süt premiksi'), (r'besi premi|premi\w* besi', 'besi premiksi'),
    (r'tamponlayici|soda', 'tamponlayıcı'), (r'mermer tozu|^m ?tozu', 'mermer tozu'), (r'(by|bay) ?pass', 'by-pass yağ'),
    (r'toksin', 'toksin bağlayıcı'), (r'tirnak', 'tırnak güçlendirici'), (r'karaciger', 'karaciğer koruyucu'),
    (r'rumen|stop ?go', 'rumen düzenleyici'), (r'sedatif', 'sedatif'), (r'magnezyum|mgcl', 'magnezyum klorür'), (r'melas', 'melas'),
    (r'kepek', 'buğday kepeği'), (r'(^| )tuz( |$)', 'tuz'), (r'biocehm|biochem', 'biochem'), (r'nutri ?lab', 'nutri lab'), (r'^premi', 'premiks'),
  ];
  for (final (d, k) in es) {
    if (RegExp(d).hasMatch(a)) return k;
  }
  return ad.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

class RsKalem {
  RsKalem.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        anahtar = '${j['anahtar'] ?? ''}',
        miktar = _n(j['miktar']),
        gunlukKg = _n(j['gunlukKg']),
        fiyat = _n(j['fiyat']),
        fiyatKaynak = '${j['fiyatKaynak'] ?? ''}',
        gunlukTl = _n(j['gunlukTl']),
        basTl = _n(j['basTl']);
  final String ad, anahtar, fiyatKaynak;
  final double miktar, gunlukKg, fiyat, gunlukTl, basTl;
}

class RsGrup {
  RsGrup.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        sayfa = '${j['sayfa'] ?? ''}',
        ogun = _n(j['ogun']),
        hayvan = _n(j['hayvan']),
        yemlenen = _n(j['yemlenen']),
        km = _n(j['km']),
        basKg = _n(j['basKg']),
        basTl = _n(j['basTl']),
        gunlukKg = _n(j['gunlukKg']),
        gunlukTl = _n(j['gunlukTl']),
        hpOrani = _n(j['hpOrani']),
        ahirlar = [
          for (final x in (j['ahirlar'] as List? ?? const []))
            if (x is Map)
              (ad: '${x['ad'] ?? ''}'.trim(), hayvan: _n(x['hayvan']), yemlenen: _n(x['yemlenen']), gunlukKg: _n(x['gunlukKg']),
                ogundeKg: _n(x['ogundeKg']), oran: _n(x['oran']), kalan: _n(x['kalan'])),
        ],
        kalemler = [for (final x in (j['kalemler'] as List? ?? const [])) if (x is Map<String, dynamic>) RsKalem.json(x)];
  final String ad, sayfa;
  final double ogun, hayvan, yemlenen, km, basKg, basTl, gunlukKg, gunlukTl;

  /// Rasyonun ham protein oranı (%, kuru maddede; sayfada yazıyorsa).
  final double hpOrani;

  /// Ahır bazında dağıtım (grup sayfasındaki "Hay. Say." bloğu).
  final List<({String ad, double hayvan, double yemlenen, double gunlukKg, double ogundeKg, double oran, double kalan})> ahirlar;
  final List<RsKalem> kalemler;
}

/// Vardiya yükleme listesindeki bir grup: mikser yükleme sırası ve ahırlara dağıtım.
class RsVGrup {
  RsVGrup.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        ogun = _n(j['ogun']),
        toplamKg = _n(j['toplamKg']),
        kalemler = [
          for (final x in (j['kalemler'] as List? ?? const []))
            if (x is Map)
              (ad: '${x['ad'] ?? ''}'.trim(), anahtar: '${x['anahtar'] ?? ''}', miktar: _n(x['miktar']), ogunOrani: _n(x['ogunOrani']),
                kg: _n(x['kg']), yukleme: _n(x['yukleme'])),
        ],
        ahirlar = [
          for (final x in (j['ahirlar'] as List? ?? const []))
            if (x is Map) (ad: '${x['ad'] ?? ''}'.trim(), hayvan: _n(x['hayvan']), kg: _n(x['kg']), yuzde: _n(x['yuzde']), kalan: _n(x['kalan'])),
        ];
  final String ad;
  final double ogun, toplamKg;
  final List<({String ad, String anahtar, double miktar, double ogunOrani, double kg, double yukleme})> kalemler;
  final List<({String ad, double hayvan, double kg, double yuzde, double kalan})> ahirlar;
  double get hayvan => ahirlar.fold(0.0, (t, a) => t + a.hayvan);
}

/// Bir vardiya sayfası (YEM RASYONLAR 1. / 2. VARDİYA).
class RsVardiya {
  RsVardiya.json(Map<String, dynamic> j)
      : sayfa = '${j['sayfa'] ?? ''}'.trim(),
        no = _n(j['no']).toInt(),
        tarih = '${j['tarih'] ?? ''}',
        gruplar = [for (final x in (j['gruplar'] as List? ?? const [])) if (x is Map<String, dynamic>) RsVGrup.json(x)];
  final String sayfa, tarih;
  final int no;
  final List<RsVGrup> gruplar;
}

/// Grup adı eşleştirme anahtarı (vardiya ile grup sayfası arasında).
String rsGrupAnahtari(String ad) => _ascii(ad).replaceAll(RegExp(r'[^a-z0-9]'), '');

class RsAy {
  RsAy.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        ciftlik = '${j['ciftlik'] ?? ''}',
        yil = _n(j['yil']).toInt(),
        ay = _n(j['ay']).toInt(),
        fiyatListesi = j['fiyatListesi'] == true,
        gruplar = [for (final x in (j['gruplar'] as List? ?? const [])) if (x is Map<String, dynamic>) RsGrup.json(x)],
        vardiyalar = [for (final x in (j['vardiyalar'] as List? ?? const [])) if (x is Map<String, dynamic>) RsVardiya.json(x)],
        yerleske = j['yerleske'] is Map<String, dynamic> ? RsYerleske.json(j['yerleske'] as Map<String, dynamic>) : null,
        uyarilar = [for (final x in (j['uyarilar'] as List? ?? const [])) '$x'];
  final String ad, ciftlik;
  final int yil, ay;
  final bool fiyatListesi;
  final List<RsGrup> gruplar;
  final List<RsVardiya> vardiyalar;

  /// Dosyadaki "AHIR YERLEŞKESİ" sayfasının şeması (yoksa null).
  final RsYerleske? yerleske;
  final List<String> uyarilar;

  String get donem => '${rsAyAdlari[(ay - 1).clamp(0, 11)]} $yil';
  int get gunSayisi => DateTime(yil, ay + 1, 0).day;
  double get hayvan => gruplar.fold(0.0, (t, g) => t + g.hayvan);
  double get gunlukKg => gruplar.fold(0.0, (t, g) => t + g.gunlukKg);
  double get gunlukTl => gruplar.fold(0.0, (t, g) => t + g.gunlukTl);
  double get aylikTl => gunlukTl * gunSayisi;
  double get aylikKg => gunlukKg * gunSayisi;
  double? get basGunlukTl => hayvan == 0 ? null : gunlukTl / hayvan;

  /// Hammadde anahtarı → (görünen ad, günlük kg, günlük TL, birim fiyat).
  Map<String, (String, double, double, double)> get hammaddeler {
    final m = <String, (String, double, double, double)>{};
    for (final g in gruplar) {
      for (final k in g.kalemler) {
        final o = m[k.anahtar];
        m[k.anahtar] = (o?.$1 ?? k.ad, (o?.$2 ?? 0) + k.gunlukKg, (o?.$3 ?? 0) + k.gunlukTl, k.fiyat > 0 ? k.fiyat : (o?.$4 ?? 0));
      }
    }
    return m;
  }
}

/// Liste için ay özeti (ayrıntı seçilince ayrıca yüklenir). Eski sunucu tam ayı gönderirse [detay] doludur.
class RsOzet {
  RsOzet.json(Map<String, dynamic> j)
      : tur = '${j['tur'] ?? 'rasyon'}',
        saglikVar = j['saglik'] == true,
        saglikGun = _ikiDuzey(j['saglikGun']),
        donemler = [for (final x in (j['donemler'] as List? ?? const [])) if (x is Map<String, dynamic>) YtDonem.json(x)],
        kupeGruplar = [for (final x in (j['kupeGruplar'] as List? ?? const [])) if (x is Map<String, dynamic>) YtKupeGrup.json(x)],
        sapTarih = '${j['sapTarih'] ?? ''}',
        saglikKayitli = _n((j['saglikOzet'] as Map?)?['kayitli']).toInt(),
        saglikKayitsiz = _n((j['saglikOzet'] as Map?)?['kayitsiz']).toInt(),
        sagmalKg = _sayilar(j['sagmalKg']),
        sagmalBas = _n(j['sagmalBas']),
        tuketimGun = _n(j['gun']).toInt(),
        rasyonKg = _n(j['rasyonKg']),
        sistemKg = _n(j['sistemKg']),
        ad = '${j['ad'] ?? ''}'.trim(),
        ciftlik = '${j['ciftlik'] ?? ''}',
        yil = _n(j['yil']).toInt(),
        ay = _n(j['ay']).toInt(),
        detay = j['gruplar'] is List ? RsAy.json(j) : null,
        _hayvan = _n(j['hayvan']),
        _gunlukKg = _n(j['gunlukKg']),
        _gunlukTl = _n(j['gunlukTl']),
        grupSayisi = _n(j['grupSayisi']).toInt(),
        fiyatlar = {
          if (j['fiyatlar'] is Map)
            for (final e in (j['fiyatlar'] as Map).entries)
              if (e.value is List && (e.value as List).length >= 2) '${e.key}': ('${(e.value as List)[0]}'.trim(), _n((e.value as List)[1])),
        };
  /// Dosya türü: 'rasyon' (aylık rasyon dosyası: beslenme) ya da 'tuketim' (yem tüketimi dosyası: maliyet).
  final String tur;

  /// Yem tüketimi dosyası: grup küpe listeleri veteriner kayıtları ve SAP ile eşleştirildi (sağlık analizi var).
  final bool saglikVar;

  /// Gün ("yyyy-MM-dd") → "vaka|kategori|grup", "dogum|grup", "toh|grup", "gebe|grup", "bos|grup", "olum|kategori|grup" → sayı.
  final Map<String, Map<String, double>> saglikGun;

  /// Ay sonu fizyolojik dönem – rasyon grubu uyumu ve grup küpe listelerinin SAP karşılığı.
  final List<YtDonem> donemler;
  final List<YtKupeGrup> kupeGruplar;
  final String sapTarih;
  final int saglikKayitli, saglikKayitsiz;

  /// Laktasyondaki grupların (yüksek / orta verim, sağmal, taze) aylık hammadde kg'ı, baş sayısı ve dosyanın gün sayısı.
  final Map<String, double> sagmalKg;
  final double sagmalBas;
  final int tuketimGun;

  /// Yem tüketimi dosyası: rasyona göre ve sistem (fire + sayım farkı dahil) aylık toplam kg.
  final double rasyonKg, sistemKg;
  final String ad, ciftlik;
  final int yil, ay, grupSayisi;
  final RsAy? detay;
  final double _hayvan, _gunlukKg, _gunlukTl;

  /// Hammadde anahtarı → (görünen ad, birim fiyat).
  final Map<String, (String, double)> fiyatlar;

  String get donem => '${rsAyAdlari[(ay - 1).clamp(0, 11)]} $yil';
  int get gunSayisi => DateTime(yil, ay + 1, 0).day;
  double get hayvan => detay?.hayvan ?? _hayvan;
  double get gunlukKg => detay?.gunlukKg ?? _gunlukKg;
  double get gunlukTl => detay?.gunlukTl ?? _gunlukTl;
  double get aylikTl => gunlukTl * gunSayisi;
  double? get basGunlukTl => hayvan == 0 ? null : gunlukTl / hayvan;
  Map<String, (String, double)> get birimFiyatlar =>
      detay == null ? fiyatlar : {for (final e in detay!.hammaddeler.entries) if (e.value.$4 > 0) e.key: (e.value.$1, e.value.$4)};
}

class Rasyonlar {
  Rasyonlar({required this.aylar, this.tuketimler = const [], this.metabolik = const [], this.performans = const {}, this.sartnameler = const [], required this.hatalar, this.atlanan = const [], required this.eksik, required this.dosyaSayisi, this.zaman = '', this.hazirlaniyor = false});
  factory Rasyonlar.json(Map<String, dynamic> j) => Rasyonlar(
        zaman: '${j['zaman'] ?? ''}',
        hazirlaniyor: j['hazirlaniyor'] == true,
        aylar: [
          for (final x in (j['aylar'] as List? ?? const []))
            if (x is Map<String, dynamic>) RsOzet.json(x),
        ].where((a) => a.yil >= rsIlkYil && a.tur == 'rasyon').toList(),
        tuketimler: [
          for (final x in (j['aylar'] as List? ?? const []))
            if (x is Map<String, dynamic>) RsOzet.json(x),
        ].where((a) => a.yil >= rsIlkYil && a.tur == 'tuketim').toList(),
        hatalar: [for (final x in (j['hatalar'] as List? ?? const [])) if (x is Map) '${x['ad']}: ${x['hata']}'],
        metabolik: [for (final x in (j['metabolik'] as List? ?? const [])) if (x is Map<String, dynamic> && x['hata'] == null) MpRapor.json(x)],
        performans: {
          if (j['performans'] is Map)
            for (final e in (j['performans'] as Map).entries) '${e.key}': _ikiDuzey(e.value),
        },
        sartnameler: [for (final x in (j['sartname'] as List? ?? const [])) if (x is Map<String, dynamic> && x['hata'] == null) RsSartname.json(x)],
        atlanan: [for (final x in (j['atlanan'] as List? ?? const [])) if (x is Map) ('${x['ad']}'.trim(), '${x['neden'] ?? ''}')],
        eksik: _n(j['eksik']).toInt(),
        dosyaSayisi: _n(j['dosyaSayisi']).toInt(),
      );
  final List<RsOzet> aylar;

  /// Yem tüketimi dosyalarının ay özetleri (maliyet kaynağı).
  final List<RsOzet> tuketimler;

  /// Metabolik profil analiz raporları (grup özetleri; en yeni önce).
  final List<MpRapor> metabolik;

  /// Sürü performansı: çiftlik → "yyyy-MM" → gösterge toplamları (döl verimi, geçiş dönemi, buzağı; ortalamalar _t / _n).
  final Map<String, Map<String, Map<String, double>>> performans;

  /// Satın alma şartnameleri (RASYON / ŞARTNAMELER): ürünün 1 kg'ında istenen asgari içerik.
  final List<RsSartname> sartnameler;

  /// Rasyondaki hammadde anahtarına karşılık gelen şartname (yoksa null).
  RsSartname? sartname(String anahtar) => sartnameler.where((s) => s.anahtar == anahtar).firstOrNull;
  final List<String> hatalar;

  /// Özetin hazırlandığı zaman (gg.aa.yyyy ss:dd).
  final String zaman;

  /// Sunucuda arka planda okuma sürüyor (sonuç birazdan güncellenecek).
  final bool hazirlaniyor;

  /// Aylık rasyon dosyası olarak tanınmayan dosyalar: (ad, neden).
  final List<(String, String)> atlanan;
  final int eksik, dosyaSayisi;

  List<String> get ciftlikler {
    final l = {for (final a in aylar) a.ciftlik}.toList();
    const sira = ['Şekersüt', 'Pan-Gev', 'Aslım', 'Taşağıl'];
    int s(String c) => sira.contains(c) ? sira.indexOf(c) : 9;
    l.sort((a, b) => s(a) != s(b) ? s(a) - s(b) : a.compareTo(b));
    return l;
  }

  /// Çiftliğin ayları, en yeni önce.
  List<RsOzet> ciftlik(String c) =>
      aylar.where((a) => a.ciftlik == c).toList()..sort((a, b) => (b.yil * 12 + b.ay).compareTo(a.yil * 12 + a.ay));
}

/// Bir çiftliğin bir yıllık özeti: rasyon planı (kg) ve muhasebenin gerçekleşen tüketimi (kg, TL).
class RsYil {
  RsYil(this.yil, this.aylar, [this.muhasebe]);
  final int yil;
  final List<RsOzet> aylar;
  final CiftlikRaporTam? muhasebe;

  int get aySayisi => aylar.length;
  double get planKg => aylar.fold(0.0, (t, a) => t + a.gunlukKg * a.gunSayisi);
  double get ortHayvan => aylar.isEmpty ? 0 : aylar.fold(0.0, (t, a) => t + a.hayvan) / aylar.length;

  /// Muhasebe kaydı olan aylar: (ay özeti, gerçekleşen).
  List<(RsOzet, RsGerceklesen)> get gerceklesen => [
        for (final a in aylar)
          if (muhasebeAyi(muhasebe, a.ciftlik, a.yil, a.ay) case final g?) (a, g),
      ];
  double get gercekKg => gerceklesen.fold(0.0, (t, x) => t + x.$2.kg);
  double get gercekTl => gerceklesen.fold(0.0, (t, x) => t + x.$2.tl);

  /// Hayvan-gün başına gerçekleşen yem maliyeti (yalnızca muhasebe kaydı olan aylar).
  double? get basGunlukTl {
    final hg = gerceklesen.fold(0.0, (t, x) => t + x.$1.hayvan * x.$1.gunSayisi);
    return hg == 0 ? null : gercekTl / hg;
  }

  /// Muhasebe kaydı olan aylarda planın gerçekleşenden farkı (%; eksi = gerçekleşen plandan fazla).
  double? get planFarkOrani {
    final plan = gerceklesen.fold(0.0, (t, x) => t + x.$1.gunlukKg * x.$1.gunSayisi);
    return gercekKg == 0 ? null : (plan - gercekKg) / gercekKg * 100;
  }
}

/// Çiftliğin yılları, en yeni önce.
List<RsYil> rasyonYillari(List<RsOzet> aylar, [CiftlikRaporTam? muhasebe]) {
  final y = {for (final a in aylar) a.yil}.toList()..sort((a, b) => b.compareTo(a));
  return [for (final x in y) RsYil(x, aylar.where((a) => a.yil == x).toList(), muhasebe)];
}

/// Bir karşılaştırma satırı: ölçü, rasyon değeri, karşı kaynak değeri.
class RsKarsilastirma {
  const RsKarsilastirma(this.olcu, this.rasyon, this.karsi, {this.birim = ''});
  final String olcu, birim;
  final double rasyon;
  final double? karsi;
  double? get fark => karsi == null ? null : rasyon - karsi!;
  double? get oran => karsi == null || karsi == 0 ? null : (rasyon - karsi!) / karsi! * 100;
}

/// Muhasebe (Çiftlik Raporları) yem tüketimi: üretim yeri ve ay için besi-düve + duran varlık (sağmal) tüketimi.
List<CrTuketim> muhasebeYemi(CiftlikRaporTam r, String ciftlik, int yil, int ay) {
  final uy = rsUretimYeri[ciftlik];
  if (uy == null) return const [];
  return [
    for (final t in [...r.yem, ...r.duranVarlik])
      if (t.yil == yil && t.ay == ay && (t.uy == uy || t.uy.startsWith('$uy ') || t.uy.startsWith('$uy-'))) t,
  ];
}

/// Hammadde bazında rasyon (aylık tahmini kg) ile muhasebe tüketimi (kg).
List<(String, double, double?, double?)> hammaddeMutabakati(RsAy a, List<CrTuketim> muh) {
  final m = <String, (double, double)>{};
  for (final t in muh) {
    final k = rasyonAnahtari(t.malzeme);
    final o = m[k];
    m[k] = ((o?.$1 ?? 0) + t.miktar, (o?.$2 ?? 0) + t.tutar);
  }
  final h = a.hammaddeler;
  final anahtarlar = {...h.keys, ...m.keys}.toList()..sort();
  return [
    for (final k in anahtarlar)
      (h[k]?.$1 ?? muh.firstWhere((t) => rasyonAnahtari(t.malzeme) == k).malzeme, (h[k]?.$2 ?? 0) * a.gunSayisi, m[k]?.$1, m[k]?.$2),
  ];
}

/// Rasyon dosyalarındaki birim fiyatlar kullanılmaz (karar, 03.12.2026: dosyalara fiyatlar yanlış girilmiş; dosyadan
/// yalnızca tüketim kg miktarları alınır). Maliyet, muhasebe yem tüketim kaydının (besi-düve + duran varlık) o çiftlik ve
/// ayki ortalama birim fiyatıyla (tutar ÷ miktar) hesaplanır. O ay kayıt yoksa aynı çiftliğin en yakın önceki ayı (en çok
/// 6 ay), o da yoksa aynı ay diğer çiftliklerin ortalaması kullanılır; fiyatın kaynağı her kalemde gösterilir.
class RsFiyat {
  const RsFiyat(this.fiyat, this.kaynak);
  final double fiyat;
  final String kaynak;
}

final _kgDisi = RegExp(r'^(adt|adet|ad|lt|l|litre|pk|paket|st|ton)$', caseSensitive: false);

Map<String, (double, double)> _muhasebeKgTl(Iterable<CrTuketim> l) {
  final m = <String, (double, double)>{};
  for (final t in l) {
    if (t.miktar <= 0 || _kgDisi.hasMatch(t.ek.trim())) continue;
    final k = rasyonAnahtari(t.malzeme);
    final o = m[k];
    m[k] = ((o?.$1 ?? 0) + t.miktar, (o?.$2 ?? 0) + t.tutar);
  }
  return m;
}

/// Hammadde anahtarı → muhasebe ortalama birim fiyatı ve kaynağı.
Map<String, RsFiyat> muhasebeFiyatlari(CiftlikRaporTam r, String ciftlik, int yil, int ay) {
  final sonuc = <String, RsFiyat>{};
  void ekle(Iterable<CrTuketim> l, String kaynak) {
    _muhasebeKgTl(l).forEach((k, v) {
      if (!sonuc.containsKey(k) && v.$1 > 0 && v.$2 > 0) sonuc[k] = RsFiyat(v.$2 / v.$1, kaynak);
    });
  }

  for (var geri = 0; geri <= 6; geri++) {
    final d = DateTime(yil, ay - geri);
    ekle(muhasebeYemi(r, ciftlik, d.year, d.month), geri == 0 ? 'muhasebe ${rsAyAdlari[d.month - 1]} ${d.year}' : 'muhasebe ${rsAyAdlari[d.month - 1]} ${d.year} (son kayıt)');
  }
  for (final c in rsUretimYeri.keys) {
    if (c != ciftlik) ekle(muhasebeYemi(r, c, yil, ay), 'muhasebe ${rsAyAdlari[ay - 1]} $yil, $c');
  }
  return sonuc;
}

/// Bir ayın rasyonunun muhasebe fiyatlarıyla maliyeti.
class RsMaliyet {
  RsMaliyet(this.ay, this.fiyatlar);
  final RsAy ay;
  final Map<String, RsFiyat> fiyatlar;

  RsFiyat? fiyat(RsKalem k) => fiyatlar[k.anahtar];
  double kalemGunlukTl(RsKalem k) => k.gunlukKg * (fiyat(k)?.fiyat ?? 0);
  double kalemBasTl(RsKalem k) => k.miktar * (fiyat(k)?.fiyat ?? 0);
  double grupGunlukTl(RsGrup g) => g.kalemler.fold(0.0, (t, k) => t + kalemGunlukTl(k));
  double grupBasTl(RsGrup g) => g.kalemler.fold(0.0, (t, k) => t + kalemBasTl(k));
  double get gunlukTl => ay.gruplar.fold(0.0, (t, g) => t + grupGunlukTl(g));
  double get aylikTl => gunlukTl * ay.gunSayisi;
  double? get basGunlukTl => ay.hayvan == 0 ? null : gunlukTl / ay.hayvan;

  /// Muhasebede fiyatı bulunamayan hammaddeler (maliyete katılmaz).
  List<String> get fiyatsiz => {
        for (final g in ay.gruplar)
          for (final k in g.kalemler)
            if (fiyat(k) == null) k.ad,
      }.toList();
}

RsMaliyet rasyonMaliyeti(RsAy a, CiftlikRaporTam? muhasebe) =>
    RsMaliyet(a, muhasebe == null ? const {} : muhasebeFiyatlari(muhasebe, a.ciftlik, a.yil, a.ay));

/// Ay bazında rasyon planı (kg) ile muhasebenin gerçekleşen tüketimi (kg, TL).
class RsGerceklesen {
  const RsGerceklesen(this.kg, this.tl);
  final double kg, tl;
}

RsGerceklesen? muhasebeAyi(CiftlikRaporTam? r, String ciftlik, int yil, int ay) {
  if (r == null) return null;
  final l = muhasebeYemi(r, ciftlik, yil, ay);
  if (l.isEmpty) return null;
  final kg = l.where((t) => !_kgDisi.hasMatch(t.ek.trim())).fold(0.0, (t, x) => t + x.miktar);
  return RsGerceklesen(kg, l.fold(0.0, (t, x) => t + x.tutar));
}

/// Rasyonun Maliyet Takip, muhasebe ve Sürü Envanteri ile karşılaştırması (bir çiftlik, bir ay).
List<RsKarsilastirma> rasyonKarsilastir(RsAy a, {MaliyetTakip? mt, CiftlikRaporTam? muhasebe, SuruEnvanteri? suru}) {
  final l = <RsKarsilastirma>[];
  final h = mt?.hayvan.where((x) => x.ciftlik == a.ciftlik && x.yil == a.yil && x.ay == a.ay).firstOrNull;
  if (h != null) {
    l.add(RsKarsilastirma('Aylık yem gideri — Maliyet Takip', rasyonMaliyeti(a, muhasebe).aylikTl, h.yem, birim: 'TL'));
    l.add(RsKarsilastirma('Hayvan sayısı — Maliyet Takip', a.hayvan, h.hayvan, birim: 'baş'));
  }
  if (muhasebe != null) {
    final m = muhasebeYemi(muhasebe, a.ciftlik, a.yil, a.ay);
    if (m.isNotEmpty) {
      // Duran varlık satırlarında "ek" ölçü birimidir; kilogram dışındaki birimler (adet, litre…) kg toplamına katılmaz.
      final kgDisi = RegExp(r'^(adt|adet|ad|lt|l|litre|pk|paket|st|ton)$', caseSensitive: false);
      final kg = m.where((t) => !kgDisi.hasMatch(t.ek.trim()));
      l.add(RsKarsilastirma('Aylık yem tüketimi — muhasebe', a.aylikKg, kg.fold<double>(0, (t, x) => t + x.miktar), birim: 'kg'));
      l.add(RsKarsilastirma('Aylık yem tutarı — muhasebe', rasyonMaliyeti(a, muhasebe).aylikTl, m.fold<double>(0, (t, x) => t + x.tutar), birim: 'TL'));
    }
  }
  if (suru != null) {
    final d = suru.ciftlik(a.ciftlik).where((x) => x.tarih != null && x.tarih!.year == a.yil && x.tarih!.month == a.ay).firstOrNull;
    if (d != null) l.add(RsKarsilastirma('Hayvan sayısı — SAP envanteri (${d.tarih!.day}.${d.tarih!.month})', a.hayvan, d.toplam.toDouble(), birim: 'baş'));
  }
  return l;
}

/// Aynı ayda aynı hammaddenin çiftlikler arasında farklı birim fiyatla hesaplanması (≥ %25 fark).
List<String> fiyatTutarsizliklari(Rasyonlar r) {
  final l = <String>[];
  final donemler = {for (final a in r.aylar) a.yil * 100 + a.ay};
  for (final d in donemler) {
    final aylar = r.aylar.where((a) => a.yil * 100 + a.ay == d).toList();
    if (aylar.length < 2) continue;
    final f = <String, List<(String, double, String)>>{};
    for (final a in aylar) {
      a.birimFiyatlar.forEach((k, v) {
        if (v.$2 > 0) f.putIfAbsent(k, () => []).add((a.ciftlik, v.$2, v.$1));
      });
    }
    f.forEach((k, v) {
      if (v.length < 2) return;
      final mn = v.map((x) => x.$2).reduce((a, b) => a < b ? a : b), mx = v.map((x) => x.$2).reduce((a, b) => a > b ? a : b);
      if (mn > 0 && mx / mn >= 1.25) {
        l.add('${aylar.first.donem} — ${v.first.$3}: ${v.map((x) => '${x.$1} ${x.$2.toStringAsFixed(2).replaceAll('.', ',')} TL').join(', ')}');
      }
    });
  }
  return l;
}


// ---------------------------------------------------------------------------------------------------------------------
// Ahır yerleşkesi: dosyadaki şema sayfası (birleştirilmiş hücrelerden bölmeler) ve rasyon dağıtımının bölmelere eşlenmesi.

/// Şemadaki bir bölme: r, c satır / sütun (0 tabanlı), rs, cs yükseklik / genişlik (hücre).
typedef RsKutu = ({String ad, int r, int c, int rs, int cs});

class RsYerleske {
  RsYerleske.json(Map<String, dynamic> j)
      : sayfa = '${j['sayfa'] ?? ''}',
        satir = _n(j['satir']).toInt(),
        sutun = _n(j['sutun']).toInt(),
        kutular = [
          for (final x in (j['kutular'] as List? ?? const []))
            if (x is Map)
              (ad: '${x['ad'] ?? ''}'.trim(), r: _n(x['r']).toInt(), c: _n(x['c']).toInt(), rs: _n(x['rs']).toInt(), cs: _n(x['cs']).toInt()),
        ],
        notlar = [
          for (final x in (j['notlar'] as List? ?? const []))
            if (x is Map) (ad: '${x['ad'] ?? ''}'.trim(), r: _n(x['r']).toInt(), c: _n(x['c']).toInt()),
        ],
        silaj = [
          for (final x in (j['silaj'] as List? ?? const []))
            if (x is Map) (ad: '${x['ad'] ?? ''}'.trim(), miktar: _n(x['miktar']), tur: '${x['tur'] ?? ''}'.trim()),
        ],
        cizim = j['cizim'] is Map<String, dynamic> && (j['cizim'] as Map)['sut'] is List ? RsCizim.json(j['cizim'] as Map<String, dynamic>) : null;
  final String sayfa;
  final int satir, sutun;
  final List<RsKutu> kutular;

  /// Sayfanın birebir çizimi (kenarlık, renk, yazı); sunucu okuyamadıysa null.
  final RsCizim? cizim;

  /// Bina tarafları: kenarındaki "AHIR 3 SAĞ" gibi yazıların, binanın o tarafındaki bölmelerle birleştirilmiş hali.
  late final List<RsBolme> bolmeler = rsBolmeler(kutular);
  final List<({String ad, int r, int c})> notlar;
  final List<({String ad, double miktar, String tur})> silaj;
}

/// Ahır adının parçaları: "YARI AÇIK AHIR 5 - SOL", "AÇIK AHIR 4 SAĞ 2", "AHIR 4 SOL 1-2", "PADOKS SAĞ 1".
/// Veteriner kayıtlarındaki kısaltılmış konumlar yerleşke adlarına çevrilir:
/// "A-5 SOL" / "A5 SOL" → ahır 5 sol · "A.A. 4 SOL 3" → yarı açık 4 sol (ahır 3 tarafındaki köşe) · "Y.A. 2 SAĞ" → yarı açık 2 sağ ·
/// "A2 SOL1 TOPALLAR" → ahır 2 sol 1 (topallar). Taraftan sonraki sayı köşe / bölme ayrımıdır; şemada ayrı çizilmemişse
/// hayvan binanın o tarafına işlenir.
String veterinerKonumu(String ad) {
  // _ascii noktalama işaretlerini boşluğa çevirir: "A-5 SOL" → "a 5 sol", "A.A. 4 SOL 3" → "a a 4 sol 3".
  var a = ' ${_ascii(ad)} ';
  // İşletme kullanımı (Şekersüt): "A.A. 4" = yarı açık 4. Taraftan sonraki sayı, bölmenin hangi köşede olduğunu gösterir
  // ("A.A. 4 SOL 3": yarı açık 4 solun ahır 3 sol tarafındaki köşesi; "A2 SOL1": ahır 2 sol 1, ahır 3 sağ tarafındaki köşe).
  a = a.replaceAll(RegExp(r' y a ?(?=\d)'), ' yari acik ');
  a = a.replaceAll(RegExp(r' a a ?(?=\d)'), ' yari acik ');
  a = a.replaceAll(RegExp(r' a ?(?=\d)'), ' ahir ');
  a = a.replaceAllMapped(RegExp(r'(sag|sol)(\d)'), (m) => '${m[1]} ${m[2]}');
  return a.replaceAll(RegExp(r'\s+'), ' ').trim();
}

class _AhirAdi {
  _AhirAdi(String ad) {
    final t = veterinerKonumu(ad).split(' ').where((x) => x.isNotEmpty).toList();
    yari = t.contains('yari');
    acik = t.contains('acik');
    eski = t.contains('eski');
    ahir = t.contains('ahir');
    final kok = <String>[], ek = <String>[];
    for (final x in t) {
      if (x == 'sag' || x == 'sol') {
        if (yon == null) {
          yon = x;
          continue;
        }
      }
      if (RegExp(r'^\d+$').hasMatch(x)) {
        if (yon == null && no == null) {
          no = x;
        } else if (yon != null) {
          ek.add(x);
        }
        continue;
      }
      if (const {'yari', 'acik', 'eski', 'ahir'}.contains(x)) continue;
      kok.add(x);
    }
    this.kok = kok.join(' ');
    this.ek = ek.join(' ');
  }
  late final bool yari, acik, eski, ahir;
  String? no, yon;
  late final String kok, ek;
}

/// Yerleşke sayfasının birebir çizimi (piksel; A1'in sol üst köşesi 0,0).
class RsCizim {
  RsCizim.json(Map<String, dynamic> j)
      : sut = [for (final x in (j['sut'] as List? ?? const [])) _n(x)],
        sat = [for (final x in (j['sat'] as List? ?? const [])) _n(x)],
        cizgiler = [
          for (final x in (j['cizgi'] as List? ?? const []))
            if (x is List && x.length >= 5) (x1: _n(x[0]), y1: _n(x[1]), x2: _n(x[2]), y2: _n(x[3]), kalinlik: _n(x[4])),
        ],
        dolgular = [
          for (final x in (j['dolgu'] as List? ?? const []))
            if (x is List && x.length >= 5) (x: _n(x[0]), y: _n(x[1]), w: _n(x[2]), h: _n(x[3]), renk: int.tryParse('${x[4]}', radix: 16) ?? 0xFFFFFF),
        ],
        yazilar = [
          for (final x in (j['yazi'] as List? ?? const []))
            if (x is List && x.length >= 9)
              (x: _n(x[0]), y: _n(x[1]), w: _n(x[2]), h: _n(x[3]), metin: '${x[4]}', aci: _n(x[5]), dikey: _n(x[6]) == 1, boy: _n(x[7]),
                kalin: _n(x[8]) == 1, yatay: x.length > 9 ? '${x[9]}' : '', dusey: x.length > 10 ? '${x[10]}' : ''),
        ] {
    var t = 0.0;
    for (final w in sut) {
      x.add(t);
      t += w;
    }
    x.add(t);
    t = 0;
    for (final h in sat) {
      y.add(t);
      t += h;
    }
    y.add(t);
  }
  final List<double> sut, sat;
  final List<({double x1, double y1, double x2, double y2, double kalinlik})> cizgiler;
  final List<({double x, double y, double w, double h, int renk})> dolgular;
  final List<({double x, double y, double w, double h, String metin, double aci, bool dikey, double boy, bool kalin, String yatay, String dusey})> yazilar;

  /// Sütun / satır başlangıçları (piksel); son eleman toplam genişlik / yükseklik.
  final List<double> x = [], y = [];
  double get genislik => x.last;
  double get yukseklik => y.last;

  /// Hücre aralığının piksel dikdörtgeni (r, c 0 tabanlı).
  ({double x, double y, double w, double h}) alan(int r, int c, int rs, int cs) {
    double px(int i) => x[i.clamp(0, x.length - 1)];
    double py(int i) => y[i.clamp(0, y.length - 1)];
    return (x: px(c), y: py(r), w: px(c + cs) - px(c), h: py(r + rs) - py(r));
  }
}

/// Haritada çizilen bölüm: bir binanın sağ / sol tarafı (birden çok iç bölmeyle) ya da tek başına bir bölme.
class RsBolme {
  RsBolme(this.ad, this.icerik, this.parcalar)
      : r = parcalar.map((k) => k.r).reduce((a, b) => a < b ? a : b),
        c = parcalar.map((k) => k.c).reduce((a, b) => a < b ? a : b),
        rs = parcalar.map((k) => k.r + k.rs).reduce((a, b) => a > b ? a : b) - parcalar.map((k) => k.r).reduce((a, b) => a < b ? a : b),
        cs = parcalar.map((k) => k.c + k.cs).reduce((a, b) => a > b ? a : b) - parcalar.map((k) => k.c).reduce((a, b) => a < b ? a : b);
  final String ad;

  /// İç bölmelerde yazan içerik (GEBE DÜVELER, REVİR …).
  final List<String> icerik;
  final List<RsKutu> parcalar;
  final int r, c, rs, cs;
  RsKutu get kutu => (ad: ad, r: r, c: c, rs: rs, cs: cs);
}

/// Şemadaki taraf yazıları: "AHIR 3 SAĞ" ve "AHIR 3 SOL" gibi bir binanın iki kenarına yazılmış adlar ayrı bina değildir;
/// binanın o tarafındaki iç bölmeleri adlandırır. Yazının hangi yandaki bölmeleri kapsadığı, aynı binanın karşı taraf
/// yazısının bulunduğu yöne göre belirlenir (karşı taraf yoksa, yanında taraf adı taşımayan bölme olan yöne göre).
/// Kendi içinde taraf adı yazan bölmeler (AHIR 1 sol / AHIR 1 sağ) olduğu gibi kalır.
List<RsBolme> rsBolmeler(List<RsKutu> kutular) {
  final p = [for (final k in kutular) k.ad.isEmpty ? null : _AhirAdi(k.ad)];
  bool tarafli(int i) => p[i]?.yon != null;
  bool ortusur(RsKutu a, RsKutu b) => a.r < b.r + b.rs && b.r < a.r + a.rs;
  String bina(_AhirAdi x) => '${x.yari}|${x.acik}|${x.ahir}|${x.eski}|${x.no}|${x.kok}';
  final sahip = <int, int>{}; // iç bölme → taraf yazısı
  final yazilar = <int>[];
  for (var i = 0; i < kutular.length; i++) {
    if (!tarafli(i)) continue;
    final k = kutular[i];
    final karsi = [
      for (var j = 0; j < kutular.length; j++)
        if (j != i && tarafli(j) && p[j]!.yon != p[i]!.yon && bina(p[j]!) == bina(p[i]!) && ortusur(kutular[j], k)) j,
    ];
    final yonler = karsi.isEmpty ? [-1, 1] : [kutular[karsi.first].c < k.c ? -1 : 1];
    for (final y in yonler) {
      final kom = [
        for (var j = 0; j < kutular.length; j++)
          if (j != i && !tarafli(j) && ortusur(kutular[j], k) && (y < 0 ? kutular[j].c + kutular[j].cs == k.c : kutular[j].c == k.c + k.cs)) j,
      ];
      if (kom.isEmpty) continue;
      yazilar.add(i);
      for (final j in kom) {
        sahip.putIfAbsent(j, () => i);
      }
      break;
    }
  }
  final l = <RsBolme>[];
  for (final i in yazilar) {
    final ic = [for (final e in sahip.entries) if (e.value == i) e.key];
    if (ic.isEmpty) continue;
    l.add(RsBolme(kutular[i].ad, [for (final j in ic) if (kutular[j].ad.isNotEmpty) kutular[j].ad].toSet().toList(), [for (final j in ic) kutular[j]]));
  }
  for (var i = 0; i < kutular.length; i++) {
    if (yazilar.contains(i) || sahip.containsKey(i)) continue;
    l.add(RsBolme(kutular[i].ad, const [], [kutular[i]]));
  }
  return l;
}

/// Rasyon dosyasındaki dağıtım noktasını (ahır adı) şemadaki bölmeye eşler; bulunamazsa -1.
/// Hayvan cinsi (grup adından): Sağmal, Düve, Besi, Buzağı; tanınmayan Sınıflandırılmamış.
String rsCins(String grupAdi) {
  final a = _ascii(grupAdi);
  if (RegExp(r'buzagi|kulube|iglo|mama|7 aydan|sosyal').hasMatch(a)) return 'Buzağı';
  if (RegExp(r'verim|close|sagmal|kuru donem|inek').hasMatch(a)) return 'Sağmal';
  if (RegExp(r'duve').hasMatch(a)) return 'Düve';
  if (RegExp(r'besi|dana|ithal|tosun').hasMatch(a)) return 'Besi';
  return 'Sınıflandırılmamış';
}

const rsCinsSirasi = ['Sağmal', 'Düve', 'Besi', 'Buzağı', 'Sınıflandırılmamış'];

/// Kurallar (dosyadaki adlandırmaya göre): "AHIR 5 SOL" kapalı ahır yoksa yarı açık "AHIR 5 - SOL" (sağmal) bölmesi;
/// "AÇIK AHIR 5 SAĞ 1" yarı açık "5 SAĞ" (besi) bölmesi; alt bölme numarası ("SOL 3", "SOL 1-2") varsa önce o aranır.
/// Numarasız adlar (PADOKS) bölme adının kendisiyle eşlenir. Tahmin yapılmaz: uyan bölme yoksa eşlenmez.
int rsAhirEsle(String ad, List<RsKutu> kutular) {
  final a = _AhirAdi(ad);
  final p = [for (final k in kutular) k.ad.isEmpty ? null : _AhirAdi(k.ad)];
  // Harf sırası karışmış yazımlar (PADOSK / PADOKS) aynı ad sayılır.
  String harfler(String x) => (x.replaceAll(' ', '').split('')..sort()).join();
  if (a.no == null) {
    if (a.kok.isEmpty) return -1;
    for (var i = 0; i < p.length; i++) {
      if (p[i] != null && p[i]!.no == null && (p[i]!.kok == a.kok || harfler(p[i]!.kok) == harfler(a.kok))) return i;
    }
    return -1;
  }
  final ayni = [
    for (var i = 0; i < p.length; i++)
      if (p[i] != null && !p[i]!.eski && p[i]!.no == a.no && p[i]!.yon == a.yon) i,
  ];
  // "AÇIK AHIR 1" şemada açık / yarı açık olarak ayrı çizilmemişse aynı numaralı ahır bölmesidir (ör. AHIR 1 sol / sağ).
  final turler = a.acik
      ? [(int i) => p[i]!.acik && !p[i]!.ahir, (int i) => p[i]!.acik, (int i) => !p[i]!.acik]
      : [(int i) => !p[i]!.acik, (int i) => p[i]!.yari && p[i]!.ahir];
  for (final uy in turler) {
    final l = ayni.where(uy).toList();
    if (l.isEmpty) continue;
    if (a.ek.isNotEmpty) {
      for (final i in l) {
        if (p[i]!.ek == a.ek) return i;
      }
      for (final i in l) {
        if (p[i]!.ek.split(' ').contains(a.ek)) return i;
      }
    }
    for (final i in l) {
      if (p[i]!.ek.isEmpty) return i;
    }
    if (l.length == 1 && a.ek.isEmpty) return l.first;
    return -1;
  }
  return -1;
}

/// Bir bölmeye düşen rasyon dağıtımı: grup, dosyadaki ahır adı, hayvan, günlük kg ve muhasebe fiyatıyla günlük TL.
typedef RsBolmeYuku = ({RsGrup grup, String ahir, double hayvan, double yemlenen, double gunlukKg, double ogundeKg, double gunlukTl});

class RsYerleskeYuku {
  RsYerleskeYuku(this.bolmeler, this.eslenmeyen);

  /// Bölüm sırası (yerleske.bolmeler indeksi) → yükler.
  final Map<int, List<RsBolmeYuku>> bolmeler;

  /// Şemada yeri bulunamayan dağıtım noktaları.
  final List<RsBolmeYuku> eslenmeyen;

  double get eslenenKg => bolmeler.values.expand((l) => l).fold(0.0, (t, y) => t + y.gunlukKg);
}

RsYerleskeYuku rsYerleskeYuku(RsAy a, RsMaliyet m) {
  final y = a.yerleske;
  final b = <int, List<RsBolmeYuku>>{}, e = <RsBolmeYuku>[];
  if (y == null) return RsYerleskeYuku(b, e);
  final kutular = [for (final x in y.bolmeler) x.kutu];
  for (final g in a.gruplar) {
    final kgTl = g.basKg > 0 ? m.grupBasTl(g) / g.basKg : 0.0;
    for (final h in g.ahirlar) {
      if (h.hayvan <= 0 && h.gunlukKg <= 0) continue;
      final yk = (grup: g, ahir: h.ad, hayvan: h.hayvan, yemlenen: h.yemlenen, gunlukKg: h.gunlukKg, ogundeKg: h.ogundeKg, gunlukTl: h.gunlukKg * kgTl);
      final i = rsAhirEsle(h.ad, kutular);
      if (i < 0) {
        e.add(yk);
      } else {
        (b[i] ??= []).add(yk);
      }
    }
  }
  return RsYerleskeYuku(b, e);
}

/// Silaj çukurlarındaki kayıtlı mısır silajının rasyondaki günlük mısır silajı tüketimine göre yetme süresi (gün).
/// Çukur miktarı ton kabul edilir (dosyada birim yazmıyor). Tüketim yoksa null.
double? rsSilajYetmeGunu(RsAy a) {
  final y = a.yerleske;
  if (y == null) return null;
  final ton = y.silaj.where((s) => _ascii(s.tur).contains('misir')).fold(0.0, (t, s) => t + s.miktar);
  final kg = a.gruplar.expand((g) => g.kalemler).where((k) => k.anahtar == 'mısır silajı').fold(0.0, (t, k) => t + k.gunlukKg);
  if (ton <= 0 || kg <= 0) return null;
  return ton * 1000 / kg;
}


// ---------------------------------------------------------------------------------------------------------------------
// Yem tüketimi dosyaları: maliyetin miktar kaynağı. Fiyat muhasebeden (aynı ay ortalaması, yoksa en yakın önceki ay).

class YtKalem {
  YtKalem.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        anahtar = rasyonAnahtari('${j['ad'] ?? ''}'),
        basKg = _n(j['basKg']),
        gunlukKg = _n(j['gunlukKg']),
        aylikKg = _n(j['aylikKg']);
  final String ad, anahtar;
  final double basKg, gunlukKg, aylikKg;
}

class YtGrup {
  YtGrup.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        hayvan = _n(j['hayvan']),
        kalemler = [for (final x in (j['kalemler'] as List? ?? const [])) if (x is Map<String, dynamic>) YtKalem.json(x)];
  final String ad;
  final double hayvan;
  final List<YtKalem> kalemler;
  double get aylikKg => kalemler.fold(0.0, (t, k) => t + k.aylikKg);
}

/// "rasyon": rasyona göre tüketim · "sistem": fire ve sayım farkları dahil (SAP'ye işlenen) tüketim.
class YtBlok {
  YtBlok.json(Map<String, dynamic> j)
      : tur = '${j['tur'] ?? 'rasyon'}',
        gun = _n(j['gun']).toInt(),
        hesapGun = _n(j['hesapGun']).toInt(),
        gruplar = [for (final x in (j['gruplar'] as List? ?? const [])) if (x is Map<String, dynamic>) YtGrup.json(x)];
  final String tur;
  final int gun, hesapGun;
  final List<YtGrup> gruplar;
  double get aylikKg => gruplar.fold(0.0, (t, g) => t + g.aylikKg);
  double get hayvan => gruplar.fold(0.0, (t, g) => t + g.hayvan);

  /// Hammadde anahtarı → (görünen ad, aylık kg).
  Map<String, (String, double)> get hammaddeler {
    final m = <String, (String, double)>{};
    for (final g in gruplar) {
      for (final k in g.kalemler) {
        m[k.anahtar] = (m[k.anahtar]?.$1 ?? k.ad, (m[k.anahtar]?.$2 ?? 0) + k.aylikKg);
      }
    }
    return m;
  }
}

class YtAy {
  YtAy.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        ciftlik = '${j['ciftlik'] ?? ''}',
        yil = _n(j['yil']).toInt(),
        ay = _n(j['ay']).toInt(),
        bloklar = [for (final x in (j['bloklar'] as List? ?? const [])) if (x is Map<String, dynamic>) YtBlok.json(x)],
        uyarilar = [for (final x in (j['uyarilar'] as List? ?? const [])) '$x'],
        kupe = j['kupe'] is Map<String, dynamic> ? YtKupe.json(j['kupe'] as Map<String, dynamic>) : null;
  final String ad, ciftlik;
  final int yil, ay;
  final List<YtBlok> bloklar;
  final List<String> uyarilar;

  /// Grup küpe listelerinin SAP envanteriyle eşleştirmesi (yalnızca sayılar; küpe numarası gelmez).
  final YtKupe? kupe;

  String get donem => '${rsAyAdlari[(ay - 1).clamp(0, 11)]} $yil';
  int get gunSayisi => DateTime(yil, ay + 1, 0).day;
  YtBlok? get rasyon => bloklar.where((b) => b.tur == 'rasyon').firstOrNull;
  YtBlok? get sistem => bloklar.where((b) => b.tur == 'sistem').firstOrNull;

  /// Maliyete esas tablo: sistem tüketimi (SAP'ye işlenen); yoksa rasyona göre tüketim.
  YtBlok? get esas => sistem ?? rasyon;
}

Map<String, double> _sayilar(Object? v) =>
    v is Map ? {for (final e in v.entries) '${e.key}': _n(e.value)} : const {};

/// Yem tüketimi dosyasındaki bir grubun küpe listesinin SAP envanterindeki karşılığı.
class YtKupeGrup {
  YtKupeGrup.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        liste = _n(j['liste']).toInt(),
        bulunan = _n(j['bulunan']).toInt(),
        cikmis = _n(j['cikmis']).toInt(),
        bulunamayan = _n(j['bulunamayan']).toInt(),
        mukerrer = _n(j['mukerrer']).toInt(),
        sinif = _sayilar(j['sinif']);
  final String ad;
  final int liste, bulunan, cikmis, bulunamayan, mukerrer;

  /// "CİNS|CİNSİYET|MENŞEİ|IRK" → baş.
  final Map<String, double> sinif;

  /// Sınıflar, büyükten küçüğe.
  List<MapEntry<String, double>> get sirali => sinif.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

class YtKupe {
  YtKupe.json(Map<String, dynamic> j)
      : sapTarih = DateTime.tryParse('${j['sapTarih'] ?? ''}'),
        sapAd = '${j['sapAd'] ?? ''}',
        sapYok = j['sapYok'] == true,
        hata = '${j['hata'] ?? ''}',
        yok = '${j['yok'] ?? ''}',
        sapToplam = _n(j['sapToplam']).toInt(),
        grupsuzToplam = _n(j['grupsuzToplam']).toInt(),
        grupsuz = _sayilar(j['grupsuz']),
        gruplar = [for (final x in (j['gruplar'] as List? ?? const [])) if (x is Map<String, dynamic>) YtKupeGrup.json(x)],
        saglik = j['saglik'] is Map<String, dynamic> ? YtSaglik.json(j['saglik'] as Map<String, dynamic>) : null;
  final YtSaglik? saglik;
  final DateTime? sapTarih;
  final String sapAd, hata, yok;
  final bool sapYok;
  final int sapToplam, grupsuzToplam;
  final Map<String, double> grupsuz;
  final List<YtKupeGrup> gruplar;

  int get liste => gruplar.fold(0, (t, g) => t + g.liste);
  int get bulunan => gruplar.fold(0, (t, g) => t + g.bulunan);
  int get cikmis => gruplar.fold(0, (t, g) => t + g.cikmis);
  int get bulunamayan => gruplar.fold(0, (t, g) => t + g.bulunamayan);
  int get mukerrer => gruplar.fold(0, (t, g) => t + g.mukerrer);
}

Map<String, Map<String, double>> _ikiDuzey(Object? v) =>
    v is Map ? {for (final e in v.entries) '${e.key}': _sayilar(e.value)} : const {};

/// Veteriner kayıtlarından çıkarılan ay sonu fizyolojik dönemi ve rasyon grubu uyumu.
class YtDonem {
  YtDonem.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}',
        etiket = '${j['etiket'] ?? ''}',
        toplam = _n(j['toplam']).toInt(),
        uygun = _n(j['uygun']).toInt(),
        beklenen = [for (final x in (j['beklenen'] as List? ?? const [])) '$x'],
        gruplar = _sayilar(j['gruplar']);
  final String ad, etiket;
  final int toplam, uygun;

  /// Bu dönemdeki hayvanın bulunması gereken grup(lar); boşsa dosyada uygun grup yok ya da yalnızca bilgi amaçlı.
  final List<String> beklenen;
  final Map<String, double> gruplar;

  bool uygunMu(String grup) =>
      beklenen.contains(grup) || (ad == 'sagmal' && beklenen.isNotEmpty && const {'sagmal', 'yuksek', 'orta', 'fresh'}.contains(ytSinif(grup)));
}

/// Sürü sağlığı ve beslenme entegrasyonu (yalnızca sayılar).
class YtSaglik {
  YtSaglik.json(Map<String, dynamic> j)
      : tarih = DateTime.tryParse('${j['tarih'] ?? ''}'),
        hata = '${j['hata'] ?? ''}',
        gebelikSuresi = _n(j['gebelikSuresi']).toInt(),
        gebelikOrnek = _n(j['gebelikOrnek']).toInt(),
        kayitli = _n(j['kayitli']).toInt(),
        kayitsiz = _n(j['kayitsiz']).toInt(),
        cozulmeyenTasma = _n(j['cozulmeyenTasma']).toInt(),
        donemler = [for (final x in (j['donem'] as List? ?? const [])) if (x is Map<String, dynamic>) YtDonem.json(x)],
        vaka = _ikiDuzey(j['vaka']),
        olum = _ikiDuzey(j['olum']),
        yer = _ikiDuzey(j['yer']),
        tedaviGun = _sayilar(j['tedaviGun']),
        konum = _sayilar(j['konum']),
        konumKat = _ikiDuzey(j['konumKat']),
        dogum = _sayilar(j['dogum']),
        toh = _sayilar(j['toh']),
        listeDisi = _sayilar(j['listeDisi']),
        geb = {
          if (j['geb'] is Map)
            for (final e in (j['geb'] as Map).entries)
              '${e.key}': e.value is List && (e.value as List).length == 2 ? (_n((e.value as List)[0]), _n((e.value as List)[1])) : (0.0, 0.0),
        },
        dosyalar = [for (final x in (j['dosyalar'] as List? ?? const [])) '$x'];
  final DateTime? tarih;
  final String hata;
  final int gebelikSuresi, gebelikOrnek, kayitli, kayitsiz, cozulmeyenTasma;
  final List<YtDonem> donemler;

  /// Kategori → grup → hasta hayvan · ölüm kategorisi → grup → baş · konum → dönem → baş (son bilinen yer).
  final Map<String, Map<String, double>> vaka, olum, yer;
  final Map<String, double> tedaviGun, konum, dogum, toh, listeDisi;

  /// Veteriner konumu → hastalık kategorisi → ay içinde o bölmede o kategoride tedavi gören hayvan.
  final Map<String, Map<String, double>> konumKat;

  /// Grup → (gebe, boş) muayene sonucu.
  final Map<String, (double, double)> geb;
  final List<String> dosyalar;
}

/// Grup adının sınıfı (sunucudaki ssSinif_ ile aynı kural).
String ytSinif(String ad) {
  final a = _ascii(ad);
  bool v(String d) => RegExp(d).hasMatch(a);
  if (v(r'close|yakin|transition|dogum oncesi')) return 'close';
  if (v(r'fresh|taze')) return 'fresh';
  if (v(r'revir|hasta|topal')) return 'revir';
  if (v(r'kuru')) return 'kuru';
  if (v(r'gebe ?duve')) return 'gebeduve';
  if (v(r'besi|ithal|dana|tosun|erkek')) return 'besi';
  if (v(r'duve')) return 'duve';
  if (v(r'yuksek')) return 'yuksek';
  if (v(r'orta|dusuk')) return 'orta';
  if (v(r'sagmal|verim|sagilan|inek')) return 'sagmal';
  if (v(r'buzagi|mama|kulube|iglo|sut emen')) return 'buzagi';
  return 'diger';
}

/// Küpe listesindeki grup adının yem tüketimi tablosundaki karşılığı (aynı ad, yoksa aynı sınıf).
YtGrup? ytRasyonGrubu(YtBlok? b, String ad) {
  if (b == null) return null;
  final a = _ascii(ad);
  return b.gruplar.where((g) => _ascii(g.ad) == a).firstOrNull ??
      b.gruplar.where((g) => ytSinif(g.ad) == ytSinif(ad) && ytSinif(ad) != 'diger').firstOrNull;
}

/// Hayvanın bulunması gereken grubun rasyonu ile bulunduğu grubun rasyonu arasındaki baş başı günlük fark (hammadde anahtarı → kg).
/// Pozitif: hayvan olması gerekenden az alıyor (eksik); negatif: fazla.
Map<String, double>? ytBeslenmeFarki(YtAy a, String beklenen, String bulundugu) {
  final b = a.rasyon ?? a.esas;
  final e = ytRasyonGrubu(b, beklenen), g = ytRasyonGrubu(b, bulundugu);
  if (e == null || g == null || identical(e, g)) return null;
  final m = <String, double>{};
  for (final k in e.kalemler) {
    m[k.anahtar] = (m[k.anahtar] ?? 0) + k.basKg;
  }
  for (final k in g.kalemler) {
    m[k.anahtar] = (m[k.anahtar] ?? 0) - k.basKg;
  }
  return m;
}

/// "DANA|D|Y|HOLSTEIN" → "Dana · dişi · yerli · Holstein" (SAP Cins / Cinsiyet / Menşei uyarlama tabloları).
String ytSinifAdi(String anahtar) {
  final p = anahtar.split('|');
  // Cins Türkçe küçültülür (BUZAĞI → Buzağı); ırk adı Latin harflidir (HOLSTEIN → Holstein).
  String buyuk(String x, {bool tr = false}) {
    if (x.isEmpty || x == '—') return '';
    final k = tr ? x.substring(1).replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase() : x.substring(1).toLowerCase().replaceAll('i̇', 'i');
    return x[0] + k;
  }
  String ascii(String x) => x.replaceAll('İ', 'I').replaceAll('Ş', 'S').replaceAll('Ç', 'C').replaceAll('Ğ', 'G').replaceAll('Ü', 'U').replaceAll('Ö', 'O');
  final cs = p.length > 1 ? ascii(p[1]) : '', me = p.length > 2 ? ascii(p[2]) : '';
  return [
    buyuk(p[0], tr: true),
    if (cs.startsWith('D')) 'dişi' else if (cs.startsWith('E')) 'erkek',
    if (me.startsWith('I')) 'ithal' else if (me.startsWith('Y')) 'yerli',
    if (p.length > 3 && p[3] != '—' && p[3].isNotEmpty) buyuk(p[3]),
  ].where((x) => x.isNotEmpty).join(' · ');
}

/// Yem tüketimi maliyeti: dosyadaki aylık kg × muhasebe birim fiyatı.
class YtMaliyet {
  YtMaliyet(this.ay, this.fiyatlar, this.muhasebe);
  final YtAy ay;
  final Map<String, RsFiyat> fiyatlar;

  /// Muhasebenin o ayki gerçekleşen tüketimi: hammadde anahtarı → (kg, TL).
  final Map<String, (double, double)> muhasebe;

  RsFiyat? fiyat(String anahtar) => fiyatlar[anahtar];
  double kalemTl(YtKalem k) => k.aylikKg * (fiyat(k.anahtar)?.fiyat ?? 0);
  double grupTl(YtGrup g) => g.kalemler.fold(0.0, (t, k) => t + kalemTl(k));
  double blokTl(YtBlok? b) => b == null ? 0 : b.gruplar.fold(0.0, (t, g) => t + grupTl(g));

  /// Baş başı günlük TL (grubun hayvan sayısı ve ayın gün sayısıyla).
  double? basGunlukTl(YtGrup g) => g.hayvan <= 0 ? null : grupTl(g) / g.hayvan / ay.gunSayisi;

  List<String> get fiyatsiz => {
        for (final b in ay.bloklar)
          for (final g in b.gruplar)
            for (final k in g.kalemler)
              if (fiyat(k.anahtar) == null) k.ad,
      }.toList();
}

YtMaliyet yemTuketimMaliyeti(YtAy a, CiftlikRaporTam? muh) => YtMaliyet(
      a,
      muh == null ? const {} : muhasebeFiyatlari(muh, a.ciftlik, a.yil, a.ay),
      muh == null ? const {} : _muhasebeKgTl(muhasebeYemi(muh, a.ciftlik, a.yil, a.ay)),
    );


/// Rasyondaki hayvan sayısının işletme günlük raporuyla (Hayvan_Günlük: Fethiye = Şekersüt, Erentepe = Pan-Gev) karşılaştırması.
/// Rasyon yalnızca mikserle yemlenen grupları kapsar; sütle / mama ile beslenen buzağılar genellikle rasyon dosyasında yoktur.
class RsSuruKarsilastirma {
  RsSuruKarsilastirma(this.tarih, this.satirlar);
  final DateTime tarih;

  /// (ölçü, rasyon baş, günlük rapor baş, rasyondaki günlük kg). Günlük rapora göre ihtiyaç = kg / rasyon baş × rapor baş.
  final List<(String, double, double, double)> satirlar;
}

RsSuruKarsilastirma? rsSuruKarsilastir(RsAy a, List<GunlukSatir> gunluk) {
  Suru? s(GunlukSatir g) => a.ciftlik == 'Şekersüt' ? g.fethiye : (a.ciftlik == 'Pan-Gev' ? g.erentepe : null);
  // Ayın en son dolu günü; ay içinde kayıt yoksa ay başından önceki son gün.
  final ayin = gunluk.where((g) => g.tarih.year == a.yil && g.tarih.month == a.ay && (s(g)?.toplam ?? 0) > 0).toList();
  final once = gunluk.where((g) => g.tarih.isBefore(DateTime(a.yil, a.ay)) && (s(g)?.toplam ?? 0) > 0).toList();
  final g = ayin.isNotEmpty ? ayin.last : (once.isNotEmpty ? once.last : null);
  if (g == null) return null;
  final r = s(g)!;
  bool closeUp(RsGrup x) => RegExp(r'close|kuru').hasMatch(_ascii(x.ad));
  Iterable<RsGrup> sec(List<String> c, [bool Function(RsGrup)? f]) => a.gruplar.where((x) => c.contains(rsCins(x.ad)) && (f == null || f(x)));
  (double, double) top(Iterable<RsGrup> l) => (l.fold(0.0, (t, x) => t + x.hayvan), l.fold(0.0, (t, x) => t + x.gunlukKg));
  final sg = top(sec(['Sağmal'], (x) => !closeUp(x))), ku = top(sec(['Sağmal'], closeUp)), be = top(sec(['Besi'])), ge = top(sec(['Düve', 'Buzağı']));
  return RsSuruKarsilastirma(g.tarih, [
    ('Sağmal (sağılan)', sg.$1, r.sagmal, sg.$2),
    ('Kuru gebe (close up)', ku.$1, r.kuruGebe, ku.$2),
    ('Erkek / besi', be.$1, r.erkek, be.$2),
    ('Düve ve dişi buzağı', ge.$1, r.toplam - r.sagmal - r.kuruGebe - r.erkek, ge.$2),
    ('Toplam hayvan', a.hayvan, r.toplam, a.gunlukKg),
  ]);
}


/// Rasyondaki hayvan sayılarının işletme günlük raporuyla (fethiye / erentepe şube raporları; Hayvan_Detay) grup grup
/// karşılaştırması. Raporun "dişiler" ve "erkekler" blokları sırayla okunur (ilk "toplam" dişilerin, sonraki "Toplam"
/// erkeklerin toplamıdır). Satır: (ölçü, rasyon baş, rapor baş, rapordaki kalemler, rasyondaki gruplar).
class RsSuruDetay {
  RsSuruDetay(this.tarih, this.isletme, this.satirlar);
  final DateTime tarih;
  final String isletme;
  final List<({String olcu, double rasyon, double rapor, double? sap, String raporKalem, String rasyonGrup, bool alt})> satirlar;
  SuruDokumu? sapDokum;
}

RsSuruDetay? rsSuruDetay(RsAy a, List<DetaySatir> detay, {SuruDokumu? sap}) {
  final isl = a.ciftlik == 'Şekersüt' ? 'Fethiye Şube' : (a.ciftlik == 'Pan-Gev' ? 'Erentepe Şube' : null);
  if (isl == null) return null;
  final gunler = <DateTime>{
    for (final d in detay)
      if (d.isletme == isl && _ascii(d.gosterge) == 'genel toplam' && d.deger > 0 && d.tarih.year == a.yil && d.tarih.month == a.ay) d.tarih,
  }.toList()
    ..sort();
  if (gunler.isEmpty) {
    final once = <DateTime>{
      for (final d in detay)
        if (d.isletme == isl && _ascii(d.gosterge) == 'genel toplam' && d.deger > 0 && d.tarih.isBefore(DateTime(a.yil, a.ay))) d.tarih,
    }.toList()
      ..sort();
    if (once.isEmpty) return null;
    gunler.add(once.last);
  }
  final gun = gunler.last;
  final l = [for (final d in detay) if (d.isletme == isl && d.tarih == gun) d];
  final disi = <String, double>{}, erkek = <String, double>{}, sayi = <String, double>{};
  var blok = 0; // 0: "hayvan sayisi" bölümü, 1: dişiler, 2: erkekler
  double genel = 0;
  for (final d in l) {
    final g = _ascii(d.gosterge);
    if (g == 'genel toplam') {
      genel = d.deger;
      continue;
    }
    if (_ascii(d.bolum) == 'hayvan sayisi') {
      sayi[g] = d.deger;
      continue;
    }
    if (d.bolum.trim().isNotEmpty) continue;
    if (blok == 0) blok = 1;
    if (g == 'toplam') {
      blok = blok == 1 ? 2 : 3;
      continue;
    }
    if (blok == 1) disi[g] = (disi[g] ?? 0) + d.deger;
    if (blok == 2) erkek[g] = (erkek[g] ?? 0) + d.deger;
  }
  double t(Map<String, double> m, List<String> k) => k.fold(0.0, (s, x) => s + (m[x] ?? 0));
  Iterable<RsGrup> gr(bool Function(RsGrup) f) => a.gruplar.where(f);
  double bas(Iterable<RsGrup> l) => l.fold(0.0, (s, x) => s + x.hayvan);
  String adlar(Iterable<RsGrup> l) => l.isEmpty ? 'rasyonda yok' : l.map((x) => '${x.ad} ${x.hayvan.round()}').join(', ');
  bool closeUp(RsGrup x) => RegExp(r'close|kuru').hasMatch(_ascii(x.ad));
  bool ithal(RsGrup x) => RegExp(r'ithal').hasMatch(_ascii(x.ad));
  final sagmal = gr((x) => rsCins(x.ad) == 'Sağmal' && !closeUp(x)), kuru = gr((x) => rsCins(x.ad) == 'Sağmal' && closeUp(x));
  final duve = gr((x) => rsCins(x.ad) == 'Düve'), ith = gr((x) => rsCins(x.ad) == 'Besi' && ithal(x));
  final yerli = gr((x) => rsCins(x.ad) == 'Besi' && !ithal(x)), buz = gr((x) => rsCins(x.ad) == 'Buzağı');
  final yuksek = gr((x) => RegExp(r'yuksek').hasMatch(_ascii(x.ad))), orta = gr((x) => RegExp(r'orta').hasMatch(_ascii(x.ad)));
  // Sütten kesilen buzağılar "Besi 1 küçük" rasyonuyla, holstein danalar büyük besi rasyonlarıyla beslenir (Ekim 2026 karşılaştırması).
  bool kucuk(RsGrup x) => RegExp(r'kucuk|besi 1').hasMatch(_ascii(x.ad));
  final buyuk = [for (final x in yerli) if (!kucuk(x)) x], kesilen = [for (final x in yerli) if (kucuk(x)) x];
  final duveK = ['disi dana', 'boga alti duve', 'gebe duve', 'deforme duve'];
  final sagilan = disi['sagilan hayvan sayisi'] ?? sayi['sagilan hay say'] ?? 0;
  final ithalR = t(erkek, [for (final k in erkek.keys) if (k.contains('ithal')) k]);
  final kuruBos = t(disi, ['kuru bos inek', 'kuru deforme inek']);
  double? s(List<String> c, {String? cinsiyet, String? mensei}) => sap?.say(c, cinsiyet: cinsiyet, mensei: mensei);
  final sutEmen = t(disi, ['sut emen buzagi', 'bugun dogan buzagi']) + t(erkek, ['sut emen buzagi', 'bugun dogan buzagi']);
  final kesilenR = t(disi, ['sutten kesilen buzagi']) + t(erkek, ['sutten kesilen buzagi']);
  final satirlar = <({String olcu, double rasyon, double rapor, double? sap, String raporKalem, String rasyonGrup, bool alt})>[
    (olcu: 'Sağmal (sağılan)', rasyon: bas(sagmal), rapor: sagilan, sap: null, raporKalem: 'sağılan hayvan sayısı', rasyonGrup: adlar(sagmal), alt: false),
    if (sayi.containsKey('yuksek verim'))
      (olcu: '· Yüksek verim', rasyon: bas(yuksek), rapor: sayi['yuksek verim']!, sap: null, raporKalem: 'rapor: yüksek verim', rasyonGrup: adlar(yuksek), alt: true),
    if (sayi.containsKey('orta verim') && (sayi['orta verim'] ?? 0) > 0 || orta.isNotEmpty)
      (olcu: '· Orta verim', rasyon: bas(orta), rapor: sayi['orta verim'] ?? 0, sap: null, raporKalem: 'rapor: orta verim', rasyonGrup: adlar(orta), alt: true),
    if ((sayi['antibiyotik'] ?? 0) > 0)
      (olcu: '· Antibiyotikli', rasyon: 0, rapor: sayi['antibiyotik']!, sap: null, raporKalem: 'rapor: antibiyotik', rasyonGrup: 'rasyonda ayrı grup yok', alt: true),
    (olcu: 'Kuru gebe (close up)', rasyon: bas(kuru), rapor: t(disi, ['kuru gebe inek']), sap: null, raporKalem: 'kuru gebe inek', rasyonGrup: adlar(kuru), alt: false),
    if (kuruBos > 0)
      (olcu: 'Kuru boş / deforme inek', rasyon: 0, rapor: kuruBos, sap: null, raporKalem: 'kuru boş, kuru-deforme inek', rasyonGrup: '—', alt: false),
    (olcu: 'İnek toplamı', rasyon: bas(sagmal) + bas(kuru), rapor: sagilan + t(disi, ['kuru gebe inek']) + kuruBos, sap: s(['İNEK']),
      raporKalem: 'sağılan + kuru', rasyonGrup: 'SAP: İNEK', alt: true),
    (olcu: 'Düve', rasyon: bas(duve), rapor: t(disi, duveK), sap: sap == null ? null : s(['DÜVE'])! + s(['DANA'], cinsiyet: 'D')!,
      raporKalem: 'dişi dana, boğa altı, gebe, deforme düve', rasyonGrup: '${adlar(duve)} · SAP: DÜVE + dişi DANA', alt: false),
    (olcu: 'İthal besi', rasyon: bas(ith), rapor: ithalR, sap: s(['DANA', 'TOSUN', 'BOĞA'], cinsiyet: 'E', mensei: 'I'),
      raporKalem: 'dışarıdan alınan (ithal)', rasyonGrup: '${adlar(ith)} · SAP: erkek ithal', alt: false),
    (olcu: 'Holstein dana (yerli besi)', rasyon: bas(buyuk), rapor: t(erkek, ['holstein dana']), sap: s(['DANA', 'TOSUN', 'BOĞA'], cinsiyet: 'E', mensei: 'Y'),
      raporKalem: 'erkekler: holstein dana', rasyonGrup: '${adlar(buyuk)} · SAP: erkek yerli', alt: false),
    (olcu: 'Sütten kesilen buzağı', rasyon: bas(kesilen), rapor: kesilenR, sap: null, raporKalem: 'dişi + erkek sütten kesilen', rasyonGrup: adlar(kesilen), alt: false),
    (olcu: 'Süt emen buzağı', rasyon: bas(buz), rapor: sutEmen, sap: null, raporKalem: 'dişi + erkek süt emen, bugün doğan', rasyonGrup: 'süt / mama ile beslenir', alt: false),
    (olcu: 'Buzağı toplamı', rasyon: bas(kesilen) + bas(buz), rapor: kesilenR + sutEmen, sap: s(['BUZAĞI']),
      raporKalem: 'sütten kesilen + süt emen', rasyonGrup: 'SAP: BUZAĞI', alt: true),
    (olcu: 'Toplam', rasyon: a.hayvan, rapor: genel, sap: sap?.toplam.toDouble(), raporKalem: 'genel toplam', rasyonGrup: '${a.gruplar.length} grup', alt: false),
  ];
  return RsSuruDetay(gun, isl, satirlar)..sapDokum = sap;
}


// ---------------------------------------------------------------------------------------------------------------------
// Metabolik profil analiz raporları: kan serumu değerleri laboratuvarın referans aralıklarıyla, GRUP bazında.

class MpParametre {
  MpParametre.json(Map<String, dynamic> j)
      : kod = '${j['kod'] ?? ''}',
        ad = '${j['ad'] ?? ''}',
        birim = '${j['birim'] ?? ''}',
        alt = j['alt'] == null ? null : _n(j['alt']),
        ust = j['ust'] == null ? null : _n(j['ust']);
  final String kod, ad, birim;
  final double? alt, ust;
  String get aralik => alt == null ? (ust == null ? '' : '< ${_mpSayi(ust!)}') : '${_mpSayi(alt!)}–${ust == null ? '' : _mpSayi(ust!)}';
}

String _mpSayi(double v) => (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '')).replaceAll('.', ',');

/// Metabolik profil numune grubu: numune kodunun sonundaki harf (Şekersüt, 13.11.2026 bilgisi).
/// K / O / B = sağmal grubundan küçük / orta / büyük cüsseli; harfsiz numuneler gebe grup.
String mpGrupAdi(String harf) => switch (harf.trim().toUpperCase()) {
      'K' => 'Sağmal – küçük cüsseli',
      'O' => 'Sağmal – orta cüsseli',
      'B' => 'Sağmal – büyük cüsseli',
      '—' || '' => 'Gebe grup',
      final h => '$h grubu',
    };

class MpGrup {
  MpGrup.json(Map<String, dynamic> j)
      : harf = '${j['harf'] ?? '—'}',
        n = _n(j['n']).toInt(),
        ort = _sayilar(j['ort']),
        olculen = _sayilar(j['olculen']),
        yuksek = _sayilar(j['yuksek']),
        dusuk = _sayilar(j['dusuk']);
  final String harf;
  final int n;
  final Map<String, double> ort, olculen, yuksek, dusuk;

  String get ad => mpGrupAdi(harf);

  /// Aralık dışı numune sayısı (yüksek + düşük).
  int disari(String kod) => ((yuksek[kod] ?? 0) + (dusuk[kod] ?? 0)).toInt();
}

class MpRapor {
  MpRapor.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}',
        tarih = '${j['tarih'] ?? ''}',
        raporNo = '${j['raporNo'] ?? ''}',
        ciftlik = '${j['ciftlik'] ?? ''}',
        numune = _n(j['numune']).toInt(),
        referans = [for (final x in (j['referans'] as List? ?? const [])) if (x is Map<String, dynamic>) MpParametre.json(x)],
        gruplar = [for (final x in (j['gruplar'] as List? ?? const [])) if (x is Map<String, dynamic>) MpGrup.json(x)];
  final String ad, tarih, raporNo, ciftlik;
  final int numune;
  final List<MpParametre> referans;
  final List<MpGrup> gruplar;
}


/// Satın alma şartnamesi: ürünün 1 kg'ında bulunması gereken asgari içerik (tablodaki değer; sapma payı hesaba katılmaz).
class RsSartname {
  RsSartname.json(Map<String, dynamic> j)
      : ad = '${j['ad'] ?? ''}'.trim(),
        anahtar = '${j['anahtar'] ?? ''}',
        guncelleme = '${j['guncelleme'] ?? ''}',
        kalemler = [
          for (final t in (j['tablolar'] as List? ?? const []))
            if (t is Map)
              for (final k in (t['kalemler'] as List? ?? const []))
                if (k is Map)
                  (
                    tablo: '${t['baslik'] ?? ''}'.trim(),
                    ad: '${k['ad'] ?? ''}'.trim(),
                    birim: '${k['birim'] ?? ''}'.trim(),
                    deger: '${k['deger'] ?? ''}'.trim(),
                    sayi: k['sayi'] is num ? (k['sayi'] as num).toDouble() : null,
                  ),
        ];
  final String ad, anahtar, guncelleme;
  final List<({String tablo, String ad, String birim, String deger, double? sayi})> kalemler;

  /// Hayvan başına günlük alım hesaplanabilen kalemler: birimi "…/kg" olan ve değeri sayı olanlar (ilk tablo; ek şartnameler hariç).
  List<({String ad, String birim, double sayi})> get kgBasina => [
        for (final k in kalemler)
          if (k.sayi != null && k.tablo == kalemler.first.tablo && RegExp(r'^\s*(IU|mg|g)\s*/\s*kg\s*$', caseSensitive: false).hasMatch(k.birim))
            (ad: k.ad, birim: k.birim.split('/').first.trim(), sayi: k.sayi!),
      ];
}

/// Rasyondaki miktar (kg/baş/gün) × şartname değeri (birim/kg): hayvan başına günlük alım, okunur birimle.
(double, String) sartnameGunluk(double kgBas, double deger, String birim) {
  var v = kgBas * deger, b = birim;
  if (b.toLowerCase() == 'mg' && v >= 1000) {
    v /= 1000;
    b = 'g';
  }
  if (b.toLowerCase() == 'g' && v >= 1000) {
    v /= 1000;
    b = 'kg';
  }
  return (v, b);
}

/// Bir rasyon grubunun şartnamesi olan katkılarından hayvan başına günlük asgari vitamin / mineral alımı.
/// Hesap: rasyondaki miktar (kg/baş/gün) × şartnamedeki 1 kg içerik. Ölçülmüş değer değildir; şartnamenin taahhüt ettiği asgari değerdir.
class RsBesinAlimi {
  RsBesinAlimi(List<RsSartname> sartnameler, RsGrup g) {
    final toplam = <String, (String, double, String, Set<String>)>{};
    for (final k in g.kalemler) {
      final s = sartnameler.where((x) => x.anahtar == _esAnahtar(k.anahtar)).firstOrNull;
      if (s == null) {
        if (k.miktar > 0 && k.miktar < 0.5) sartnamesiz.add(k.ad);
        continue;
      }
      final kb = s.kgBasina;
      if (kb.isEmpty) continue;
      urunler.add((
        kalem: k,
        sartname: s,
        satirlar: [
          for (final x in kb) (ad: x.ad, deger: x.sayi, birim: x.birim, gunluk: sartnameGunluk(k.miktar, x.sayi, x.birim)),
        ],
      ));
      for (final x in kb) {
        // Toplama için ortak birim: IU ya da mg.
        final mg = x.birim.toLowerCase() == 'g' ? 1000.0 : 1.0, b = x.birim.toUpperCase() == 'IU' ? 'IU' : 'mg';
        final ad = x.ad.replaceAll(RegExp(r'Vitamini\b', caseSensitive: false), 'Vitamin').replaceAll(RegExp(r'\s+'), ' ').trim();
        final a = _anahtar(ad) + b, o = toplam[a];
        toplam[a] = (o?.$1 ?? ad, (o?.$2 ?? 0) + k.miktar * x.sayi * mg, b, {...?o?.$4, k.ad});
      }
    }
    this.toplam = [
      for (final e in toplam.values)
        if (e.$4.length > 1) (ad: e.$1, gunluk: sartnameGunluk(1, e.$2, e.$3), urunler: e.$4.toList()),
    ];
  }
  final urunler = <({RsKalem kalem, RsSartname sartname, List<({String ad, double deger, String birim, (double, String) gunluk})> satirlar})>[];

  /// Birden çok katkıda bulunan madde: toplam günlük alım ve katkılar.
  late final List<({String ad, (double, String) gunluk, List<String> urunler})> toplam;

  /// Rasyondaki küçük miktarlı (< 0,5 kg/baş) kalemlerden şartnamesi bulunmayanlar.
  final sartnamesiz = <String>[];

  /// Adı desene uyan maddelerin bütün katkılardan toplam günlük alımı (yoksa null).
  (double, String)? madde(RegExp desen) {
    double t = 0;
    String? b;
    for (final u in urunler) {
      for (final x in u.satirlar) {
        if (!desen.hasMatch(x.ad)) continue;
        final iu = x.birim.toUpperCase() == 'IU';
        if (b != null && (b == 'IU') != iu) continue;
        b = iu ? 'IU' : 'mg';
        t += u.kalem.miktar * x.deger * (x.birim.toLowerCase() == 'g' ? 1000 : 1);
      }
    }
    return b == null ? null : sartnameGunluk(1, t, b);
  }

  static String _esAnahtar(String a) => a == 'rumrn düzenleyici' ? 'rumen düzenleyici' : a;
  static String _anahtar(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().replaceAll(RegExp(r'[^a-zçğıöşü0-9%]'), '');
}
