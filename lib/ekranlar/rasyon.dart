/// Rasyon ve Yem Tüketimi: çiftliklerin aylık rasyon dosyalarından grup rasyonları, günlük ve aylık yem miktarı ve maliyeti,
/// hammadde ihtiyacı; muhasebe yem tüketimi, Maliyet Takip ve SAP envanteriyle karşılaştırma ve veri kalitesi uyarıları.
import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor_tam.dart';
import '../veri/rasyon.dart';
import '../veri/suru_envanteri.dart';
import 'bilesenler.dart';
import 'koordinasyon.dart';
import 'esk.dart' show tl;
import 'sureme.dart' show SaglikBeslenmeEkran;
import 'urun_karlilik.dart' show maliyetTakipVerisi;

class RasyonEkran extends StatefulWidget {
  const RasyonEkran({super.key, this.saglik = false});

  /// Sürü Sağlığı ve Beslenme görünümü: rasyon grupları, SAP envanteri, veteriner kayıtları ve metabolik profil birlikte.
  final bool saglik;
  @override
  State<RasyonEkran> createState() => _RasyonEkranState();
}

class _RasyonEkranState extends State<RasyonEkran> {
  late Future<Rasyonlar> _f = _yukle();
  Future<SuruEnvanteri?>? _suru;

  /// Görünüm: 'maliyet' (yem tüketimi dosyaları + muhasebe fiyatı) ya da 'beslenme' (aylık rasyon dosyaları).
  String _gorunum = 'maliyet';

  /// Kapsamdan ayrıntıya seçim yolu: yıl › ay › çiftlik › cins › grup › vardiya (ahırlar en altta).
  int? _yil, _aySec;
  String? _ciftlik, _cins, _grup;
  int? _vno;
  final Map<String, Future<YtAy>> _tDetaylar = {};

  final Map<String, Future<RsAy>> _detaylar = {};

  /// Kullanıcı kararı: otomatik yoklama yok. Sonuç her sabah hazırlanır; gün içinde ↻ ile güncellenir.
  Future<Rasyonlar> _yukle({String mod = 'hizli'}) async => Rasyonlar.json(await VeriDeposu.ben.rasyon(mod: mod));

  Future<RsAy> _detay(RsOzet o) => _detaylar.putIfAbsent('${o.ciftlik}|${o.yil}|${o.ay}', () async {
        final j = await VeriDeposu.ben.rasyonAy(o.ciftlik, o.yil, o.ay);
        if (j['ay'] is! Map<String, dynamic>) throw '${j['hata'] ?? 'Ay ayrıntısı alınamadı.'}';
        return RsAy.json(j['ay'] as Map<String, dynamic>);
      });

  Future<SuruEnvanteri?> _suruYukle() async {
    try {
      return SuruEnvanteri.json(await VeriDeposu.ben.suruEnvanteri());
    } catch (_) {
      return null;
    }
  }

  Future<YtAy> _tDetay(RsOzet o) => _tDetaylar.putIfAbsent('${o.ciftlik}|${o.yil}|${o.ay}', () async {
        final j = await VeriDeposu.ben.rasyonAy(o.ciftlik, o.yil, o.ay, tur: 'tuketim');
        if (j['ay'] is! Map<String, dynamic>) throw '${j['hata'] ?? 'Ay ayrıntısı alınamadı.'}';
        return YtAy.json(j['ay'] as Map<String, dynamic>);
      });

