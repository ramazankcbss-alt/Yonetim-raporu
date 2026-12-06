// Koordinasyon Merkezi: bölümlerin ortak veri merkezine bağlantısı, bölümler arası analizler, çelişkiler ve resmi kaynak
// kuralları. Ayrıca diğer ekranlara gömülen "Bölümler arası bağlantı" paneli ve Veri Kalitesi'ndeki çelişki paneli.
import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/koordinasyon_servisi.dart';
import '../tema.dart';
import '../veri/koordinasyon.dart';
import 'bilesenler.dart';

/// Gömülü panelde gösterilecek analiz.
enum KoordineliTur { rasyon, saglik, sut }

KoordineliAnaliz _analiz(KoordineliTur t, OrtakVeriMerkezi m, String c, OrtakAy d) => switch (t) {
      KoordineliTur.rasyon => rasyonEnvanterAnalizi(m, c, d),
      KoordineliTur.saglik => saglikBeslenmeAnalizi(m, c, d),
      KoordineliTur.sut => sutMaliyetAnalizi(m, c, d),
    };

Set<String> _gostergeler(KoordineliTur t) => switch (t) {
      KoordineliTur.rasyon => rasyonGostergeleri,
      KoordineliTur.saglik => saglikGostergeleri,
      KoordineliTur.sut => sutGostergeleri,
    };

List<String> _ciftlikler(KoordineliTur? t, OrtakVeriMerkezi m) {
  final l = m.ciftlikler;
  if (t == KoordineliTur.sut) return [for (final c in l) if (c == 'Şekersüt' || c == 'Pan-Gev') c];
  return l;
}

// ---------------------------------------------------------------------------------------------------------------------

/// Koordinasyon Merkezi ekranı.
class KoordinasyonEkran extends StatefulWidget {
  const KoordinasyonEkran({super.key, this.ciftlik, this.donem});
  final String? ciftlik;
  final OrtakAy? donem;

  @override
  State<KoordinasyonEkran> createState() => _KoordinasyonEkranState();
}

class _KoordinasyonEkranState extends State<KoordinasyonEkran> {
  late Future<OrtakVeriMerkezi> _f = KoordinasyonServisi.hazirla();

  void _yenile() => setState(() => _f = KoordinasyonServisi.hazirla(yenile: true));

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Koordinasyon Merkezi'),
            actions: [IconButton(tooltip: 'Bölümleri yeniden oku', onPressed: _yenile, icon: const Icon(Icons.refresh))],
            bottom: const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
              Tab(text: 'Çapraz Analiz'),
              Tab(text: 'Çelişkiler'),
              Tab(text: 'Bölümler'),
              Tab(text: 'Kaynak Kuralları'),
            ]),
          ),
          body: FutureBuilder<OrtakVeriMerkezi>(
            future: _f,
            builder: (context, s) {
              if (s.hasError) return HataGovde(mesaj: '${s.error}', yenile: _yenile);
              if (!s.hasData) {
                return const Center(
                    child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Bölümlerin verileri ortak merkezde birleştiriliyor…', textAlign: TextAlign.center),
                  ]),
                ));
              }
              final m = s.data!;
              return TabBarView(children: [
                _CaprazAnaliz(m: m, ciftlik: widget.ciftlik, donem: widget.donem),
                _Celiskiler(m: m),
                _Bolumler(m: m),
                const _Kurallar(),
              ]);
            },
          ),
        ),
      );
}

/// Çiftlik ve ay seçimiyle bütün bölümler arası analizler.
class _CaprazAnaliz extends StatefulWidget {
  const _CaprazAnaliz({required this.m, this.ciftlik, this.donem});
  final OrtakVeriMerkezi m;
  final String? ciftlik;
  final OrtakAy? donem;

  @override
  State<_CaprazAnaliz> createState() => _CaprazAnalizState();
}

