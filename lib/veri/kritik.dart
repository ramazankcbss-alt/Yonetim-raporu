// Kritik Göstergeler: teknik göstergelerin ayrı ayrı izlenmesi ve kayıtların çapraz kontrolü.
// Yalnızca uygulama sahibine özeldir (paylaşıma açılmaz).
// Amaç kişileri değerlendirmek değil, işleyişteki düzensizliği bulup karar almaktır.
// KVKK: tüm değerler çiftlik ve süreç toplamıdır; kişi adı, küpe numarası, plaka kullanılmaz.
// Hedefler uydurulmaz: yalnızca Takip_Girişleri sayfasına "Hedef: …" olarak girilen değerler kullanılır.

import '../bicim.dart';
import 'ciftlik_rapor.dart';
import 'hastalik.dart';
import 'maliyet_takip.dart';
import 'model.dart';
import 'stok_suru.dart';
import 'sureme.dart';

/// Takip_Girişleri: Tarih | Çiftlik | Gösterge | Değer | Birim | Not
class TakipGirisi {
  const TakipGirisi({this.tarih, this.ciftlik = '', required this.gosterge, this.deger, this.birim = '', this.not = ''});
  final DateTime? tarih;
  final String ciftlik, gosterge, birim, not;
  final double? deger;

  static TakipGirisi? oku(Object? v) {
    if (v is! List) return null;
    String m(int i) => i < v.length ? '${v[i] ?? ''}'.trim() : '';
    if (m(2).isEmpty) return null;
    return TakipGirisi(
        tarih: tarihEsnek(v.isNotEmpty ? v[0] : null),
        ciftlik: m(1),
        gosterge: m(2),
        deger: v.length > 3 ? sayiOku(v[3]) : null,
        birim: m(4),
        not: m(5));
  }
}

enum KDurum { uyari, izleniyor, hedefte, veriYok }

class KNokta {
  const KNokta(this.etiket, this.deger);
  final String etiket;
  final double deger;
}

class KGosterge {
  const KGosterge({
    required this.ad,
    required this.siklik,
    required this.kaynak,
    required this.deger,
    required this.alt,
    required this.durum,
    this.seri = const [],
    this.birim = '',
    this.hedef,
    this.hedefAdi = '',
    this.yorum = '',
    this.ayrinti = const [],
  });
  final String ad, siklik, kaynak, deger, alt, birim, hedefAdi, yorum;
  final KDurum durum;
  final List<KNokta> seri;
  final double? hedef;

  /// (etiket, değer) ayrıntı satırları
  final List<(String, String)> ayrinti;
}

class KKontrol {
  const KKontrol({required this.ad, required this.sonuc, required this.durum, required this.aciklama, this.duzeltme = '', this.satirlar = const []});
  final String ad, sonuc, aciklama, duzeltme;
  final KDurum durum;
  final List<(String, String)> satirlar;
}

class KritikSonuc {
  const KritikSonuc(this.gostergeler, this.kontroller);
  final List<KGosterge> gostergeler;
  final List<KKontrol> kontroller;
  List<String> get duzeltmeler => [for (final k in kontroller) if (k.durum == KDurum.uyari && k.duzeltme.isNotEmpty) k.duzeltme];
}

const _ay = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
const _ayTam = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
int _gun(int y, int a) => DateTime(y, a + 1, 0).day;
String _yuzde(double v) => '%${sayi(v, ondalik: 1)}';
String _ayEt(int y, int a) => '${_ay[a - 1]} ${'$y'.substring(2)}';

/// Hedefe ya da (hedef yoksa) önceki dönem ortalamasına göre durum. [buyukIyi]: değerin büyümesi iyi mi.
KDurum _durum(double? son, List<double> onceki, double? hedef, {required bool buyukIyi}) {
  if (son == null) return KDurum.veriYok;
  if (hedef != null) return (buyukIyi ? son >= hedef : son <= hedef) ? KDurum.hedefte : KDurum.uyari;
  if (onceki.isEmpty) return KDurum.izleniyor;
  final ort = onceki.reduce((a, b) => a + b) / onceki.length;
  if (ort == 0) return KDurum.izleniyor;
  final sapma = (son - ort) / ort.abs();
  return (buyukIyi ? sapma < -0.10 : sapma > 0.10) ? KDurum.uyari : KDurum.izleniyor;
}

double? _hedef(List<TakipGirisi> g, String ad) {
  final l = [for (final x in g) if (x.gosterge == 'Hedef: $ad' && x.deger != null) x]
    ..sort((a, b) => (a.tarih ?? DateTime(2000)).compareTo(b.tarih ?? DateTime(2000)));
  return l.isEmpty ? null : l.last.deger;
}

bool _ciftEs(String a, String b) {
  String k(String s) => s.toLowerCase().replaceAll('-', '').replaceAll(' ', '').replaceAll('erentepe', 'pangev').replaceAll('fethiye', 'şekersüt');
  return k(a) == k(b);
}

KritikSonuc kritikHesapla({
  required List<GunlukSatir> gunluk,
  required SuremeArsiv sureme,
  required List<HastalikKaydi> hastalik,
  required SuruHareketleri suru,
  required List<StokSayimi> sayimlar,
  required List<TakipGirisi> girisler,
  required DateTime bugun,
  CiftlikRaporu? muhasebe,
  MaliyetTakip? mt,
}) {
  final g = <KGosterge>[
    _satilamayanSut(gunluk, girisler, bugun),
    _sagmal(sureme, gunluk, girisler),
    _mastit(hastalik, girisler, bugun),
    _gebelik(sureme, girisler, bugun),
    _tekrarTohumlama(sureme, girisler, bugun),
    _duve(sureme, girisler),
    if (muhasebe != null) _yemLitre(muhasebe, girisler),
    if (mt != null) _yemAnac(mt, suru, muhasebe, girisler),
    _kabaYem(sayimlar, mt, girisler),
    _sutKalitesi(sureme, girisler, bugun),
  ];
  final k = <KKontrol>[
    _spermaKontrol(sayimlar, sureme),
    _memeTupuKontrol(sayimlar, hastalik),
    _stokDenklemi(sayimlar),
    _yemSayimFarki(sayimlar, mt),
    _satilanSutKontrol(gunluk, muhasebe),
  ];
  return KritikSonuc(g, k);
}

// ---------------------------------------------------------------- göstergeler

typedef _Hafta = (DateTime, double, double, double, double, int);

