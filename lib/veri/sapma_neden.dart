// Süt maliyeti sapmasının ayrıntılı nedenleri ("Neden? Ayrıntılı döküm").
//
//  • Yem: Maliyet Takip › YEM (anaç bloğu) malzeme tüketimi; artış fiyat, miktar (kg/anaç/gün) ve verim
//    (L/sağmal/gün) etkisine ayrılır. Karşılaştırma aynı yılın önceki aylarıyla yapılır (yem sayfası yıllıktır).
//    Diğer süt çiftliğinin aynı ayı karşılaştırma olarak verilir (fiyat artışı ortak mı, çiftliğe özgü mü).
//  • Amortisman: muhasebe gider raporu hesap kırılımı; bütün varlık grupları benzer oranda arttıysa
//    "olası dönem sonu kaydı" olarak işaretlenir (yorum, kesin bilgi değil).
//  • İşçilik: muhasebedeki personel giderleri yalnızca grup toplamıdır (KVKK: kişi bazında bilgi yok).
//    Muhasebe toplamı değişmediği hâlde rapordaki direkt işçilik arttıysa "olası dağıtım farkı" denir.
//  • Araç kaynaklı hesaplar: akaryakıt, taşıt bakım, kira, sigorta, personel taşıma.
//  • Genel üretim giderleri: kalan muhasebe hesapları (sigorta, elektrik, veteriner ilacı, bakım…).
// Kaynak sayıları; tahmin ya da uydurma rakam kullanılmaz, eksik veri olan bölüm gösterilmez.

import 'ciftlik_rapor.dart';
import 'ciftlik_rapor_tam.dart';
import 'maliyet_takip.dart';
import 'stok_suru.dart';

/// Bölüm etiketi: kaynakta doğrudan görülen artış mı, yorum mu.
enum NedenTuru { gercek, muhasebeKaydi, dagitimFarki, bilgi }

class NedenSatiri {
  const NedenSatiri(this.etiket, this.deger, {this.yon = 0});
  final String etiket, deger;

  /// 1: maliyeti artırıcı, -1: azaltıcı, 0: nötr.
  final int yon;
}

class NedenBolumu {
  const NedenBolumu(this.baslik, this.tur, this.satirlar, {this.not = '', this.olasi = false});
  final String baslik, not;
  final NedenTuru tur;
  final List<NedenSatiri> satirlar;

  /// Etiketteki açıklama kaynaktan değil yorumdan geliyorsa (ör. "olası dönem sonu kaydı").
  final bool olasi;
}

/// Süt çiftliği tanımı: muhasebe üretim yeri, yem bloğu ve muhasebe birim ürünü.
class SutCiftligi {
  const SutCiftligi(this.ad, this.uy, this.yemGrubu, this.urun);
  final String ad, uy, yemGrubu, urun;
}

const kSutCiftlikTanimlari = [
  SutCiftligi('Şekersüt', '1613', 'Şekersüt anaç', kSekersut),
  SutCiftligi('Pan-Gev', '1614', 'Pan-Gev anaç', kPangev),
];

