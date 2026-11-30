import 'package:flutter/material.dart';

import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor.dart';
import '../veri/hastalik.dart';
import '../veri/kritik.dart';
import '../veri/model.dart';
import '../veri/sureme.dart';
import 'urun_karlilik.dart' show maliyetTakipVerisi;

/// Kritik Göstergeler: teknik göstergelerin ayrı ayrı takibi, kayıtların çapraz kontrolü ve
/// süreç düzeltmeleri. Yalnızca uygulama sahibine özeldir; paylaşılmaz ve gönderilmez.
class KritikEkran extends StatefulWidget {
  const KritikEkran({super.key, required this.veri});
  final RaporVerisi veri;

  @override
  State<KritikEkran> createState() => _KritikEkranState();
}

class _KritikEkranState extends State<KritikEkran> {
  late final Future<(CiftlikRaporu?, List<HastalikKaydi>)> _yuk = () async {
    final r = await CiftlikRaporu.yukle().then<CiftlikRaporu?>((x) => x).catchError((Object _) => null);
    final h = await hastalikYukle(widget.veri.gecmis).catchError((Object _) => <HastalikKaydi>[]);
    return (r, h);
  }();

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Kritik Göstergeler'),
            bottom: const TabBar(tabs: [Tab(text: 'Göstergeler'), Tab(text: 'Çapraz kontrol'), Tab(text: 'Düzeltmeler')]),
          ),
          body: ListenableBuilder(
            listenable: VeriDeposu.ben,
            builder: (context, _) => FutureBuilder<(CiftlikRaporu?, List<HastalikKaydi>)>(
              future: _yuk,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
                final v = VeriDeposu.ben.veri ?? widget.veri;
                final (r, h) = snap.data ?? (null, const <HastalikKaydi>[]);
                final sonuc = kritikHesapla(
                  gunluk: v.gunluk,
                  sureme: SuremeArsiv.yukle(),
                  hastalik: h,
                  suru: v.suruHareketleri,
                  sayimlar: v.stokSayimlari.isNotEmpty ? v.stokSayimlari : [if (!v.stokSayimi.bos) v.stokSayimi],
                  girisler: v.takipGirisi,
                  bugun: DateTime.now(),
                  muhasebe: r,
                  mt: maliyetTakipVerisi(),
                );
                return TabBarView(children: [
                  _Gostergeler(sonuc.gostergeler),
                  _Kontroller(sonuc.kontroller),
                  _Duzeltmeler(sonuc),
                ]);
              },
            ),
          ),
        ),
      );
}

(Color, Color, String) _renk(KDurum d) => switch (d) {
      KDurum.uyari => (Renk.kirmizi, Renk.kirmiziAcik, 'Uyarı'),
      KDurum.hedefte => (Renk.yesil, Renk.yesilAcik, 'Hedefte'),
      KDurum.izleniyor => (Renk.mavi, Renk.maviAcik, 'İzleniyor'),
      KDurum.veriYok => (Renk.soluk, Renk.cizgi, 'Veri yok'),
    };

class _Rozet extends StatelessWidget {
  const _Rozet(this.d, {this.metin});
  final KDurum d;
  final String? metin;
  @override
  Widget build(BuildContext context) {
    final (on, arka, m) = _renk(d);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: arka, borderRadius: BorderRadius.circular(8)),
      child: Text(metin ?? m, style: TextStyle(fontSize: 11, color: on, fontWeight: FontWeight.w600)),
    );
  }
}

class _Gostergeler extends StatelessWidget {
  const _Gostergeler(this.l);
  final List<KGosterge> l;

  @override
  Widget build(BuildContext context) {
    final uyari = l.where((x) => x.durum == KDurum.uyari).length;
    return ListView(padding: const EdgeInsets.all(12), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
        child: Text(
          '${l.length} gösterge · $uyari uyarı. Hedefler Takip_Girişleri sayfasına "Hedef: …" olarak girildiğinde kartlar hedefe göre değerlendirilir; '
          'hedef yoksa önceki dönemlerin ortalamasıyla karşılaştırılır.',
          style: const TextStyle(fontSize: 12.5, color: Renk.soluk, height: 1.4),
        ),
      ),
      LayoutBuilder(builder: (context, c) {
        final genis = (c.maxWidth - 10) / 2;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final g in l)
            SizedBox(
              width: genis,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _Ayrinti(g))),
                child: Container(
                  height: 150,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Renk.kart, borderRadius: BorderRadius.circular(12), border: Border.all(color: Renk.cizgi)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(g.ad, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                    const SizedBox(height: 4),
                    _Rozet(g.durum),
                    const Spacer(),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(g.deger, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: _renk(g.durum).$1 == Renk.soluk ? Renk.yazi : _renk(g.durum).$1)),
                    ),
                    Text(g.alt, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
                  ]),
                ),
              ),
            ),
        ]);
      }),
      const SizedBox(height: 12),
      const Text('Kişi adı, küpe numarası veya plaka kullanılmaz; tüm değerler çiftlik toplamıdır.',
          style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
    ]);
  }
}

