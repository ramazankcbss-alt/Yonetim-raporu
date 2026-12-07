import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/koordinasyon_servisi.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/koordinasyon.dart';
import '../veri/mutabakat.dart';
import '../veri/sap_maliyet.dart';
import 'bilesenler.dart';
import 'esk.dart' show tl;

/// Mutabakat: her ay her göstergede resmi kaynak (SAP, muhasebe, yem tüketim dosyası) ile kontrol kaynaklarının
/// (şube günlük raporları, Sürü Hareketleri, rasyon, Maliyet Takip, veteriner kayıtları) aynı rakamı verip vermediği;
/// 31.12.2026 açılış kontrolü. Farkı uygulama düzeltmez; fark kaynağında düzeltilir.
/// KVKK: yalnızca çiftlik ve ay toplamları; sorumlu olarak rol yazılır.
class MutabakatEkran extends StatefulWidget {
  const MutabakatEkran({super.key});

  @override
  State<MutabakatEkran> createState() => _MutabakatEkranState();
}

/// Mutabakat dönemi Ekim 2026'dan başlar (yönetim döneminin başlangıcı).
const _ilkAy = 2026 * 12 + 10;

class _MutabakatEkranState extends State<MutabakatEkran> {
  late Future<OrtakVeriMerkezi> _f = KoordinasyonServisi.hazirla();
  OrtakAy? _secili;

  void _yenile() => setState(() => _f = KoordinasyonServisi.hazirla(yenile: true));

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Mutabakat'),
            actions: [IconButton(tooltip: 'Kaynakları yeniden oku', onPressed: _yenile, icon: const Icon(Icons.refresh))],
            bottom: const TabBar(tabs: [Tab(text: 'Aylık mutabakat'), Tab(text: 'Açılış 31.12.2026')]),
          ),
          body: FutureBuilder<OrtakVeriMerkezi>(
            future: _f,
            builder: (context, s) {
              if (s.hasError) return HataGovde(mesaj: '${s.error}', yenile: _yenile);
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              final m = s.data!;
              return TabBarView(children: [_aylik(m), _Acilis(m: m)]);
            },
          ),
        ),
      );

  Widget _aylik(OrtakVeriMerkezi m) {
    final bugun = DateTime.now();
    final buAy = bugun.year * 12 + bugun.month;
    final aylar = [for (var n = buAy - 1; n >= _ilkAy; n--) (yil: (n - 1) ~/ 12, ay: (n - 1) % 12 + 1)];
    if (aylar.isEmpty) return const SizedBox.shrink();
    final a = aylar.contains(_secili) ? _secili! : aylar.first;
    final s = mutabakatHesapla(m, a, bugun: bugun);
    return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
      const BilgiKutusu(
          yazi: 'Her göstergenin tek bir resmi kaynağı vardır; diğer dosyalar kontrol kaynağıdır. Sayılarda (baş) tolerans yoktur. '
              'Tutar ve miktarlarda yalnızca yuvarlama farkı (binde 1) kabul edilir. Fark uygulamada düzeltilmez; '
              'kaynağında (SAP ya da ilgili dosyada) düzeltilince burada kendiliğinden kapanır.'),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 4, children: [
        for (final x in aylar)
          ChoiceChip(label: Text(ayAdi(x)), selected: x == a, onSelected: (_) => setState(() => _secili = x)),
      ]),
      const SizedBox(height: 10),
      _Ozet(s),
      for (final c in ortakCiftlikler)
        if (s.kalemler.any((k) => k.ciftlik == c)) ...[
          BolumBasligi(c, ikon: Icons.agriculture_outlined),
          for (final k in s.kalemler.where((k) => k.ciftlik == c)) _KalemKarti(k),
        ],
      if (s.kalemler.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 16),
          child: Text('Bu ay için kaynaklardan veri gelmedi.', style: TextStyle(color: Renk.soluk)),
        ),
    ]);
  }
}

