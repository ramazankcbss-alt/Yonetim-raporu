import 'package:flutter/material.dart';

import '../servis/donem.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor.dart' show raporAylari;
import 'bilesenler.dart';

/// Açılış ekranı: çalışma yılı seçilir, uygulamanın bütün bölümleri o yıla göre açılır.
class DonemSecimEkran extends StatelessWidget {
  const DonemSecimEkran({super.key});

  @override
  Widget build(BuildContext context) {
    final simdi = DateTime.now().year;
    final v = VeriDeposu.ben.veri;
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
      ]),
    );
  }
}