String _s(double v, int o) {
  final t = v.abs().toStringAsFixed(o).split('.');
  final b = t[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return '${v < 0 ? '−' : ''}$b${o > 0 ? ',${t[1]}' : ''}';
}

String _tlL(double v) => '${v >= 0 ? '+' : '−'}${_s(v.abs(), 2)} ₺/L';
String _bin(double v) => v.abs() >= 1e6 ? '${_s(v / 1e6, 2)} mn ₺' : '${_s(v / 1e3, 0)} bin ₺';
int _gun(int yil, int ay) => DateTime(yil, ay + 1, 0).day;
const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

/// Yem ayrıştırması (fiyat / miktar / verim).
class YemAyristirma {
  const YemAyristirma({
    required this.tlL,
    required this.bazTlL,
    required this.fiyatEtkisi,
    required this.miktarEtkisi,
    required this.kgAnacEyl,
    required this.kgAnacBaz,
    required this.verim,
    required this.verimBaz,
    required this.kalemFiyat,
    required this.kalemMiktar,
    required this.bazAd,
  });
  final double tlL, bazTlL, fiyatEtkisi, miktarEtkisi, kgAnacEyl, kgAnacBaz;
  final double? verim, verimBaz;
  final String bazAd;

  /// (malzeme, baz fiyat, ay fiyatı, tutar etkisi ₺)
  final List<(String, double, double, double)> kalemFiyat;

  /// (malzeme, baz kg/anaç/gün, ay kg/anaç/gün, ₺/L etkisi)
  final List<(String, double, double, double)> kalemMiktar;
}

YemAyristirma? yemAyristir(SutCiftligi c, int yil, int ay, MaliyetTakip mt, CiftlikRaporu muhasebe, SuruHareketleri suru) {
  if (ay < 2) return null;
  // Maliyet Takip dosyası yıllıktır: yalnızca kendi yılı için kullanılır.
  final my = RegExp(r'20\d\d').firstMatch(mt.kaynak);
  if (my != null && int.parse(my[0]!) != yil) return null;
  final yem = [for (final x in mt.yem) if (x.grup == c.yemGrubu && x.ay <= ay && x.tutar != null) x];
  BirimAy? b(int a) => muhasebe.birimAylar(c.urun).where((x) => x.yil == yil && x.ayNo == a && !x.tutarsiz && x.miktar > 0).firstOrNull;
  double? anac(int a) {
    final s = suru.deger(c.ad, yil, a, 'SAĞMAL'), k = suru.deger(c.ad, yil, a, 'KURU');
    return s == null || s == 0 ? null : s + (k ?? 0);
  }

  final bazAylar = [
    for (var a = 1; a < ay; a++)
      if (b(a) != null && anac(a) != null && yem.any((x) => x.ay == a && x.miktar > 0)) a
  ];
  final e = b(ay), an = anac(ay);
  if (bazAylar.length < 2 || e == null || an == null) return null;
  final malzemeler = {for (final x in yem) x.malzeme};
  double q(String m, Iterable<int> aylar) => yem.where((x) => x.malzeme == m && aylar.contains(x.ay)).fold(0.0, (s, x) => s + x.miktar);
  double t(String m, Iterable<int> aylar) => yem.where((x) => x.malzeme == m && aylar.contains(x.ay)).fold(0.0, (s, x) => s + x.tutar!);
  final bazLitre = bazAylar.fold(0.0, (s, a) => s + b(a)!.miktar);
  final bazAnacGun = bazAylar.fold(0.0, (s, a) => s + anac(a)! * _gun(yil, a));
  final anacGun = an * _gun(yil, ay);
  var bazTop = 0.0, eylTop = 0.0, eylBazFiyat = 0.0, qBaz = 0.0, qEyl = 0.0;
  final kf = <(String, double, double, double)>[], km = <(String, double, double, double)>[];
  for (final m in malzemeler) {
    final qb = q(m, bazAylar), tb = t(m, bazAylar), qe = q(m, [ay]), te = t(m, [ay]);
    bazTop += tb;
    eylTop += te;
    qBaz += qb;
    qEyl += qe;
    final pb = qb > 0 ? tb / qb : null;
    if (pb != null && qe > 0) {
      eylBazFiyat += qe * pb;
      kf.add((m, pb, te / qe, qe * (te / qe - pb)));
    } else {
      eylBazFiyat += te;
    }
    if (pb != null) km.add((m, qb / bazAnacGun, qe / anacGun, (qe / anacGun - qb / bazAnacGun) * anacGun * pb / e.miktar));
  }
  if (bazTop == 0 || eylTop == 0) return null;
  final sag = suru.deger(c.ad, yil, ay, 'SAĞMAL')!;
  final bazSag = bazAylar.fold(0.0, (s, a) => s + suru.deger(c.ad, yil, a, 'SAĞMAL')! * _gun(yil, a));
  kf.sort((a, b) => b.$4.abs().compareTo(a.$4.abs()));
  km.sort((a, b) => b.$4.abs().compareTo(a.$4.abs()));
  return YemAyristirma(
    tlL: eylTop / e.miktar,
    bazTlL: bazTop / bazLitre,
    fiyatEtkisi: (eylTop - eylBazFiyat) / e.miktar,
    miktarEtkisi: eylBazFiyat / e.miktar - bazTop / bazLitre,
    kgAnacEyl: qEyl / anacGun,
    kgAnacBaz: qBaz / bazAnacGun,
    verim: e.miktar / sag / _gun(yil, ay),
    verimBaz: bazLitre / bazSag,
    kalemFiyat: kf,
    kalemMiktar: km,
    bazAd: bazAylar.length == ay - 1 ? '${_aylar[0]}–${_aylar[ay - 2]}' : '${bazAylar.length} ay',
  );
}

/// Muhasebe gider raporu: üretim yeri, yıl, ay için hesap → tutar (personel grupları grup adıyla).
Map<String, double> _hesaplar(CiftlikRaporTam tam, String uy, int yil, int ay, bool Function(CrGider) secim) {
  final m = <String, double>{};
  for (final g in tam.gider) {
    if (g.yil != yil || g.ay != ay || !_uyEs(g.uy, uy) || !secim(g)) continue;
    final ad = g.hesap.isEmpty ? g.grup : g.hesap;
    m[ad] = (m[ad] ?? 0) + g.tutar;
  }
  return m;
}

bool _uyEs(String a, String uy) => a.trim() == uy || a.trim().startsWith('$uy ');

/// Önceki 12 ayın (yıl/ay) listesi.
List<(int, int)> _once12(int yil, int ay) => [
      for (var i = 12; i >= 1; i--)
        (DateTime(yil, ay - i).year, DateTime(yil, ay - i).month),
    ];

/// (ay tutarı, önceki 12 ayın ortalaması, önceki ay tutarı) hesap bazında.
Map<String, (double, double, double)> _karsilastir(CiftlikRaporTam tam, String uy, int yil, int ay, bool Function(CrGider) secim) {
  final simdi = _hesaplar(tam, uy, yil, ay, secim);
  final once = _once12(yil, ay);
  final toplam = <String, double>{};
  var dolu = 0;
  for (final (y, a) in once) {
    final h = _hesaplar(tam, uy, y, a, secim);
    if (h.isNotEmpty) dolu++;
    for (final e in h.entries) {
      toplam[e.key] = (toplam[e.key] ?? 0) + e.value;
    }
  }
  if (dolu == 0) return const {};
  final onceki = _hesaplar(tam, uy, once.last.$1, once.last.$2, secim);
  return {
    for (final k in {...simdi.keys, ...toplam.keys}) k: (simdi[k] ?? 0, (toplam[k] ?? 0) / dolu, onceki[k] ?? 0),
  };
}

String _kucuk(String s) => s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

String _hesapAdi(String h) {
  final a = h.replaceFirst(RegExp(r'^\d+\s+'), '').replaceFirst(RegExp(r'^AMORTİSMAN\s*-\s*'), '').trim();
  return a.isEmpty ? h : '${a[0]}${_kucuk(a).substring(1)}';
}

/// Süt maliyeti sapmasının ayrıntılı nedenleri; veri yoksa boş liste.
List<NedenBolumu> sutMaliyetNedenleri({
  required SutCiftligi c,
  required int yil,
  required int ay,
  required CiftlikRaporu muhasebe,
  required SuruHareketleri suru,
  MaliyetTakip? mt,
  CiftlikRaporTam? tam,
}) {
  final out = <NedenBolumu>[];
  final b = muhasebe.birimAylar(c.urun).where((x) => x.yil == yil && x.ayNo == ay && !x.tutarsiz && x.miktar > 0).firstOrNull;
  if (b == null) return out;

  // 1) Yem
  if (mt != null) {
    final y = yemAyristir(c, yil, ay, mt, muhasebe, suru);
    if (y != null) {
      final satirlar = <NedenSatiri>[
        NedenSatiri('Yem / litre', '${_s(y.tlL, 2)} ₺ (${y.bazAd} ort. ${_s(y.bazTlL, 2)})', yon: y.tlL > y.bazTlL ? 1 : -1),
        NedenSatiri('Fiyat etkisi', _tlL(y.fiyatEtkisi), yon: y.fiyatEtkisi.sign.toInt()),
        NedenSatiri('Miktar / rasyon etkisi', _tlL(y.miktarEtkisi), yon: y.miktarEtkisi.sign.toInt()),
        NedenSatiri('Yem / anaç / gün', '${_s(y.kgAnacBaz, 1)} → ${_s(y.kgAnacEyl, 1)} kg', yon: y.kgAnacEyl > y.kgAnacBaz ? 1 : -1),
        if (y.verim != null && y.verimBaz != null)
          NedenSatiri('Süt / sağmal / gün', '${_s(y.verimBaz!, 2)} → ${_s(y.verim!, 2)} L', yon: y.verim! < y.verimBaz! ? 1 : -1),
        for (final x in y.kalemFiyat.where((x) => x.$4.abs() >= 20000).take(4))
          NedenSatiri('${_baslik(x.$1)} fiyatı', '${_s(x.$2, 2)} → ${_s(x.$3, 2)} ₺/kg (${x.$4 >= 0 ? '+' : '−'}${_bin(x.$4.abs())})',
              yon: x.$4.sign.toInt()),
        for (final x in y.kalemMiktar.where((x) => x.$4.abs() >= 0.15).take(4))
          NedenSatiri('${_baslik(x.$1)} miktarı', '${_s(x.$2, 1)} → ${_s(x.$3, 1)} kg/anaç/gün (${_tlL(x.$4)})', yon: x.$4.sign.toInt()),
      ];
      // Diğer süt çiftliği aynı ay: fiyat artışı ortak mı?
      final diger = kSutCiftlikTanimlari.where((x) => x.ad != c.ad).firstOrNull;
      final d = diger == null ? null : yemAyristir(diger, yil, ay, mt, muhasebe, suru);
      var not = '';
      if (d != null) {
        satirlar.add(NedenSatiri('${diger!.ad} (karşılaştırma)',
            'yem ${_tlL(d.tlL - d.bazTlL)}, fiyat etkisi ${_tlL(d.fiyatEtkisi)}'
                '${d.verim != null && d.verimBaz != null ? ', verim ${_s(d.verimBaz!, 1)} → ${_s(d.verim!, 1)} L' : ''}'));
        final ortakFiyat = y.fiyatEtkisi > 0.2 && d.fiyatEtkisi > 0.2;
        final verimFarki = y.verim != null && y.verimBaz != null && d.verim != null && d.verimBaz != null &&
            y.verim! < y.verimBaz! && d.verim! >= d.verimBaz!;
        not = [
          if (ortakFiyat) 'Yem fiyat artışı ${diger.ad}\'de de var; çiftliğe özgü değil, satın alma tarafında değerlendirilmeli.',
          if (verimFarki) '${diger.ad}\'de yem artarken verim de arttı; ${c.ad}\'te yem artışı süte dönüşmedi.',
        ].join(' ');
      }
      out.add(NedenBolumu('Hammadde (yem)', y.tlL > y.bazTlL ? NedenTuru.gercek : NedenTuru.bilgi, satirlar,
          not: not.isEmpty ? 'Karşılaştırma ${y.bazAd} $yil ortalamasıyla (yem sayfası yıllıktır).' : not));
    }
  }

  if (tam == null || tam.gider.isEmpty) return out;

  // 2) Amortisman
  final am = _karsilastir(tam, c.uy, yil, ay, (g) => g.grup.startsWith('41.') && !g.hesap.contains('BAKIM'));
  final amDolu = am.entries.where((e) => e.value.$1 > 0 || e.value.$2 > 0).toList()..sort((a, b) => b.value.$1.compareTo(a.value.$1));
  if (amDolu.isNotEmpty) {
    final oranlar = [for (final e in amDolu) if (e.value.$3 > 0 && e.value.$1 > 0) e.value.$1 / e.value.$3]..sort();
    final medyan = oranlar.isEmpty ? 1.0 : oranlar[oranlar.length ~/ 2];
    final benzer = oranlar.where((o) => (o / medyan - 1).abs() <= 0.15).length;
    final donemSonu = oranlar.length >= 4 && medyan >= 1.25 && benzer >= oranlar.length - 1;
    final top = amDolu.fold(0.0, (s, e) => s + e.value.$1), topOrt = amDolu.fold(0.0, (s, e) => s + e.value.$2);
    out.add(NedenBolumu(
      'Amortisman',
      donemSonu ? NedenTuru.muhasebeKaydi : (top > topOrt * 1.1 ? NedenTuru.gercek : NedenTuru.bilgi),
      [
        NedenSatiri('Muhasebe toplamı', '${_bin(top)} (12 ay ort. ${_bin(topOrt)})', yon: top > topOrt ? 1 : -1),
        for (final e in amDolu.take(6))
          NedenSatiri(_hesapAdi(e.key), '${_bin(e.value.$3)} → ${_bin(e.value.$1)}', yon: e.value.$1 > e.value.$3 ? 1 : (e.value.$1 < e.value.$3 ? -1 : 0)),
      ],
      olasi: donemSonu,
      not: donemSonu
          ? '$benzer varlık grubu önceki aya göre benzer oranda (yaklaşık ${_s(medyan, 2)} kat) arttı; olası dönem sonu kaydı. '
              'Varlık bazında döküm için muhasebeden sabit kıymet listesi gerekir.'
          : 'Varlık bazında döküm için muhasebeden sabit kıymet listesi gerekir.',
    ));
  }

  // 3) İşçilik (muhasebede yalnızca personel grup toplamları; kişi bazında bilgi yok)
  final pe = _karsilastir(tam, c.uy, yil, ay, (g) => RegExp(r'^\s*[23]\.').hasMatch(g.grup) && !g.hesap.contains('TAŞIMA'));
  if (pe.isNotEmpty) {
    final top = pe.values.fold(0.0, (s, x) => s + x.$1), ort = pe.values.fold(0.0, (s, x) => s + x.$2);
    final once = [for (final (y2, a2) in _once12(yil, ay)) muhasebe.birimAylar(c.urun).where((x) => x.yil == y2 && x.ayNo == a2 && !x.tutarsiz && x.miktar > 0).firstOrNull]
        .whereType<BirimAy>()
        .toList();
    double dL(BirimAy x) => (x.bilesen['Direkt işçilik'] ?? 0) / x.miktar;
    final direkt = dL(b), direktOrt = once.isEmpty ? null : once.fold(0.0, (s, x) => s + dL(x)) / once.length;
    // Muhasebedeki personel gideri artmamışken (±%5 içinde ya da azalmış) rapordaki direkt işçilik belirgin artmışsa dağıtım farkıdır.
    final ledgerSabit = ort > 0 && top <= ort * 1.05;
    final dagitim = ledgerSabit && direktOrt != null && direkt - direktOrt > 0.3;
    out.add(NedenBolumu(
      'İşçilik',
      dagitim ? NedenTuru.dagitimFarki : (top > ort * 1.05 ? NedenTuru.gercek : NedenTuru.bilgi),
      [
        NedenSatiri('Muhasebe personel gideri', '${_bin(top)} (12 ay ort. ${_bin(ort)})', yon: top > ort * 1.02 ? 1 : (top < ort * 0.98 ? -1 : 0)),
        if (direktOrt != null)
          NedenSatiri('Rapordaki direkt işçilik', '${_s(direktOrt, 2)} → ${_s(direkt, 2)} ₺/L', yon: direkt > direktOrt ? 1 : -1),
        for (final e in (pe.entries.toList()..sort((a, b) => (b.value.$1 - b.value.$2).abs().compareTo((a.value.$1 - a.value.$2).abs()))).take(3))
          NedenSatiri(e.key.replaceFirst(RegExp(r'^\s*\d+\.'), ''), '${_bin(e.value.$1)} (ort. ${_bin(e.value.$2)})',
              yon: e.value.$1 > e.value.$2 ? 1 : -1),
      ],
      olasi: dagitim,
      not: '${dagitim ? 'Muhasebedeki personel gideri ${top < ort * 0.95 ? 'azaldığı' : 'değişmediği'} hâlde rapor işçiliğin daha büyük kısmını direkt işçilik olarak dağıtmış; olası dağıtım farkı. ' : ''}'
          'Kişi bazında bilgi gösterilmez.',
    ));
  }

  // 4) Araç kaynaklı hesaplar
  final ar = _karsilastir(tam, c.uy, yil, ay,
      (g) => RegExp(r'MOTORİN|AKARYAKIT|TAŞIT|ARAÇ|PERSONEL TAŞIMA').hasMatch(g.hesap) && !g.grup.startsWith('41.'));
  final arDolu = ar.entries.where((e) => e.value.$1 > 0 || e.value.$2 > 0).toList()
    ..sort((a, b) => (b.value.$1 - b.value.$2).abs().compareTo((a.value.$1 - a.value.$2).abs()));
  if (arDolu.isNotEmpty) {
    out.add(NedenBolumu('Araç kaynaklı', NedenTuru.bilgi, [
      for (final e in arDolu.take(5))
        NedenSatiri(_hesapAdi(e.key), '${_bin(e.value.$1)} (ort. ${_bin(e.value.$2)})',
            yon: e.value.$1 > e.value.$2 * 1.1 ? 1 : (e.value.$1 < e.value.$2 * 0.9 ? -1 : 0)),
    ]));
  }

  // 5) Genel üretim giderleri: amortisman, personel ve araç dışındaki muhasebe hesapları
  final aracRe = RegExp(r'MOTORİN|AKARYAKIT|TAŞIT|ARAÇ|PERSONEL TAŞIMA');
  bool genel(CrGider g) =>
      g.hesap.isNotEmpty && !g.grup.startsWith('41.') && !RegExp(r'^\s*[23]\.').hasMatch(g.grup) && !aracRe.hasMatch(g.hesap);
  final ge = _karsilastir(tam, c.uy, yil, ay, genel);
  final geDolu = ge.entries.where((e) => e.value.$1 > 0 || e.value.$2 > 0).toList()
    ..sort((a, b) => (b.value.$1 - b.value.$2).abs().compareTo((a.value.$1 - a.value.$2).abs()));
  if (geDolu.isNotEmpty) {
    final top = ge.values.fold(0.0, (s, x) => s + x.$1), ort = ge.values.fold(0.0, (s, x) => s + x.$2);
    // En çok artan kalem geçen yılın aynı ayına göre belirgin arttıysa not düşülür (kaynaktan hesaplanan oran).
    var not = '';
    final artan = geDolu.where((e) => e.value.$1 > e.value.$2).firstOrNull;
    if (artan != null) {
      final gy = _hesaplar(tam, c.uy, yil - 1, ay, genel)[artan.key] ?? 0;
      if (gy > 0 && artan.value.$1 / gy >= 1.5) {
        not = '${_hesapAdi(artan.key)} geçen yılın aynı ayına göre ${_s(artan.value.$1 / gy, 1)} kat '
            '(${_aylar[ay - 1]} ${yil - 1}: ${_bin(gy)}).';
      }
    }
    out.add(NedenBolumu(
      'Genel üretim giderleri',
      top > ort * 1.1 ? NedenTuru.gercek : NedenTuru.bilgi,
      [
        NedenSatiri('Muhasebe toplamı', '${_bin(top)} (12 ay ort. ${_bin(ort)})', yon: top > ort * 1.05 ? 1 : (top < ort * 0.95 ? -1 : 0)),
        for (final e in geDolu.take(5))
          NedenSatiri(_hesapAdi(e.key), '${_bin(e.value.$1)} (ort. ${_bin(e.value.$2)})',
              yon: e.value.$1 > e.value.$2 * 1.1 ? 1 : (e.value.$1 < e.value.$2 * 0.9 ? -1 : 0)),
      ],
      not: not,
    ));
  }
  return out;
}

String _baslik(String m) => m.isEmpty ? m : '${m[0]}${_kucuk(m).substring(1)}';