KGosterge _satilamayanSut(List<GunlukSatir> gunluk, List<TakipGirisi> gir, DateTime bugun) {
  // Pazartesi–Pazar haftaları; en az 5 günü olan tamamlanmış haftalar.
  final sonPazar = DateTime(bugun.year, bugun.month, bugun.day).subtract(Duration(days: bugun.weekday % 7));
  final haftalar = <_Hafta>[]; // baş, sağılan F, satılan F, sağılan E, satılan E, gün
  for (var i = 7; i >= 0; i--) {
    final son = sonPazar.subtract(Duration(days: 7 * i)), bas = son.subtract(const Duration(days: 6));
    final gunler = [for (final x in gunluk) if (!x.tarih.isBefore(bas) && !x.tarih.isAfter(son) && x.sut > 0) x];
    if (gunler.length < 5) continue;
    haftalar.add((
      bas,
      gunler.fold(0.0, (s, x) => s + x.fethiye.sut),
      gunler.fold(0.0, (s, x) => s + x.fethiye.satilan),
      gunler.fold(0.0, (s, x) => s + x.erentepe.sut),
      gunler.fold(0.0, (s, x) => s + x.erentepe.satilan),
      gunler.length
    ));
  }
  const ad = 'Satılamayan süt (%)';
  final hedef = _hedef(gir, ad);
  if (haftalar.isEmpty) {
    return KGosterge(
        ad: 'Satılamayan süt', siklik: 'Günlük kayıt · haftalık değerlendirme', kaynak: 'Hayvan_Günlük',
        deger: '—', alt: 'Tamamlanmış hafta yok', durum: KDurum.veriYok, hedef: hedef, hedefAdi: ad);
  }
  double oran(_Hafta h) => (h.$2 + h.$4) == 0 ? 0 : (h.$2 - h.$3 + h.$4 - h.$5) / (h.$2 + h.$4) * 100;
  String et(DateTime b) => '${b.day}.${b.month}';
  final seri = [for (final h in haftalar) KNokta(et(h.$1), oran(h))];
  final s = haftalar.last;
  final kg = s.$2 - s.$3 + s.$4 - s.$5;
  final bas = s.$1, son = bas.add(const Duration(days: 6));
  double toplam(String gosterge) => gir
      .where((x) => x.gosterge == gosterge && x.tarih != null && !x.tarih!.isBefore(bas) && !x.tarih!.isAfter(son))
      .fold(0.0, (t, x) => t + (x.deger ?? 0));
  final dagilim = [
    for (final d in ['Buzağıya içirilen süt (kg)', 'İlaçlı dökülen süt (kg)', 'Reddedilen süt (kg)', 'Diğer süt firesi (kg)'])
      if (toplam(d) > 0) (d.replaceAll(' (kg)', ''), '${sayi(toplam(d))} kg'),
  ];
  final aciklanan = dagilim.isEmpty ? 0.0 : ['Buzağıya içirilen süt (kg)', 'İlaçlı dökülen süt (kg)', 'Reddedilen süt (kg)', 'Diğer süt firesi (kg)'].fold(0.0, (t, d) => t + toplam(d));
  return KGosterge(
    ad: 'Satılamayan süt',
    siklik: 'Günlük kayıt · haftalık değerlendirme',
    kaynak: 'Hayvan_Günlük (sağılan − satılan); dağılım: Takip_Girişleri',
    deger: _yuzde(oran(s)),
    alt: '${sayi(kg)} kg · ${et(bas)}–${et(son)}',
    birim: '%',
    seri: seri,
    durum: _durum(oran(s), [for (final h in haftalar.take(haftalar.length - 1)) oran(h)], hedef, buyukIyi: false),
    hedef: hedef,
    hedefAdi: ad,
    yorum: dagilim.isEmpty
        ? 'Satılamayan sütün nereye gittiği (buzağı, ilaçlı süt, ret, fire) kayıtlı değil. Takip_Girişleri sayfasına girildikçe dağılım burada görünür.'
        : 'Girilen dağılım satılamayan sütün ${_yuzde(kg == 0 ? 0 : aciklanan / kg * 100)} kadarını açıklıyor.',
    ayrinti: [
      ('Fethiye', '${sayi(s.$2 - s.$3)} kg (${_yuzde(s.$2 == 0 ? 0 : (s.$2 - s.$3) / s.$2 * 100)})'),
      ('Erentepe', '${sayi(s.$4 - s.$5)} kg (${_yuzde(s.$4 == 0 ? 0 : (s.$4 - s.$5) / s.$4 * 100)})'),
      ...dagilim,
    ],
  );
}

KGosterge _sagmal(SuremeArsiv a, List<GunlukSatir> gunluk, List<TakipGirisi> gir) {
  final l = [...a.suru]..sort((x, y) => x.t.compareTo(y.t));
  const ad = 'Sağmal sayısı';
  final hedef = _hedef(gir, ad);
  if (l.isEmpty) {
    return KGosterge(ad: 'Sağmal sayısı', siklik: 'Haftalık', kaynak: 'Sürü sağlığı ve üreme arşivi', deger: '—', alt: 'Veri yok', durum: KDurum.veriYok, hedefAdi: ad, hedef: hedef);
  }
  final son = l.last;
  final aylik = <String, SuremeSatir>{};
  for (final x in l) {
    if (x.t.isBefore(DateTime(son.t.year - 2, son.t.month))) continue;
    aylik.putIfAbsent('${x.t.year}-${x.t.month}', () => x);
  }
  final seri = [for (final x in aylik.values) KNokta(_ayEt(x.t.year, x.t.month), x.v('sagmal'))];
  final ilk = l.first;
  final pg = gunluk.isEmpty ? null : (gunluk.toList()..sort((x, y) => x.tarih.compareTo(y.tarih))).last;
  return KGosterge(
    ad: 'Sağmal sayısı',
    siklik: 'Haftalık',
    kaynak: 'Sürü sağlığı ve üreme arşivi (Şekersüt); Hayvan_Günlük (Pan-Gev)',
    deger: sayi(son.v('sagmal')),
    alt: 'Şekersüt · ${son.t.day}.${son.t.month}.${son.t.year}',
    seri: seri,
    durum: _durum(son.v('sagmal'), [for (final p in seri.take(seri.length > 1 ? seri.length - 1 : 0)) p.deger].reversed.take(12).toList(), hedef, buyukIyi: true),
    hedef: hedef,
    hedefAdi: ad,
    yorum: 'Sabit giderler (işçilik, amortisman, genel üretim) daha az litreye bölündükçe litre maliyeti yükselir.',
    ayrinti: [
      ('Arşivin ilk kaydı', '${sayi(ilk.v('sagmal'))} (${_ayTam[ilk.t.month - 1]} ${ilk.t.year})'),
      ('Gebe inek / kuru gebe', '${sayi(son.v('gebe_inek'))} / ${sayi(son.v('kuru_gebe'))}'),
      ('Boş inek', sayi(son.v('bos_inek'))),
      if (pg != null) ('Pan-Gev sağmal', '${sayi(pg.erentepe.sagmal)} (${pg.tarih.day}.${pg.tarih.month})'),
    ],
  );
}