Color _renk(MDurum d) => switch (d) {
      MDurum.mutabik => Renk.yesil,
      MDurum.fark => Renk.kirmizi,
      MDurum.bekleniyor => Renk.amber,
      MDurum.tekKaynak => Renk.soluk,
    };

Color _zemin(MDurum d) => switch (d) {
      MDurum.mutabik => Renk.yesilAcik,
      MDurum.fark => Renk.kirmiziAcik,
      MDurum.bekleniyor => Renk.amberAcik,
      MDurum.tekKaynak => Renk.zemin,
    };

class _Ozet extends StatelessWidget {
  const _Ozet(this.s);
  final MutabakatAyi s;

  @override
  Widget build(BuildContext context) {
    final durum = s.hazir
        ? 'Ay kapanışa hazır: bütün göstergeler mutabık.'
        : s.kayitSuresi
            ? 'SAP ay sonu kayıt süresi ${tarihKisa(kayitSonGunu(s.donem))} tarihinde doluyor; farklar bu süre içinde kapanabilir.'
            : 'Ay kapanışa hazır değil: farklar kaynağında düzeltilmeli.';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${ayAdi(s.donem)} mutabakatı', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final d in MDurum.values)
              if (s.say(d) > 0)
                Chip(
                  label: Text('${d.ad}: ${s.say(d)}', style: TextStyle(color: _renk(d), fontWeight: FontWeight.w600)),
                  backgroundColor: _zemin(d),
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                ),
          ]),
          const SizedBox(height: 6),
          Text(durum, style: TextStyle(fontSize: 13, color: s.hazir ? Renk.yesil : Renk.yazi)),
        ]),
      ),
    );
  }
}

class _KalemKarti extends StatelessWidget {
  const _KalemKarti(this.k);
  final MKalem k;

  @override
  Widget build(BuildContext context) {
    final g = k.gosterge;
    String d(double v) => '${sayi(v, ondalik: g.ondalik)} ${g.birim}';
    final r = k.resmi;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(g.ad, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: _zemin(k.durum), borderRadius: BorderRadius.circular(10)),
              child: Text(k.durum.ad, style: TextStyle(fontSize: 12, color: _renk(k.durum), fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 6),
          VeriTablosu(
            basliklar: const ['Kaynak', 'Değer', 'Fark'],
            ilkSutunGenislik: 190,
            satirlar: [
              if (r != null) ['${r.bolum.ad} (resmi)\n${r.not}', d(r.deger), '—'],
              for (final o in k.kontrol)
                [
                  '${o.bolum.ad}\n${o.not}',
                  d(o.deger),
                  r == null
                      ? '—'
                      : mutabik(g, r.deger, o.deger)
                          ? '✓'
                          : '${o.deger - r.deger >= 0 ? '+' : '−'}${sayi((o.deger - r.deger).abs(), ondalik: g.ondalik)}',
                ],
            ],
          ),
          const SizedBox(height: 4),
          Text(k.aciklama, style: const TextStyle(fontSize: 12, color: Renk.soluk)),
        ]),
      ),
    );
  }
}

/// 31.12.2026 açılış kontrolü: 2027 yalnızca mutabık bir açılışla başlar.
class _Acilis extends StatefulWidget {
  const _Acilis({required this.m});
  final OrtakVeriMerkezi m;

  @override
  State<_Acilis> createState() => _AcilisState();
}

class _AcilisState extends State<_Acilis> {
  late final Future<SapMaliyet?> _sap =
      VeriDeposu.ben.sapMaliyet().then<SapMaliyet?>(SapMaliyet.json).catchError((Object _) => null);

  static const _donem = (yil: 2026, ay: 12);

