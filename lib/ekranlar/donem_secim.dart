import 'package:flutter/material.dart';

import '../servis/donem.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor.dart' show raporAylari;
import '../veri/hastalik.dart';
import '../veri/model.dart' show GecmisVeri;
import '../veri/yil_karsilastirma.dart';
import 'tarla.dart';
import 'bilesenler.dart';

/// Açılış ekranı: çalışma yılı seçilir, uygulamanın bütün bölümleri o yıla göre açılır.
class DonemSecimEkran extends StatelessWidget {
  const DonemSecimEkran({super.key});

  @override
  Widget build(BuildContext context) {
    final simdi = DateTime.now().year;
    // Yıllar ekranı tam veriyi kullanır (yıl ayıklaması yalnızca yıl seçildikten sonra uygulanır).
    final v = VeriDeposu.ben.tumVeri ?? VeriDeposu.ben.veri;
    String veriDurumu(int y) {
      final sh = v?.suruHareketleri;
      final son = sh == null ? 0 : sh.sonAy('Şekersüt', y);
      return son == 0 ? 'Sürü kaydı yok' : 'Sürü kayıtları: Ocak–${raporAylari[son - 1]}';
    }

    String durum(int y) => y < simdi
        ? 'Kapanmış yıl'
        : y == simdi
            ? 'Açık yıl'
            : 'Açılış bekleniyor (31.12.${y - 1} mutabakatı)';
    return Scaffold(
      appBar: AppBar(title: const Text('Yönetim Raporu – Yıllar')),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 24), children: [
        const BilgiKutusu(
            yazi: 'Her yıl ayrı bir bölümdür. Yılı seçin; uygulamanın bütün bölümleri o yılın verisi ve raporlarıyla açılır. '
                'Yıl değiştirmek için üst çubuktaki yıl düğmesini kullanın. Mevcutlar (hayvan, stok, açık bakiye, ekili tarla) '
                'bir önceki yılın kapanışından devreder.'),
        const SizedBox(height: 12),
        for (final y in Donem.yillar.reversed)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Donem.secili.value = y,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                child: Row(children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: Renk.anaAcik,
                    child: Icon(y == simdi ? Icons.insights : (y < simdi ? Icons.event_available : Icons.event_note), color: Renk.ana),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('$y yılı', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text('${durum(y)} · ${y - 1}-$y tarım sezonu · ${veriDurumu(y)}',
                          style: const TextStyle(fontSize: 14, color: Renk.soluk, height: 1.35)),
                    ]),
                  ),
                  const Icon(Icons.chevron_right, color: Renk.soluk),
                ]),
              ),
            ),
          ),
        if (v != null)
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 14, 4, 0),
            child: Text('Yıllara göre karşılaştırma', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
        if (v != null) _Karsilastirma(yillaraGoreKarsilastir(v.suruHareketleri, Donem.karsilastirmaYillari)),
        if (v != null) _HastalikKarsilastirma(gecmis: v.gecmis, saglik: v.saglikKayit),
        if (v != null)
          Card(
            margin: const EdgeInsets.only(top: 10),
            child: ListTile(
              leading: const Icon(Icons.compare_arrows, color: Renk.ana),
              title: const Text('Tarla: yıllara göre ekim karşılaştırması'),
              subtitle: const Text('Sezonların çiftlik ve ürün alanları, parsel geçmişi'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TarlaEkran(veri: v, karsilastirma: true))),
            ),
          ),
      ]),
    );
  }
}

/// Yıllara göre karşılaştırma: yalnızca bu ekranda; yılların içinde başka yıl verisi gösterilmez.
class _Karsilastirma extends StatelessWidget {
  const _Karsilastirma(this.l);
  final List<CiftlikKarsilastirma> l;