class _Ayrinti extends StatelessWidget {
  const _Ayrinti(this.g);
  final KGosterge g;

  @override
  Widget build(BuildContext context) {
    final (renk, _, _) = _renk(g.durum);
    return Scaffold(
      appBar: AppBar(title: Text(g.ad)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Expanded(child: Text(g.deger, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: renk == Renk.soluk ? Renk.yazi : renk))),
          _Rozet(g.durum),
        ]),
        Text(g.alt, style: const TextStyle(color: Renk.soluk)),
        const SizedBox(height: 6),
        Text(
          g.hedef == null ? 'Hedef girilmedi (Takip_Girişleri › "Hedef: ${g.hedefAdi}")' : 'Hedef: ${_say(g.hedef!)} ${g.birim}',
          style: const TextStyle(fontSize: 12.5, color: Renk.soluk),
        ),
        if (g.seri.length > 1) ...[const SizedBox(height: 16), _Cubuklar(g.seri, hedef: g.hedef)],
        if (g.yorum.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Renk.anaAcik, borderRadius: BorderRadius.circular(10)),
            child: Text(g.yorum, style: const TextStyle(height: 1.4)),
          ),
        ],
        if (g.ayrinti.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text('Ayrıntı', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final (a, b) in g.ayrinti) _Satir(a, b),
        ],
        const SizedBox(height: 16),
        _Satir('Ölçüm sıklığı', g.siklik),
        _Satir('Kaynak', g.kaynak),
      ]),
    );
  }
}

String _say(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceAll('.', ',');

class _Satir extends StatelessWidget {
  const _Satir(this.a, this.b);
  final String a, b;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 5, child: Text(a, style: const TextStyle(color: Renk.soluk, fontSize: 13))),
          const SizedBox(width: 8),
          Expanded(flex: 6, child: Text(b, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13))),
        ]),
      );
}

/// Basit çubuk grafik: son değer koyu, hedef varsa kesikli değil düz bir çizgi.
class _Cubuklar extends StatelessWidget {
  const _Cubuklar(this.seri, {this.hedef});
  final List<KNokta> seri;
  final double? hedef;

  @override
  Widget build(BuildContext context) {
    final enb = [...seri.map((e) => e.deger), if (hedef != null) hedef!].reduce((a, b) => a > b ? a : b);
    const h = 120.0;
    return SizedBox(
      height: h + 34,
      child: Stack(children: [
        if (hedef != null && enb > 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: 34 + h * hedef! / enb,
            child: Container(height: 1.5, color: Renk.yesil),
          ),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < seri.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text(_kisa(seri[i].deger), style: const TextStyle(fontSize: 9, color: Renk.soluk), maxLines: 1, overflow: TextOverflow.clip),
                  Container(
                    height: enb <= 0 ? 0 : (h * seri[i].deger / enb).clamp(1, h),
                    decoration: BoxDecoration(
                      color: i == seri.length - 1 ? Renk.anaKoyu : Renk.ana.withValues(alpha: 0.35),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(seri[i].etiket, style: const TextStyle(fontSize: 9, color: Renk.soluk), maxLines: 1, overflow: TextOverflow.clip),
                ]),
              ),
            ),
        ]),
      ]),
    );
  }
}

String _kisa(double v) => v >= 1000 ? '${(v / 1000).toStringAsFixed(1).replaceAll('.', ',')}b' : (v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1).replaceAll('.', ','));

