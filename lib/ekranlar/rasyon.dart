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
import 'esk.dart' show tl;
import 'urun_karlilik.dart' show maliyetTakipVerisi;

class RasyonEkran extends StatefulWidget {
  const RasyonEkran({super.key});
  @override
  State<RasyonEkran> createState() => _RasyonEkranState();
}

class _RasyonEkranState extends State<RasyonEkran> {
  late Future<Rasyonlar> _f = _yukle();
  Future<SuruEnvanteri?>? _suru;
  String? _ciftlik;
  final Map<String, int> _secili = {};
  int? _yil;
  int _vardiya = 0;

  /// Görünüm: 'maliyet' (yem tüketimi dosyaları + muhasebe fiyatı) ya da 'beslenme' (aylık rasyon dosyaları).
  String _gorunum = 'maliyet';
  String? _tCiftlik;
  int? _tYil;
  final Map<String, int> _tSecili = {};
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
      appBar: AppBar(title: const Text('Rasyon ve Yem Tüketimi'), actions: [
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
          return RefreshIndicator(
            onRefresh: () async => _yenile(),
            child: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'maliyet', icon: Icon(Icons.payments_outlined), label: Text('Maliyet')),
                  ButtonSegment(value: 'beslenme', icon: Icon(Icons.health_and_safety_outlined), label: Text('Beslenme')),
                  ButtonSegment(value: 'harita', icon: Icon(Icons.map_outlined), label: Text('Ahır haritası')),
                ],
                selected: {_gorunum},
                onSelectionChanged: (x) => setState(() => _gorunum = x.first),
              ),
              const SizedBox(height: 10),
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
              if (_gorunum == 'maliyet') ..._maliyetGovde(r) else ..._beslenmeGovde(r, harita: _gorunum == 'harita'),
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