class _CaprazAnalizState extends State<_CaprazAnaliz> {
  late String? _c = widget.ciftlik != null && widget.m.ciftlikler.contains(widget.ciftlik)
      ? widget.ciftlik
      : widget.m.ciftlikler.firstOrNull;
  late OrtakAy? _d = widget.donem ?? (_c == null ? null : varsayilanAy(widget.m, _c!, {...sutGostergeleri, ...saglikGostergeleri}));

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    if (m.bos || _c == null) {
      return ListView(padding: const EdgeInsets.all(14), children: const [
        BilgiKutusu(yazi: 'Bölümlerden henüz veri alınamadı. Önce Asistan ekranındaki "Anlık güncelleme" ile verileri yenileyin.', uyari: true),
      ]);
    }
    final c = _c!;
    final aylar = m.aylar(c);
    final d = _d != null && aylar.contains(_d) ? _d! : (aylar.isEmpty ? null : aylar.first);
    return ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 24), children: [
      const BilgiKutusu(
          yazi: 'Her bölüm kendi kaynağından okuduğu değerleri ortak merkeze bildirir; aşağıdaki analizler birden çok bölümün verisi '
              'birlikte değerlendirilerek hesaplanır. Hesaplar telefonda yapılır, veri dışarıya gönderilmez.'),
      _CiftlikSecici(
          ciftlikler: m.ciftlikler,
          secili: c,
          degisti: (x) => setState(() {
                _c = x;
                _d = varsayilanAy(m, x, {...sutGostergeleri, ...saglikGostergeleri});
              })),
      if (d != null) ...[
        Secici<OrtakAy>(secenekler: aylar, secili: d, etiket: ayAdi, degisti: (x) => setState(() => _d = x)),
        for (final a in tumAnalizler(m, c, d)) _AnalizKarti(a),
      ],
    ]);
  }
}

class _CiftlikSecici extends StatelessWidget {
  const _CiftlikSecici({required this.ciftlikler, required this.secili, required this.degisti});
  final List<String> ciftlikler;
  final String secili;
  final ValueChanged<String> degisti;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Wrap(spacing: 8, runSpacing: 6, children: [
          for (final c in ciftlikler)
            ChoiceChip(label: Text(c), selected: c == secili, onSelected: (_) => degisti(c)),
        ]),
      );
}

/// Bir bölümler arası analizin kartı.
class _AnalizKarti extends StatelessWidget {
  const _AnalizKarti(this.a, {this.baslikGoster = true});
  final KoordineliAnaliz a;
  final bool baslikGoster;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: Renk.kart, borderRadius: BorderRadius.circular(14), border: Border.all(color: Renk.cizgi)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (baslikGoster) ...[
            Text(a.baslik, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Renk.anaKoyu)),
            Text('${a.ciftlik} · ${ayAdi(a.donem)}', style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
            const SizedBox(height: 8),
          ],
          for (final s in a.satirlar)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.etiket.trim(),
                        style: TextStyle(
                            fontSize: 13.5,
                            color: Renk.yazi,
                            fontWeight: s.vurgu ? FontWeight.w600 : FontWeight.w400,
                            fontStyle: s.etiket.startsWith('  ') ? FontStyle.italic : FontStyle.normal)),
                    Text(s.bolumler.map((b) => b.ad).join(' + '), style: const TextStyle(fontSize: 11, color: Renk.soluk)),
                  ]),
                ),
                const SizedBox(width: 8),
                Text(s.deger,
                    style: TextStyle(fontSize: 13.5, fontWeight: s.vurgu ? FontWeight.w700 : FontWeight.w500, color: Renk.yazi)),
              ]),
            ),
          if (a.bulgular.isNotEmpty) ...[
            const Divider(height: 18),
            for (final b in a.bulgular)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(b.startsWith('Dikkat') ? Icons.warning_amber_rounded : Icons.insights_outlined,
                      size: 18, color: b.startsWith('Dikkat') ? Renk.amber : Renk.mavi),
                  const SizedBox(width: 6),
                  Expanded(child: Text(b, style: const TextStyle(fontSize: 13, color: Renk.yazi))),
                ]),
              ),
          ],
          if (a.eksikler.isNotEmpty) ...[
            const SizedBox(height: 4),
            for (final e in a.eksikler) Text('• $e', style: const TextStyle(fontSize: 12, color: Renk.soluk)),
          ],
          if (a.bos && a.eksikler.isEmpty)
            const Text('Bu ay için ilgili bölümlerde veri yok.', style: TextStyle(fontSize: 12.5, color: Renk.soluk)),
        ]),
      );
}