  void _yenile({String mod = 'tara'}) => setState(() {
        _detaylar.clear();
        _tDetaylar.clear();
        _f = _yukle(mod: mod);
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.saglik ? 'Sağlık ve Beslenme' : 'Rasyon ve Yem Tüketimi'), actions: [
        IconButton(tooltip: 'Yeni ve değişen dosyaları oku', icon: const Icon(Icons.refresh), onPressed: _yenile),
        PopupMenuButton<String>(
          onSelected: (_) => _yenile(mod: 'yeniden'),
          itemBuilder: (_) => const [PopupMenuItem(value: 'y', child: Text('Bütün dosyaları yeniden oku'))],
        ),
      ]),
      body: FutureBuilder<Rasyonlar>(
        future: _f,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(
                child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(),
                SizedBox(height: 14),
                Text('Rasyon özeti yükleniyor. Yeni ya da değişen dosya okunuyorsa birkaç dakika sürebilir.',
                    textAlign: TextAlign.center, style: TextStyle(color: Renk.soluk)),
              ]),
            ));
          }
          if (s.hasError) return HataGovde(mesaj: '${s.error}', yenile: _yenile);
          final r = s.data!;
          if (r.aylar.isEmpty && r.hazirlaniyor) {
            return const Center(
                child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.hourglass_top, size: 40, color: Renk.soluk),
                SizedBox(height: 14),
                Text('Rasyon dosyaları sunucuda arka planda okunuyor. Ekranı kapatsanız da okuma sürer; '
                    'birkaç dakika sonra ↻ ile sonucu alabilirsiniz.', textAlign: TextAlign.center, style: TextStyle(color: Renk.soluk)),
              ]),
            ));
          }
          if (r.aylar.isEmpty && r.tuketimler.isEmpty) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              const BilgiKutusu(yazi: 'Drive\'da rasyon ya da yem tüketimi dosyası bulunamadı.'),
              for (final h in r.hatalar) Padding(padding: const EdgeInsets.only(top: 8), child: BilgiKutusu(yazi: h, uyari: true)),
            ]);
          }
          if (widget.saglik) {
            return RefreshIndicator(
              onRefresh: () async => _yenile(),
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: _saglikEkrani(r)),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _yenile(),
            child: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'maliyet', icon: Icon(Icons.payments_outlined), label: Text('Tüketim ve maliyet')),
                  ButtonSegment(value: 'beslenme', icon: Icon(Icons.health_and_safety_outlined), label: Text('Beslenme ve rasyon')),
                ],
                selected: {_gorunum},
                onSelectionChanged: (x) => setState(() {
                  _gorunum = x.first;
                  _yolKes(1);
                }),
              ),
              const SizedBox(height: 10),
              const KoordineliPanel(tur: KoordineliTur.rasyon),
              if (r.hazirlaniyor)
                const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: BilgiKutusu(
                        yazi: 'Yeni ve değişen dosyalar sunucuda arka planda okunuyor; gösterilen sonuç bir önceki hazırlığa ait. '
                            'Birkaç dakika sonra ↻ ile güncel sonucu alabilirsiniz.')),
              if (r.eksik > 0 && !r.hazirlaniyor)
                Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: BilgiKutusu(uyari: true, yazi: '${r.eksik} dosya henüz okunmadı (süre sınırı). Yenile ile devam edilir.')),
              ..._hiyerarsi(r),
              if (r.zaman.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text('Özet hazırlanma zamanı: ${r.zaman} (her sabah 05:00\'te yenilenir; yeni dosya için ↻)',
                      style: const TextStyle(fontSize: 12, color: Renk.soluk)),
                ),
            ]),
          );
        },
      ),
    );
  }

  /// Seçim yolunu verilen düzeyden itibaren temizler (1: yıl, 2: ay, 3: çiftlik, 4: cins, 5: grup, 6: vardiya).
  void _yolKes(int d) {
    if (d <= 1) _yil = null;
    if (d <= 2) _aySec = null;
    if (d <= 3) _ciftlik = null;
    if (d <= 4) _cins = null;
    if (d <= 5) _grup = null;
    if (d <= 6) _vno = null;
  }

  Widget _yolCubugu() {
    final l = <(String, int)>[
      ('Yıllar', 1),
      if (_yil != null) ('$_yil', 2),
      if (_aySec != null) (rsAyAdlari[_aySec! - 1], 3),
      if (_ciftlik != null) (_ciftlik!, 4),
      if (_cins != null) (_cins == '_harita' ? 'Ahır haritası' : _cins!, 5),
      if (_grup != null) (_grup!, 6),
      if (_vno != null) (_vno == 0 ? 'Ahırlar' : '$_vno. vardiya', 7),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (var k = 0; k < l.length; k++) ...[
          if (k > 0) const Icon(Icons.chevron_right, size: 18, color: Renk.soluk),
          k == l.length - 1
              ? Text(l[k].$1, style: const TextStyle(fontWeight: FontWeight.w700))
              : InkWell(
                  onTap: () => setState(() => _yolKes(l[k].$2)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                    child: Text(l[k].$1, style: const TextStyle(color: Renk.mavi, fontWeight: FontWeight.w600)),
                  ),
                ),
        ],
      ]),
    );
  }

  Widget _duzeyKarti(String baslik, String alt, {String sag = '', VoidCallback? tik, Color? renk}) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        child: ListTile(
          onTap: tik,
          leading: renk == null ? null : Container(width: 6, height: 36, decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(3))),
          title: Text(baslik, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: alt.isEmpty ? null : Text(alt),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (sag.isNotEmpty) Text(sag, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (tik != null) const Icon(Icons.chevron_right, color: Renk.soluk),
          ]),
        ),
      );

  String _ozetMetni(Iterable<RsOzet> l, CiftlikRaporTam? muh) {
    final muhTl = l.fold(0.0, (t, o) => t + (muhasebeAyi(muh, o.ciftlik, o.yil, o.ay)?.tl ?? 0));
    if (_gorunum == 'maliyet') {
      final sis = l.fold(0.0, (t, o) => t + (o.sistemKg > 0 ? o.sistemKg : o.rasyonKg));
      return '${sayi(sis / 1000, ondalik: 0)} ton yem${muhTl > 0 ? ' · muhasebe ${tl(muhTl)}' : ''}';
    }
    final plan = l.fold(0.0, (t, o) => t + o.gunlukKg * o.gunSayisi);
    return 'rasyon planı ${sayi(plan / 1000, ondalik: 0)} ton';
  }

  /// Kapsamdan ayrıntıya: görünüm › yıl › ay › çiftlik › hayvan cinsi › grup › vardiya › ahırlar.
  List<Widget> _hiyerarsi(Rasyonlar r) {
    final maliyet = _gorunum == 'maliyet';
    final kaynak = maliyet ? r.tuketimler : r.aylar;
    final muh = VeriDeposu.ben.veri?.ciftlikRaporTam;
    final bilgi = BilgiKutusu(
        yazi: maliyet
            ? 'Kaynak: aylık yem tüketimi dosyaları ("RASYON TÜKETİM" sayfası). Miktarlar dosyadan, birim fiyatlar muhasebe yem tüketim kaydının '
                'o çiftlik ve ayki ortalamasından alınır. Maliyete esas tablo fire ve sayım farkları dahil sistem tüketimidir. Grup küpe listeleri yalnızca SAP envanteri ve veteriner kayıtlarıyla eşleştirmede kullanılır; küpe numaraları saklanmaz ve gösterilmez (KVKK).'
            : 'Kaynak: aylık rasyon dosyaları (Drive › RASYON). Grup rasyonları, kuru madde, ham protein, öğün sayısı, vardiya yükleme listeleri ve '
                'ahırlara dağıtım. Rasyon dosyasındaki fiyatlar kullanılmaz.');
    if (kaynak.isEmpty) {
      return [
        bilgi,
        const SizedBox(height: 8),
        BilgiKutusu(
            uyari: true,
            yazi: maliyet
                ? 'Yem tüketimi dosyası henüz okunmadı. Sunucu güncellemesinden sonra ↻ ile okumayı başlatın.'
                : 'Drive\'da adında "rasyon" geçen aylık rasyon dosyası bulunamadı.'),
      ];
    }
    final l = <Widget>[_yolCubugu()];
    // 1. Yıl
    if (_yil == null) {
      final yillar = {for (final o in kaynak) o.yil}.toList()..sort((a, b) => b - a);
      l.add(const BolumBasligi('Yıl seçin', ikon: Icons.calendar_today_outlined));
      for (final y in yillar) {
        final ol = kaynak.where((o) => o.yil == y);
        l.add(_duzeyKarti('$y', '${{for (final o in ol) o.ay}.length} ay · ${{for (final o in ol) o.ciftlik}.length} çiftlik · ${_ozetMetni(ol, muh)}',
            tik: () => setState(() => _yil = y)));
      }
      return [bilgi, const SizedBox(height: 8), ...l];
    }
    // 2. Ay
    if (_aySec == null) {
      final aylar = {for (final o in kaynak.where((o) => o.yil == _yil)) o.ay}.toList()..sort((a, b) => b - a);
      l.add(BolumBasligi('$_yil · ay seçin', ikon: Icons.date_range_outlined, aciklama: 'Bütün çiftliklerin ay toplamı'));
      for (final a in aylar) {
        final ol = kaynak.where((o) => o.yil == _yil && o.ay == a);
        l.add(_duzeyKarti('${rsAyAdlari[a - 1]} $_yil', '${ol.map((o) => o.ciftlik).join(', ')} · ${_ozetMetni(ol, muh)}',
            tik: () => setState(() => _aySec = a)));
      }
      return l;
    }
    // 3. Çiftlik
    final ayin = kaynak.where((o) => o.yil == _yil && o.ay == _aySec).toList();
    if (_ciftlik == null || !ayin.any((o) => o.ciftlik == _ciftlik)) {
      _ciftlik = null;
      l.add(BolumBasligi('${rsAyAdlari[_aySec! - 1]} $_yil · çiftlik seçin', ikon: Icons.agriculture_outlined));
      for (final o in ayin) {
        final g = muhasebeAyi(muh, o.ciftlik, o.yil, o.ay);
        l.add(_duzeyKarti(
            o.ciftlik,
            maliyet
                ? '${sayi(o.hayvan)} baş · sistem ${sayi(o.sistemKg / 1000, ondalik: 1)} ton · rasyona göre ${sayi(o.rasyonKg / 1000, ondalik: 1)} ton'
                    '${g == null ? '' : ' · muhasebe ${tl(g.tl)}'}'
                : '${sayi(o.hayvan)} baş · ${o.grupSayisi} grup · günlük ${sayi(o.gunlukKg / 1000, ondalik: 1)} ton',
            tik: () => setState(() => _ciftlik = o.ciftlik)));
      }
      return l;
    }
    final o = ayin.firstWhere((x) => x.ciftlik == _ciftlik);
    if (maliyet) {
      l.add(FutureBuilder<YtAy>(
        future: _tDetay(o),
        builder: (context, d) {
          if (d.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()));
          }
          if (d.hasError) return BilgiKutusu(yazi: '${d.error}', uyari: true);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _tuketimDuzey(d.data!, muh));
        },
      ));
    } else {
      final det = o.detay;
      l.add(det != null
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _beslenmeDuzey(r, det))
          : FutureBuilder<RsAy>(
              future: _detay(o),
              builder: (context, d) {
                if (d.connectionState != ConnectionState.done) {
                  return const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()));
                }
                if (d.hasError) return BilgiKutusu(yazi: '${d.error}', uyari: true);
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _beslenmeDuzey(r, d.data!));
              },
            ));
    }
    return l;
  }

  static const _cinsRenk = {'Sağmal': Renk.yesil, 'Düve': Color(0xFF9333EA), 'Besi': Renk.turuncu, 'Buzağı': Renk.mavi, 'Sınıflandırılmamış': Renk.soluk};

  /// Tüketim ve maliyet: çiftlik (cinsler) › cins (gruplar) › grup ayrıntısı.
  List<Widget> _tuketimDuzey(YtAy a, CiftlikRaporTam? muh) {
    final esas = a.esas;
    if (esas == null) return [const BilgiKutusu(uyari: true, yazi: 'Dosyada tüketim tablosu okunamadı.'), ..._tuketimKalite(a)];
    final m = yemTuketimMaliyeti(a, muh);
    YtGrup? ras(YtGrup g) => a.rasyon?.gruplar.where((x) => rsGrupAnahtari(x.ad) == rsGrupAnahtari(g.ad)).firstOrNull;
    if (_cins == null) return _tuketimAy(a, muh);
    final gl = esas.gruplar.where((g) => rsCins(g.ad) == _cins).toList();
    final tl0 = gl.fold<double>(0, (t, g) => t + m.grupTl(g)), bas = gl.fold<double>(0, (t, g) => t + g.hayvan);
    return [
      GostergeIzgarasi(kartlar: [
        GostergeKarti(ikon: Icons.payments_outlined, renk: Renk.amber, baslik: '$_cins · aylık maliyet', deger: muh == null ? '—' : tl(tl0),
            alt: 'sistem tüketimi × muhasebe fiyatı'),
        GostergeKarti(ikon: Icons.pets_outlined, baslik: 'Hayvan', deger: '${sayi(bas)} baş', alt: '${gl.length} grup'),
        GostergeKarti(ikon: Icons.calculate_outlined, renk: Renk.mavi, baslik: 'Baş başı günlük',
            deger: muh == null || bas == 0 ? '—' : tl(tl0 / bas / a.gunSayisi), alt: '${a.gunSayisi} gün'),
      ]),
      BolumBasligi('$_cins · gruplar', ikon: Icons.groups_outlined, aciklama: 'Gruba dokunarak hammadde ve maliyet ayrıntısını açın'),
      for (final g in gl)
        _duzeyKarti(
            g.ad,
            '${sayi(g.hayvan)} baş · ${sayi(g.aylikKg / 1000, ondalik: 1)} ton'
            '${ras(g) != null && (ras(g)!.aylikKg - g.aylikKg).abs() > 1 ? ' (rasyona göre ${sayi(ras(g)!.aylikKg / 1000, ondalik: 1)} ton)' : ''}'
            '${m.basGunlukTl(g) != null && muh != null ? ' · baş/gün ${tl(m.basGunlukTl(g))}' : ''}',
            sag: muh == null ? '' : tl(m.grupTl(g)),
            tik: () => _ytGrupAc(g, ras(g), m)),
      const Padding(
        padding: EdgeInsets.only(top: 4),
        child: Text('Yem tüketimi dosyalarında vardiya ve ahır kırılımı yoktur; vardiya ve ahırlar "Beslenme ve rasyon" bölümündedir.',
            style: TextStyle(fontSize: 12, color: Renk.soluk)),
      ),
    ];
  }

  /// Beslenme ve rasyon: çiftlik (cinsler) › cins (gruplar) › grup (vardiyalar) › vardiya (ahırlar + harita).
  List<Widget> _beslenmeDuzey(Rasyonlar r, RsAy a) {
    if (_cins == '_harita') return _yerleske(a).isEmpty ? [const BilgiKutusu(yazi: 'Bu ayın rasyon dosyasında ahır yerleşke sayfası yok.')] : _yerleske(a);
    if (_cins == null) return _ayGovde(r, a);
    final gl = a.gruplar.where((g) => rsCins(g.ad) == _cins).toList();
    if (_grup == null || !gl.any((g) => g.ad == _grup)) {
      _grup = null;
      return [
        BolumBasligi('$_cins · gruplar', ikon: Icons.groups_outlined, aciklama: 'Gruba dokunarak vardiya ve ahır dağıtımına inin'),
        for (final g in gl)
          _duzeyKarti(
              g.ad,
              [
                g.hayvan > 0 ? '${sayi(g.hayvan)} baş' : 'bu ay hayvan yok',
                if (g.ogun > 0) '${sayi(g.ogun)} öğün',
                'baş başı ${sayi(g.basKg, ondalik: 1)} kg',
                if (g.km > 0) 'KM ${sayi(g.km, ondalik: 1)} kg',
                if (g.hpOrani > 0) 'HP %${sayi(g.hpOrani, ondalik: 1)}',
              ].join(' · '),
              sag: '${sayi(g.gunlukKg)} kg/gün',
              renk: _cinsRenk[_cins],
              tik: () => setState(() => _grup = g.ad)),
      ];
    }
    final g = gl.firstWhere((x) => x.ad == _grup);
    final vler = [
      for (final v in a.vardiyalar)
        if (v.gruplar.where((x) => rsGrupAnahtari(x.ad) == rsGrupAnahtari(g.ad)).firstOrNull case final vg?) (v, vg),
    ];
    if (_vno == null) {
      return [
        GostergeIzgarasi(kartlar: [
          GostergeKarti(ikon: Icons.pets_outlined, baslik: 'Hayvan', deger: '${sayi(g.hayvan)} baş', alt: 'yemlenen ${sayi(g.yemlenen)}'),
          GostergeKarti(ikon: Icons.restaurant_outlined, renk: Renk.yesil, baslik: 'Öğün', deger: g.ogun > 0 ? sayi(g.ogun) : '—',
              alt: 'günlük ${sayi(g.gunlukKg)} kg'),
          GostergeKarti(ikon: Icons.grain_outlined, renk: Renk.amber, baslik: 'Kuru madde', deger: g.km > 0 ? '${sayi(g.km, ondalik: 1)} kg' : '—',
              alt: g.hpOrani > 0 ? 'ham protein %${sayi(g.hpOrani, ondalik: 1)}' : 'baş başı / gün'),
        ]),
        const BolumBasligi('Rasyon', ikon: Icons.receipt_long_outlined),
        VeriTablosu(
          basliklar: const ['Hammadde', 'Baş/gün kg', 'Pay', 'Grup günlük kg'],
          ilkSutunGenislik: 150,
          vurguluSonSatir: true,
          satirlar: [
            for (final x in g.kalemler)
              [x.ad, sayi(x.miktar, ondalik: x.miktar < 1 ? 3 : 1), g.basKg > 0 ? '%${sayi(x.miktar / g.basKg * 100, ondalik: 1)}' : '—', sayi(x.gunlukKg)],
            ['Toplam', sayi(g.basKg, ondalik: 2), '', sayi(g.gunlukKg)],
          ],
        ),
        ..._besinBolumu(r, g),
        const BolumBasligi('Vardiyalar', ikon: Icons.local_shipping_outlined, aciklama: 'Vardiyaya dokunarak yükleme listesi, ahırlar ve haritaya inin'),
        for (final (v, vg) in vler)
          _duzeyKarti('${v.no}. vardiya', 'mikser ${sayi(vg.toplamKg)} kg · ${vg.ahirlar.length} ahıra dağıtım${v.tarih.isNotEmpty ? ' · ${v.tarih}' : ''}',
              tik: () => setState(() => _vno = v.no)),
        if (vler.isEmpty || g.ogun <= 1 && vler.length < 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(vler.isEmpty ? 'Bu grup vardiya yükleme listelerinde yok.' : 'Günde ${sayi(g.ogun)} öğün; tek vardiyada yükleniyor.',
                style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
          ),
        _duzeyKarti('Ahırlar', '${g.ahirlar.length} ahır · grup sayfasındaki günlük dağıtım ve harita', tik: () => setState(() => _vno = 0)),
      ];
    }
    // Ahırlar: vardiya seçiliyse o vardiyanın dağıtımı, değilse grup sayfasındaki günlük dağıtım; harita bu grubun bölmelerini gösterir.
    final sec = vler.where((x) => x.$1.no == _vno).firstOrNull;
    return [
      if (sec != null) ...[
        BolumBasligi('${sec.$1.no}. vardiya · mikser yükleme', ikon: Icons.local_shipping_outlined, aciklama: sec.$1.sayfa),
        VeriTablosu(
          basliklar: const ['Hammadde', 'Vardiya kg', 'Yükleme (kümülatif)'],
          ilkSutunGenislik: 150,
          satirlar: [for (final k in sec.$2.kalemler) [k.ad, sayi(k.kg), sayi(k.yukleme)]],
        ),
        BolumBasligi('${sec.$1.no}. vardiya · ahırlara dağıtım', ikon: Icons.warehouse_outlined),
        VeriTablosu(
          basliklar: const ['Ahır', 'Hayvan', 'Verilen kg', 'Oran', 'Mikserde kalan'],
          ilkSutunGenislik: 150,
          satirlar: [
            for (final h in sec.$2.ahirlar) [h.ad, sayi(h.hayvan), sayi(h.kg), h.yuzde > 0 ? sayi(h.yuzde, ondalik: 2) : '—', sayi(h.kalan)],
          ],
        ),
      ] else ...[
        BolumBasligi('${g.ad} · ahırlar', ikon: Icons.warehouse_outlined, aciklama: 'Grup sayfasındaki günlük dağıtım'),
        VeriTablosu(
          basliklar: const ['Ahır', 'Hayvan', 'Yemlenen', 'Günlük kg', 'Öğünde kg', 'Oran'],
          ilkSutunGenislik: 150,
          satirlar: [
            for (final h in g.ahirlar)
              [h.ad, sayi(h.hayvan), sayi(h.yemlenen), sayi(h.gunlukKg), sayi(h.ogundeKg), h.oran > 0 ? sayi(h.oran, ondalik: 2) : '—'],
          ],
        ),
      ],
      ..._yerleske(a, yalniz: g),
    ];
  }

  String _miktar((double, String) x) => '${sayi(x.$1, ondalik: x.$1 < 10 ? 2 : x.$1 < 100 ? 1 : 0)} ${x.$2}';

  /// Şartnamesi olan katkılardan hayvan başına günlük asgari vitamin / mineral alımı.
  List<Widget> _besinBolumu(Rasyonlar r, RsGrup g) {
    if (r.sartnameler.isEmpty) return const [];
    final b = RsBesinAlimi(r.sartnameler, g);
    if (b.urunler.isEmpty && b.sartnamesiz.isEmpty) return const [];
    return [
      const BolumBasligi('Vitamin ve mineral · şartname değeri', ikon: Icons.science_outlined,
          aciklama: 'Hayvan başına günlük = rasyondaki miktar × satın alma şartnamesindeki 1 kg içerik (asgari değer; ürün analizi değildir)'),
      if (b.urunler.isEmpty)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text('Bu grubun rasyonunda şartnamesi bulunan katkı yok.', style: TextStyle(fontSize: 12.5, color: Renk.soluk)),
        ),
      for (final u in b.urunler) ...[
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 4),
          child: Text('${u.kalem.ad} · ${sayi(u.kalem.miktar * 1000)} g/baş/gün',
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
        ),
        VeriTablosu(
          basliklar: const ['Madde', 'Şartname (1 kg)', 'Baş/gün'],
          ilkSutunGenislik: 170,
          satirlar: [for (final x in u.satirlar) [x.ad, '${sayi(x.deger)} ${x.birim}', _miktar(x.gunluk)]],
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text('Kaynak: ${u.sartname.ad}${u.sartname.guncelleme.isNotEmpty ? ' (güncelleme ${u.sartname.guncelleme})' : ''}',
              style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
        ),
      ],
      if (b.toplam.isNotEmpty) ...[
        const Padding(
          padding: EdgeInsets.only(top: 4, bottom: 4),
          child: Text('Birden çok katkıdan gelen maddeler (toplam)', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
        ),
        VeriTablosu(
          basliklar: const ['Madde', 'Baş/gün', 'Katkılar'],
          metinSutunlari: const {0, 2},
          ilkSutunGenislik: 170,
          satirlar: [for (final x in b.toplam) [x.ad, _miktar(x.gunluk), x.urunler.join(', ')]],
        ),
      ],
      if (b.sartnamesiz.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Text('Şartnamesi bulunmayan katkılar (hesaba katılmadı): ${b.sartnamesiz.join(', ')}',
              style: const TextStyle(fontSize: 12, color: Renk.soluk)),
        ),
    ];
  }

  List<Widget> _tuketimAy(YtAy a, CiftlikRaporTam? muh) {
    final m = yemTuketimMaliyeti(a, muh);
    final esas = a.esas, ras = a.rasyon, sis = a.sistem;
    if (esas == null) return [const BilgiKutusu(uyari: true, yazi: 'Dosyada tüketim tablosu okunamadı.'), ..._tuketimKalite(a)];
    final g0 = muhasebeAyi(muh, a.ciftlik, a.yil, a.ay);
    final tl0 = m.blokTl(esas), hayvan = (ras ?? esas).hayvan;
    final anahtarlar = {...?ras?.hammaddeler.keys, ...?sis?.hammaddeler.keys, ...m.muhasebe.keys}.toList()
      ..sort((x, y) => ((esas.hammaddeler[y]?.$2 ?? 0) * (m.fiyat(y)?.fiyat ?? 0)).compareTo((esas.hammaddeler[x]?.$2 ?? 0) * (m.fiyat(x)?.fiyat ?? 0)));
    String ad(String k) => esas.hammaddeler[k]?.$1 ?? ras?.hammaddeler[k]?.$1 ?? k;
    return [
      const SizedBox(height: 10),
      GostergeIzgarasi(kartlar: [
        GostergeKarti(ikon: Icons.payments_outlined, renk: Renk.amber, baslik: 'Aylık yem maliyeti',
            deger: muh == null ? '—' : tl(tl0), alt: muh == null ? 'muhasebe verisi yüklenmedi' : '${sis != null ? 'sistem tüketimi' : 'rasyona göre'} × muhasebe fiyatı'),
        GostergeKarti(ikon: Icons.scale_outlined, renk: Renk.yesil, baslik: 'Aylık yem', deger: '${sayi(esas.aylikKg / 1000, ondalik: 1)} ton',
            alt: ras != null && sis != null ? 'rasyona göre ${sayi(ras.aylikKg / 1000, ondalik: 1)} ton' : ''),
        GostergeKarti(ikon: Icons.pets_outlined, baslik: 'Hayvan (ay ortalaması)', deger: '${sayi(hayvan)} baş', alt: '${esas.gruplar.length} grup'),
        GostergeKarti(ikon: Icons.calculate_outlined, renk: Renk.mavi, baslik: 'Baş başı günlük',
            deger: muh == null || hayvan == 0 ? '—' : tl(tl0 / hayvan / a.gunSayisi), alt: '${a.gunSayisi} gün'),
        if (g0 != null)
          GostergeKarti(ikon: Icons.receipt_long_outlined, renk: Renk.kirmizi, baslik: 'Muhasebe kaydı', deger: tl(g0.tl),
              alt: '${sayi(g0.kg / 1000, ondalik: 1)} ton · dosyadan ${fark(g0.kg / 1000 - esas.aylikKg / 1000)} ton'),
      ]),
      if (m.fiyatsiz.isNotEmpty && muh != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: BilgiKutusu(uyari: true, yazi: 'Muhasebede fiyatı bulunamadığı için maliyete katılmayanlar: ${m.fiyatsiz.join(', ')}.'),
        ),
      const BolumBasligi('Hayvan cinslerine göre', ikon: Icons.category_outlined, aciklama: 'Cinse dokunarak gruplara inin'),
      for (final c in rsCinsSirasi)
        if (esas.gruplar.where((g) => rsCins(g.ad) == c).toList() case final gl when gl.isNotEmpty)
          _duzeyKarti(c, '${sayi(gl.fold<double>(0, (t, g) => t + g.hayvan))} baş · ${gl.length} grup · ${sayi(gl.fold<double>(0, (t, g) => t + g.aylikKg) / 1000, ondalik: 1)} ton',
              sag: muh == null ? '' : tl(gl.fold<double>(0, (t, g) => t + m.grupTl(g))), renk: _cinsRenk[c], tik: () => setState(() => _cins = c)),
      const BolumBasligi('Hammaddelere göre', ikon: Icons.inventory_2_outlined,
          aciklama: 'Rasyona göre ve sistem (fire + sayım farkı dahil) tüketimi, muhasebe kaydıyla birlikte'),
      VeriTablosu(
        basliklar: const ['Hammadde', 'Rasyona göre kg', 'Sistem kg', 'Muhasebe kg', 'Birim TL', 'Tutar', 'Fiyat kaynağı'],
        ilkSutunGenislik: 150,
        vurguluSonSatir: true,
        satirlar: [
          for (final k in anahtarlar)
            [ad(k), ras?.hammaddeler[k] == null ? '—' : sayi(ras!.hammaddeler[k]!.$2), sis?.hammaddeler[k] == null ? '—' : sayi(sis!.hammaddeler[k]!.$2),
              m.muhasebe[k] == null ? '—' : sayi(m.muhasebe[k]!.$1), m.fiyat(k) == null ? '—' : sayi(m.fiyat(k)!.fiyat, ondalik: 2),
              m.fiyat(k) == null || esas.hammaddeler[k] == null ? '—' : tl(esas.hammaddeler[k]!.$2 * m.fiyat(k)!.fiyat), m.fiyat(k)?.kaynak ?? 'muhasebede yok'],
          ['Toplam', ras == null ? '—' : sayi(ras.aylikKg), sis == null ? '—' : sayi(sis.aylikKg),
            m.muhasebe.isEmpty ? '—' : sayi(m.muhasebe.values.fold<double>(0, (t, x) => t + x.$1)), '', tl(tl0), ''],
        ],
      ),
      const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Text('Tutar: maliyete esas tablodaki aylık kg × muhasebe birim fiyatı. Muhasebe kg: o ay muhasebeye işlenen yem tüketimi; '
            'dosyadaki sistem tüketimiyle farkı incelenmelidir.', style: TextStyle(fontSize: 12, color: Renk.soluk)),
      ),
      // Küpe–SAP eşleştirmesi ve sürü sağlığı tabloları Sağlık ve Beslenme ekranında (aynı tablo iki yerde olmasın).
      if (!widget.saglik && a.kupe?.saglik != null) _saglikBaglantisi(),
      if (widget.saglik) ..._kupeEsleme(a.kupe),
      if (widget.saglik) ..._saglik(a, muh == null ? null : m),
      ..._tuketimKalite(a),
    ];
  }

  /// Grup küpe listeleri × SAP envanteri: her grubun SAP cins, cinsiyet, menşei ve ırk dağılımı (yalnızca sayılar).
  List<Widget> _kupeEsleme(YtKupe? k) {
    if (k == null || k.gruplar.isEmpty && k.hata.isEmpty) return const [];
    String g(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
    String dagilim(YtKupeGrup x) => x.sirali.map((e) => '${ytSinifAdi(e.key)} ${sayi(e.value)}').join('; ');
    final aciklama = k.hata.isNotEmpty
        ? 'Eşleştirme yapılamadı'
        : k.sapYok
            ? 'Ay sonu SAP envanter dökümü bulunamadı; yalnızca liste sayıları gösteriliyor'
            : 'SAP ${k.sapTarih == null ? '' : g(k.sapTarih!)} dökümü · ${sayi(k.liste.toDouble())} küpeden ${sayi(k.bulunan.toDouble())} tanesi SAP\'te aktif';
    return [
      BolumBasligi('Grup listeleri ve SAP envanteri', ikon: Icons.qr_code_2_outlined, aciklama: aciklama),
      if (k.hata.isNotEmpty) BilgiKutusu(uyari: true, yazi: k.hata),
      if (k.gruplar.isNotEmpty)
        VeriTablosu(
          basliklar: k.sapYok
              ? const ['Grup', 'Listedeki baş']
              : const ['Grup', 'Listede', 'SAP\'te aktif', 'Çıkışı yapılmış', 'SAP\'te yok', 'Mükerrer', 'SAP sınıfı (cins · cinsiyet · menşei · ırk)'],
          ilkSutunGenislik: 150,
          vurguluSonSatir: true,
          satirlar: [
            for (final x in k.gruplar)
              k.sapYok
                  ? [x.ad, sayi(x.liste.toDouble())]
                  : [x.ad, sayi(x.liste.toDouble()), sayi(x.bulunan.toDouble()), x.cikmis == 0 ? '' : sayi(x.cikmis.toDouble()),
                      x.bulunamayan == 0 ? '' : sayi(x.bulunamayan.toDouble()), x.mukerrer == 0 ? '' : sayi(x.mukerrer.toDouble()), dagilim(x)],
            k.sapYok
                ? ['Toplam', sayi(k.liste.toDouble())]
                : ['Toplam', sayi(k.liste.toDouble()), sayi(k.bulunan.toDouble()), sayi(k.cikmis.toDouble()), sayi(k.bulunamayan.toDouble()),
                    sayi(k.mukerrer.toDouble()), 'SAP aktif toplam ${sayi(k.sapToplam.toDouble())}'],
          ],
        ),
      if (!k.sapYok && k.grupsuzToplam > 0) ...[
        const SizedBox(height: 10),
        Text('SAP\'te aktif olup hiçbir grup listesinde bulunmayan: ${sayi(k.grupsuzToplam.toDouble())} baş',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        VeriTablosu(
          basliklar: const ['SAP sınıfı', 'Baş'],
          ilkSutunGenislik: 220,
          satirlar: [
            for (final e in (k.grupsuz.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))) [ytSinifAdi(e.key), sayi(e.value)],
          ],
        ),
      ],
      const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Text('Yem tüketimi dosyasındaki grup küpe listeleri, ay sonu SAP envanter dökümüyle sunucuda eşleştirilir. Küpe numaraları '
            'yalnızca eşleştirme anında kullanılır; uygulamaya, önbelleğe ve Drive\'a kaydedilmez. "Çıkışı yapılmış": SAP\'te satış ya da '
            'ölüm çıkışı işlenmiş, listede hâlâ duran hayvan. "SAP\'te yok": küpe SAP dökümünde bulunamadı (kayıt ya da yazım farkı). '
            '"Mükerrer": aynı küpe birden çok grup listesinde.', style: TextStyle(fontSize: 12, color: Renk.soluk)),
      ),
    ];
  }


  /// Veteriner kayıtları × rasyon grupları: dönem–grup uyumu, eksik / fazla yem, hastalık, doğum, tohumlama, gebelik, ölüm.
  List<Widget> _saglik(YtAy a, YtMaliyet? m) {
    final s = a.kupe?.saglik;
    if (s == null) return const [];
    String g(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
    if (s.hata.isNotEmpty) {
      return [
        const BolumBasligi('Sürü sağlığı ve beslenme', ikon: Icons.health_and_safety_outlined),
        BilgiKutusu(uyari: true, yazi: 'Veteriner kayıtları okunamadı: ${s.hata}'),
      ];
    }
    final gruplar = [for (final x in a.kupe!.gruplar) x.ad];
    final bas = {for (final x in a.kupe!.gruplar) x.ad: x.liste.toDouble()};
    String sb(double? v) => (v ?? 0) == 0 ? '' : sayi(v);
    String oran(double n, String grup) => (bas[grup] ?? 0) > 0 ? '${sayi(n)} (%${sayi(n / bas[grup]! * 100, ondalik: 1)})' : sayi(n);
    // Eksik / fazla yem: uygun olmayan grupta duran her dönem × grup.
    final farklar = <(YtDonem, String, double, String, double)>[];  // dönem, bulunduğu grup, baş, beklenen grup, baş başı kg/gün
    final tlFark = <(YtDonem, String), double>{};
    for (final d in s.donemler) {
      if (d.beklenen.isEmpty) continue;
      for (final e in d.gruplar.entries) {
        if (d.uygunMu(e.key)) continue;
        final f = ytBeslenmeFarki(a, d.beklenen.first, e.key);
        if (f == null) continue;
        farklar.add((d, e.key, e.value, d.beklenen.first, f.values.fold(0.0, (t, x) => t + x)));
        if (m != null) {
          tlFark[(d, e.key)] = f.entries.fold(0.0, (t, x) => t + x.value * (m.fiyat(x.key)?.fiyat ?? 0)) * e.value * a.gunSayisi;
        }
      }
    }
    final katlar = s.vaka.keys.toList()..sort((x, y) => s.vaka[y]!.values.fold(0.0, (t, v) => t + v).compareTo(s.vaka[x]!.values.fold(0.0, (t, v) => t + v)));
    final olumKat = s.olum.keys.toList();
    return [
      BolumBasligi('Sürü sağlığı ve beslenme', ikon: Icons.health_and_safety_outlined,
          aciklama: 'Veteriner kayıtları ${s.tarih == null ? '' : g(s.tarih!)} itibarıyla · listedeki ${sayi(s.kayitli.toDouble())} hayvanın kaydı var, '
              '${sayi(s.kayitsiz.toDouble())} hayvanın kaydı yok'),
      const Text('Fizyolojik dönem ve rasyon grubu uyumu', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      if (s.donemler.isEmpty)
        const BilgiKutusu(yazi: 'Grup listesindeki hayvanlar için doğum, tohumlama ya da gebelik kaydı bulunamadı.')
      else
        VeriTablosu(
          basliklar: const ['Dönem', 'Hayvan', 'Uygun grupta', 'Farklı grupta', 'Bulunduğu gruplar', 'Olması gereken grup'],
          ilkSutunGenislik: 190,
          satirlar: [
            for (final d in s.donemler)
              [
                d.etiket,
                sayi(d.toplam.toDouble()),
                d.beklenen.isEmpty ? '' : sayi(d.uygun.toDouble()),
                d.beklenen.isEmpty ? '' : (d.toplam - d.uygun == 0 ? '✓' : sayi((d.toplam - d.uygun).toDouble())),
                (d.gruplar.entries.toList()..sort((x, y) => y.value.compareTo(x.value))).map((e) => '${e.key} ${sayi(e.value)}').join('; '),
                d.ad == 'revir' || d.ad == 'gecikmis' ? 'kontrol edilmeli' : d.beklenen.isEmpty ? 'dosyada uygun grup yok' : d.beklenen.join(' / '),
              ],
          ],
        ),
      if (farklar.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Text('Yanlış grupta duran hayvanların yemi', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        VeriTablosu(
          basliklar: [
            'Dönem', 'Bulunduğu grup', 'Baş', 'Olması gereken', 'Baş başı kg/gün', 'Durum', 'Aylık kg',
            if (m != null) 'Aylık TL',
          ],
          ilkSutunGenislik: 170,
          satirlar: [
            for (final (d, grup, n, bek, kg) in farklar)
              [
                d.etiket, grup, sayi(n), bek, sayi(kg.abs(), ondalik: 2), kg > 0.05 ? 'eksik yem' : kg < -0.05 ? 'fazla yem' : 'aynı miktar',
                sayi(kg.abs() * n * a.gunSayisi),
                if (m != null) tl((tlFark[(d, grup)] ?? 0).abs()),
              ],
          ],
        ),
      ],
      if (katlar.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text('Ay içinde tedavi gören hayvanlar (${a.donem})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        VeriTablosu(
          basliklar: ['Grup', 'Baş', for (final k in katlar) k, 'Tedavi günü'],
          ilkSutunGenislik: 140,
          satirlar: [
            for (final gr in gruplar)
              [gr, sayi(bas[gr]), for (final k in katlar) (s.vaka[k]?[gr] ?? 0) == 0 ? '' : oran(s.vaka[k]![gr]!, gr), sb(s.tedaviGun[gr])],
            if ((s.listeDisi['vaka'] ?? 0) > 0) ['Grup listesinde yok', '', for (final _ in katlar) '', '${sayi(s.listeDisi['vaka'])} hayvan'],
          ],
        ),
      ],
      const SizedBox(height: 12),
      Text('Doğum, tohumlama, gebelik ve ölüm (${a.donem})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      VeriTablosu(
        basliklar: ['Grup', 'Doğum', 'Tohumlama', 'Gebe', 'Boş', 'Gebelik oranı', for (final k in olumKat) 'Ölüm: $k'],
        ilkSutunGenislik: 140,
        satirlar: [
          for (final gr in gruplar)
            [
              gr,
              sb(s.dogum[gr]),
              sb(s.toh[gr]),
              sb(s.geb[gr]?.$1),
              sb(s.geb[gr]?.$2),
              s.geb[gr] == null || s.geb[gr]!.$1 + s.geb[gr]!.$2 == 0 ? '' : '%${sayi(s.geb[gr]!.$1 / (s.geb[gr]!.$1 + s.geb[gr]!.$2) * 100, ondalik: 1)}',
              for (final k in olumKat) sb(s.olum[k]?[gr]),
            ],
        ],
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
            'Kaynak: ${s.dosyalar.join(', ')}. Dönem, ay sonuna göre doğum, tohumlama ve gebelik muayenesi kayıtlarından hesaplanır; '
            'beklenen doğum = gebe kalınan tohumlama + ${s.gebelikSuresi} gün${s.gebelikOrnek > 0 ? ' (çiftlik kayıtlarındaki ${s.gebelikOrnek} doğumun ortalaması)' : ' (kayıtlardan hesaplanamadı; Holstein ortalaması)'}. '
            'Taze: doğumdan sonraki 21 gün; close-up: doğuma 21 gün; kuru: doğuma 22–60 gün. Yem farkı, olması gereken grubun baş başı '
            'rasyonundan bulunduğu grubun baş başı rasyonu çıkarılarak bulunur (yem tüketimi dosyası). Hastalıkta her hayvan bir kez sayılır; '
            'oran grubun listedeki baş sayısına göredir.'
            '${s.cozulmeyenTasma > 0 ? ' Küpe numarası bulunamayan ${s.cozulmeyenTasma} tasma kaydı eşleştirilemedi.' : ''} '
            'Küpe ve tasma numaraları yalnızca eşleştirmede kullanılır, saklanmaz; uygulayan ve tohumlayan bilgisi okunmaz.',
            style: const TextStyle(fontSize: 12, color: Renk.soluk)),
      ),
    ];
  }

  /// Sağlık kayıtlarındaki konumlar (A-5 SOL, A.A. 4 SOL 3 …) yerleşke bölmelerine işlenir.
  /// Sağlık haritası hastalık seçimi (null = bütün tedaviler).
  String? _haritaKat;

  List<Widget> _saglikHaritasi(RsAy a, YtSaglik? s, {List<RsSartname> sartnameler = const []}) {
    final y = a.yerleske;
    if (s == null || y == null || y.kutular.isEmpty || (s.konum.isEmpty && s.yer.isEmpty)) return const [];
    int bolme(String konum) {
      final k = rsAhirEsle(veterinerKonumu(konum), y.kutular);
      if (k < 0) return -1;
      final kutu = y.kutular[k];
      for (var i = 0; i < y.bolmeler.length; i++) {
        if (y.bolmeler[i].parcalar.contains(kutu)) return i;
      }
      return -1;
    }

    // Kategoriler: ay içinde konumu yazılı tedavilerden, vaka sayısına göre.
    final katToplam = <String, double>{};
    for (final m in s.konumKat.values) {
      m.forEach((k, v) => katToplam[k] = (katToplam[k] ?? 0) + v);
    }
    final katlar = katToplam.keys.toList()..sort((p, q) => katToplam[q]!.compareTo(katToplam[p]!));
    final kat = katlar.contains(_haritaKat) ? _haritaKat : null;
    double sayiAl(String konum) => kat == null ? (s.konum[konum] ?? 0) : (s.konumKat[konum]?[kat] ?? 0);

    final vaka = <int, (double, double)>{}, eslenmeyen = <String, double>{};
    for (final kn in {...s.konum.keys, ...s.konumKat.keys}) {
      final n = sayiAl(kn);
      if (n <= 0) continue;
      final i = bolme(kn);
      if (i < 0) { eslenmeyen[kn] = (eslenmeyen[kn] ?? 0) + n; continue; }
      vaka[i] = ((vaka[i]?.$1 ?? 0) + n, vaka[i]?.$2 ?? 0);
    }
    for (final e in s.yer.entries) {
      final n = e.value.values.fold(0.0, (t, x) => t + x), i = bolme(e.key);
      if (i < 0) continue;
      vaka[i] = (vaka[i]?.$1 ?? 0, (vaka[i]?.$2 ?? 0) + n);
    }
    // Bölmedeki hayvan: rasyon dosyasının dağıtım tablosundan (oran için).
    final yuk = rsYerleskeYuku(a, rasyonMaliyeti(a, null));
    final satirlar = [
      for (final e in vaka.entries)
        if (e.value.$1 > 0)
          (
            ad: y.bolmeler[e.key].ad,
            grup: {for (final x in yuk.bolmeler[e.key] ?? const <RsBolmeYuku>[]) x.grup.ad}.join(', '),
            hayvan: (yuk.bolmeler[e.key] ?? const <RsBolmeYuku>[]).fold(0.0, (t, x) => t + x.hayvan),
            vaka: e.value.$1,
            gruplar: [for (final x in yuk.bolmeler[e.key] ?? const <RsBolmeYuku>[]) x.grup],
          ),
    ]..sort((p, q) {
        final op = p.hayvan > 0 ? p.vaka / p.hayvan : 0.0, oq = q.hayvan > 0 ? q.vaka / q.hayvan : 0.0;
        return oq != op ? oq.compareTo(op) : q.vaka.compareTo(p.vaka);
      });
    final ad = kat ?? 'Bütün tedaviler';
    // Seçilen hastalıkla ilişkili besin maddeleri: rasyon grubunun şartname değerinden hayvan başına günlük alım (yorum veteriner hekim ve beslemecide).
    final kk = (kat ?? '').toLowerCase();
    final besin = sartnameler.isEmpty
        ? const <(String, RegExp)>[]
        : kk.contains('mastit')
            ? [('E vit.', RegExp(r'vitamin[i]?\s*e\b', caseSensitive: false)), ('Sodyum selenit', RegExp(r'selen', caseSensitive: false))]
            : kk.contains('topal') || kk.contains('ayak')
                ? [('Biotin', RegExp(r'biotin', caseSensitive: false)), ('Çinko bileşikleri', RegExp(r'çinko|Çinko|ÇİNKO', caseSensitive: false))]
                : const <(String, RegExp)>[];
    String besinDeger(List<RsGrup> gl, RegExp d) {
      final l = {for (final g in gl) if (RsBesinAlimi(sartnameler, g).madde(d) case final v?) _miktar(v)};
      return l.isEmpty ? '—' : l.join(' / ');
    }

    return [
      if (katlar.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            ChoiceChip(label: const Text('Tümü'), selected: kat == null, onSelected: (_) => setState(() => _haritaKat = null)),
            for (final k in katlar)
              ChoiceChip(
                  label: Text('$k (${sayi(katToplam[k])})'), selected: kat == k, onSelected: (_) => setState(() => _haritaKat = k)),
          ]),
        ),
      ..._yerleske(a, saglik: vaka),
      if (satirlar.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text('Bölmelere göre: $ad', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text('Ay içinde tedavi gören hayvan (her hayvan bir kez) ve bölmedeki hayvana oranı; en yüksek orandan sıralı.',
            style: TextStyle(fontSize: 12, color: Renk.soluk)),
        const SizedBox(height: 6),
        VeriTablosu(
          basliklar: ['Bölme', 'Rasyon grubu', 'Hayvan', 'Vaka', 'Oran', for (final x in besin) '${x.$1} baş/gün'],
          ilkSutunGenislik: 120,
          satirlar: [
            for (final r in satirlar)
              [r.ad, r.grup.isEmpty ? '—' : r.grup, r.hayvan > 0 ? sayi(r.hayvan) : '—', sayi(r.vaka),
                r.hayvan > 0 ? '%${sayi(r.vaka / r.hayvan * 100, ondalik: 1)}' : '—',
                for (final x in besin) besinDeger(r.gruplar, x.$2)],
          ],
        ),
        if (besin.isNotEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Besin sütunları: rasyondaki katkı miktarı × satın alma şartnamesindeki asgari içerik (ölçülmüş değer değildir). '
                'İhtiyaçla karşılaştırma ve yorum veteriner hekim ve beslemecidedir.',
                style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
          ),
      ],
      if (eslenmeyen.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Şemada karşılığı bulunamayan tedavi konumları: ${eslenmeyen.entries.map((e) => '${e.key} (${sayi(e.value)})').join(', ')}',
              style: const TextStyle(fontSize: 12, color: Renk.soluk)),
        ),
      if (katlar.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Hastalık ayrımı için sunucu eşleştirmesinin yenilenmesi gerekiyor (↻).', style: TextStyle(fontSize: 12, color: Renk.soluk)),
        ),
    ];
  }

  // ---- Sağlık ve Beslenme ekranı ----
  String? _sCiftlik;
  RsOzet? _sAy;

  static const _mpGrupAdi = {'K': 'K grubu', 'B': 'B grubu', 'O': 'O grubu', '—': 'Grup harfi yok'};

  List<Widget> _saglikEkrani(Rasyonlar r) {
    final ciftlikler = {...r.tuketimler.where((t) => t.saglikVar).map((t) => t.ciftlik), ...r.metabolik.map((m) => m.ciftlik)}
        .where((c) => c.isNotEmpty).toList()..sort();
    if (ciftlikler.isEmpty) {
      return [
        if (r.hazirlaniyor) const BilgiKutusu(yazi: 'Eşleştirme sunucuda arka planda sürüyor; birkaç dakika sonra ↻ ile yenileyin.'),
        const BilgiKutusu(yazi: 'Henüz eşleştirilmiş ay yok. Yem tüketimi dosyalarındaki grup küpe listeleri, SAP envanteri ve veteriner '
            'kayıtlarıyla eşleştirildikçe burada görünür.'),
      ];
    }
    final cf = ciftlikler.contains(_sCiftlik) ? _sCiftlik! : ciftlikler.first;
    final aylar = r.tuketimler.where((t) => t.ciftlik == cf && t.saglikVar).toList()
      ..sort((a, b) => (b.yil * 12 + b.ay).compareTo(a.yil * 12 + a.ay));
    final ay = aylar.where((t) => identical(t, _sAy)).firstOrNull ?? aylar.firstOrNull;
    final rasyonAyi = ay == null ? null : r.aylar.where((x) => x.ciftlik == cf && x.yil == ay.yil && x.ay == ay.ay).firstOrNull;
    final mp = r.metabolik.where((m) => m.ciftlik == cf).toList();
    return [
      if (r.hazirlaniyor)
        const Padding(padding: EdgeInsets.only(bottom: 8), child: BilgiKutusu(yazi: 'Sunucuda yeni aylar eşleştiriliyor; birkaç dakika sonra ↻ ile yenileyin.')),
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final c in ciftlikler)
          ChoiceChip(label: Text(c), selected: c == cf, onSelected: (_) => setState(() { _sCiftlik = c; _sAy = null; })),
      ]),
      if (aylar.isNotEmpty) ...[
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final a in aylar)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: Text(a.donem), selected: identical(a, ay), onSelected: (_) => setState(() => _sAy = a)),
              ),
          ]),
        ),
      ],
      const SizedBox(height: 6),
      const Text('Rasyon grupları (yem tüketimi dosyasındaki küpe listeleri), SAP hayvan envanteri, veteriner kayıtları ve metabolik profil '
          'raporları küpe numarası ve grup üzerinden birleştirilir. Ekran karar vermez; ekstra katkı ya da rasyon değişikliği kararı için '
          'gereken veriyi yan yana gösterir (veteriner hekim ve zooteknist değerlendirmesi).',
          style: TextStyle(fontSize: 12, color: Renk.soluk)),
      ..._metabolikBolumu(mp),
      if (ay != null)
        FutureBuilder<YtAy>(
          future: _tDetay(ay),
          builder: (c, s) {
            if (s.hasError) return BilgiKutusu(uyari: true, yazi: '${s.error}');
            if (s.data == null) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
            final y = s.data!;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ..._saglik(y, null),
              ..._kupeEsleme(y.kupe),
              if (rasyonAyi != null)
                FutureBuilder<RsAy>(
                  future: _detay(rasyonAyi),
                  builder: (c2, s2) => s2.data == null
                      ? const SizedBox.shrink()
                      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _saglikHaritasi(s2.data!, y.kupe?.saglik, sartnameler: r.sartnameler)),
                ),
            ]);
          },
        ),
    ];
  }

  /// Metabolik profil: her rapor için parametre × grup; ortalama ve referans dışı numune sayısı.
  List<Widget> _metabolikBolumu(List<MpRapor> l) {
    if (l.isEmpty) return const [];
    return [
      const BolumBasligi('Metabolik profil (kan serumu)', ikon: Icons.bloodtype_outlined,
          aciklama: 'Laboratuvar raporu; referans aralıkları raporun kendisinden (MSD Veterinary Manual). Grup bazında okunur.'),
      for (final m in l.take(3)) ...[
        Text('${m.tarih} · ${m.numune} numune${m.raporNo.isEmpty ? '' : ' · ${m.raporNo}'}',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        VeriTablosu(
          basliklar: ['Parametre', 'Referans', for (final g in m.gruplar) '${_mpGrupAdi[g.harf] ?? '${g.harf} grubu'} (${g.n})'],
          ilkSutunGenislik: 130,
          satirlar: [
            for (final p in m.referans)
              if (m.gruplar.any((g) => g.ort[p.kod] != null))
                [
                  p.ad,
                  '${p.aralik} ${p.birim}',
                  for (final g in m.gruplar)
                    g.ort[p.kod] == null
                        ? '—'
                        : '${sayi(g.ort[p.kod], ondalik: 2)}${g.disari(p.kod) == 0 ? '' : '  ${(g.yuksek[p.kod] ?? 0) > 0 ? '▲' : '▼'}${g.disari(p.kod)}/${(g.olculen[p.kod] ?? g.n).toInt()}'}',
                ],
          ],
        ),
        const SizedBox(height: 10),
      ],
      const Text('▲ / ▼: referansın üstünde / altında kalan numune sayısı / ölçülen numune. Grup harfi numune kodunun sonundaki harftir '
          '(ör. Ş-2319-K → K). Numune ve hayvan numaraları saklanmaz.', style: TextStyle(fontSize: 12, color: Renk.soluk)),
    ];
  }



  void _ytGrupAc(YtGrup g, YtGrup? ras, YtMaliyet m) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (c, k) => ListView(controller: k, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          Text(g.ad, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          Text('${sayi(g.hayvan)} baş · ${sayi(g.aylikKg)} kg / ay · ${tl(m.grupTl(g))}', style: const TextStyle(color: Renk.soluk)),
          const SizedBox(height: 10),
          VeriTablosu(
            basliklar: const ['Hammadde', 'Baş/gün kg', 'Günlük kg', 'Aylık kg', 'Rasyona göre kg', 'Birim TL', 'Tutar'],
            ilkSutunGenislik: 140,
            vurguluSonSatir: true,
            satirlar: [
              for (final x in g.kalemler)
                [x.ad, sayi(x.basKg, ondalik: x.basKg < 1 ? 3 : 2), sayi(x.gunlukKg), sayi(x.aylikKg),
                  () {
                    final r = ras?.kalemler.where((y) => y.anahtar == x.anahtar).firstOrNull;
                    return r == null ? '—' : sayi(r.aylikKg);
                  }(),
                  m.fiyat(x.anahtar) == null ? '—' : sayi(m.fiyat(x.anahtar)!.fiyat, ondalik: 2), tl(m.kalemTl(x))],
              ['Toplam', '', '', sayi(g.aylikKg), ras == null ? '—' : sayi(ras.aylikKg), '', tl(m.grupTl(g))],
            ],
          ),
        ]),
      ),
    );
  }

  List<Widget> _tuketimKalite(YtAy a) => [
        if (a.uyarilar.isNotEmpty) ...[
          const BolumBasligi('Veri kalitesi', ikon: Icons.rule_outlined, renk: Renk.amber,
              aciklama: 'Yem tüketimi dosyasında kontrol edilmesi gereken noktalar (dosyalar uygulamadan değiştirilmez)'),
          for (final u in a.uyarilar) Padding(padding: const EdgeInsets.only(bottom: 6), child: BilgiKutusu(yazi: u, uyari: true)),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Dosya: ${a.ad}', style: const TextStyle(fontSize: 12, color: Renk.soluk)),
        ),
      ];

  List<Widget> _ay(RsAy a) {
    final hm = a.hammaddeler.entries.toList()..sort((x, y) => y.value.$2.compareTo(x.value.$2));
    final kmGrup = a.gruplar.where((g) => g.km > 0 && g.hayvan > 0).toList();
    final kmOrt = kmGrup.isEmpty ? null : kmGrup.fold(0.0, (t, g) => t + g.km * g.hayvan) / kmGrup.fold(0.0, (t, g) => t + g.hayvan);
    return [
      GostergeIzgarasi(kartlar: [
        GostergeKarti(ikon: Icons.pets_outlined, baslik: 'Rasyondaki hayvan', deger: '${sayi(a.hayvan)} baş', alt: '${a.gruplar.length} grup'),
        GostergeKarti(ikon: Icons.scale_outlined, renk: Renk.yesil, baslik: 'Günlük yem (plan)', deger: '${sayi(a.gunlukKg / 1000, ondalik: 1)} ton',
            alt: 'aylık ${sayi(a.aylikKg / 1000, ondalik: 0)} ton'),
        GostergeKarti(ikon: Icons.calculate_outlined, renk: Renk.mavi, baslik: 'Baş başı günlük yem',
            deger: a.hayvan == 0 ? '—' : '${sayi(a.gunlukKg / a.hayvan, ondalik: 1)} kg', alt: 'yaş ağırlık, bütün gruplar'),
        if (kmOrt != null)
          GostergeKarti(ikon: Icons.grain_outlined, renk: Renk.amber, baslik: 'Kuru madde (ort.)', deger: '${sayi(kmOrt, ondalik: 1)} kg',
              alt: 'baş başı / gün, hayvan sayısıyla ağırlıklı'),
      ]),
      const BolumBasligi('Hayvan cinslerine göre', ikon: Icons.category_outlined, aciklama: 'Cinse dokunarak gruplara, vardiyalara ve ahırlara inin'),
      for (final c in rsCinsSirasi)
        if (a.gruplar.where((g) => rsCins(g.ad) == c).toList() case final gl when gl.isNotEmpty)
          _duzeyKarti(c, '${sayi(gl.fold<double>(0, (t, g) => t + g.hayvan))} baş · ${gl.length} grup', sag: '${sayi(gl.fold<double>(0, (t, g) => t + g.gunlukKg))} kg/gün',
              renk: _cinsRenk[c], tik: () => setState(() => _cins = c)),
      if (a.yerleske != null)
        _duzeyKarti('Ahır haritası', 'Bütün grupların ahırlara dağılımı ve silaj çukurları', tik: () => setState(() => _cins = '_harita')),
      const BolumBasligi('Hammadde ihtiyacı', ikon: Icons.inventory_2_outlined, aciklama: 'Bütün grupların toplamı (rasyon planı)'),
      VeriTablosu(
        basliklar: const ['Hammadde', 'Günlük kg', 'Aylık ton', 'Pay'],
        ilkSutunGenislik: 150,
        vurguluSonSatir: true,
        satirlar: [
          for (final e in hm)
            [e.value.$1, sayi(e.value.$2), sayi(e.value.$2 * a.gunSayisi / 1000, ondalik: 1),
              a.gunlukKg > 0 ? '%${sayi(e.value.$2 / a.gunlukKg * 100, ondalik: 1)}' : '—'],
          ['Toplam', sayi(a.gunlukKg), sayi(a.aylikKg / 1000, ondalik: 1), ''],
        ],
      ),
    ];
  }

  List<Widget> _ayGovde(Rasyonlar r, RsAy a) => [
        ..._ay(a),
        ..._suruKarsilastirma(a),
        if (r.tuketimler.any((t) => t.ciftlik == a.ciftlik && t.yil == a.yil && t.ay == a.ay && t.saglikVar)) _saglikBaglantisi(),
        ..._karsilastirma(a),
        ..._kalite(r, a),
      ];

  /// Rasyon ve Yem ekranından Sağlık ve Beslenme ekranına geçiş (sağlık tabloları orada).
  Widget _saglikBaglantisi() => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Card(
          child: ListTile(
            leading: const Icon(Icons.health_and_safety_outlined, color: Renk.anaKoyu),
            title: const Text('Grup listeleri, SAP eşleştirmesi ve sürü sağlığı'),
            subtitle: const Text('Sağlık ve Beslenme ekranında görüntüle'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SaglikBeslenmeEkran())),
          ),
        ),
      );

  /// Rasyondaki hayvan sayısı ile işletme günlük raporunun karşılaştırması.
  List<Widget> _suruKarsilastirma(RsAy a) => [..._suruDetay(a), ..._suruOzet(a)];

  /// İşletme günlük raporu (fethiye / erentepe şube raporları; dişi / erkek kırılımı), rasyon grupları ve SAP envanteri
  /// (cins × cinsiyet × menşei) satır satır.
  List<Widget> _suruDetay(RsAy a) {
    if (rsSuruDetay(a, VeriDeposu.ben.veri?.detay ?? const []) == null) return const [];
    return [
      FutureBuilder<SuruEnvanteri?>(
        future: _suru ??= _suruYukle(),
        builder: (context, s) {
          final dl = s.data?.ciftlik(a.ciftlik) ?? const <SuruDokumu>[];
          // Aynı ayın dökümü (ay sonu), yoksa ay başından önceki son döküm.
          final sap = dl.where((d) => d.tarih != null && d.tarih!.year == a.yil && d.tarih!.month == a.ay).firstOrNull ??
              dl.where((d) => d.tarih != null && d.tarih!.isBefore(DateTime(a.yil, a.ay))).firstOrNull;
          final k = rsSuruDetay(a, VeriDeposu.ben.veri?.detay ?? const [], sap: sap)!;
          String g(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
          final anaSatir = k.satirlar.where((x) => !x.alt && x.olcu != 'Toplam');
          final tutan = anaSatir.where((x) => (x.rasyon - x.rapor).abs() < 0.5).length;
          final sapEski = sap?.tarih != null && (sap!.tarih!.year != a.yil || sap.tarih!.month != a.ay);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            BolumBasligi('Hayvan sayıları: rasyon, ${k.isletme} raporu ve SAP', ikon: Icons.fact_check_outlined,
                aciklama: 'Rapor ${g(k.tarih)}${sap?.tarih == null ? '' : ' · SAP ${g(sap!.tarih!)}'}${sapEski ? ' (önceki ay sonu)' : ''}'
                    ' · ${anaSatir.length} kalemden $tutan tanesi rasyonla tutuyor'),
            VeriTablosu(
              basliklar: const ['Ölçü', 'Rasyon', 'Rapor', 'SAP', 'Rasyon − rapor', 'Rapor − SAP', 'Rapordaki kalemler', 'Rasyon grupları / SAP sınıfı'],
              ilkSutunGenislik: 170,
              vurguluSonSatir: true,
              satirlar: [
                for (final x in k.satirlar)
                  [
                    x.olcu,
                    sayi(x.rasyon),
                    sayi(x.rapor),
                    x.sap == null ? '' : sayi(x.sap!),
                    (x.rasyon - x.rapor).abs() < 0.5 ? '✓' : fark(x.rasyon - x.rapor),
                    x.sap == null ? '' : ((x.rapor - x.sap!).abs() < 0.5 ? '✓' : fark(x.rapor - x.sap!)),
                    x.raporKalem,
                    x.rasyonGrup,
                  ],
              ],
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Rapor: şube günlük raporunun o ayki son günü. SAP: envanter dökümü (ay sonu), SAP uyarlama tablolarındaki cins, '
                  'cinsiyet ve menşeiye göre sayılır (Düve = DÜVE + dişi DANA; ithal / yerli besi = erkek DANA, TOSUN, BOĞA). Sütten kesilen '
                  'buzağılar Besi 1 küçük, holstein danalar büyük besi rasyonuyla eşleştirilir. Süt emen buzağılar rasyon dışıdır.',
                  style: TextStyle(fontSize: 12, color: Renk.soluk)),
            ),
          ]);
        },
      ),
    ];
  }

  List<Widget> _suruOzet(RsAy a) {
    final k = rsSuruKarsilastir(a, VeriDeposu.ben.veri?.gunluk ?? const []);
    if (k == null) return const [];
    final t = '${k.tarih.day.toString().padLeft(2, '0')}.${k.tarih.month.toString().padLeft(2, '0')}.${k.tarih.year}';
    return [
      BolumBasligi('Günlük rapordaki hayvan sayısına göre yem ihtiyacı', ikon: Icons.scale_outlined,
          aciklama: 'Günlük rapor: ${a.ciftlik == 'Şekersüt' ? 'Fethiye Şube' : 'Erentepe Şube'} $t'),
      VeriTablosu(
        basliklar: const ['Ölçü', 'Rasyon baş', 'Günlük rapor baş', 'Fark', 'Rasyon kg/gün', 'Rapora göre kg/gün'],
        ilkSutunGenislik: 170,
        vurguluSonSatir: true,
        satirlar: [
          for (final (o, r, g, kg) in k.satirlar)
            [o, sayi(r), sayi(g), fark(r - g), sayi(kg), r > 0 ? sayi(kg / r * g) : '—'],
        ],
      ),
      const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Text('Rasyon dosyası yalnızca mikserle (TMR) yemlenen grupları ve "Hay. Say." bloklarındaki hayvanları kapsar. Sütle ve '
            'buzağı maması ile beslenen buzağılar ile rasyona alınmamış hayvanlar günlük raporda vardır; fark çoğunlukla bu gruplardan '
            'gelir. Rasyon sayıları ay başında yazılır, günlük rapor ise o günün sayısıdır. "Rapora göre kg/gün": rasyonun baş başı '
            'miktarının günlük rapordaki hayvan sayısıyla çarpımı (rasyonda olmayan buzağılar dahil edilemez).', style: TextStyle(fontSize: 12, color: Renk.soluk)),
      ),
    ];
  }

  List<Widget> _yerleske(RsAy a, {RsGrup? yalniz, Map<int, (double, double)>? saglik}) {
    final y = a.yerleske;
    if (y == null || y.kutular.isEmpty) return const [];
    final m = rasyonMaliyeti(a, null);
    final tum = rsYerleskeYuku(a, m);
    // Grup düzeyinde yalnızca o grubun bölmeleri boyanır.
    final yuk = yalniz == null
        ? tum
        : RsYerleskeYuku({
            for (final e in tum.bolmeler.entries)
              if (e.value.any((x) => x.grup == yalniz)) e.key: [for (final x in e.value) if (x.grup == yalniz) x],
          }, [for (final x in tum.eslenmeyen) if (x.grup == yalniz) x]);
    final gruplar = [for (final g in a.gruplar) if (g.ahirlar.isNotEmpty && (yalniz == null || g == yalniz)) g];
    final renk = {for (var i = 0; i < gruplar.length; i++) gruplar[i]: _grupRenkleri[i % _grupRenkleri.length]};
    final gun = rsSilajYetmeGunu(a);
    final turlar = <String, double>{};
    for (final s in y.silaj) {
      turlar[s.tur.isEmpty ? 'belirtilmemiş' : s.tur] = (turlar[s.tur.isEmpty ? 'belirtilmemiş' : s.tur] ?? 0) + s.miktar;
    }
    return [
      if (saglik != null)
        const BolumBasligi('Sağlık haritası', ikon: Icons.healing_outlined,
            aciklama: 'Ay içinde tedavi gören hayvanların bölmeleri (veteriner kayıtlarındaki konum); bölmeye dokunarak rasyonu açın')
      else
      BolumBasligi('Ahır yerleşkesi', ikon: Icons.map_outlined,
          aciklama: 'Dosyadaki "${y.sayfa}" şeması; bölmeye dokunarak yem ve rasyon ayrıntısını açın. İki parmakla yakınlaştırılır.'),
      Wrap(spacing: 10, runSpacing: 4, children: [
        for (final g in gruplar)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 12, height: 12, decoration: BoxDecoration(color: renk[g], borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 4),
            Text('${g.ad} · ${sayi(g.ahirlar.fold<double>(0, (t, h) => t + h.gunlukKg) / 1000, ondalik: 1)} t/gün',
                style: const TextStyle(fontSize: 12)),
          ]),
      ]),
      const SizedBox(height: 8),
      _YerleskeHaritasi(yerleske: y, yuk: yuk, renk: renk, saglik: saglik ?? const {},
          onTap: (i) => _bolmeAc(y.bolmeler[i], yuk.bolmeler[i] ?? const [], m)),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text('Haritaya işlenen: ${sayi(yuk.eslenenKg / 1000, ondalik: 1)} t/gün · rasyon toplamı ${sayi(a.gunlukKg / 1000, ondalik: 1)} t/gün',
            style: const TextStyle(fontSize: 12, color: Renk.soluk)),
      ),
      const SizedBox(height: 12),
      const Text('Bölmelere göre', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      VeriTablosu(
        basliklar: const ['Bölme', 'Grup', 'Hayvan', 'Günlük kg', 'Öğün'],
        ilkSutunGenislik: 150,
        vurguluSonSatir: true,
        satirlar: [
          for (final e in (yuk.bolmeler.entries.toList()
            ..sort((p, q) => q.value.fold<double>(0, (t, x) => t + x.hayvan).compareTo(p.value.fold<double>(0, (t, x) => t + x.hayvan)))))
            [y.bolmeler[e.key].ad, e.value.map((x) => x.grup.ad).toSet().join(' + '), sayi(e.value.fold<double>(0, (t, x) => t + x.hayvan)),
              sayi(e.value.fold<double>(0, (t, x) => t + x.gunlukKg)), e.value.map((x) => x.grup.ogun > 0 ? sayi(x.grup.ogun) : '—').toSet().join(' / ')],
          ['Toplam', '', sayi(yuk.bolmeler.values.expand((l) => l).fold<double>(0, (t, x) => t + x.hayvan)), sayi(yuk.eslenenKg), ''],
        ],
      ),
      if (yuk.eslenmeyen.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: BilgiKutusu(
            uyari: true,
            yazi: 'Şemada karşılığı bulunamayan dağıtım noktaları (rasyon dosyasındaki ad ile şemadaki bölme adı farklı): '
                '${yuk.eslenmeyen.map((e) => '${e.ahir} (${e.grup.ad}, ${sayi(e.hayvan)} baş, ${sayi(e.gunlukKg)} kg/gün)').join('; ')}.',
          ),
        ),
      if (y.silaj.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Text('Silaj çukurları', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        VeriTablosu(
          basliklar: const ['Çukur', 'Miktar', 'İçerik'],
          ilkSutunGenislik: 130,
          vurguluSonSatir: true,
          satirlar: [
            for (final s in y.silaj) [s.ad, sayi(s.miktar, ondalik: 1), s.tur.isEmpty ? '—' : s.tur],
            for (final e in turlar.entries) ['Toplam ${e.key}', sayi(e.value, ondalik: 1), ''],
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
              'Miktarlar dosyadaki değerdir; birim yazmadığı için ton olarak okundu.'
              '${gun == null ? '' : ' Mısır silajı, rasyondaki günlük mısır silajı tüketimiyle yaklaşık ${sayi(gun)} gün yeter.'}',
              style: const TextStyle(fontSize: 12, color: Renk.soluk)),
        ),
      ],
    ];
  }

  void _bolmeAc(RsBolme k, List<RsBolmeYuku> l, RsMaliyet m) {
    final hm = <String, (String, double)>{};
    for (final y in l) {
      if (y.grup.basKg <= 0) continue;
      for (final x in y.grup.kalemler) {
        final kg = y.gunlukKg * x.miktar / y.grup.basKg;
        hm[x.anahtar] = (hm[x.anahtar]?.$1 ?? x.ad, (hm[x.anahtar]?.$2 ?? 0) + kg);
      }
    }
    final hs = hm.values.toList()..sort((a, b) => b.$2.compareTo(a.$2));
    final topKg = l.fold<double>(0, (t, y) => t + y.gunlukKg);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: l.isEmpty ? 0.3 : 0.7,
        builder: (c, sk) => ListView(controller: sk, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          Text(k.ad.isEmpty ? 'Adsız bölme' : k.ad, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          if (k.icerik.isNotEmpty) Text('Bölmeler: ${k.icerik.join(', ')}', style: const TextStyle(color: Renk.soluk)),
          if (l.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Bu ayın rasyon dosyasında bu bölmeye yem dağıtımı yok.', style: TextStyle(color: Renk.soluk)),
            )
          else ...[
            Text('${sayi(l.fold<double>(0, (t, y) => t + y.hayvan))} baş · ${sayi(topKg)} kg/gün',
                style: const TextStyle(color: Renk.soluk)),
            const SizedBox(height: 10),
            VeriTablosu(
              basliklar: const ['Grup', 'Dosyadaki ahır', 'Hayvan', 'Yemlenen', 'Öğün', 'Günlük kg', 'Öğünde kg', 'KM / HP'],
              ilkSutunGenislik: 130,
              satirlar: [
                for (final y in l)
                  [y.grup.ad, y.ahir, sayi(y.hayvan), sayi(y.yemlenen), y.grup.ogun > 0 ? sayi(y.grup.ogun) : '—', sayi(y.gunlukKg),
                    sayi(y.ogundeKg), [if (y.grup.km > 0) '${sayi(y.grup.km, ondalik: 1)} kg', if (y.grup.hpOrani > 0) '%${sayi(y.grup.hpOrani, ondalik: 1)}'].join(' / ')],
              ],
            ),
            const SizedBox(height: 12),
            const Text('Bölmeye giden hammaddeler', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            VeriTablosu(
              basliklar: const ['Hammadde', 'Günlük kg', 'Aylık ton'],
              ilkSutunGenislik: 150,
              vurguluSonSatir: true,
              satirlar: [
                for (final h in hs) [h.$1, sayi(h.$2, ondalik: h.$2 < 10 ? 1 : 0), sayi(h.$2 * 30 / 1000, ondalik: 2)],
                ['Toplam', sayi(topKg), sayi(topKg * 30 / 1000, ondalik: 1)],
              ],
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Hammadde dağılımı grubun baş başı rasyon oranlarıyla bölmenin günlük yemine bölüştürülerek bulunur; aylık ton 30 gün üzerinden.',
                  style: TextStyle(fontSize: 12, color: Renk.soluk)),
            ),
          ],
        ]),
      ),
    );
  }

  List<Widget> _karsilastirma(RsAy a) {
    _suru ??= _suruYukle();
    final mt = maliyetTakipVerisi();
    final muh = VeriDeposu.ben.veri?.ciftlikRaporTam;
    final List<CrTuketim> muhYem = muh == null ? const [] : muhasebeYemi(muh, a.ciftlik, a.yil, a.ay);
    return [
      const BolumBasligi('Diğer bölümlerle karşılaştırma', ikon: Icons.compare_arrows,
          aciklama: 'Rasyon planı ile gerçekleşen kayıtlar arasındaki fark. Kaynak dosyalar değiştirilmez; farklar incelenmek üzere gösterilir.'),
      FutureBuilder<SuruEnvanteri?>(
        future: _suru,
        builder: (context, s) {
          final l = rasyonKarsilastir(a, mt: mt, muhasebe: muh, suru: s.data).where((k) => k.birim != 'TL').toList();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (l.isEmpty)
              BilgiKutusu(
                  yazi: '${a.donem} için ${a.ciftlik} adına Maliyet Takip, muhasebe yem tüketimi ya da SAP envanteri kaydı bulunamadı'
                      '${s.connectionState != ConnectionState.done ? ' (SAP envanteri yükleniyor…)' : ''}.')
            else
              VeriTablosu(
                basliklar: const ['Ölçü', 'Rasyon', 'Kayıt', 'Fark'],
                ilkSutunGenislik: 170,
                satirlar: [
                  for (final k in l)
                    [k.olcu, _deger(k.rasyon, k.birim), k.karsi == null ? '—' : _deger(k.karsi!, k.birim),
                      k.oran == null ? '—' : '${fark(k.fark!)} (%${sayi(k.oran!, ondalik: 0)})'],
                ],
              ),
            if (s.connectionState != ConnectionState.done && l.isNotEmpty)
              const Padding(padding: EdgeInsets.only(top: 6), child: Text('SAP envanteri yükleniyor…', style: TextStyle(color: Renk.soluk, fontSize: 12.5))),
          ]);
        },
      ),
      if (muhYem.isNotEmpty) ...[
        const Padding(
          padding: EdgeInsets.fromLTRB(2, 14, 2, 6),
          child: Text('Hammadde bazında: rasyon (aylık tahmini) ve muhasebe tüketimi', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
        VeriTablosu(
          basliklar: const ['Hammadde', 'Rasyon kg', 'Muhasebe kg'],
          ilkSutunGenislik: 150,
          satirlar: [
            for (final x in hammaddeMutabakati(a, muhYem))
              [x.$1, x.$2 > 0 ? sayi(x.$2) : '—', x.$3 == null ? '—' : sayi(x.$3)],
          ],
        ),
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Muhasebe malzeme adları rasyondaki hammadde adlarıyla otomatik eşleştirilir; eşleşmeyenler ayrı satırda görünür.',
              style: TextStyle(fontSize: 12, color: Renk.soluk)),
        ),
      ],
    ];
  }

  String _deger(double v, String birim) => birim == 'TL' ? tl(v) : '${sayi(v)} $birim';

  List<Widget> _kalite(Rasyonlar r, RsAy a) {
    // Rasyon dosyalarındaki fiyatlar kullanılmadığı için fiyatla ilgili uyarılar gösterilmez.
    final uyarilar = a.uyarilar.where((u) => !RegExp(r'fiyat|maliyet', caseSensitive: false).hasMatch(u)).toList();
    if (uyarilar.isEmpty && r.hatalar.isEmpty && r.atlanan.isEmpty) return const [];
    return [
      const BolumBasligi('Veri kalitesi', ikon: Icons.rule_outlined, renk: Renk.amber,
          aciklama: 'Rasyon dosyasında kontrol edilmesi gereken noktalar (dosyalar uygulamadan değiştirilmez)'),
      for (final u in uyarilar) Padding(padding: const EdgeInsets.only(bottom: 6), child: BilgiKutusu(yazi: u, uyari: true)),
      for (final h in r.hatalar) Padding(padding: const EdgeInsets.only(bottom: 6), child: BilgiKutusu(yazi: h, uyari: true)),
      if (r.atlanan.isNotEmpty)
        Card(
          margin: const EdgeInsets.only(top: 6),
          child: ExpansionTile(
            leading: const Icon(Icons.folder_off_outlined, color: Renk.soluk),
            title: Text('Okunmayan dosyalar (${r.atlanan.length})', style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Adında "rasyon" geçen ama aylık çiftlik rasyonu olarak tanınmayan dosyalar', style: TextStyle(fontSize: 12)),
            children: [
              for (final (ad, neden) in r.atlanan)
                ListTile(dense: true, title: Text(ad), subtitle: Text(neden)),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text('Dosya: ${a.ad}', style: const TextStyle(fontSize: 12, color: Renk.soluk)),
      ),
    ];
  }
}

const _grupRenkleri = [
  Color(0xFF16A34A), Color(0xFF2563EB), Color(0xFFD97706), Color(0xFF9333EA), Color(0xFFDC2626),
  Color(0xFF0891B2), Color(0xFF65A30D), Color(0xFFDB2777), Color(0xFF7C2D12), Color(0xFF475569),
];

/// Ahır yerleşke şeması: dosyadaki birleştirilmiş hücreler bölme olarak çizilir; rasyon dağıtımı olan bölmeler grup rengiyle
/// boyanır ve üzerinde hayvan sayısı ile günlük yem yazar.
class _YerleskeHaritasi extends StatefulWidget {
  const _YerleskeHaritasi({required this.yerleske, required this.yuk, required this.renk, required this.onTap, this.saglik = const {}});
  final RsYerleske yerleske;

  /// Bölme → (ay içinde tedavi gören hayvan, son bilinen yeri bu bölme olan kayıtlı hayvan).
  final Map<int, (double, double)> saglik;
  final RsYerleskeYuku yuk;
  final Map<RsGrup, Color> renk;
  final void Function(int) onTap;
  @override
  State<_YerleskeHaritasi> createState() => _YerleskeHaritasiState();
}

class _YerleskeHaritasiState extends State<_YerleskeHaritasi> {
  // Hücre boyu: tablodaki bir sütun / satırın haritadaki karşılığı. Bölmeler arasında _bosluk kadar ara bırakılır.
  static const _sw = 76.0, _sh = 21.0, _bosluk = 5.0;
  final _tc = TransformationController();
  double? _genislik;

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  void _olcekle(double o) => _tc.value = Matrix4.diagonal3Values(o, o, 1);

  @override
  Widget build(BuildContext context) {
    final y = widget.yerleske;
    if (y.cizim != null) return _birebir(context, y.cizim!);
    // Boş kenar satır / sütunları kırp.
    var r0 = y.satir, c0 = y.sutun;
    for (final k in y.bolmeler) {
      if (k.r < r0) r0 = k.r;
      if (k.c < c0) c0 = k.c;
    }
    for (final n in y.notlar) {
      if (n.r < r0) r0 = n.r;
      if (n.c < c0) c0 = n.c;
    }
    final w = (y.sutun - c0) * _sw + 16, h = (y.satir - r0) * _sh + 16;
    return LayoutBuilder(builder: (context, cs) {
      final sigdir = (cs.maxWidth / w).clamp(0.2, 1.0);
      // Açılışta okunabilir boy: bölmeler küçülmesin diye en az 0,7 ölçek; harita sürüklenerek gezilir.
      final acilis = sigdir < 0.7 ? 0.7 : sigdir;
      if (_genislik != cs.maxWidth) {
        _genislik = cs.maxWidth;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _olcekle(acilis);
        });
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          TextButton.icon(onPressed: () => _olcekle(sigdir), icon: const Icon(Icons.fit_screen_outlined, size: 18), label: const Text('Tamamı')),
          TextButton.icon(onPressed: () => _olcekle(acilis), icon: const Icon(Icons.zoom_in, size: 18), label: const Text('Okunur boy')),
          const Spacer(),
          const Text('Sürükleyerek gezin', style: TextStyle(fontSize: 12, color: Renk.soluk)),
        ]),
        Container(
          height: (MediaQuery.of(context).size.height * 0.62).clamp(380.0, 760.0),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Renk.cizgi), borderRadius: BorderRadius.circular(10)),
          clipBehavior: Clip.antiAlias,
          child: InteractiveViewer(
            transformationController: _tc,
            constrained: false,
            minScale: 0.2,
            maxScale: 4,
            boundaryMargin: const EdgeInsets.all(120),
            child: SizedBox(
              width: w,
              height: h,
              child: Stack(children: [
                for (var i = 0; i < y.bolmeler.length; i++) _kutu(i, y.bolmeler[i], r0, c0),
                for (final n in y.notlar)
                  Positioned(
                    left: 8 + (n.c - c0) * _sw,
                    top: 8 + (n.r - r0) * _sh,
                    width: _sw,
                    height: _sh,
                    child: Center(child: Text(n.ad, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Renk.soluk))),
                  ),
              ]),
            ),
          ),
        ),
      ]);
    });
  }

  /// Sayfadaki çizimin birebir kopyası; rasyon dağıtımı olan bölümler grup rengiyle boyanır, üzerine hayvan sayısı yazılır.
  Widget _birebir(BuildContext context, RsCizim c) {
    final y = widget.yerleske;
    return LayoutBuilder(builder: (context, cs) {
      final sigdir = (cs.maxWidth / c.genislik).clamp(0.15, 1.0);
      final acilis = sigdir < 0.55 ? 0.55 : sigdir;
      if (_genislik != cs.maxWidth) {
        _genislik = cs.maxWidth;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _olcekle(acilis);
        });
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          TextButton.icon(onPressed: () => _olcekle(sigdir), icon: const Icon(Icons.fit_screen_outlined, size: 18), label: const Text('Tamamı')),
          TextButton.icon(onPressed: () => _olcekle(acilis), icon: const Icon(Icons.zoom_in, size: 18), label: const Text('Okunur boy')),
          const Spacer(),
          const Text('Sürükleyerek gezin', style: TextStyle(fontSize: 12, color: Renk.soluk)),
        ]),
        Container(
          height: (MediaQuery.of(context).size.height * 0.62).clamp(380.0, 760.0),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Renk.cizgi), borderRadius: BorderRadius.circular(10)),
          clipBehavior: Clip.antiAlias,
          child: InteractiveViewer(
            transformationController: _tc,
            constrained: false,
            minScale: 0.1,
            maxScale: 5,
            boundaryMargin: const EdgeInsets.all(150),
            child: SizedBox(
              width: c.genislik,
              height: c.yukseklik,
              child: Stack(children: [
                // Önce bölüm boyaları (çizginin altında kalsın), sonra sayfanın kendisi, en üstte hayvan sayıları.
                for (var i = 0; i < y.bolmeler.length; i++)
                  if (widget.yuk.bolmeler[i] case final l? when l.isNotEmpty)
                    for (final p in y.bolmeler[i].parcalar)
                      () {
                        final a = c.alan(p.r, p.c, p.rs, p.cs);
                        return Positioned(left: a.x, top: a.y, width: a.w, height: a.h,
                            child: ColoredBox(color: (widget.renk[l.first.grup] ?? Renk.ana).withValues(alpha: 0.28)));
                      }(),
                Positioned.fill(child: CustomPaint(painter: _SayfaCizimi(c))),
                for (var i = 0; i < y.bolmeler.length; i++) _etiket(i, y.bolmeler[i], c),
              ]),
            ),
          ),
        ),
      ]);
    });
  }

  /// Bölümün üstündeki dokunma alanı ve hayvan sayısı rozeti.
  Widget _etiket(int i, RsBolme k, RsCizim c) {
    final l = widget.yuk.bolmeler[i] ?? const <RsBolmeYuku>[];
    final a = c.alan(k.r, k.c, k.rs, k.cs);
    final ahir = k.parcalar.length > 1 || k.icerik.isNotEmpty || RegExp(r'ahır|ahir|açık|acik|padoks|revir|düve|duve|besi', caseSensitive: false).hasMatch(k.ad);
    final renk = l.isEmpty ? null : widget.renk[l.first.grup];
    final hayvan = l.fold<double>(0, (t, y) => t + y.hayvan), kg = l.fold<double>(0, (t, y) => t + y.gunlukKg);
    return Positioned(
      left: a.x,
      top: a.y,
      width: a.w,
      height: a.h,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => widget.onTap(i),
        child: (l.isEmpty && !ahir && widget.saglik[i] == null)
            ? const SizedBox.expand()
            : Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: renk ?? const Color(0xFF94A3B8), width: renk == null ? 1 : 1.6),
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(l.isEmpty ? '— baş' : '${sayi(hayvan)} baş',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: l.isEmpty ? Renk.soluk : Renk.yazi)),
                      if (widget.saglik[i] case final sg? when sg.$1 > 0)
                        Text('${sayi(sg.$1)} tedavi', style: const TextStyle(fontSize: 10.5, color: Renk.kirmizi, fontWeight: FontWeight.w800)),
                      if (l.isNotEmpty) ...[
                        Text('${sayi(kg / 1000, ondalik: 1)} t/gün', style: const TextStyle(fontSize: 10.5, color: Renk.yazi)),
                        Text(l.map((y) => y.grup.ad).toSet().join(' + '),
                            style: TextStyle(fontSize: 9.5, color: renk ?? Renk.soluk, fontWeight: FontWeight.w700)),
                      ],
                    ]),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _kutu(int i, RsBolme k, int r0, int c0) {
    final l = widget.yuk.bolmeler[i] ?? const <RsBolmeYuku>[];
    final renk = l.isEmpty ? null : widget.renk[l.first.grup];
    final kw = k.cs * _sw - _bosluk * 2, kh = k.rs * _sh - _bosluk * 2;
    final w = kw < 20 ? 20.0 : kw, h = kh < 16 ? 16.0 : kh;
    final hayvan = l.fold<double>(0, (t, y) => t + y.hayvan), kg = l.fold<double>(0, (t, y) => t + y.gunlukKg);
    final yazi = Column(mainAxisSize: MainAxisSize.min, children: [
      if (k.ad.isNotEmpty)
        Text(k.ad, textAlign: TextAlign.center, maxLines: 3,
            style: TextStyle(fontSize: 11.5, height: 1.15, fontWeight: FontWeight.w700, color: l.isEmpty ? Renk.soluk : Renk.yazi)),
      if (k.icerik.isNotEmpty)
        Text(k.icerik.join(' · '), textAlign: TextAlign.center, maxLines: 3, style: const TextStyle(fontSize: 9.5, color: Renk.soluk)),
      const SizedBox(height: 4),
      // Her bölümde hayvan sayısı: rasyon dosyasında bu bölüme dağıtım yoksa "—".
      Text(l.isEmpty ? '— baş' : '${sayi(hayvan)} baş',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: l.isEmpty ? Renk.soluk : Renk.yazi)),
      if (l.isNotEmpty) ...[
        Text('${sayi(kg / 1000, ondalik: 1)} t/gün', style: const TextStyle(fontSize: 11, color: Renk.yazi)),
        Text(l.map((y) => y.grup.ad).toSet().join(' + '), textAlign: TextAlign.center, maxLines: 2,
            style: TextStyle(fontSize: 9.5, color: renk ?? Renk.soluk, fontWeight: FontWeight.w600)),
      ],
    ]);
    final cizgi = renk ?? const Color(0xFF94A3B8);
    return Positioned(
      left: 8 + (k.c - c0) * _sw + _bosluk,
      top: 8 + (k.r - r0) * _sh + _bosluk,
      width: w,
      height: h,
      child: GestureDetector(
        onTap: () => widget.onTap(i),
        child: Container(
          decoration: BoxDecoration(
            color: renk?.withValues(alpha: 0.18) ?? Renk.zemin,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: cizgi, width: renk == null ? 1 : 2),
          ),
          child: Stack(children: [
            // Aynı tarafın iç bölmeleri ince çizgiyle ayrılır.
            if (k.parcalar.length > 1)
              for (final p in k.parcalar)
                Positioned(
                  left: (p.c - k.c) * _sw,
                  top: (p.r - k.r) * _sh,
                  width: p.cs * _sw - _bosluk * 2,
                  height: p.rs * _sh - _bosluk * 2,
                  child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: cizgi.withValues(alpha: 0.35), width: 0.8))),
                ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: w - 8, child: yazi))),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Sayfanın kendi çizimi: dolgu renkleri, kenarlıklar (kalınlıklarıyla) ve yazılar (sayfadaki açıyla).