  /// Tüketim ve maliyet: yem tüketimi dosyalarındaki aylık miktarlar × muhasebe ortalama birim fiyatı.
  List<Widget> _maliyetGovde(Rasyonlar r) {
    const sira = ['Şekersüt', 'Pan-Gev', 'Aslım', 'Taşağıl'];
    final cl = {for (final a in r.tuketimler) a.ciftlik}.toList()
      ..sort((a, b) => (sira.contains(a) ? sira.indexOf(a) : 9) - (sira.contains(b) ? sira.indexOf(b) : 9));
    if (cl.isEmpty) {
      return const [BilgiKutusu(yazi: 'Drive\'da adında "yem tüketimi" geçen dosya bulunamadı ya da henüz okunmadı. ↻ ile okumayı başlatın.')];
    }
    final c = cl.contains(_tCiftlik) ? _tCiftlik! : cl.first;
    final tum = r.tuketimler.where((a) => a.ciftlik == c).toList()..sort((a, b) => (b.yil * 12 + b.ay).compareTo(a.yil * 12 + a.ay));
    final yillar = {for (final a in tum) a.yil}.toList()..sort((a, b) => b - a);
    final yil = yillar.contains(_tYil) ? _tYil! : yillar.first;
    final aylar = tum.where((a) => a.yil == yil).toList();
    final i = (_tSecili['$c|$yil'] ?? 0).clamp(0, aylar.length - 1);
    final o = aylar[i];
    final muh = VeriDeposu.ben.veri?.ciftlikRaporTam;
    return [
      const BilgiKutusu(
          yazi: 'Kaynak: çiftliklerin aylık yem tüketimi dosyaları ("RASYON TÜKETİM" sayfası). Miktarlar dosyadan, birim fiyatlar muhasebe yem '
              'tüketim kaydının o çiftlik ve ayki ortalamasından alınır (kayıt yoksa en yakın önceki ay). Maliyete esas tablo, fire ve sayım '
              'farkları dahil "sistem tüketimi"dir; rasyona göre tüketim ayrıca gösterilir. Küpe listeleri okunmaz (KVKK).'),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final x in cl) ChoiceChip(label: Text(x), selected: x == c, onSelected: (_) => setState(() => _tCiftlik = x)),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final y in yillar)
          ChoiceChip(
            avatar: const Icon(Icons.calendar_today_outlined, size: 16),
            label: Text('$y'),
            selected: y == yil,
            onSelected: (_) => setState(() => _tYil = y),
          ),
      ]),
      const SizedBox(height: 10),
      Secici<int>(
        secenekler: [for (var k = 0; k < aylar.length; k++) k],
        secili: i,
        etiket: (k) => aylar[k].donem,
        degisti: (k) => setState(() => _tSecili['$c|$yil'] = k),
      ),
      FutureBuilder<YtAy>(
        future: _tDetay(o),
        builder: (context, d) {
          if (d.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()));
          }
          if (d.hasError) return Padding(padding: const EdgeInsets.only(top: 10), child: BilgiKutusu(yazi: '${d.error}', uyari: true));
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _tuketimAy(d.data!, muh));
        },
      ),
      ..._tuketimSeyir(aylar, muh),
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
      const BolumBasligi('Gruplara göre', ikon: Icons.groups_outlined, aciklama: 'Satıra dokunarak hammaddeleri açın'),
      for (final g in esas.gruplar)
        () {
          final gr = ras?.gruplar.where((x) => rsGrupAnahtari(x.ad) == rsGrupAnahtari(g.ad)).firstOrNull;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              onTap: () => _ytGrupAc(g, gr, m),
              title: Text(g.ad, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${sayi(g.hayvan)} baş · ${sayi(g.aylikKg / 1000, ondalik: 1)} ton'
                  '${gr != null && (gr.aylikKg - g.aylikKg).abs() > 1 ? ' (rasyona göre ${sayi(gr.aylikKg / 1000, ondalik: 1)} ton)' : ''}'
                  '${m.basGunlukTl(g) != null && muh != null ? ' · baş/gün ${tl(m.basGunlukTl(g))}' : ''}'),
              trailing: Text(muh == null ? '' : tl(m.grupTl(g)), style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          );
        }(),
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
      ..._tuketimKalite(a),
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

  List<Widget> _tuketimSeyir(List<RsOzet> aylar, CiftlikRaporTam? muh) {
    if (aylar.length < 2) return const [];
    return [
      BolumBasligi('${aylar.first.yil} yılı — aylara göre', ikon: Icons.timeline_outlined,
          aciklama: 'Yem tüketimi dosyasındaki miktarlar ve muhasebe kaydı'),
      VeriTablosu(
        basliklar: const ['Ay', 'Hayvan', 'Rasyona göre ton', 'Sistem ton', 'Muhasebe ton', 'Muhasebe TL'],
        ilkSutunGenislik: 110,
        satirlar: [
          for (final a in aylar)
            () {
              final g = muhasebeAyi(muh, a.ciftlik, a.yil, a.ay);
              return [a.donem, sayi(a.hayvan), a.rasyonKg > 0 ? sayi(a.rasyonKg / 1000, ondalik: 1) : '—',
                a.sistemKg > 0 ? sayi(a.sistemKg / 1000, ondalik: 1) : '—', g == null ? '—' : sayi(g.kg / 1000, ondalik: 1), g == null ? '—' : tl(g.tl)];
            }(),
        ],
      ),
    ];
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

  /// Beslenme ve rasyon: aylık rasyon dosyaları (grup rasyonları, kuru madde, protein, öğün, ahır dağıtımı, vardiya). Maliyet içermez.
  List<Widget> _beslenmeGovde(Rasyonlar r, {bool harita = false}) {
    if (r.aylar.isEmpty) return const [BilgiKutusu(yazi: 'Drive\'da adında "rasyon" geçen aylık rasyon dosyası bulunamadı.')];
    final cl = r.ciftlikler;
    final c = cl.contains(_ciftlik) ? _ciftlik! : cl.first;
    final yillar = rasyonYillari(r.ciftlik(c), VeriDeposu.ben.veri?.ciftlikRaporTam);
    final yil = yillar.firstWhere((y) => y.yil == _yil, orElse: () => yillar.first);
    final aylar = yil.aylar;
    final i = (_secili['$c|${yil.yil}'] ?? 0).clamp(0, aylar.length - 1);
    final o = aylar[i];
    return [
      const BilgiKutusu(
          yazi: 'Kaynak: çiftliklerin aylık rasyon dosyaları (Drive › RASYON). Hayvanların beslenmesi ve sağlığı için grup rasyonları, '
              'kuru madde, ham protein, öğün sayısı, ahırlara dağıtım ve vardiya yükleme listeleri gösterilir. '
              'Rasyon dosyasındaki fiyatlar kullanılmaz; maliyet "Tüketim ve maliyet" bölümünde yem tüketimi dosyalarından hesaplanır.'),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final x in cl) ChoiceChip(label: Text(x), selected: x == c, onSelected: (_) => setState(() => _ciftlik = x)),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 6, children: [
        for (final y in yillar)
          ChoiceChip(
            avatar: const Icon(Icons.calendar_today_outlined, size: 16),
            label: Text('${y.yil}'),
            selected: y.yil == yil.yil,
            onSelected: (_) => setState(() => _yil = y.yil),
          ),
      ]),
      const SizedBox(height: 10),
      Secici<int>(
        secenekler: [for (var k = 0; k < aylar.length; k++) k],
        secili: i,
        etiket: (k) => aylar[k].donem,
        degisti: (k) => setState(() => _secili['$c|${yil.yil}'] = k),
      ),
      if (o.detay != null)
        ...(harita ? _harita(o.detay!) : _ayGovde(r, o.detay!))
      else
        FutureBuilder<RsAy>(
          future: _detay(o),
          builder: (context, d) {
            if (d.connectionState != ConnectionState.done) {
              return const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()));
            }
            if (d.hasError) return Padding(padding: const EdgeInsets.only(top: 10), child: BilgiKutusu(yazi: '${d.error}', uyari: true));
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: harita ? _harita(d.data!) : _ayGovde(r, d.data!));
          },
        ),
    ];
  }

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
      const BolumBasligi('Grup rasyonları', ikon: Icons.groups_outlined, aciklama: 'Satıra dokunarak rasyonun kalemlerini ve ahır dağıtımını açın'),
      for (final g in a.gruplar)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            onTap: () => _grupAc(g, rasyonMaliyeti(a, null)),
            title: Text(g.ad, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text([
              g.hayvan > 0 ? '${sayi(g.hayvan)} baş' : 'bu ay hayvan yok',
              if (g.ogun > 0) '${sayi(g.ogun)} öğün',
              'baş başı ${sayi(g.basKg, ondalik: 1)} kg',
              if (g.km > 0) 'KM ${sayi(g.km, ondalik: 1)} kg',
              if (g.hpOrani > 0) 'HP %${sayi(g.hpOrani, ondalik: 1)}',
            ].join(' · ')),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${sayi(g.gunlukKg)} kg', style: const TextStyle(fontWeight: FontWeight.w700)),
              const Text('günlük', style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
            ]),
          ),
        ),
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

  void _grupAc(RsGrup g, RsMaliyet m) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        builder: (c, k) => ListView(controller: k, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          Text(g.ad, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          Text('Sayfa: ${g.sayfa} · ${sayi(g.hayvan)} baş (yemlenen ${sayi(g.yemlenen, ondalik: 1)})'
              '${g.ogun > 0 ? ' · günde ${sayi(g.ogun)} öğün' : ''}',
              style: const TextStyle(color: Renk.soluk)),
          const SizedBox(height: 10),
          VeriTablosu(
            basliklar: const ['Hammadde', 'Baş/gün kg', 'Pay', 'Grup günlük kg'],
            ilkSutunGenislik: 150,
            vurguluSonSatir: true,
            satirlar: [
              for (final x in g.kalemler)
                [x.ad, sayi(x.miktar, ondalik: x.miktar < 1 ? 3 : 1), g.basKg > 0 ? '%${sayi(x.miktar / g.basKg * 100, ondalik: 1)}' : '—',
                  sayi(x.gunlukKg)],
              ['Toplam', sayi(g.basKg, ondalik: 2), '', sayi(g.gunlukKg)],
            ],
          ),
          if (g.km > 0 || g.hpOrani > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text([
                if (g.km > 0) 'Kuru madde: baş başı ${sayi(g.km, ondalik: 2)} kg/gün',
                if (g.hpOrani > 0) 'Ham protein: %${sayi(g.hpOrani, ondalik: 2)}',
              ].join(' · '), style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          if (g.ahirlar.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Ahırlara dağıtım', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            VeriTablosu(
              basliklar: const ['Ahır', 'Hayvan', 'Yemlenen', 'Günlük kg', 'Öğünde kg', 'Oran', 'Mikserde kalan'],
              ilkSutunGenislik: 140,
              vurguluSonSatir: true,
              satirlar: [
                for (final h in g.ahirlar)
                  [h.ad, sayi(h.hayvan), sayi(h.yemlenen), sayi(h.gunlukKg), sayi(h.ogundeKg), h.oran > 0 ? sayi(h.oran, ondalik: 2) : '—', sayi(h.kalan)],
                ['Toplam', sayi(g.ahirlar.fold<double>(0, (t, h) => t + h.hayvan)), sayi(g.ahirlar.fold<double>(0, (t, h) => t + h.yemlenen)),
                  sayi(g.ahirlar.fold<double>(0, (t, h) => t + h.gunlukKg)), sayi(g.ahirlar.fold<double>(0, (t, h) => t + h.ogundeKg)), '', ''],
              ],
            ),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Yemlenen: hayvan sayısının oranla düzeltilmiş karşılığı (oran 0,8 = ahıra tam payın %80\'i verilir). '
                  'Öğünde kg: bir öğünde ahıra verilen yem. Mikserde kalan: o ahırdan sonra mikserde kalan yem.',
                  style: TextStyle(fontSize: 12, color: Renk.soluk)),
            ),
          ],
        ]),
      ),
    );
  }

  List<Widget> _ayGovde(Rasyonlar r, RsAy a) => [..._ay(a), ..._vardiyalar(a), ..._karsilastirma(a), ..._kalite(r, a)];

  List<Widget> _harita(RsAy a) {
    final l = _yerleske(a);
    if (l.isNotEmpty) return l;
    return [
      const SizedBox(height: 10),
      BilgiKutusu(yazi: '${a.donem} rasyon dosyasında "AHIR YERLEŞKESİ" sayfası yok; bu çiftlik / ay için harita çizilemiyor.'),
    ];
  }

  List<Widget> _yerleske(RsAy a) {
    final y = a.yerleske;
    if (y == null || y.kutular.isEmpty) return const [];
    final m = rasyonMaliyeti(a, null);
    final yuk = rsYerleskeYuku(a, m);
    final gruplar = [for (final g in a.gruplar) if (g.ahirlar.isNotEmpty) g];
    final renk = {for (var i = 0; i < gruplar.length; i++) gruplar[i]: _grupRenkleri[i % _grupRenkleri.length]};
    final gun = rsSilajYetmeGunu(a);
    final turlar = <String, double>{};
    for (final s in y.silaj) {
      turlar[s.tur.isEmpty ? 'belirtilmemiş' : s.tur] = (turlar[s.tur.isEmpty ? 'belirtilmemiş' : s.tur] ?? 0) + s.miktar;
    }
    return [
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
      _YerleskeHaritasi(yerleske: y, yuk: yuk, renk: renk, onTap: (i) => _bolmeAc(y.kutular[i], yuk.bolmeler[i] ?? const [], m)),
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
            [y.kutular[e.key].ad, e.value.map((x) => x.grup.ad).toSet().join(' + '), sayi(e.value.fold<double>(0, (t, x) => t + x.hayvan)),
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

  void _bolmeAc(RsKutu k, List<RsBolmeYuku> l, RsMaliyet m) {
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

  List<Widget> _vardiyalar(RsAy a) {
    if (a.vardiyalar.isEmpty) return const [];
    final m = rasyonMaliyeti(a, VeriDeposu.ben.veri?.ciftlikRaporTam);
    final grupAdlari = <String, String>{};
    for (final v in a.vardiyalar) {
      for (final g in v.gruplar) {
        grupAdlari.putIfAbsent(rsGrupAnahtari(g.ad), () => g.ad);
      }
    }
    double? rasyonKg(String k) {
      final g = a.gruplar.where((x) => rsGrupAnahtari(x.ad) == k).firstOrNull;
      return g?.gunlukKg;
    }

    final v = a.vardiyalar[_vardiya.clamp(0, a.vardiyalar.length - 1)];
    return [
      BolumBasligi('Vardiya yükleme ve ahır dağıtımı', ikon: Icons.local_shipping_outlined,
          aciklama: 'Kaynak: ${a.vardiyalar.map((x) => x.sayfa).join(', ')}'
              '${a.vardiyalar.first.tarih.isNotEmpty ? ' (${a.vardiyalar.first.tarih})' : ''}. Mikser yükleme sırası ve ahırlara dağıtım.'),
      VeriTablosu(
        basliklar: [
          'Grup',
          'Öğün',
          for (final x in a.vardiyalar) '${x.no}. vardiya kg',
          'Günlük kg',
          'Grup sayfası kg',
        ],
        ilkSutunGenislik: 150,
        satirlar: [
          for (final e in grupAdlari.entries)
            () {
              final vg = [for (final x in a.vardiyalar) x.gruplar.where((g) => rsGrupAnahtari(g.ad) == e.key).firstOrNull];
              final toplam = vg.fold(0.0, (t, g) => t + (g?.toplamKg ?? 0));
              final ogun = vg.map((g) => g?.ogun ?? 0).fold(0.0, (t, o) => o > t ? o : t);
              final rk = rasyonKg(e.key);
              return [e.value, ogun > 0 ? sayi(ogun) : '—', for (final g in vg) g == null ? '—' : sayi(g.toplamKg), sayi(toplam),
                rk == null ? '—' : sayi(rk)];
            }(),
        ],
      ),
      const Padding(
        padding: EdgeInsets.only(top: 6, bottom: 8),
        child: Text('Günlük kg: vardiyaların toplamı. Grup sayfası kg: aynı grubun rasyon sayfasındaki günlük toplamı (fark, hayvan sayısı '
            'ya da öğün dağılımı güncellemesinden kaynaklanabilir).', style: TextStyle(fontSize: 12, color: Renk.soluk)),
      ),
      if (a.vardiyalar.length > 1)
        Wrap(spacing: 8, children: [
          for (var i = 0; i < a.vardiyalar.length; i++)
            ChoiceChip(label: Text('${a.vardiyalar[i].no}. Vardiya'), selected: v == a.vardiyalar[i], onSelected: (_) => setState(() => _vardiya = i)),
        ]),
      for (final g in v.gruplar)
        Card(
          margin: const EdgeInsets.only(top: 8),
          child: ExpansionTile(
            title: Text(g.ad, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${v.no}. vardiya · ${sayi(g.toplamKg)} kg${g.ogun > 0 ? ' · günde ${sayi(g.ogun)} öğün' : ''}'
                '${g.hayvan > 0 ? ' · ${sayi(g.hayvan)} baş' : ''}'),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              VeriTablosu(
                basliklar: const ['Hammadde', 'Baş/gün kg', 'Öğün', 'Vardiya kg', 'Yükleme (kümülatif)', 'Tutar'],
                ilkSutunGenislik: 140,
                vurguluSonSatir: true,
                satirlar: [
                  for (final k in g.kalemler)
                    [k.ad, k.miktar > 0 ? sayi(k.miktar, ondalik: k.miktar < 1 ? 3 : 2) : '—', k.ogunOrani > 0 ? sayi(k.ogunOrani, ondalik: 2) : '—',
                      sayi(k.kg), k.yukleme > 0 ? sayi(k.yukleme) : '—', m.fiyatlar[k.anahtar] == null ? '—' : tl(k.kg * m.fiyatlar[k.anahtar]!.fiyat)],
                  ['Toplam', '', '', sayi(g.toplamKg), '',
                    tl(g.kalemler.fold<double>(0, (t, k) => t + k.kg * (m.fiyatlar[k.anahtar]?.fiyat ?? 0)))],
                ],
              ),
              if (g.ahirlar.isNotEmpty) ...[
                const SizedBox(height: 10),
                VeriTablosu(
                  basliklar: const ['Ahır', 'Hayvan', 'Öğünde kg', 'Baş başı kg', 'Oran', 'Mikserde kalan'],
                  ilkSutunGenislik: 130,
                  satirlar: [
                    for (final h in g.ahirlar)
                      [h.ad, h.hayvan > 0 ? sayi(h.hayvan) : '—', sayi(h.kg), h.hayvan > 0 ? sayi(h.kg / h.hayvan, ondalik: 1) : '—',
                        h.yuzde > 0 ? sayi(h.yuzde, ondalik: 2) : '—', sayi(h.kalan)],
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('Oran: ahıra verilen yemin hayvan sayısına göre düzeltme katsayısı (1 = tam pay). '
                      'Mikserde kalan: o ahırdan sonra mikserde kalan yem.', style: TextStyle(fontSize: 12, color: Renk.soluk)),
                ),
              ],
            ],
          ),
        ),
    ];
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
  const _YerleskeHaritasi({required this.yerleske, required this.yuk, required this.renk, required this.onTap});
  final RsYerleske yerleske;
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
    // Boş kenar satır / sütunları kırp.
    var r0 = y.satir, c0 = y.sutun;
    for (final k in y.kutular) {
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
                for (var i = 0; i < y.kutular.length; i++) _kutu(i, y.kutular[i], r0, c0),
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

  Widget _kutu(int i, RsKutu k, int r0, int c0) {
    final l = widget.yuk.bolmeler[i] ?? const <RsBolmeYuku>[];
    final renk = l.isEmpty ? null : widget.renk[l.first.grup];
    final kw = k.cs * _sw - _bosluk * 2, kh = k.rs * _sh - _bosluk * 2;
    final hayvan = l.fold<double>(0, (t, y) => t + y.hayvan), kg = l.fold<double>(0, (t, y) => t + y.gunlukKg);
    final yazi = Column(mainAxisSize: MainAxisSize.min, children: [
      if (k.ad.isNotEmpty)
        Text(k.ad, textAlign: TextAlign.center, maxLines: 4,
            style: TextStyle(fontSize: 11, height: 1.15, fontWeight: FontWeight.w600, color: l.isEmpty ? Renk.soluk : Renk.yazi)),
      const SizedBox(height: 4),
      // Her bölmede hayvan sayısı: rasyon dosyasında bu bölmeye dağıtım yoksa "—".
      Text(l.isEmpty ? '— baş' : '${sayi(hayvan)} baş',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: l.isEmpty ? Renk.soluk : Renk.yazi)),
      if (l.isNotEmpty) ...[
        Text('${sayi(kg / 1000, ondalik: 1)} t/gün', style: const TextStyle(fontSize: 11, color: Renk.yazi)),
        Text(l.map((y) => y.grup.ad).toSet().join(' + '), textAlign: TextAlign.center, maxLines: 2,
            style: TextStyle(fontSize: 9.5, color: renk ?? Renk.soluk, fontWeight: FontWeight.w600)),
      ],
    ]);
    return Positioned(
      left: 8 + (k.c - c0) * _sw + _bosluk,
      top: 8 + (k.r - r0) * _sh + _bosluk,
      width: kw < 20 ? 20 : kw,
      height: kh < 16 ? 16 : kh,
      child: GestureDetector(
        onTap: () => widget.onTap(i),
        child: Container(
          decoration: BoxDecoration(
            color: renk?.withValues(alpha: 0.18) ?? Renk.zemin,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: renk ?? const Color(0xFF94A3B8), width: renk == null ? 1 : 2),
          ),
          padding: const EdgeInsets.all(4),
          child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: (kw < 20 ? 20 : kw) - 8, child: yazi))),
        ),
      ),
    );
  }
}