KGosterge _mastit(List<HastalikKaydi> h, List<TakipGirisi> gir, DateTime bugun) {
  const ad = 'Aylık mastit vakası';
  final hedef = _hedef(gir, ad);
  final y = bugun.year;
  final aylik = List<double>.filled(12, 0);
  final cf = <String, double>{};
  for (final x in h) {
    if (x.yil != y || x.hastalik != 'Mastit') continue;
    aylik[x.ay - 1] += x.adet;
    if (x.ay == bugun.month) cf[x.ciftlik] = (cf[x.ciftlik] ?? 0) + x.adet;
  }
  final ayS = bugun.month;
  final seri = [for (var a = 1; a <= ayS; a++) KNokta(_ay[a - 1], aylik[a - 1])];
  final onceki = [for (var a = 1; a < ayS; a++) aylik[a - 1]];
  // Son 4 hafta (tarihli kayıtlar)
  final haftalar = <(String, double)>[];
  for (var i = 3; i >= 0; i--) {
    final son = DateTime(bugun.year, bugun.month, bugun.day).subtract(Duration(days: 7 * i)), bas = son.subtract(const Duration(days: 6));
    final n = h.where((x) => x.hastalik == 'Mastit' && x.tarih != null && !x.tarih!.isBefore(bas) && !x.tarih!.isAfter(son)).fold(0.0, (s, x) => s + x.adet);
    haftalar.add(('${bas.day}.${bas.month}–${son.day}.${son.month}', n));
  }
  final ort = onceki.isEmpty ? null : onceki.reduce((a, b) => a + b) / onceki.length;
  return KGosterge(
    ad: 'Mastit',
    siklik: 'Haftalık vaka · aylık değerlendirme',
    kaynak: 'Veteriner Paneli hastalık arşivi',
    deger: sayi(aylik[ayS - 1]),
    alt: '${_ayTam[ayS - 1]} vakası${ort == null ? '' : ' · Oca–${_ay[ayS - 2]} ort. ${sayi(ort)}'}',
    seri: seri,
    durum: _durum(aylik[ayS - 1], onceki, hedef, buyukIyi: false),
    hedef: hedef,
    hedefAdi: ad,
    yorum: 'Mastit hem süt kaybına (ilaçlı süt dökümü) hem süt kalitesine ve fiyat kesintisine yol açar.',
    ayrinti: [
      for (final e in cf.entries) ('${e.key} (${_ayTam[ayS - 1]})', sayi(e.value)),
      for (final w in haftalar) ('Hafta ${w.$1}', sayi(w.$2)),
    ],
  );
}

KGosterge _gebelik(SuremeArsiv a, List<TakipGirisi> gir, DateTime bugun) {
  const ad = 'Gebelik oranı (%)';
  final hedef = _hedef(gir, ad);
  final y = bugun.year;
  final gebe = <String, List<double>>{}, top = <String, List<double>>{};
  for (final x in a.gebelik) {
    if (x.t.year != y) continue;
    final c = x.ciftlik;
    gebe.putIfAbsent(c, () => List.filled(12, 0));
    top.putIfAbsent(c, () => List.filled(12, 0));
    if (x.tur == 'Gebe') gebe[c]![x.t.month - 1] += x.v('adet');
    if (x.tur == 'Gebe' || x.tur.startsWith('Boş')) top[c]![x.t.month - 1] += x.v('adet');
  }
  const c = 'Şekersüt';
  final seri = <KNokta>[];
  for (var m = 1; m <= 12; m++) {
    final t = top[c]?[m - 1] ?? 0;
    if (t > 0) seri.add(KNokta(_ay[m - 1], gebe[c]![m - 1] / t * 100));
  }
  if (seri.isEmpty) {
    return KGosterge(ad: 'Gebelik oranı', siklik: 'Aylık', kaynak: 'Sürü sağlığı ve üreme arşivi', deger: '—', alt: 'Muayene kaydı yok', durum: KDurum.veriYok, hedef: hedef, hedefAdi: ad);
  }
  return KGosterge(
    ad: 'Gebelik oranı',
    siklik: 'Aylık',
    kaynak: 'Sürü sağlığı ve üreme arşivi (gebelik muayenesi)',
    deger: _yuzde(seri.last.deger),
    alt: 'Şekersüt · ${seri.last.etiket} muayeneleri',
    birim: '%',
    seri: seri,
    durum: _durum(seri.last.deger, [for (final p in seri.take(seri.length - 1)) p.deger], hedef, buyukIyi: true),
    hedef: hedef,
    hedefAdi: ad,
    yorum: 'Muayenede gebe çıkan hayvanların gebe ve boş toplamına oranı.',
    ayrinti: [
      for (final cf in top.keys)
        if (cf != c)
          (
            '$cf (yıl)',
            _yuzde(top[cf]!.fold(0.0, (s, x) => s + x) == 0 ? 0 : gebe[cf]!.fold(0.0, (s, x) => s + x) / top[cf]!.fold(0.0, (s, x) => s + x) * 100)
          ),
      ('Şekersüt (yıl)', _yuzde(top[c]!.fold(0.0, (s, x) => s + x) == 0 ? 0 : gebe[c]!.fold(0.0, (s, x) => s + x) / top[c]!.fold(0.0, (s, x) => s + x) * 100)),
    ],
  );
}

