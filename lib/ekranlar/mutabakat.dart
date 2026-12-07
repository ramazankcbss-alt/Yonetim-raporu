import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/donem.dart';
import '../servis/koordinasyon_servisi.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/koordinasyon.dart';
import '../veri/mutabakat.dart';
import '../veri/sap_maliyet.dart';
import 'bilesenler.dart';
import 'esk.dart' show tl;

/// Koordinasyon Merkezi › Mutabakat: seçili çalışma yılında her ay her göstergede resmi kaynak (SAP, muhasebe, yem tüketim
/// dosyası) ile kontrol kaynaklarının (şube günlük raporları, Sürü Hareketleri, rasyon, Maliyet Takip, veteriner kayıtları)
/// aynı rakamı verip vermediği; yılın açılış kontrolü (önceki yılın 31 Aralık'ı). Farkı uygulama düzeltmez; fark kaynağında
/// düzeltilir. KVKK: yalnızca çiftlik ve ay toplamları; sorumlu olarak rol yazılır.
class MutabakatSekmesi extends StatefulWidget {
  const MutabakatSekmesi({super.key, required this.m});
  final OrtakVeriMerkezi m;

  @override
  State<MutabakatSekmesi> createState() => _MutabakatSekmesiState();
}

/// Mutabakat dönemi Ekim 2026'dan başlar (yönetim döneminin başlangıcı).
const _ilkAy = 2026 * 12 + 10;

class _MutabakatSekmesiState extends State<MutabakatSekmesi> {
  OrtakAy? _secili;
  bool _acilis = false;

  @override
  Widget build(BuildContext context) {
    final y = Donem.yil;
    final secim = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SegmentedButton<bool>(
        segments: [
          const ButtonSegment(value: false, label: Text('Aylık mutabakat')),
          ButtonSegment(value: true, label: Text('Açılış 31.12.${y - 1}')),
        ],
        selected: {_acilis},
        onSelectionChanged: (x) => setState(() => _acilis = x.first),
      ),
    );
    if (_acilis) return _Acilis(m: widget.m, yil: y, ust: secim);
    final m = widget.m;
    final bugun = DateTime.now();
    final buAy = bugun.year * 12 + bugun.month;
    final aylar = [
      for (var n = y * 12 + 12; n >= y * 12 + 1; n--)
        if (n < buAy && n >= _ilkAy) (yil: (n - 1) ~/ 12, ay: (n - 1) % 12 + 1),
    ];
    if (aylar.isEmpty) {
      return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
        secim,
        BilgiKutusu(
            yazi: y * 12 + 12 < _ilkAy
                ? '$y yılı mutabakat dönemi dışında: kontrollü veri akışı Ekim 2026 ile başladı.'
                : '$y yılının henüz kapanmış ayı yok. İlk mutabakat, ilk ay kapandıktan sonra burada görünür.'),
      ]);
    }
    final a = aylar.contains(_secili) ? _secili! : aylar.first;
    final s = mutabakatHesapla(m, a, bugun: bugun);
    return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
      secim,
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

/// Yılın açılış kontrolü (önceki yılın 31 Aralık'ı): yıl yalnızca mutabık bir açılışla başlar.
class _Acilis extends StatefulWidget {
  const _Acilis({required this.m, required this.yil, required this.ust});
  final OrtakVeriMerkezi m;
  final int yil;
  final Widget ust;

  @override
  State<_Acilis> createState() => _AcilisState();
}

class _AcilisState extends State<_Acilis> {
  // Açılış devri önceki yılın kapanışıdır: yıl ayıklaması uygulanmamış veri kullanılır.
  late final Future<SapMaliyet?> _sap =
      VeriDeposu.ben.sapMaliyet(tum: true).then<SapMaliyet?>(SapMaliyet.json).catchError((Object _) => null);
  late final Future<OrtakVeriMerkezi> _mTum = KoordinasyonServisi.hazirlaTum();


  @override
  Widget build(BuildContext context) => FutureBuilder<(SapMaliyet?, OrtakVeriMerkezi)>(
        future: Future.wait([_sap, _mTum]).then((l) => (l[0] as SapMaliyet?, l[1] as OrtakVeriMerkezi)),
        builder: (context, s2) {
          final snap = AsyncSnapshot<SapMaliyet?>.withData(ConnectionState.done, s2.data?.$1);
          final v = VeriDeposu.ben.tumVeri ?? VeriDeposu.ben.veri;
          final o = widget.yil - 1, t = '31.12.$o';
          final hayvan = mutabakatHesapla(s2.data?.$2 ?? widget.m, (yil: o, ay: 12), gostergeler: const [G.hayvan]);
          final sap = snap.data?.aylar.where((a) => a.yil == o && a.ay == 12 && a.hata == null).firstOrNull;
          final stok = v?.stokSayimlari.where((s) => s.donemNo == o * 100 + 12).firstOrNull;
          final acik = v?.mali.acik ?? const [];
          final kalemler = <(String, String, String, MDurum)>[
            (
              'Hayvan mevcudu',
              'SAP $t geçmiş envanter raporu (resmi); şube günlük raporu, rasyon dosyası ve Maliyet Takip (kontrol). '
                  'Sorumlu: ${kaynakSorumlusu[Bolum.suruEnvanteri]}.',
              hayvan.kalemler.isEmpty
                  ? '$t dökümleri henüz yok.'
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
              'SAP Çiftlik Maliyet Raporu $t: çiftlikte bulunan hayvanların birikmiş maliyeti. Karşılaştırılacak ikinci kaynak '
                  '(muhasebe bilançosundaki canlı varlık hesabı) henüz bağlı değil.',
              sap == null
                  ? 'SAP Çiftlik Maliyet Raporu $t dosyası bekleniyor.'
                  : [for (final y in smUretimYerleri) if (sap.hayvan(y) > 0) '${snap.data!.yerAdi(y)}: ${tl(SmOzet(sap.gruplar.where((g) => g.yer == y && g.aktif)).t['gider'])}'].join(' · '),
              sap == null ? MDurum.bekleniyor : MDurum.tekKaynak,
            ),
            (
              'Yem ve ilaç stokları',
              'Aralık $o stok sayım dosyası. Karşılaştırılacak ikinci kaynak (SAP stok bakiyesi) henüz bağlı değil.',
              stok == null ? 'Aralık $o sayımı bekleniyor.' : 'Aralık $o sayımı alındı (${stok.dosya}).',
              stok == null ? MDurum.bekleniyor : MDurum.tekKaynak,
            ),
            (
              'Açık bakiyeler',
              'Muhasebe açık fatura listesi ($t itibarıyla). Karşılaştırılacak ikinci kaynak henüz bağlı değil.',
              acik.isEmpty ? 'Açık bakiye listesi bekleniyor.' : 'Güncel liste: ${acik.length} kalem ($t itibarıyla yeniden alınacak).',
              MDurum.bekleniyor,
            ),
            (
              'Ekili tarlalar',
              'Ziraat tarla planı ($o-${widget.yil} sezonu ekili alanlar). Karşılaştırılacak ikinci kaynak henüz bağlı değil.',
              '$t itibarıyla ekili alanların teyidi bekleniyor.',
              MDurum.bekleniyor,
            ),
          ];
          return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
            widget.ust,
            BilgiKutusu(
                yazi: '${widget.yil} yılı, $t itibarıyla bütün kaynakların aynı rakamı verdiği bir açılışla başlar. Aşağıdaki kalemlerin '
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