/// Resmi kaynak ile kontrol kaynakları arasındaki farklar.
class _Celiskiler extends StatelessWidget {
  const _Celiskiler({required this.m});
  final OrtakVeriMerkezi m;

  @override
  Widget build(BuildContext context) {
    final l = m.celiskiler();
    return ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 24), children: [
      BilgiKutusu(
          yazi: l.isEmpty
              ? 'Bölümler arasında toleransı aşan fark bulunmadı.'
              : '${l.length} farklılık bulundu. Resmi kaynak esas alınır; farklar ilgili dosyanın sorumlusuyla kontrol edilmelidir. '
                  'Hiçbir bölüm farkı kendi başına düzeltmez.',
          uyari: l.isNotEmpty),
      if (l.isNotEmpty) ...[
        const BolumBasligi('Özet', ikon: Icons.summarize_outlined),
        for (final o in celiskiOzeti(l))
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
                '• ${o.gosterge.ad} – ${o.bolum.ad}: ${o.adet} ay/çiftlik, resmi kaynaktan ortalama '
                '${o.ortalamaOran >= 0 ? '+' : '−'}%${sayi(o.ortalamaOran.abs() * 100, ondalik: 1)}',
                style: const TextStyle(fontSize: 13)),
          ),
        const SizedBox(height: 8),
        const BolumBasligi('Ayrıntı', ikon: Icons.list_alt_outlined),
      ],
      CeliskiListesi(celiskiler: l),
    ]);
  }
}

/// Çelişki listesi (Koordinasyon Merkezi ve Veri Kalitesi'nde kullanılır).
class CeliskiListesi extends StatelessWidget {
  const CeliskiListesi({super.key, required this.celiskiler, this.enCok});
  final List<Celiski> celiskiler;
  final int? enCok;

  @override
  Widget build(BuildContext context) {
    final l = enCok == null ? celiskiler : celiskiler.take(enCok!).toList();
    return Column(children: [
      for (final c in l)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: Renk.kart, borderRadius: BorderRadius.circular(12), border: Border.all(color: Renk.cizgi)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${c.ciftlik} · ${ayAdi(c.donem)} · ${c.gosterge.ad}',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: Renk.yazi)),
            const SizedBox(height: 3),
            Text(c.aciklama, style: const TextStyle(fontSize: 13, color: Renk.yazi)),
            if (c.diger.not.isNotEmpty || c.resmi.not.isNotEmpty)
              Text('Kaynak: ${[c.resmi.not, c.diger.not].where((x) => x.isNotEmpty).join(' / ')}',
                  style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
          ]),
        ),
      if (enCok != null && celiskiler.length > enCok!)
        Text('… ve ${celiskiler.length - enCok!} farklılık daha (Koordinasyon Merkezi › Çelişkiler).',
            style: const TextStyle(fontSize: 12, color: Renk.soluk)),
    ]);
  }
}

/// Bölümlerin merkeze bağlantı durumu.
class _Bolumler extends StatelessWidget {
  const _Bolumler({required this.m});
  final OrtakVeriMerkezi m;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 24), children: [
        const BilgiKutusu(
            yazi: 'Her bölüm verisini ortak merkeze bildirir ve diğer bölümlerin verisini yalnızca okur. Bağlanamayan bölüm, '
                'diğer bölümlerin analizinde "veri yok" olarak görünür; tahmini değer kullanılmaz.'),
        for (final b in Bolum.values) _BolumKarti(m.durum[b]!, m),
      ]);
}