KGosterge _tekrarTohumlama(SuremeArsiv a, List<TakipGirisi> gir, DateTime bugun) {
  const ad = '3. ve sonraki tohumlama (%)';
  final hedef = _hedef(gir, ad);
  final y = bugun.year;
  final ucPlus = List<double>.filled(12, 0), tum = List<double>.filled(12, 0);
  var duveUc = 0.0, duveTum = 0.0;
  final sira = <String, double>{};
  for (final x in a.tohumlama) {
    if (x.t.year != y || x.ciftlik != 'Şekersüt') continue;
    final p = x.alt.split('|');
    final n = x.v('adet');
    if (p.first == 'İnek') {
      tum[x.t.month - 1] += n;
      if (p.length > 1 && p[1] == '3. ve üzeri') ucPlus[x.t.month - 1] += n;
      if (p.length > 1) sira[p[1]] = (sira[p[1]] ?? 0) + n;
    } else if (p.first == 'Düve') {
      duveTum += n;
      if (p.length > 1 && p[1] == '3. ve üzeri') duveUc += n;
    }
  }
  final seri = [for (var m = 1; m <= 12; m++) if (tum[m - 1] > 0) KNokta(_ay[m - 1], ucPlus[m - 1] / tum[m - 1] * 100)];
  final yilTum = tum.fold(0.0, (s, x) => s + x), yilUc = ucPlus.fold(0.0, (s, x) => s + x);
  if (yilTum == 0) {
    return KGosterge(ad: 'Tekrarlayan tohumlama', siklik: 'Haftalık sayı · aylık oran', kaynak: 'Sürü sağlığı ve üreme arşivi', deger: '—', alt: 'Kayıt yok', durum: KDurum.veriYok, hedef: hedef, hedefAdi: ad);
  }
  final oran = yilUc / yilTum * 100;
  return KGosterge(
    ad: 'Tekrarlayan tohumlama',
    siklik: 'Haftalık sayı · aylık oran',
    kaynak: 'Sürü sağlığı ve üreme arşivi (tohumlama kayıtları)',
    deger: _yuzde(oran),
    alt: 'Şekersüt inek · $y yılı, 3. ve sonraki deneme',
    birim: '%',
    seri: seri,
    durum: _durum(seri.isEmpty ? null : seri.last.deger, [for (final p in seri.take(seri.length - 1)) p.deger], hedef, buyukIyi: false),
    hedef: hedef,
    hedefAdi: ad,
    yorum: 'Tohumlamaların büyük kısmının tekrar deneme olması, kızgınlık tespiti, tohumlama zamanlaması veya beslenme kaynaklı bir üreme sorununa işaret eder.',
    ayrinti: [
      for (final e in sira.entries) (e.key, sayi(e.value)),
      if (duveTum > 0) ('Düvede 3. ve sonraki', '${sayi(duveUc)} / ${sayi(duveTum)} (${_yuzde(duveUc / duveTum * 100)})'),
    ],
  );
}

KGosterge _duve(SuremeArsiv a, List<TakipGirisi> gir) {
  const ad = 'Uygun düve';
  final hedef = _hedef(gir, ad);
  final l = [...a.suru]..sort((x, y) => x.t.compareTo(y.t));
  if (l.isEmpty) {
    return KGosterge(ad: 'Tohumlamaya uygun düve', siklik: 'Haftalık', kaynak: 'Sürü sağlığı ve üreme arşivi', deger: '—', alt: 'Veri yok', durum: KDurum.veriYok, hedef: hedef, hedefAdi: ad);
  }
  final son = l.last;
  final aylik = <String, SuremeSatir>{};
  for (final x in l) {
    if (x.t.isBefore(DateTime(son.t.year - 1, son.t.month))) continue;
    aylik.putIfAbsent('${x.t.year}-${x.t.month}', () => x);
  }
  final seri = [for (final x in aylik.values) KNokta(_ayEt(x.t.year, x.t.month), x.v('uygun_duve'))];
  return KGosterge(
    ad: 'Tohumlamaya uygun düve',
    siklik: 'Haftalık',
    kaynak: 'Sürü sağlığı ve üreme arşivi (sürü durumu)',
    deger: sayi(son.v('uygun_duve')),
    alt: 'Şekersüt · ${son.t.day}.${son.t.month}.${son.t.year}',
    seri: seri,
    durum: _durum(son.v('uygun_duve'), [for (final p in seri.take(seri.length > 1 ? seri.length - 1 : 0)) p.deger], hedef, buyukIyi: false),
    hedef: hedef,
    hedefAdi: ad,
    yorum: 'Tohumlanmayı bekleyen düve sayısı. Bu düvelerin zamanında tohumlanması sağmal sayısını yeniden artırmanın en kısa yoludur.',
    ayrinti: [
      ('Genç düve', sayi(son.v('genc_duve'))),
      ('Boş düve', sayi(son.v('bos_duve'))),
      ('Tohumlu düve', sayi(son.v('tohumlu_duve'))),
      ('Gebe düve', sayi(son.v('gebe_duve'))),
    ],
  );
}

KGosterge _yemLitre(CiftlikRaporu r, List<TakipGirisi> gir) {
  const ad = 'Süt başına yem maliyeti (₺/L)';
  final hedef = _hedef(gir, ad);
  List<KNokta> seri(String urun) => [
        for (final b in r.birimAylar(urun))
          if (!b.tutarsiz && b.miktar > 0 && (b.bilesen['Hammadde (yem)'] ?? 0) > 0) KNokta(_ayEt(b.yil, b.ayNo), b.bilesen['Hammadde (yem)']! / b.miktar)
      ];
  final s = seri(kSekersut), p = seri(kPangev);
  if (s.isEmpty) {
    return KGosterge(ad: 'Süt başına yem maliyeti', siklik: 'Aylık', kaynak: 'Çiftlik Raporları', deger: '—', alt: 'Veri yok', durum: KDurum.veriYok, hedef: hedef, hedefAdi: ad);
  }
  final son = s.last;
  final onceki = [for (final x in s.take(s.length - 1).toList().reversed.take(12)) x.deger];
  return KGosterge(
    ad: 'Süt başına yem maliyeti',
    siklik: 'Aylık (muhasebe kapanınca)',
    kaynak: 'Çiftlik Raporları (birim maliyet)',
    deger: '${sayi(son.deger, ondalik: 2)} ₺/L',
    alt: 'Şekersüt · ${son.etiket}',
    birim: '₺/L',
    seri: s.length > 12 ? s.sublist(s.length - 12) : s,
    durum: _durum(son.deger, onceki, hedef, buyukIyi: false),
    hedef: hedef,
    hedefAdi: ad,
    yorum: 'Fiyat artışı iki çiftlikte ortaksa sorun fiyatta; yalnızca bir çiftlikte artıyorsa rasyon veya verimde.',
    ayrinti: [
      if (p.isNotEmpty) ('Pan-Gev · ${p.last.etiket}', '${sayi(p.last.deger, ondalik: 2)} ₺/L'),
      if (onceki.isNotEmpty) ('Şekersüt önceki 12 ay ort.', '${sayi(onceki.reduce((a, b) => a + b) / onceki.length, ondalik: 2)} ₺/L'),
    ],
  );
}

