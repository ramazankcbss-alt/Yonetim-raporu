import 'package:flutter/material.dart';

import '../bicim.dart';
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
          final gecerli = v.aylar.where((a) => a.hata == null).toList();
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
                const Padding(
                  padding: EdgeInsets.only(top: 20),
                  child: Text('Henüz okunmuş döküm yok. Sunucu dökümleri arka planda okuyor; birkaç dakika sonra aşağı çekerek yenileyin.',
                      style: TextStyle(color: Renk.soluk)),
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
      for (final yer in yerler) ..._yer(v, a, yer, o != null),
    ];
  }

  List<Widget> _yer(SapMaliyet v, SmAy a, String yer, bool ayIciVar) {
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
      if (ayIciVar && tipler.length > 1) ...[
        const Padding(
          padding: EdgeInsets.only(top: 8, bottom: 4),
          child: Text('Maliyet tipine göre ay içi gider', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
        ),
        VeriTablosu(
          basliklar: const ['Maliyet tipi', 'Hayvan', 'Ay içi gider'],
          ilkSutunGenislik: 170,
          satirlar: [
            for (final t in tipler)
              [
                '${smMaliyetTipi[t] ?? (t.isEmpty ? 'Belirtilmemiş' : t)} ($t)',
                sayi(a.gruplar.where((g) => g.yer == yer && g.mlyt == t && g.aktif).fold(0, (s, g) => s + g.n).toDouble()),
                tl(v.ayIci(a, yer, suz: (g) => g.mlyt == t)?['gider']),
              ],
          ],
        ),
      ],
      const SizedBox(height: 6),
    ];
  }
}