  @override
  Widget build(BuildContext context) {
    if (l.isEmpty) return const SizedBox.shrink();
    String n(double? x) => x == null ? '—' : x.round().toString();
    const b = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Renk.soluk);
    return _Acilir(
      baslik: 'Sürü: yıllara göre karşılaştırma',
      alt: 'Sürü Hareketleri · aynı dönem · baş. 2025 yalnızca teknik karşılaştırma içindir (çalışma yılı değildir).',
      ikon: Icons.pets,
      children: [
        for (final c in l)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text('${c.ciftlik} · Ocak–${raporAylari[c.ay - 1]}', style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.anaKoyu)),
            children: [
              Table(
                columnWidths: const {0: FlexColumnWidth(1.1)},
                children: [
                  TableRow(children: [
                    const Text('Yıl', style: b),
                    Text('Sürü (${raporAylari[c.ay - 1]})', style: b, textAlign: TextAlign.right),
                    const Text('Doğum', style: b, textAlign: TextAlign.right),
                    const Text('Kesim', style: b, textAlign: TextAlign.right),
                    const Text('Ölen', style: b, textAlign: TextAlign.right),
                  ]),
                  for (final r in c.satirlar)
                    TableRow(children: [
                      Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text('${r.yil}')),
                      Text(n(r.suru), textAlign: TextAlign.right),
                      Text(n(r.dogum), textAlign: TextAlign.right),
                      Text(n(r.kesim), textAlign: TextAlign.right),
                      Text(n(r.olen), textAlign: TextAlign.right),
                    ]),
                ],
              ),
            ],
          ),
      ],
    );
  }
}

/// Kapalı başlayan, dokununca açılan karşılaştırma kartı.
class _Acilir extends StatelessWidget {
  const _Acilir({required this.baslik, required this.alt, required this.ikon, required this.children});
  final String baslik, alt;
  final IconData ikon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(top: 10),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          leading: Icon(ikon, color: Renk.ana),
          shape: const Border(),
          collapsedShape: const Border(),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          title: Text(baslik, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          subtitle: Text(alt, style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
          children: children,
        ),
      );
}

/// Hastalık vakaları: yılların aynı dönemi (Ocak–son kayıtlı ay), en sık görülen hastalıklar.
class _HastalikKarsilastirma extends StatelessWidget {
  const _HastalikKarsilastirma({required this.gecmis, this.saglik = const []});
  final List<GecmisVeri> gecmis;
  final List<List<Object?>> saglik;

  @override
  Widget build(BuildContext context) => FutureBuilder<List<HastalikKaydi>>(
        future: hastalikYukle(gecmis, saglik: saglik),
        builder: (context, s) {
          final l = s.data ?? const <HastalikKaydi>[];
          final yillar = <int>{for (final k in l) if (Donem.karsilastirmaYillari.contains(k.yil)) k.yil}.toList()..sort();
          if (yillar.length < 2) return const SizedBox.shrink();
          final ay = l.where((k) => k.yil == yillar.last).fold(0, (a, k) => k.ay > a ? k.ay : a);
          final top = <String, Map<int, int>>{};
          for (final k in l) {
            if (!yillar.contains(k.yil) || k.ay > ay) continue;
            final m = top.putIfAbsent(k.hastalik, () => {});
            m[k.yil] = (m[k.yil] ?? 0) + k.adet;
          }
          int toplam(Map<int, int> m) => m.values.fold(0, (a, b) => a + b);
          final sira = top.entries.toList()..sort((a, b) => toplam(b.value).compareTo(toplam(a.value)));
          const b = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Renk.soluk);
          return _Acilir(
            baslik: 'Hastalık vakaları: yıllara göre',
            alt: 'Veteriner kayıtları · Ocak–${raporAylari[ay - 1]} · vaka sayısı (en sık 6 hastalık)',
            ikon: Icons.vaccines_outlined,
            children: [
              Table(columnWidths: const {0: FlexColumnWidth(2)}, children: [
                TableRow(children: [const Text('Hastalık', style: b), for (final y in yillar) Text('$y', style: b, textAlign: TextAlign.right)]),
                for (final e in sira.take(6))
                  TableRow(children: [
                    Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Text(e.key)),
                    for (final y in yillar) Text('${e.value[y] ?? 0}', textAlign: TextAlign.right),
                  ]),
              ]),
            ],
          );
        },
      );
}