KGosterge _yemAnac(MaliyetTakip mt, SuruHareketleri suru, CiftlikRaporu? r, List<TakipGirisi> gir) {
  const ad = 'Yem (kg/anaç/gün)';
  final hedef = _hedef(gir, ad);
  final ym = RegExp(r'20\d\d').firstMatch(mt.kaynak);
  final yil = ym == null ? DateTime.now().year : int.parse(ym[0]!);
  final seri = <KNokta>[], verim = <(String, double)>[];
  final malzemeAy = <int, Map<String, double>>{};
  for (var a = 1; a <= 12; a++) {
    final kg = mt.yem.where((x) => x.grup == 'Şekersüt anaç' && x.ay == a).fold(0.0, (s, x) => s + x.miktar);
    final sg = suru.deger('Şekersüt', yil, a, 'SAĞMAL'), ku = suru.deger('Şekersüt', yil, a, 'KURU');
    if (kg <= 0 || sg == null || sg == 0) continue;
    final anac = sg + (ku ?? 0);
    seri.add(KNokta(_ay[a - 1], kg / anac / _gun(yil, a)));
    malzemeAy[a] = {for (final x in mt.yem.where((x) => x.grup == 'Şekersüt anaç' && x.ay == a)) x.malzeme: x.miktar / anac / _gun(yil, a)};
    final b = r?.birimAylar(kSekersut).where((x) => x.yil == yil && x.ayNo == a && x.miktar > 0).firstOrNull;
    if (b != null) verim.add((_ay[a - 1], b.miktar / sg / _gun(yil, a)));
  }
  if (seri.isEmpty) {
    return KGosterge(ad: 'Rasyon: yem tüketimi', siklik: 'Aylık', kaynak: 'Maliyet Takip › YEM', deger: '—', alt: 'Veri yok', durum: KDurum.veriYok, hedef: hedef, hedefAdi: ad);
  }
  final son = seri.last;
  final sonAy = malzemeAy.keys.last, oncekiAy = malzemeAy.keys.length > 1 ? malzemeAy.keys.elementAt(malzemeAy.length - 2) : null;
  final degisim = <(String, double)>[];
  if (oncekiAy != null) {
    final m1 = malzemeAy[oncekiAy]!, m2 = malzemeAy[sonAy]!;
    for (final k in {...m1.keys, ...m2.keys}) {
      final d = (m2[k] ?? 0) - (m1[k] ?? 0);
      if (d.abs() >= 0.3) degisim.add((k, d));
    }
    degisim.sort((a, b) => b.$2.abs().compareTo(a.$2.abs()));
  }
  final rasyonNot = [for (final x in gir) if (x.gosterge == 'Rasyon değişikliği') x];
  return KGosterge(
    ad: 'Rasyon: yem tüketimi',
    siklik: 'Aylık; değişiklikler girildikçe',
    kaynak: 'Maliyet Takip › YEM; Sürü Hareketleri; rasyon notları: Takip_Girişleri',
    deger: '${sayi(son.deger, ondalik: 1)} kg',
    alt: 'Şekersüt anaç başına günlük · ${son.etiket} $yil',
    birim: 'kg',
    seri: seri,
    durum: _durum(son.deger, [for (final p in seri.take(seri.length - 1)) p.deger], hedef, buyukIyi: false),
    hedef: hedef,
    hedefAdi: ad,
    yorum: 'Yem artarken süt verimi artmıyorsa rasyon süte dönüşmüyor demektir.',
    ayrinti: [
      if (verim.isNotEmpty) ('Süt verimi · ${verim.last.$1}', '${sayi(verim.last.$2, ondalik: 2)} L/sağmal/gün'),
      if (verim.length > 1) ('Süt verimi · ${verim[verim.length - 2].$1}', '${sayi(verim[verim.length - 2].$2, ondalik: 2)} L/sağmal/gün'),
      for (final d in degisim.take(5)) ('${_ay[sonAy - 1]} değişimi: ${d.$1}', '${d.$2 > 0 ? '+' : '−'}${sayi(d.$2.abs(), ondalik: 1)} kg/anaç/gün'),
      for (final n in rasyonNot.reversed.take(3)) ('Rasyon notu ${n.tarih == null ? '' : '${n.tarih!.day}.${n.tarih!.month}'}', n.not.isEmpty ? '${n.ciftlik} ${n.deger ?? ''}' : n.not),
    ],
  );
}

const _kabaYemKalem = {'MISIR SILAJI': 'Mısır silajı stoku (ton)', 'YONCA BALYASI': 'Yonca stoku (ton)', 'SAP BALYASI': 'Sap / saman stoku (ton)'};
const _uyCiftlik = {'1613': ('Şekersüt', 'Şekersüt'), '1614': ('Pan-Gev', 'Pan-Gev')}; // üretim yeri → (ad, MT grup öneki)