class _SayfaCizimi extends CustomPainter {
  _SayfaCizimi(this.c);
  final RsCizim c;

  @override
  void paint(Canvas canvas, Size size) {
    for (final d in c.dolgular) {
      canvas.drawRect(Rect.fromLTWH(d.x, d.y, d.w, d.h), Paint()..color = Color(0xFF000000 | d.renk));
    }
    final p = Paint()
      ..color = const Color(0xFF1F2937)
      ..strokeCap = StrokeCap.square;
    for (final l in c.cizgiler) {
      p.strokeWidth = l.kalinlik;
      canvas.drawLine(Offset(l.x1, l.y1), Offset(l.x2, l.y2), p);
    }
    for (final t in c.yazilar) {
      final dikey = t.dikey;
      final stil = TextStyle(fontSize: t.boy * 1.25, fontWeight: t.kalin ? FontWeight.w700 : FontWeight.w400, color: const Color(0xFF374151), height: 1.1);
      // Sheets API, xlsx'ten gelen 90° döndürmeyi bildirmiyor; dar ve uzun hücreye sığmayan yazı sayfadaki gibi aşağıdan yukarı okunur.
      final tek = TextPainter(text: TextSpan(text: t.metin, style: stil), textDirection: TextDirection.ltr)..layout();
      final aci = t.aci != 0 ? t.aci : (!dikey && t.h > t.w * 1.3 && tek.width > t.w - 4 ? 90.0 : 0.0);
      final yan = aci.abs() >= 45;
      final metin = dikey ? t.metin.split('').join('\n') : t.metin;
      final tp = TextPainter(
        text: TextSpan(text: metin, style: stil),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: dikey ? 40 : (yan ? (t.h > 0 ? t.h : 400) : (t.w > 20 ? t.w + 200 : 400)));
      canvas.save();
      if (yan) {
        canvas.translate(t.x + t.w / 2, t.y + t.h / 2);
        canvas.rotate(-aci * 3.141592653589793 / 180);
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      } else {
        final ortala = t.yatay == 'CENTER' || dikey;
        final sag = t.yatay == 'RIGHT';
        final dx = ortala ? t.x + (t.w - tp.width) / 2 : (sag ? t.x + t.w - tp.width - 3 : t.x + 3);
        final dy = t.dusey == 'TOP' ? t.y + 2 : (t.dusey == 'MIDDLE' || dikey ? t.y + (t.h - tp.height) / 2 : t.y + t.h - tp.height - 2);
        tp.paint(canvas, Offset(dx, dy));
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SayfaCizimi old) => old.c != c;
}