class _BolumKarti extends StatelessWidget {
  const _BolumKarti(this.d, this.m);
  final BolumDurumu d;
  final OrtakVeriMerkezi m;

  @override
  Widget build(BuildContext context) {
    final aylar = <int>{for (final o in m.olgular) if (o.bolum == d.bolum) o.ayNo}.toList()..sort();
    String ay(int n) => ayAdi((yil: (n - 1) ~/ 12, ay: (n - 1) % 12 + 1));
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration:
          BoxDecoration(color: Renk.kart, borderRadius: BorderRadius.circular(14), border: Border.all(color: Renk.cizgi)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(d.bagli ? Icons.link : Icons.link_off, size: 19, color: d.bagli ? Renk.yesil : Renk.amber),
          const SizedBox(width: 8),
          Expanded(child: Text(d.bolum.ad, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5))),
          Text(d.bagli ? 'Bağlı' : 'Bağlanamadı',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: d.bagli ? Renk.yesil : Renk.amber)),
        ]),
        const SizedBox(height: 4),
        Text(d.bolum.kaynak, style: const TextStyle(fontSize: 12, color: Renk.soluk)),
        if (d.bagli) ...[
          const SizedBox(height: 6),
          Text('Bildirdiği göstergeler: ${[for (final g in ortakGostergeler) if (d.gostergeler.contains(g.anahtar)) g.ad].join(', ')}',
              style: const TextStyle(fontSize: 12.5)),
          Text('${sayi(d.olguSayisi.toDouble())} değer · ${aylar.isEmpty ? '' : '${ay(aylar.first)} – ${ay(aylar.last)}'}',
              style: const TextStyle(fontSize: 12, color: Renk.soluk)),
        ] else if (d.hata != null)
          Text(hataMetni(d.hata!), style: const TextStyle(fontSize: 12, color: Renk.amber)),
      ]),
    );
  }
}

/// Göstergelerin resmi kaynakları ve çelişki toleransları.
class _Kurallar extends StatelessWidget {
  const _Kurallar();

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 24), children: [
        const BilgiKutusu(
            yazi: 'Koordinasyon kuralları: (1) her göstergenin tek resmi kaynağı vardır; (2) bölümler birbirinin verisini okur, '
                'değiştiremez; (3) ortak anahtarlar çiftlik, yıl ve aydır; (4) resmi kaynaktan toleranstan fazla sapan değer '
                'Veri Kalitesi\'ne çelişki olarak bildirilir; (5) kişi adı, küpe numarası, personel ve ücret ayrıntısı merkeze alınmaz.'),
        for (final g in ortakGostergeler)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration:
                BoxDecoration(color: Renk.kart, borderRadius: BorderRadius.circular(12), border: Border.all(color: Renk.cizgi)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${g.ad} (${g.birim})', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
              Text('Resmi kaynak: ${g.resmi.ad} · Tolerans: %${sayi(g.tolerans * 100)}',
                  style: const TextStyle(fontSize: 12.5, color: Renk.anaKoyu)),
              if (g.esas.isNotEmpty) Text(g.esas, style: const TextStyle(fontSize: 12, color: Renk.soluk)),
            ]),
          ),
      ]);
}

// ---------------------------------------------------------------------------------------------------------------------

/// Diğer bölümlerin ekranlarına gömülen "Bölümler arası bağlantı" paneli (açılır kapanır).
class KoordineliPanel extends StatefulWidget {
  const KoordineliPanel({super.key, required this.tur, this.ciftlik, this.acik = false});
  final KoordineliTur tur;
  final String? ciftlik;

  /// Panel açık başlasın mı?
  final bool acik;

  @override
  State<KoordineliPanel> createState() => _KoordineliPanelState();
}