  @override
  Widget build(BuildContext context) => FutureBuilder<SapMaliyet?>(
        future: _sap,
        builder: (context, snap) {
          final v = VeriDeposu.ben.veri;
          final hayvan = mutabakatHesapla(widget.m, _donem, gostergeler: const [G.hayvan]);
          final sap = snap.data?.aylar.where((a) => a.yil == 2026 && a.ay == 12 && a.hata == null).firstOrNull;
          final stok = v?.stokSayimlari.where((s) => s.donemNo == 202612).firstOrNull;
          final acik = v?.mali.acik ?? const [];
          final kalemler = <(String, String, String, MDurum)>[
            (
              'Hayvan mevcudu',
              'SAP 31.12.2026 geçmiş envanter raporu (resmi); şube günlük raporu, rasyon dosyası ve Maliyet Takip (kontrol). '
                  'Sorumlu: ${kaynakSorumlusu[Bolum.suruEnvanteri]}.',
              hayvan.kalemler.isEmpty
                  ? '31.12.2026 dökümleri henüz yok.'
                  : hayvan.kalemler.map((k) => '${k.ciftlik}: ${k.durum.ad}').join(' · '),
              hayvan.kalemler.isEmpty
                  ? MDurum.bekleniyor
                  : hayvan.kalemler.any((k) => k.durum == MDurum.fark)
                      ? MDurum.fark
                      : hayvan.kalemler.any((k) => k.durum == MDurum.bekleniyor)
                          ? MDurum.bekleniyor
                          : MDurum.mutabik,
            ),
            (
              'Hayvan varlığının değeri',
              'SAP Çiftlik Maliyet Raporu 31.12.2026: çiftlikte bulunan hayvanların birikmiş maliyeti. Karşılaştırılacak ikinci kaynak '
                  '(muhasebe bilançosundaki canlı varlık hesabı) henüz bağlı değil.',
              sap == null
                  ? 'SAP Çiftlik Maliyet Raporu 31.12.2026 dosyası bekleniyor.'
                  : [for (final y in smUretimYerleri) if (sap.hayvan(y) > 0) '${snap.data!.yerAdi(y)}: ${tl(SmOzet(sap.gruplar.where((g) => g.yer == y && g.aktif)).t['gider'])}'].join(' · '),
              sap == null ? MDurum.bekleniyor : MDurum.tekKaynak,
            ),
            (
              'Yem ve ilaç stokları',
              'Aralık 2026 stok sayım dosyası. Karşılaştırılacak ikinci kaynak (SAP stok bakiyesi) henüz bağlı değil.',
              stok == null ? 'Aralık 2026 sayımı bekleniyor.' : 'Aralık 2026 sayımı alındı (${stok.dosya}).',
              stok == null ? MDurum.bekleniyor : MDurum.tekKaynak,
            ),
            (
              'Açık bakiyeler',
              'Muhasebe açık fatura listesi (31.12.2026 itibarıyla). Karşılaştırılacak ikinci kaynak henüz bağlı değil.',
              acik.isEmpty ? 'Açık bakiye listesi bekleniyor.' : 'Güncel liste: ${acik.length} kalem (31.12.2026 itibarıyla yeniden alınacak).',
              MDurum.bekleniyor,
            ),
            (
              'Ekili tarlalar',
              'Ziraat tarla planı (2026–2027 sezonu ekili alanlar). Karşılaştırılacak ikinci kaynak henüz bağlı değil.',
              '31.12.2026 itibarıyla ekili alanların teyidi bekleniyor.',
              MDurum.bekleniyor,
            ),
          ];
          return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
            const BilgiKutusu(
                yazi: '2027 yılı, 31.12.2026 itibarıyla bütün kaynakların aynı rakamı verdiği bir açılışla başlar. Aşağıdaki kalemlerin '
                    'her biri mutabık olmadan açılış devri yapılmaz. "Tek kaynak" görünen kalemler için ikinci bir kontrol kaynağı '
                    'tanımlanması gerekir.'),
            const SizedBox(height: 8),
            for (final (ad, kaynak, durum, d) in kalemler)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text(ad, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: _zemin(d), borderRadius: BorderRadius.circular(10)),
                        child: Text(d.ad, style: TextStyle(fontSize: 12, color: _renk(d), fontWeight: FontWeight.w700)),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    Text(durum, style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 4),
                    Text(kaynak, style: const TextStyle(fontSize: 12, color: Renk.soluk)),
                  ]),
                ),
              ),
          ]);
        },
      );
}
