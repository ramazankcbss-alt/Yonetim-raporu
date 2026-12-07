import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/donem.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor.dart' show raporAylari;
import '../veri/sap_maliyet.dart';
import 'bilesenler.dart';
import 'esk.dart' show tl;

/// Mali Raporlar › SAP maliyet: SAP Çiftlik Maliyet Raporu ay sonu dökümlerinden çiftlik bazında gider ve gelir.
/// KVKK: yalnızca çiftlik × maliyet tipi × durum toplamları; hayvan ya da küpe bilgisi yoktur.
class SapMaliyetSekmesi extends StatefulWidget {
  const SapMaliyetSekmesi({super.key});

  @override
  State<SapMaliyetSekmesi> createState() => _SapMaliyetSekmesiState();
}

class _SapMaliyetSekmesiState extends State<SapMaliyetSekmesi> {
  late Future<SapMaliyet> _f = _yukle();
  int? _secili;

  Future<SapMaliyet> _yukle({String mod = 'hizli'}) async => SapMaliyet.json(await VeriDeposu.ben.sapMaliyet(mod: mod));

  @override
  Widget build(BuildContext context) => FutureBuilder<SapMaliyet>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return Center(child: Padding(padding: const EdgeInsets.all(20), child: Text('SAP maliyet verisi alınamadı: ${snap.error}')));
          }
          final v = snap.data!;
          // Seçili çalışma yılının ayları (önceki ayın dökümü ay içi hesabında yine kullanılır).
          final gecerli = v.aylar.where((a) => a.hata == null && a.yil == Donem.yil).toList();
          return RefreshIndicator(
            onRefresh: () async {
              final f = _yukle(mod: 'tara');
              setState(() => _f = f);
              await f;
            },
            child: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 24), children: [
              BilgiKutusu(
                yazi: 'Kaynak: SAP Çiftlik Maliyet Raporu ay sonu dökümleri (05 – Mali Raporlar › Çiftlikler Maliyet Raporu SAP). '
                    'SAP tutarları hayvan bazında birikimlidir; "Ay içi" sütunu iki ay sonu toplamının farkıdır. '
                    'Bu raporda yem ve süt kalemleri hayvan bazında işlenmediği için sıfır görünür; dönem maliyeti '
                    'hayvanların stok değerine (kayan ortalama fiyat) aktarılmıştır. Muhasebe gider raporunun yerine geçmez. '
                    'Hayvan ve küpe bilgisi alınmaz, yalnızca çiftlik toplamları gösterilir.'
                    '${v.zaman.isEmpty ? '' : ' Son okuma: ${v.zaman}.'}',
              ),
              if (v.kalan > 0)
                BilgiKutusu(uyari: true, yazi: '${v.kalan} döküm sunucuda okunuyor; birkaç dakika sonra aşağı çekerek yenileyin.'),
              for (final h in v.hatalar) BilgiKutusu(uyari: true, yazi: h),
              if (gecerli.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: Text('${Donem.yil} yılı için okunmuş döküm yok. Dosyalar yüklendiyse sunucu arka planda okuyor; birkaç dakika sonra aşağı çekerek yenileyin.',
                      style: const TextStyle(color: Renk.soluk)),
                )
              else
                ..._ay(v, gecerli),
            ]),
          );
        },
      );

  List<Widget> _ay(SapMaliyet v, List<SmAy> gecerli) {
    final a = gecerli.firstWhere((x) => x.anahtar == _secili, orElse: () => gecerli.last);
    final o = v.onceki(a);
    final yerler = {...a.yerler}.toList()
      ..sort((x, y) {
        const sira = ['1613', '1614', '1605', '1604', '1611'];
        final i = sira.indexOf(x), j = sira.indexOf(y);
        return (i < 0 ? 99 : i).compareTo(j < 0 ? 99 : j);
      });
    return [
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 4, children: [
        for (final x in gecerli)
          ChoiceChip(
            label: Text('${raporAylari[x.ay - 1]} ${x.yil}'),
            selected: x.anahtar == a.anahtar,
            onSelected: (_) => setState(() => _secili = x.anahtar),
          ),
      ]),
      const SizedBox(height: 4),
      Text('Döküm: ${a.kaynak} · ${sayi(a.satir.toDouble())} satır', style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
      if (o == null)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: BilgiKutusu(yazi: 'Önceki ayın dökümü olmadığı için bu ay için yalnızca birikimli tutarlar gösteriliyor.'),
        ),
      for (final yer in yerler) ..._yer(v, a, yer),
    ];
  }

  List<Widget> _yer(SapMaliyet v, SmAy a, String yer) {
    final b = a.toplam(yer), d = v.ayIci(a, yer);
    String deger(String k, bool tutar, Map<String, double>? m) => m == null ? '—' : (tutar ? tl(m[k]) : sayi(m[k]));
    final litre = d == null || (d['sutMik'] ?? 0) <= 0 ? null : d['gider']! / d['sutMik']!;
    final tipler = {for (final g in a.gruplar) if (g.yer == yer) g.mlyt}.toList()..sort();
    return [
      BolumBasligi(v.yerAdi(yer), ikon: Icons.agriculture_outlined,
          aciklama: 'Çiftlikteki hayvan: ${sayi(a.hayvan(yer).toDouble())} · dökümdeki toplam kayıt: ${sayi(a.hayvan(yer, sadeceAktif: false).toDouble())}'),
      VeriTablosu(
        basliklar: const ['Kalem', 'Ay içi', 'Birikimli'],
        ilkSutunGenislik: 170,
        satirlar: [
          for (final (k, ad, tutar) in smKalemler)
            if ((b[k] ?? 0) != 0 || (d?[k] ?? 0) != 0) [ad, deger(k, tutar, d), deger(k, tutar, b)],
          if (litre != null) ['Ay içi gider ÷ süt miktarı', '${sayi(litre, ondalik: 2)} TL', '—'],
        ],
      ),
      ..._cikanlar(v, a, yer, tipler),
      ..._varlik(v, a, yer, tipler),
      const SizedBox(height: 6),
    ];
  }

  String _tip(String t) => '${smMaliyetTipi[t] ?? (t.isEmpty ? 'Belirtilmemiş' : t)} ($t)';
  String _ort(double? x, {int ondalik = 0}) => x == null ? '—' : sayi(x, ondalik: ondalik);

  static const _alt = TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600);
  static const _not = TextStyle(fontSize: 11.5, color: Renk.soluk);

  /// 1 ve 4: ay içinde kesilen hayvanların baş başına maliyeti, geliri, kârı, kg ve kalış ayı başına maliyeti; ölenlerin kaybı.
  List<Widget> _cikanlar(SapMaliyet v, SmAy a, String yer, List<String> tipler) {
    final ks = v.cikan(a, yer, 'KS'), ol = v.cikan(a, yer, 'OL');
    if (ks == null) return const [];
    final satirlar = <List<String>>[];
    for (final t in [...tipler, null]) {
      final x = t == null ? ks : v.cikan(a, yer, 'KS', mlyt: t)!;
      if (x.n <= 0 || (t == null && satirlar.length < 2)) continue;
      satirlar.add([
        t == null ? 'Toplam' : _tip(t),
        sayi(x.n.toDouble()),
        tl(x.basina('gider')),
        tl(x.basina('gelir')),
        tl(x.basina('kar')),
        _ort(x.basina('kg')),
        x.bolu('gider', 'kg') == null ? '—' : '${sayi(x.bolu('gider', 'kg'), ondalik: 2)} TL',
        _ort(x.basina('sure'), ondalik: 1),
        x.bolu('gider', 'sure') == null ? '—' : tl(x.bolu('gider', 'sure')),
      ]);
    }
    return [
      const Padding(padding: EdgeInsets.only(top: 10, bottom: 4), child: Text('Ay içinde kesilen hayvanlar (baş başına)', style: _alt)),
      if (satirlar.isEmpty)
        const Text('Bu ay kesime giden hayvan yok.', style: TextStyle(fontSize: 12.5, color: Renk.soluk))
      else ...[
        VeriTablosu(
          basliklar: const ['Maliyet tipi', 'Baş', 'Maliyet', 'Gelir', 'Kâr / zarar', 'Kesim kg', 'Kg başına maliyet', 'Kalış (ay)', 'Ay başına maliyet'],
          ilkSutunGenislik: 140,
          vurguluSonSatir: satirlar.length > 1 && satirlar.last.first == 'Toplam',
          satirlar: satirlar,
        ),
        const Text('Maliyet: hayvanın girişinden kesimine kadar SAP\'ta biriken tutar. Gelir: kesimhane alım tutarı ve yavru değeri.', style: _not),
      ],
      if (ol != null && ol.n > 0)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Ay içinde ölen: ${sayi(ol.n.toDouble())} baş · birikmiş maliyeti ${tl(ol.t['gider'])} '
              '(baş başına ${tl(ol.basina('gider'))})${(ol.t['gelir'] ?? 0) != 0 ? ' · geliri ${tl(ol.t['gelir'])}' : ''}.',
              style: const TextStyle(fontSize: 12.5)),
        ),
    ];
  }

  /// 2 ve 3: ay sonunda çiftlikte bulunan hayvanların maliyet tipine göre birikmiş maliyeti (hayvan varlığının değeri).
  List<Widget> _varlik(SapMaliyet v, SmAy a, String yer, List<String> tipler) {
    final satirlar = <List<String>>[];
    List<String> satir(String ad, SmOzet x) => [
          ad,
          sayi(x.n.toDouble()),
          tl(x.t['gider']),
          tl(x.basina('gider')),
          _ort(x.basina('sure'), ondalik: 1),
          x.bolu('gider', 'sure') == null ? '—' : tl(x.bolu('gider', 'sure')),
        ];
    for (final t in tipler) {
      final x = v.aktif(a, yer, mlyt: t);
      if (x.n > 0) satirlar.add(satir(_tip(t), x));
    }
    final toplam = v.aktif(a, yer);
    if (toplam.n <= 0) return const [];
    if (satirlar.length > 1) satirlar.add(satir('Toplam', toplam));
    return [
      const Padding(padding: EdgeInsets.only(top: 10, bottom: 4), child: Text('Çiftlikteki hayvanlar: birikmiş maliyet (varlık değeri)', style: _alt)),
      VeriTablosu(
        basliklar: const ['Maliyet tipi', 'Baş', 'Birikmiş maliyet', 'Baş başına', 'Ort. kalış (ay)', 'Ay başına maliyet'],
        ilkSutunGenislik: 140,
        vurguluSonSatir: satirlar.length > 1,
        satirlar: satirlar,
      ),
      Text('Ay sonunda çiftlikte bulunan (kesim, ölüm ve imha dışındaki) hayvanların SAP\'taki birikmiş maliyeti; '
          'canlı hayvan varlığının kayıtlı değerine karşılık gelir. ${a.tarih}', style: _not),
    ];
  }
}