class _KoordineliPanelState extends State<KoordineliPanel> {
  final Future<OrtakVeriMerkezi> _f = KoordinasyonServisi.hazirla();
  String? _c;
  OrtakAy? _d;

  String get _baslik => switch (widget.tur) {
        KoordineliTur.rasyon => 'Bölümler arası bağlantı: Sürü Envanteri',
        KoordineliTur.saglik => 'Bölümler arası bağlantı: Veteriner, Rasyon, Envanter',
        KoordineliTur.sut => 'Bölümler arası bağlantı: Yem, Bakım, Mali',
      };

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
            color: Renk.anaAcik, borderRadius: BorderRadius.circular(14), border: Border.all(color: Renk.cizgi)),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: widget.acik,
            leading: const Icon(Icons.hub_outlined, color: Renk.anaKoyu),
            title: Text(_baslik, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Renk.anaKoyu)),
            subtitle: const Text('Ortak Veri Merkezi', style: TextStyle(fontSize: 12, color: Renk.soluk)),
            childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            children: [
              FutureBuilder<OrtakVeriMerkezi>(
                future: _f,
                builder: (context, s) {
                  if (s.hasError) return Text(hataMetni('${s.error}'), style: const TextStyle(fontSize: 12.5, color: Renk.amber));
                  if (!s.hasData) {
                    return const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()));
                  }
                  final m = s.data!;
                  final cl = _ciftlikler(widget.tur, m);
                  if (cl.isEmpty) return const Text('Bağlı bölümlerde veri yok.', style: TextStyle(fontSize: 12.5));
                  final c = _c ?? (widget.ciftlik != null && cl.contains(widget.ciftlik) ? widget.ciftlik! : cl.first);
                  final aylar = m.aylar(c, gostergeler: _gostergeler(widget.tur));
                  final d = _d != null && aylar.contains(_d) ? _d! : varsayilanAy(m, c, _gostergeler(widget.tur));
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _CiftlikSecici(
                        ciftlikler: cl,
                        secili: c,
                        degisti: (x) => setState(() {
                              _c = x;
                              _d = null;
                            })),
                    if (d == null)
                      const Text('Bu çiftlik için ilgili bölümlerde veri yok.', style: TextStyle(fontSize: 12.5))
                    else ...[
                      Secici<OrtakAy>(secenekler: aylar, secili: d, etiket: ayAdi, degisti: (x) => setState(() => _d = x)),
                      _AnalizKarti(_analiz(widget.tur, m, c, d), baslikGoster: false),
                    ],
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => Navigator.of(context)
                            .push(MaterialPageRoute<void>(builder: (_) => KoordinasyonEkran(ciftlik: c, donem: d))),
                        icon: const Icon(Icons.hub_outlined, size: 18),
                        label: const Text('Koordinasyon Merkezi'),
                      ),
                    ),
                  ]);
                },
              ),
            ],
          ),
        ),
      );
}

/// Veri Kalitesi'ndeki "Bölümler arası çelişkiler" paneli.
class CeliskiPaneli extends StatelessWidget {
  const CeliskiPaneli({super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder<OrtakVeriMerkezi>(
        future: KoordinasyonServisi.hazirla(),
        builder: (context, s) {
          if (!s.hasData) {
            return s.hasError
                ? const SizedBox.shrink()
                : const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()));
          }
          final l = s.data!.celiskiler();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const BolumBasligi('Bölümler arası çelişkiler',
                ikon: Icons.hub_outlined,
                aciklama: 'Ortak Veri Merkezi: aynı gösterge için resmi kaynak ile diğer bölümlerin değerleri arasındaki farklar.'),
            if (l.isEmpty)
              const BilgiKutusu(yazi: 'Bölümler arasında toleransı aşan fark bulunmadı.')
            else
              CeliskiListesi(celiskiler: l, enCok: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const KoordinasyonEkran())),
                icon: const Icon(Icons.hub_outlined, size: 18),
                label: const Text('Koordinasyon Merkezi'),
              ),
            ),
          ]);
        },
      );
}