KGosterge _kabaYem(List<StokSayimi> sayimlar, MaliyetTakip? mt, List<TakipGirisi> gir) {
  const ad = 'Kaba yem yeterliliği (ay)';
  final hedef = _hedef(gir, ad);
  final esik = hedef ?? 3;
  final son = sayimlar.isEmpty ? null : sayimlar.last;
  final satir = <(String, String, double?)>[]; // etiket, değer, ay
  double? enAz;
  String enAzAd = '';
  for (final uy in _uyCiftlik.keys) {
    final (cad, grup) = _uyCiftlik[uy]!;
    for (final e in _kabaYemKalem.entries) {
      // Elle girilen stok, sayımdan yeniyse onu kullan.
      final elle = [for (final x in gir) if (x.gosterge == e.value && _ciftEs(x.ciftlik, cad) && x.deger != null) x]
        ..sort((a, b) => (a.tarih ?? DateTime(2000)).compareTo(b.tarih ?? DateTime(2000)));
      double? stokKg;
      var kaynak = '';
      final k = son?.sayfalar[uy]?.where((x) => x.ad.toUpperCase() == e.key).firstOrNull;
      if (k?.sayim != null) {
        stokKg = k!.sayim!;
        kaynak = son!.ay == 0 ? 'sayım' : '${_ayTam[son.ay - 1]} sayımı';
      }
      final sayimTarihi = son == null || son.donemNo == 0 ? DateTime(2000) : DateTime(son.yil, son.ay + 1, 0);
      if (elle.isNotEmpty && (elle.last.tarih ?? DateTime(2000)).isAfter(sayimTarihi)) {
        stokKg = elle.last.deger! * 1000;
        kaynak = 'giriş ${elle.last.tarih!.day}.${elle.last.tarih!.month}';
      }
      final adK = e.key == 'MISIR SILAJI' ? 'mısır silajı' : e.key == 'YONCA BALYASI' ? 'yonca' : 'sap';
      if (stokKg == null) {
        if (son != null && son.sayfalar.containsKey(uy)) satir.add(('$cad $adK', 'sayımda kalem yok', null));
        continue;
      }
      double? aylik;
      if (mt != null) {
        final sonAy = mt.yem.where((x) => x.grup.startsWith(grup) && x.malzeme == e.key).fold(0, (m, x) => x.ay > m ? x.ay : m);
        if (sonAy > 0) aylik = mt.yem.where((x) => x.grup.startsWith(grup) && x.malzeme == e.key && x.ay == sonAy).fold<double>(0.0, (s, x) => s + x.miktar);
      }
      final ay = aylik == null || aylik == 0 ? null : stokKg / aylik;
      satir.add(('$cad $adK', '${sayi(stokKg / 1000)} ton${ay == null ? '' : ' · ≈ ${sayi(ay, ondalik: 1)} ay'} ($kaynak)', ay));
      if (ay != null && (enAz == null || ay < enAz)) {
        enAz = ay;
        enAzAd = '$cad $adK';
      }
    }
  }
  if (enAz == null) {
    return KGosterge(
        ad: 'Kaba yem stoku', siklik: 'Aylık sayım; haftalık giriş', kaynak: 'Stok Sayımları ve Tüketimleri; Takip_Girişleri',
        deger: '—', alt: 'Sayım verisi yok', durum: KDurum.veriYok, hedef: hedef, hedefAdi: ad,
        ayrinti: [for (final s in satir) (s.$1, s.$2)]);
  }
  return KGosterge(
    ad: 'Kaba yem stoku',
    siklik: 'Aylık sayım; haftalık giriş',
    kaynak: 'Stok Sayımları ve Tüketimleri; tüketim: Maliyet Takip › YEM; elle giriş: Takip_Girişleri',
    deger: '${sayi(enAz, ondalik: 1)} ay',
    alt: 'En kısa: $enAzAd',
    birim: 'ay',
    durum: enAz < esik ? KDurum.uyari : (hedef != null ? KDurum.hedefte : KDurum.izleniyor),
    hedef: hedef,
    hedefAdi: ad,
    yorum: 'Stok ÷ son ayın tüketimi (anaç ve besi). Hasat ve çiftlikler arası sevk dahil değildir.'
        '${hedef == null ? ' Hedef girilmediği için uyarı eşiği 3 ay alındı; Takip_Girişleri\'nden değiştirilebilir.' : ''}',
    ayrinti: [for (final s in satir) (s.$1, s.$2)],
  );
}

KGosterge _sutKalitesi(SuremeArsiv a, List<TakipGirisi> gir, DateTime bugun) {
  const alanlar = ['Somatik hücre (bin/ml)', 'Süt yağı (%)', 'Süt proteini (%)', 'Toplam bakteri (bin/ml)'];
  final elle = [for (final x in gir) if (alanlar.contains(x.gosterge) && x.deger != null && x.tarih != null) x]
    ..sort((x, y) => x.tarih!.compareTo(y.tarih!));
  final ar = [...a.sut]..sort((x, y) => x.t.compareTo(y.t));
  final sonTarih = [if (elle.isNotEmpty) elle.last.tarih!, if (ar.isNotEmpty) ar.last.t].fold<DateTime?>(null, (m, t) => m == null || t.isAfter(m) ? t : m);
  final guncel = sonTarih != null && bugun.difference(sonTarih).inDays <= 45;
  final shs = [for (final x in elle) if (x.gosterge == 'Somatik hücre (bin/ml)') x];
  final seri = [for (final x in shs.length > 12 ? shs.sublist(shs.length - 12) : shs) KNokta('${x.tarih!.day}.${x.tarih!.month}', x.deger!)];
  return KGosterge(
    ad: 'Süt kalitesi',
    siklik: 'Her analizde',
    kaynak: 'Takip_Girişleri; geçmiş analizler: sürü sağlığı arşivi',
    deger: shs.isNotEmpty ? '${sayi(shs.last.deger)} bin' : '—',
    alt: sonTarih == null ? 'Analiz kaydı yok' : 'Son analiz: ${sonTarih.day}.${sonTarih.month}.${sonTarih.year}',
    seri: seri,
    durum: guncel ? KDurum.izleniyor : KDurum.veriYok,
    yorum: 'Somatik hücre sayısı mastit yükünü ve süt fiyatındaki kalite primini doğrudan gösterir.',
    ayrinti: [
      for (final al in alanlar)
        if (elle.any((x) => x.gosterge == al))
          (
            '${elle.lastWhere((x) => x.gosterge == al).ciftlik} · ${al.replaceAll(RegExp(r' \(.*\)'), '')}',
            sayi(elle.lastWhere((x) => x.gosterge == al).deger, ondalik: al.contains('%') ? 2 : 0)
          ),
      if (ar.isNotEmpty)
        ('Arşivdeki son analiz (${ar.last.ciftlik})', '${ar.last.t.day}.${ar.last.t.month}.${ar.last.t.year} · SHS ${sayi(ar.last.v('shs') / 1000)} bin'),
    ],
  );
}

// ---------------------------------------------------------------- çapraz kontroller

String _cfSureme(String uy) => uy == '1613' ? 'Şekersüt' : 'Pangev';

