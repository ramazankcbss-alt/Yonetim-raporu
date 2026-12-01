/// Rasyon ve Yem Tüketimi: çiftliklerin aylık rasyon dosyalarından grup rasyonları, günlük ve aylık yem miktarı ve maliyeti,
/// hammadde ihtiyacı; muhasebe yem tüketimi, Maliyet Takip ve SAP envanteriyle karşılaştırma ve veri kalitesi uyarıları.
import 'dart:async';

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

  final Map<String, Future<RsAy>> _detaylar = {};

  Timer? _takip;

  /// Sunucu arka planda okurken 30 saniyede bir hazır sonucu yeniden ister.
  Future<Rasyonlar> _yukle({String mod = 'hizli'}) async {
    final r = Rasyonlar.json(await VeriDeposu.ben.rasyon(mod: mod));
    _takip?.cancel();
    if (r.hazirlaniyor && mounted) {
      _takip = Timer(const Duration(seconds: 30), () {
        if (mounted) {
          setState(() {
            _detaylar.clear();
            _f = _yukle();
          });
        }
      });
    }
    return r;
  }

  @override
  void dispose() {
    _takip?.cancel();
    super.dispose();
  }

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

  void _yenile({String mod = 'tara'}) => setState(() {
        _detaylar.clear();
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
                CircularProgressIndicator(),
                SizedBox(height: 14),
                Text('Rasyon dosyaları sunucuda arka planda okunuyor. Ekran açık kalırsa sonuç hazır olunca kendiliğinden gelir; '
                    'kapatırsanız da okuma sürer.', textAlign: TextAlign.center, style: TextStyle(color: Renk.soluk)),
              ]),
            ));
          }
          if (r.aylar.isEmpty) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              const BilgiKutusu(yazi: 'Drive\'da adında "rasyon" geçen bir rasyon dosyası bulunamadı.'),
              for (final h in r.hatalar) Padding(padding: const EdgeInsets.only(top: 8), child: BilgiKutusu(yazi: h, uyari: true)),
            ]);
          }
          final cl = r.ciftlikler;
          final c = cl.contains(_ciftlik) ? _ciftlik! : cl.first;
          final yillar = rasyonYillari(r.ciftlik(c));
          final yil = yillar.firstWhere((y) => y.yil == _yil, orElse: () => yillar.first);
          final aylar = yil.aylar;
          final i = (_secili['$c|${yil.yil}'] ?? 0).clamp(0, aylar.length - 1);
          final o = aylar[i];
          return RefreshIndicator(
            onRefresh: () async => _yenile(),
            child: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
              const BilgiKutusu(
                  yazi: 'Kaynak: çiftliklerin aylık rasyon dosyaları (Drive › RASYON). Grup sayfalarındaki rasyon blokları okunur; '
                      'vardiya yükleme listeleri, yemci çıktıları ve tüketim sayfaları aynı rasyonun kopyası olduğu için ayrıca sayılmaz. '
                      'Rasyon dosyası ayın planlanan rasyonudur: aylık değerler "günlük × ayın gün sayısı" tahminidir. '
                      'Birim fiyat, dosyada fiyat listesi varsa listeden, yoksa grup sayfasındaki satırdan alınır. Kaynak dosyalara yazılmaz.'),
              if (r.hazirlaniyor)
                const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: BilgiKutusu(
                        yazi: 'Yeni ve değişen dosyalar arka planda okunuyor; gösterilen sonuç bir önceki hazırlığa ait. '
                            'Ekran 30 saniyede bir kendiliğinden güncellenir.')),
              if (r.eksik > 0 && !r.hazirlaniyor)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: BilgiKutusu(uyari: true, yazi: '${r.eksik} dosya henüz okunmadı (süre sınırı). Yenile ile devam edilir.')),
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
                ..._ayGovde(r, o.detay!)
              else
                FutureBuilder<RsAy>(
                  future: _detay(o),
                  builder: (context, d) {
                    if (d.connectionState != ConnectionState.done) {
                      return const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()));
                    }
                    if (d.hasError) return Padding(padding: const EdgeInsets.only(top: 10), child: BilgiKutusu(yazi: '${d.error}', uyari: true));
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _ayGovde(r, d.data!));
                  },
                ),
              ..._seyir(yil),
              ..._yillar(yillar),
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

  List<Widget> _ay(RsAy a) {
    final hm = a.hammaddeler.entries.toList()..sort((x, y) => y.value.$3.compareTo(x.value.$3));
    return [
      GostergeIzgarasi(kartlar: [
        GostergeKarti(ikon: Icons.payments_outlined, renk: Renk.amber, baslik: 'Günlük yem maliyeti', deger: tl(a.gunlukTl),
            alt: 'aylık tahmini ${tl(a.aylikTl)}'),
        GostergeKarti(ikon: Icons.pets_outlined, baslik: 'Rasyondaki hayvan', deger: '${sayi(a.hayvan)} baş', alt: '${a.gruplar.length} grup'),
        GostergeKarti(ikon: Icons.calculate_outlined, renk: Renk.mavi, baslik: 'Baş başı günlük', deger: tl(a.basGunlukTl),
            alt: 'yem maliyeti'),
        GostergeKarti(ikon: Icons.scale_outlined, renk: Renk.yesil, baslik: 'Günlük yem', deger: '${sayi(a.gunlukKg / 1000, ondalik: 1)} ton',
            alt: 'aylık ${sayi(a.aylikKg / 1000, ondalik: 0)} ton'),
      ]),
      const BolumBasligi('Grup rasyonları', ikon: Icons.groups_outlined, aciklama: 'Satıra dokunarak rasyonun kalemlerini açın'),
      for (final g in a.gruplar)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            onTap: () => _grupAc(g),
            title: Text(g.ad, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${sayi(g.hayvan)} baş · baş başı ${sayi(g.basKg, ondalik: 1)} kg / ${tl(g.basTl)}'
                '${g.km > 0 ? ' · KM ${sayi(g.km, ondalik: 1)} kg' : ''}'),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(tl(g.gunlukTl), style: const TextStyle(fontWeight: FontWeight.w700)),
              const Text('günlük', style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
            ]),
          ),
        ),
      const BolumBasligi('Hammadde ihtiyacı', ikon: Icons.inventory_2_outlined, aciklama: 'Bütün grupların toplamı'),
      VeriTablosu(
        basliklar: const ['Hammadde', 'Günlük kg', 'Aylık ton', 'Birim TL', 'Aylık TL'],
        ilkSutunGenislik: 140,
        vurguluSonSatir: true,
        satirlar: [
          for (final e in hm)
            [e.value.$1, sayi(e.value.$2), sayi(e.value.$2 * a.gunSayisi / 1000, ondalik: 1), e.value.$4 > 0 ? sayi(e.value.$4, ondalik: 2) : '—',
              tl(e.value.$3 * a.gunSayisi)],
          ['Toplam', sayi(a.gunlukKg), sayi(a.aylikKg / 1000, ondalik: 1), '', tl(a.aylikTl)],
        ],
      ),
    ];
  }

  void _grupAc(RsGrup g) {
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
            basliklar: const ['Hammadde', 'Baş/gün kg', 'Birim TL', 'Baş/gün TL', 'Grup günlük kg'],
            ilkSutunGenislik: 140,
            vurguluSonSatir: true,
            satirlar: [
              for (final x in g.kalemler)
                [x.ad, sayi(x.miktar, ondalik: x.miktar < 1 ? 3 : 1),
                  x.fiyat > 0 ? '${sayi(x.fiyat, ondalik: 2)}${x.fiyatKaynak == 'liste' ? ' (liste)' : ''}' : '—', tl(x.basTl), sayi(x.gunlukKg)],
              ['Toplam', sayi(g.basKg, ondalik: 2), '', tl(g.basTl), sayi(g.gunlukKg)],
            ],
          ),
        ]),
      ),
    );
  }

  List<Widget> _ayGovde(Rasyonlar r, RsAy a) => [..._ay(a), ..._karsilastirma(a), ..._kalite(r, a)];

  List<Widget> _seyir(RsYil y) => [
        BolumBasligi('${y.yil} yılı — aylara göre', ikon: Icons.timeline_outlined,
            aciklama: 'Aylık tutar planlanan rasyonun ay gün sayısıyla çarpımıdır.'),
        VeriTablosu(
          basliklar: const ['Ay', 'Hayvan', 'Baş/gün TL', 'Günlük TL', 'Aylık TL'],
          ilkSutunGenislik: 120,
          vurguluSonSatir: true,
          satirlar: [
            for (final a in y.aylar) [a.donem, sayi(a.hayvan), tl(a.basGunlukTl), tl(a.gunlukTl), tl(a.aylikTl)],
            ['${y.yil} (${y.aySayisi} ay)', 'ort. ${sayi(y.ortHayvan)}', tl(y.basGunlukTl), '', tl(y.toplamTl)],
          ],
        ),
      ];

  List<Widget> _yillar(List<RsYil> yillar) {
    if (yillar.length < 2) return const [];
    return [
      const BolumBasligi('Yıllara göre', ikon: Icons.calendar_month_outlined, aciklama: 'Her yıl yalnızca kendi aylarıyla hesaplanır.'),
      VeriTablosu(
        basliklar: const ['Yıl', 'Ay', 'Ort. hayvan', 'Baş/gün TL', 'Yem (ton)', 'Toplam TL'],
        ilkSutunGenislik: 70,
        satirlar: [
          for (final y in yillar)
            ['${y.yil}', '${y.aySayisi}', sayi(y.ortHayvan), tl(y.basGunlukTl), sayi(y.toplamKg / 1000, ondalik: 0), tl(y.toplamTl)],
        ],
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
          final l = rasyonKarsilastir(a, mt: mt, muhasebe: muh, suru: s.data);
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
          basliklar: const ['Hammadde', 'Rasyon kg', 'Muhasebe kg', 'Muhasebe TL'],
          ilkSutunGenislik: 150,
          satirlar: [
            for (final x in hammaddeMutabakati(a, muhYem))
              [x.$1, x.$2 > 0 ? sayi(x.$2) : '—', x.$3 == null ? '—' : sayi(x.$3), x.$4 == null ? '—' : tl(x.$4)],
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
    final capraz = fiyatTutarsizliklari(r).where((x) => x.startsWith(a.donem)).toList();
    if (a.uyarilar.isEmpty && capraz.isEmpty && r.hatalar.isEmpty && r.atlanan.isEmpty) return const [];
    return [
      const BolumBasligi('Veri kalitesi', ikon: Icons.rule_outlined, renk: Renk.amber,
          aciklama: 'Rasyon dosyasında kontrol edilmesi gereken noktalar (dosyalar uygulamadan değiştirilmez)'),
      for (final u in a.uyarilar) Padding(padding: const EdgeInsets.only(bottom: 6), child: BilgiKutusu(yazi: u, uyari: true)),
      if (capraz.isNotEmpty) ...[
        const Padding(
            padding: EdgeInsets.fromLTRB(2, 6, 2, 6),
            child: Text('Aynı ay, aynı hammadde, çiftlikler arasında farklı birim fiyat (≥ %25)', style: TextStyle(fontWeight: FontWeight.w600))),
        for (final u in capraz) Padding(padding: const EdgeInsets.only(bottom: 6), child: BilgiKutusu(yazi: u.substring(a.donem.length + 3))),
      ],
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