class _Kontroller extends StatelessWidget {
  const _Kontroller(this.l);
  final List<KKontrol> l;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(12), children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Text(
            'Kayıtlar birbiriyle karşılaştırılır; kimseye sorulmadan kayıt ve işleyişteki düzensizlik bulunur. '
            'Sonuçlar süreç düzeyindedir, kişileri değerlendirmez.',
            style: TextStyle(fontSize: 12.5, color: Renk.soluk, height: 1.4),
          ),
        ),
        for (final k in l)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Renk.kart, borderRadius: BorderRadius.circular(12), border: Border.all(color: Renk.cizgi)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(k.ad, style: const TextStyle(fontWeight: FontWeight.w700))),
                const SizedBox(width: 8),
                _Rozet(k.durum, metin: k.sonuc),
              ]),
              const SizedBox(height: 6),
              Text(k.aciklama, style: const TextStyle(fontSize: 12.5, color: Renk.soluk, height: 1.4)),
              if (k.satirlar.isNotEmpty) ...[const SizedBox(height: 6), for (final (a, b) in k.satirlar) _Satir(a, b)],
              if (k.duzeltme.isNotEmpty && k.durum == KDurum.uyari) ...[
                const SizedBox(height: 6),
                Text('Süreç düzeltmesi: ${k.duzeltme}', style: const TextStyle(fontSize: 12.5, color: Renk.anaKoyu, fontWeight: FontWeight.w600)),
              ],
            ]),
          ),
      ]);
}

/// Çapraz kontrollerden çıkan süreç düzeltmeleri ve bilgi tedarik planı.
class _Duzeltmeler extends StatelessWidget {
  const _Duzeltmeler(this.s);
  final KritikSonuc s;

  static const _plan = [
    ('Süt analiz sonuçları (yağ, protein, somatik hücre, bakteri)', 'Önce muhasebedeki süt satış faturalarının eklerine bakılır'),
    ('Düve tohumlama planı', 'Veteriner hekimle olağan sürü değerlendirmesinde'),
    ('Silaj ve yonca analizleri', 'Ziraat sorumlusuyla kışlık yem değerlendirmesinde'),
    ('Satılamayan sütün dağılımı', 'Sağım rutini konuşulurken, bir haftalık örnekle'),
    ('Mastit etken dağılımı (kültür sonuçları)', 'Laboratuvar faturaları; gerekirse mastit değerlendirmesinde'),
    ('Boş gün ve ilk tohumlama günü ortalamaları', 'Veteriner hekimle aylık değerlendirmede'),
    ('Sağım makinesi bakım kayıtları', 'Makine ve Bakım kayıtları; gerekirse olağan kontrol olarak'),
  ];

  @override
  Widget build(BuildContext context) {
    final d = s.duzeltmeler;
    final uyarilar = [for (final g in s.gostergeler) if (g.durum == KDurum.uyari) g];
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Karar ve yönlendirme bekleyen konular', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      const SizedBox(height: 8),
      if (uyarilar.isEmpty && d.isEmpty) const Text('Şu an uyarı yok.', style: TextStyle(color: Renk.soluk)),
      for (final g in uyarilar) _Madde(Icons.trending_up, '${g.ad}: ${g.deger} (${g.alt})', Renk.kirmizi),
      for (final x in d) _Madde(Icons.build_outlined, x, Renk.anaKoyu),
      const SizedBox(height: 20),
      const Text('Bilgi tedarik planı', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      const SizedBox(height: 4),
      const Text(
        'Mevcut dosyalardan elde edilemeyenler; olağan yönetim soruları içinde, zamana yayılarak ve tek tek tedarik edilir. '
        'Gelen bilgi Takip_Girişleri sayfasına işlendiğinde ilgili gösterge otomatik güncellenir.',
        style: TextStyle(fontSize: 12.5, color: Renk.soluk, height: 1.4),
      ),
      const SizedBox(height: 8),
      for (var i = 0; i < _plan.length; i++) _Madde(Icons.looks_one_outlined, '${i + 1}. ${_plan[i].$1}\n${_plan[i].$2}', Renk.mavi),
      const SizedBox(height: 16),
      const Text(
        'Haftalık rapor ve aylık çapraz kontrol sonuçları Drive › Kritik Göstergeler Raporları klasöründe saklanır.',
        style: TextStyle(fontSize: 12, color: Renk.soluk),
      ),
    ]);
  }
}

class _Madde extends StatelessWidget {
  const _Madde(this.ikon, this.metin, this.renk);
  final IconData ikon;
  final String metin;
  final Color renk;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(ikon, size: 18, color: renk),
          const SizedBox(width: 8),
          Expanded(child: Text(metin, style: const TextStyle(fontSize: 13.5, height: 1.35))),
        ]),
      );
}