KKontrol _spermaKontrol(List<StokSayimi> sayimlar, SuremeArsiv a) {
  const ad = 'Harcanan sperma ↔ kayıtlı tohumlama';
  final s = sayimlar.isEmpty ? null : sayimlar.last;
  if (s == null || s.donemNo == 0) {
    return const KKontrol(ad: ad, sonuc: 'Sayım verisi yok', durum: KDurum.veriYok, aciklama: 'Stok sayımı geldiğinde çalışır.');
  }
  final satirlar = <(String, String)>[];
  var bozuk = false, var_ = false;
  for (final uy in _uyCiftlik.keys) {
    final k = s.sayfalar[uy]?.where((x) => x.ad.toUpperCase().contains('SPERMA')).toList() ?? const [];
    if (k.isEmpty) continue;
    final harcanan = k.fold(0.0, (t, x) => t + (x.anacTuketim ?? 0) + (x.gencTuketim ?? 0));
    final kayit = a.tohumlama.where((x) => x.ciftlik == _cfSureme(uy) && x.t.year == s.yil && x.t.month == s.ay).fold(0.0, (t, x) => t + x.v('adet'));
    if (harcanan == 0 && kayit == 0) continue;
    var_ = true;
    final fark = (harcanan - kayit).abs(), oran = fark / (harcanan > kayit ? harcanan : kayit);
    if (oran > 0.15 && fark > 3) bozuk = true;
    satirlar.add((_uyCiftlik[uy]!.$1, '${sayi(harcanan)} doz harcandı · ${sayi(kayit)} tohumlama kayıtlı (fark ${sayi(fark)})'));
  }
  if (!var_) return KKontrol(ad: ad, sonuc: 'Veri yok', durum: KDurum.veriYok, aciklama: '${_ayTam[s.ay - 1]} sayımında sperma tüketimi yok.');
  return KKontrol(
    ad: ad,
    sonuc: bozuk ? 'Tutarsız' : 'Tutarlı',
    durum: bozuk ? KDurum.uyari : KDurum.hedefte,
    aciklama: '${_ayTam[s.ay - 1]} ${s.yil}: stok sayımındaki sperma tüketimi ile üreme arşivindeki tohumlama sayısı. '
        '${bozuk ? 'Fark büyük: tohumlamaların bir kısmı kayda geçmiyor ya da sperma başka amaçla kullanılıyor olabilir.' : 'Tohumlama kayıtları eksiksiz görünüyor.'}',
    duzeltme: bozuk ? 'Her tohumlama aynı gün üreme kaydına işlenmeli; sperma çıkışı tohumlama kaydıyla eşleştirilmeli.' : '',
    satirlar: satirlar,
  );
}

final _memeTupu = RegExp(r'MEME TÜP|TÜP MEME|FATROXIMIN|BOVİMAST|CLOXALENE');

KKontrol _memeTupuKontrol(List<StokSayimi> sayimlar, List<HastalikKaydi> h) {
  const ad = 'Mastit ilacı tüketimi ↔ kayıtlı mastit vakası';
  final s = sayimlar.isEmpty ? null : sayimlar.last;
  if (s == null || s.donemNo == 0) {
    return const KKontrol(ad: ad, sonuc: 'Sayım verisi yok', durum: KDurum.veriYok, aciklama: 'Stok sayımı geldiğinde çalışır.');
  }
  final satirlar = <(String, String)>[];
  var yuksek = false;
  for (final uy in _uyCiftlik.keys) {
    final k = s.sayfalar[uy]?.where((x) => _memeTupu.hasMatch(x.ad.toUpperCase())).toList() ?? const [];
    final tup = k.fold(0.0, (t, x) => t + (x.anacTuketim ?? 0) + (x.gencTuketim ?? 0));
    final vaka = h.where((x) => x.hastalik == 'Mastit' && x.yil == s.yil && x.ay == s.ay && x.ciftlik == _cfSureme(uy)).fold(0.0, (t, x) => t + x.adet);
    if (tup == 0 && vaka == 0) continue;
    final oran = vaka == 0 ? null : tup / vaka;
    if (vaka == 0 || (oran ?? 0) > 10) yuksek = true;
    satirlar.add((_uyCiftlik[uy]!.$1, '${sayi(tup)} tüp · ${sayi(vaka)} vaka${oran == null ? '' : ' · vaka başına ${sayi(oran, ondalik: 1)}'}'));
  }
  if (satirlar.isEmpty) return KKontrol(ad: ad, sonuc: 'Veri yok', durum: KDurum.veriYok, aciklama: '${_ayTam[s.ay - 1]} sayımında meme tüpü tüketimi yok.');
  return KKontrol(
    ad: ad,
    sonuc: yuksek ? 'Tüketim yüksek' : 'İzleniyor',
    durum: yuksek ? KDurum.uyari : KDurum.izleniyor,
    aciklama: '${_ayTam[s.ay - 1]} ${s.yil}: meme içi antibiyotik tüketimi ile hastalık kaydındaki mastit vakası. '
        'Sayım dosyasında kurutma tüpleri tedavi tüketiminden ayrılmadığı için oranın bir kısmı kurutmadan gelebilir; '
        'oran çok yüksekse vakaların bir kısmı kayda geçmiyor olabilir.',
    duzeltme: 'Sayım dosyasında meme tüpü tüketimi "tedavi" ve "kurutma" olarak ayrı yazılmalı.',
    satirlar: satirlar,
  );
}

KKontrol _stokDenklemi(List<StokSayimi> sayimlar) {
  const ad = 'Stok − sayım − tüketim denklemi';
  final s = sayimlar.isEmpty ? null : sayimlar.last;
  if (s == null) return const KKontrol(ad: ad, sonuc: 'Sayım verisi yok', durum: KDurum.veriYok, aciklama: 'Stok sayımı geldiğinde çalışır.');
  final satirlar = <(String, String)>[];
  var denetlenen = 0;
  for (final e in s.sayfalar.entries) {
    for (final k in e.value) {
      if (k.stok == null || k.sayim == null) continue;
      denetlenen++;
      final fark = k.stok! - k.sayim! - (k.anacTuketim ?? 0) - (k.gencTuketim ?? 0);
      if (fark.abs() > 0.01 && fark.abs() > k.stok!.abs() * 0.005) {
        satirlar.add(('${_uyCiftlik[e.key]?.$1 ?? e.key} · ${k.ad}', 'stok ${sayi(k.stok)} − sayım ${sayi(k.sayim)} − tüketim ${sayi((k.anacTuketim ?? 0) + (k.gencTuketim ?? 0))} = ${sayi(fark)} ${k.birim}'));
      }
    }
  }
  if (denetlenen == 0) {
    return KKontrol(ad: ad, sonuc: 'Denetlenemedi', durum: KDurum.veriYok, aciklama: '${s.dosya}: stok sütunu dolu kalem yok.');
  }
  return KKontrol(
    ad: ad,
    sonuc: satirlar.isEmpty ? 'Tutarlı ($denetlenen kalem)' : '${satirlar.length} kalemde açıklanmayan fark',
    durum: satirlar.isEmpty ? KDurum.hedefte : KDurum.uyari,
    aciklama: '${_ayTam[s.ay == 0 ? 0 : s.ay - 1]} ${s.yil}: her kalemde dönem başı stok, sayım ve tüketim toplamı birbirini tutmalı. '
        'Fark genellikle çiftlikler arası sevkin nakil tablosuna işlenmemesinden kaynaklanır.',
    duzeltme: satirlar.isEmpty ? '' : 'Çiftlikler arası her sevk, sayım satırına not yerine "Çiftlikler Arası Nakil" tablosuna işlenmeli.',
    satirlar: satirlar,
  );
}

