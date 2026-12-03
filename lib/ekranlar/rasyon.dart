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
                Icon(Icons.hourglass_top, size: 40, color: Renk.soluk),
                SizedBox(height: 14),
                Text('Rasyon dosyaları sunucuda arka planda okunuyor. Ekranı kapatsanız da okuma sürer; '
                    'birkaç dakika sonra ↻ ile sonucu alabilirsiniz.', textAlign: TextAlign.center, style: TextStyle(color: Renk.soluk)),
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
          final yillar = rasyonYillari(r.ciftlik(c), VeriDeposu.ben.veri?.ciftlikRaporTam);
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
                      'Rasyon dosyalarındaki birim fiyatlar kullanılmaz (yanlış girilmiş); dosyadan yalnızca kg miktarları alınır. '
                      'Maliyet, muhasebe yem tüketim kaydının o çiftlik ve ayki ortalama birim fiyatıyla hesaplanır. Kaynak dosyalara yazılmaz.'),
              if (r.hazirlaniyor)
                const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: BilgiKutusu(
                        yazi: 'Yeni ve değişen dosyalar sunucuda arka planda okunuyor; gösterilen sonuç bir önceki hazırlığa ait. '
                            'Birkaç dakika sonra ↻ ile güncel sonucu alabilirsiniz.')),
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
    final muh = VeriDeposu.ben.veri?.ciftlikRaporTam;
    final m = rasyonMaliyeti(a, muh);
    final hm = a.hammaddeler.entries.toList()
      ..sort((x, y) => (y.value.$2 * (m.fiyatlar[y.key]?.fiyat ?? 0)).compareTo(x.value.$2 * (m.fiyatlar[x.key]?.fiyat ?? 0)));
    final g0 = muhasebeAyi(muh, a.ciftlik, a.yil, a.ay);
    return [
      GostergeIzgarasi(kartlar: [
        GostergeKarti(ikon: Icons.payments_outlined, renk: Renk.amber, baslik: 'Günlük yem maliyeti (rasyon)',
            deger: muh == null ? '—' : tl(m.gunlukTl), alt: muh == null ? 'muhasebe verisi yüklenmedi' : 'muhasebe fiyatıyla · aylık ${tl(m.aylikTl)}'),
        GostergeKarti(ikon: Icons.pets_outlined, baslik: 'Rasyondaki hayvan', deger: '${sayi(a.hayvan)} baş', alt: '${a.gruplar.length} grup'),
        GostergeKarti(ikon: Icons.calculate_outlined, renk: Renk.mavi, baslik: 'Baş başı günlük', deger: muh == null ? '—' : tl(m.basGunlukTl),
            alt: 'rasyon planı, muhasebe fiyatıyla'),
        GostergeKarti(ikon: Icons.scale_outlined, renk: Renk.yesil, baslik: 'Günlük yem (plan)', deger: '${sayi(a.gunlukKg / 1000, ondalik: 1)} ton',
            alt: 'aylık ${sayi(a.aylikKg / 1000, ondalik: 0)} ton'),
        if (g0 != null)
          GostergeKarti(ikon: Icons.receipt_long_outlined, renk: Renk.kirmizi, baslik: 'Gerçekleşen (muhasebe)', deger: tl(g0.tl),
              alt: '${sayi(g0.kg / 1000, ondalik: 0)} ton · plandan ${fark(g0.kg / 1000 - a.aylikKg / 1000)} ton'),
      ]),
      if (m.fiyatsiz.isNotEmpty && muh != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: BilgiKutusu(uyari: true, yazi: 'Muhasebede fiyatı bulunamadığı için maliyete katılmayanlar: ${m.fiyatsiz.join(', ')}.'),
        ),
      const BolumBasligi('Grup rasyonları', ikon: Icons.groups_outlined, aciklama: 'Satıra dokunarak rasyonun kalemlerini açın'),
      for (final g in a.gruplar)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            onTap: () => _grupAc(g, m),
            title: Text(g.ad, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${g.hayvan > 0 ? '${sayi(g.hayvan)} baş' : 'bu ay hayvan yok'} · ${g.ogun > 0 ? '${sayi(g.ogun)} öğün · ' : ''}'
                'baş başı ${sayi(g.basKg, ondalik: 1)} kg / ${tl(m.grupBasTl(g))}'
                '${g.km > 0 ? ' · KM ${sayi(g.km, ondalik: 1)} kg' : ''}'),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(tl(m.grupGunlukTl(g)), style: const TextStyle(fontWeight: FontWeight.w700)),
              const Text('günlük', style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
            ]),
          ),
        ),
      const BolumBasligi('Hammadde ihtiyacı', ikon: Icons.inventory_2_outlined,
          aciklama: 'Bütün grupların toplamı; birim fiyat muhasebe ortalama fiyatıdır'),
      VeriTablosu(
        basliklar: const ['Hammadde', 'Günlük kg', 'Aylık ton', 'Birim TL', 'Aylık TL'],
        ilkSutunGenislik: 140,
        vurguluSonSatir: true,
        satirlar: [
          for (final e in hm)
            () {
              final f = m.fiyatlar[e.key];
              return [e.value.$1, sayi(e.value.$2), sayi(e.value.$2 * a.gunSayisi / 1000, ondalik: 1), f == null ? '—' : sayi(f.fiyat, ondalik: 2),
                f == null ? '—' : tl(e.value.$2 * f.fiyat * a.gunSayisi)];
            }(),
          ['Toplam', sayi(a.gunlukKg), sayi(a.aylikKg / 1000, ondalik: 1), '', tl(m.aylikTl)],
        ],
      ),
      if (m.fiyatlar.values.any((f) => f.kaynak.contains('(son kayıt)') || f.kaynak.contains(',')))
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Bu ay muhasebe kaydı olmayan hammaddelerde en yakın önceki ayın ya da diğer çiftliklerin ortalama fiyatı kullanıldı; '
              'kaynağı grup ayrıntısında görünür.', style: TextStyle(fontSize: 12, color: Renk.soluk)),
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
            basliklar: const ['Hammadde', 'Baş/gün kg', 'Birim TL', 'Baş/gün TL', 'Grup günlük kg', 'Fiyat kaynağı'],
            ilkSutunGenislik: 140,
            vurguluSonSatir: true,
            satirlar: [
              for (final x in g.kalemler)
                [x.ad, sayi(x.miktar, ondalik: x.miktar < 1 ? 3 : 1), m.fiyat(x) == null ? '—' : sayi(m.fiyat(x)!.fiyat, ondalik: 2),
                  tl(m.kalemBasTl(x)), sayi(x.gunlukKg), m.fiyat(x)?.kaynak ?? 'muhasebede yok'],
              ['Toplam', sayi(g.basKg, ondalik: 2), '', tl(m.grupBasTl(g)), sayi(g.gunlukKg), ''],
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

  List<Widget> _ayGovde(Rasyonlar r, RsAy a) => [..._ay(a), ..._yerleske(a), ..._vardiyalar(a), ..._karsilastirma(a), ..._kalite(r, a)];

  List<Widget> _yerleske(RsAy a) {
    final y = a.yerleske;
    if (y == null || y.kutular.isEmpty) return const [];
    final m = rasyonMaliyeti(a, VeriDeposu.ben.veri?.ciftlikRaporTam);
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
    final topKg = l.fold<double>(0, (t, y) => t + y.gunlukKg), topTl = l.fold<double>(0, (t, y) => t + y.gunlukTl);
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
            Text('${sayi(l.fold<double>(0, (t, y) => t + y.hayvan))} baş · ${sayi(topKg)} kg/gün'
                '${topTl > 0 ? ' · ${tl(topTl)}/gün (muhasebe fiyatıyla)' : ''}',
                style: const TextStyle(color: Renk.soluk)),
            const SizedBox(height: 10),
            VeriTablosu(
              basliklar: const ['Grup', 'Dosyadaki ahır', 'Hayvan', 'Yemlenen', 'Öğün', 'Günlük kg', 'Öğünde kg', 'Günlük TL'],
              ilkSutunGenislik: 130,
              satirlar: [
                for (final y in l)
                  [y.grup.ad, y.ahir, sayi(y.hayvan), sayi(y.yemlenen), y.grup.ogun > 0 ? sayi(y.grup.ogun) : '—', sayi(y.gunlukKg),
                    sayi(y.ogundeKg), y.gunlukTl > 0 ? tl(y.gunlukTl) : '—'],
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

  List<Widget> _seyir(RsYil y) {
    final muh = y.muhasebe;
    return [
      BolumBasligi('${y.yil} yılı — aylara göre', ikon: Icons.timeline_outlined,
          aciklama: 'Plan: rasyon dosyasındaki kg × ay gün sayısı. Gerçekleşen: muhasebe yem tüketimi (fire ve sayım farkları dahil).'),
      VeriTablosu(
        basliklar: const ['Ay', 'Hayvan', 'Plan ton', 'Gerçek ton', 'Fark', 'Gerçek TL', 'Baş/gün TL'],
        ilkSutunGenislik: 110,
        vurguluSonSatir: true,
        satirlar: [
          for (final a in y.aylar)
            () {
              final g = muhasebeAyi(muh, a.ciftlik, a.yil, a.ay);
              final plan = a.gunlukKg * a.gunSayisi;
              return [a.donem, sayi(a.hayvan), sayi(plan / 1000, ondalik: 0), g == null ? '—' : sayi(g.kg / 1000, ondalik: 0),
                g == null || g.kg == 0 ? '—' : '%${sayi((g.kg - plan) / g.kg * 100, ondalik: 0)}',
                g == null ? '—' : tl(g.tl), g == null || a.hayvan == 0 ? '—' : tl(g.tl / (a.hayvan * a.gunSayisi))];
            }(),
          ['${y.yil} (${y.aySayisi} ay)', 'ort. ${sayi(y.ortHayvan)}', sayi(y.planKg / 1000, ondalik: 0), sayi(y.gercekKg / 1000, ondalik: 0), '',
            tl(y.gercekTl), tl(y.basGunlukTl)],
        ],
      ),
      const Padding(
        padding: EdgeInsets.only(top: 6),
        child: Text('Fark: gerçekleşen tüketimin plandan fazlası (fire, sayım farkı, rasyon dışı kullanım; ör. buzağı maması). '
            'Muhasebe kaydı henüz gelmeyen aylar "—" görünür.', style: TextStyle(fontSize: 12, color: Renk.soluk)),
      ),
    ];
  }

  List<Widget> _yillar(List<RsYil> yillar) {
    if (yillar.length < 2) return const [];
    return [
      const BolumBasligi('Yıllara göre', ikon: Icons.calendar_month_outlined, aciklama: 'Her yıl yalnızca kendi aylarıyla hesaplanır.'),
      VeriTablosu(
        basliklar: const ['Yıl', 'Ay', 'Ort. hayvan', 'Plan ton', 'Gerçek ton', 'Gerçek TL', 'Baş/gün TL'],
        ilkSutunGenislik: 70,
        satirlar: [
          for (final y in yillar)
            ['${y.yil}', '${y.aySayisi}', sayi(y.ortHayvan), sayi(y.planKg / 1000, ondalik: 0), sayi(y.gercekKg / 1000, ondalik: 0), tl(y.gercekTl),
              tl(y.basGunlukTl)],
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
  static const _sw = 52.0, _sh = 15.0;
  final _tc = TransformationController();
  double? _genislik;

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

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
    final w = (y.sutun - c0) * _sw + 8, h = (y.satir - r0) * _sh + 8;
    return LayoutBuilder(builder: (context, cs) {
      final olcek = (cs.maxWidth / w).clamp(0.2, 1.0);
      if (_genislik != cs.maxWidth) {
        _genislik = cs.maxWidth;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _tc.value = Matrix4.diagonal3Values(olcek, olcek, 1);
        });
      }
      return Container(
        height: (h * olcek).clamp(260.0, 560.0),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Renk.cizgi), borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: InteractiveViewer(
          transformationController: _tc,
          constrained: false,
          minScale: 0.2,
          maxScale: 5,
          boundaryMargin: const EdgeInsets.all(80),
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(children: [
              for (var i = 0; i < y.kutular.length; i++) _kutu(i, y.kutular[i], r0, c0),
              for (final n in y.notlar)
                Positioned(
                  left: 4 + (n.c - c0) * _sw,
                  top: 4 + (n.r - r0) * _sh,
                  width: _sw,
                  height: _sh,
                  child: Center(child: Text(n.ad, style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: Renk.soluk))),
                ),
            ]),
          ),
        ),
      );
    });
  }

  Widget _kutu(int i, RsKutu k, int r0, int c0) {
    final l = widget.yuk.bolmeler[i] ?? const <RsBolmeYuku>[];
    final renk = l.isEmpty ? null : widget.renk[l.first.grup];
    final kw = k.cs * _sw, kh = k.rs * _sh;
    final dik = kh > kw * 1.4;
    final hayvan = l.fold<double>(0, (t, y) => t + y.hayvan), kg = l.fold<double>(0, (t, y) => t + y.gunlukKg);
    final yazi = Column(mainAxisSize: MainAxisSize.min, children: [
      Text(k.ad, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: l.isEmpty ? Renk.soluk : Renk.yazi)),
      if (l.isNotEmpty)
        Text('${l.map((y) => y.grup.ad).toSet().join(' + ')} · ${sayi(hayvan)} baş · ${sayi(kg)} kg/gün',
            textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 7.5, color: Renk.yazi)),
    ]);
    return Positioned(
      left: 4 + (k.c - c0) * _sw,
      top: 4 + (k.r - r0) * _sh,
      width: kw,
      height: kh,
      child: GestureDetector(
        onTap: () => widget.onTap(i),
        child: Container(
          decoration: BoxDecoration(
            color: renk?.withValues(alpha: 0.28) ?? Renk.zemin,
            border: Border.all(color: renk ?? const Color(0xFF94A3B8), width: renk == null ? 0.8 : 1.4),
          ),
          padding: const EdgeInsets.all(2),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: dik
                  ? RotatedBox(quarterTurns: 3, child: SizedBox(width: kh - 4, child: yazi))
                  : SizedBox(width: kw - 4, child: yazi),
            ),
          ),
        ),
      ),
    );
  }
}