KKontrol _yemSayimFarki(List<StokSayimi> sayimlar, MaliyetTakip? mt) {
  const ad = 'Ardışık yem sayımı farkı ↔ kayıtlı yem tüketimi';
  if (sayimlar.length < 2 || mt == null) {
    return KKontrol(
        ad: ad, sonuc: 'Bekleniyor', durum: KDurum.veriYok,
        aciklama: 'İki ardışık ayın dolu sayımı gerekiyor${sayimlar.isEmpty ? '' : ' (şu an yalnızca ${_ayTam[sayimlar.last.ay - 1]} sayımı var)'}. Sonraki sayım doldurulunca çalışır.');
  }
  final b = sayimlar[sayimlar.length - 2], s = sayimlar.last;
  final ardisik = (s.yil * 12 + s.ay) - (b.yil * 12 + b.ay) == 1;
  if (!ardisik) {
    return KKontrol(ad: ad, sonuc: 'Bekleniyor', durum: KDurum.veriYok, aciklama: 'Son iki sayım ardışık aylara ait değil.');
  }
  final satirlar = <(String, String)>[];
  for (final uy in _uyCiftlik.keys) {
    final (cad, grup) = _uyCiftlik[uy]!;
    for (final m in _kabaYemKalem.keys) {
      final k1 = b.sayfalar[uy]?.where((x) => x.ad.toUpperCase() == m).firstOrNull, k2 = s.sayfalar[uy]?.where((x) => x.ad.toUpperCase() == m).firstOrNull;
      if (k1?.sayim == null || k2?.sayim == null) continue;
      final dusus = k1!.sayim! - k2!.sayim!;
      final tuk = mt.yem.where((x) => x.grup.startsWith(grup) && x.malzeme == m && x.ay == s.ay).fold(0.0, (t, x) => t + x.miktar);
      if (tuk == 0) continue;
      satirlar.add(('$cad · $m', 'sayım düşüşü ${sayi(dusus / 1000)} ton · kayıtlı tüketim ${sayi(tuk / 1000)} ton · fark ${sayi((dusus - tuk) / 1000)} ton'));
    }
  }
  return KKontrol(
    ad: ad,
    sonuc: satirlar.isEmpty ? 'Karşılaştırılacak kalem yok' : '${satirlar.length} kalem karşılaştırıldı',
    durum: satirlar.isEmpty ? KDurum.veriYok : KDurum.izleniyor,
    aciklama: '${_ayTam[b.ay - 1]} ve ${_ayTam[s.ay - 1]} sayımları arasındaki düşüş, ${_ayTam[s.ay - 1]} ayında kayıtlı tüketimle karşılaştırılır. '
        'Hasat girişi ve çiftlikler arası sevk farkı açıklayabilir; açıklanamayan fark fire veya kayıt hatasıdır.',
    duzeltme: 'Yem girişleri (hasat, satın alma, sevk) sayım dosyasına ayrı satır olarak yazılmalı.',
    satirlar: satirlar,
  );
}

KKontrol _satilanSutKontrol(List<GunlukSatir> gunluk, CiftlikRaporu? r) {
  const ad = 'Günlük satılan süt ↔ muhasebe satış miktarı';
  if (r == null || gunluk.isEmpty) {
    return const KKontrol(ad: ad, sonuc: 'Bekleniyor', durum: KDurum.veriYok, aciklama: 'Günlük kayıt veya muhasebe verisi yok.');
  }
  final satirlar = <(String, String)>[];
  var bozuk = false;
  for (final b in r.birimAylar(kSekersut)) {
    final gunler = [for (final x in gunluk) if (x.tarih.year == b.yil && x.tarih.month == b.ayNo) x];
    if (gunler.length < _gun(b.yil, b.ayNo) - 1) continue;
    final f = gunler.fold(0.0, (s, x) => s + x.fethiye.satilan);
    final p = r.birimAylar(kPangev).where((x) => x.yil == b.yil && x.ayNo == b.ayNo).firstOrNull;
    final e = gunler.fold(0.0, (s, x) => s + x.erentepe.satilan);
    final fo = b.satisMiktar == 0 ? 0 : (f - b.satisMiktar).abs() / b.satisMiktar;
    if (fo > 0.03) bozuk = true;
    satirlar.add(('Şekersüt · ${_ayEt(b.yil, b.ayNo)}', 'günlük ${sayi(f)} · muhasebe ${sayi(b.satisMiktar)}'));
    if (p != null) {
      if (p.satisMiktar > 0 && (e - p.satisMiktar).abs() / p.satisMiktar > 0.03) bozuk = true;
      satirlar.add(('Pan-Gev · ${_ayEt(b.yil, b.ayNo)}', 'günlük ${sayi(e)} · muhasebe ${sayi(p.satisMiktar)}'));
    }
  }
  if (satirlar.isEmpty) {
    final ilk = (gunluk.toList()..sort((a, b) => a.tarih.compareTo(b.tarih))).first.tarih;
    return KKontrol(
        ad: ad, sonuc: 'Bekleniyor', durum: KDurum.veriYok,
        aciklama: 'Günlük kayıt ${ilk.day}.${ilk.month}.${ilk.year} tarihinde başlıyor; aynı ayın muhasebesi kapanınca çalışır.');
  }
  return KKontrol(
    ad: ad,
    sonuc: bozuk ? 'Tutarsız' : 'Tutarlı',
    durum: bozuk ? KDurum.uyari : KDurum.hedefte,
    aciklama: 'Günlük raporlardaki satılan süt toplamı muhasebedeki satış miktarıyla %3 içinde tutmalı.',
    duzeltme: bozuk ? 'Günlük süt kayıtları ile süt alıcısının teslim belgeleri ay sonunda karşılaştırılmalı.' : '',
    satirlar: satirlar,
  );
}
