/// Sürü Envanteri: SAP canlı hayvan envanteri dökümlerinden (Drive'daki "… env" dosyaları) çiftlik bazında
/// mevcut, yaş ve rasyon grubu, kayıtlı değer ve dökümler arası değişim. Yalnızca toplu sayılar gösterilir.
import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/suru_envanteri.dart';
import 'bilesenler.dart';
import 'esk.dart' show tl;

class SuruEnvanteriEkran extends StatefulWidget {
  const SuruEnvanteriEkran({super.key});
  @override
  State<SuruEnvanteriEkran> createState() => _SuruEnvanteriEkranState();
}

class _SuruEnvanteriEkranState extends State<SuruEnvanteriEkran> {
  late Future<SuruEnvanteri> _f = _yukle();
  String? _ciftlik;
  final Map<String, int> _dokum = {};

  Future<SuruEnvanteri> _yukle({bool yeniden = false}) async =>
      SuruEnvanteri.json(await VeriDeposu.ben.suruEnvanteri(yeniden: yeniden));

  void _yenile({bool yeniden = false}) => setState(() => _f = _yukle(yeniden: yeniden));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sürü Envanteri'), actions: [
        IconButton(tooltip: 'Yenile', icon: const Icon(Icons.refresh), onPressed: _yenile),
        PopupMenuButton<String>(
          onSelected: (_) => _yenile(yeniden: true),
          itemBuilder: (_) => const [PopupMenuItem(value: 'y', child: Text('Bütün dökümleri yeniden hesapla'))],
        ),
      ]),
      body: FutureBuilder<SuruEnvanteri>(
        future: _f,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(
                child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(),
                SizedBox(height: 14),
                Text('Envanter dökümleri okunuyor. İlk açılışta büyük dosyalar nedeniyle birkaç dakika sürebilir.',
                    textAlign: TextAlign.center, style: TextStyle(color: Renk.soluk)),
              ]),
            ));
          }
          if (s.hasError) return HataGovde(mesaj: '${s.error}', yenile: _yenile);
          final v = s.data!;
          if (v.dokumler.isEmpty) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              const BilgiKutusu(
                  yazi: 'Drive\'da adı "env" ile biten (ör. "30.11.2026 şk env") bir hayvan envanteri dökümü bulunamadı.'),
              for (final h in v.hatalar) Padding(padding: const EdgeInsets.only(top: 8), child: BilgiKutusu(yazi: h, uyari: true)),
            ]);
          }
          final ciftlikler = v.ciftlikler;
          final c = ciftlikler.contains(_ciftlik) ? _ciftlik! : ciftlikler.first;
          final dokumler = v.ciftlik(c);
          final di = (_dokum[c] ?? 0).clamp(0, dokumler.length - 1);
          final d = dokumler[di];
          final onceki = di + 1 < dokumler.length ? dokumler[di + 1] : null;
          return RefreshIndicator(
            onRefresh: () async => _yenile(),
            child: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
              const BilgiKutusu(
                  yazi: 'Kaynak: SAP canlı hayvan envanteri dökümleri (Drive\'da adı "env" ile biten dosyalar). '
                      'KVKK ve veri en aza indirme gereği yalnızca toplu sayılar alınır; küpe numarası, ana/baba küpe, '
                      'kayıt yapan kullanıcı, satıcı ve müşteri bilgisi okunmaz ve saklanmaz.'),
              if (v.eksik > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: BilgiKutusu(uyari: true, yazi: '${v.eksik} döküm henüz hesaplanmadı (süre sınırı). Yenile ile devam edilir.'),
                ),
              const SizedBox(height: 8),
              GostergeIzgarasi(kartlar: [
                for (final x in ciftlikler)
                  GostergeKarti(
                    ikon: Icons.pets_outlined,
                    renk: x == c ? Renk.ana : Renk.soluk,
                    baslik: x,
                    deger: sayi(v.son(x)!.toplam.toDouble()),
                    alt: v.son(x)!.tarih == null ? 'baş' : '${tarihKisa(v.son(x)!.tarih!)} itibarıyla, baş',
                  ),
                if (ciftlikler.length > 1)
                  GostergeKarti(ikon: Icons.summarize_outlined, baslik: 'Toplam (son dökümler)', deger: sayi(v.toplamMevcut.toDouble()), alt: 'baş'),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 6, children: [
                for (final x in ciftlikler)
                  ChoiceChip(label: Text(x), selected: x == c, onSelected: (_) => setState(() => _ciftlik = x)),
              ]),
              const SizedBox(height: 10),
              Secici<int>(
                secenekler: [for (var i = 0; i < dokumler.length; i++) i],
                secili: di,
                etiket: (i) => dokumler[i].tarih == null ? dokumler[i].ad : '${tarihKisa(dokumler[i].tarih!)} dökümü',
                degisti: (i) => setState(() => _dokum[c] = i),
              ),
              ..._dokumGovde(d, onceki),
              if (v.hatalar.isNotEmpty) ...[
                const BolumBasligi('Okunamayan dosyalar', ikon: Icons.error_outline, renk: Renk.amber),
                for (final h in v.hatalar) Padding(padding: const EdgeInsets.only(bottom: 6), child: BilgiKutusu(yazi: h, uyari: true)),
              ],
            ]),
          );
        },
      ),
    );
  }

  List<Widget> _dokumGovde(SuruDokumu d, SuruDokumu? onceki) {
    final ort = d.ortalamaDeger;
    return [
      GostergeIzgarasi(kartlar: [
        GostergeKarti(ikon: Icons.pets_outlined, baslik: 'Mevcut', deger: '${sayi(d.toplam.toDouble())} baş',
            alt: onceki == null ? null : 'önceki dökümden ${fark((d.toplam - onceki.toplam).toDouble())}'),
        GostergeKarti(ikon: Icons.child_care_outlined, renk: Renk.yesil, baslik: 'Ay içinde doğum', deger: sayi(d.dogumAy.toDouble()),
            alt: 'döküm ayında doğan, mevcutta'),
        GostergeKarti(ikon: Icons.login, renk: Renk.mavi, baslik: 'Ay içinde giriş', deger: sayi(d.girisAy.toDouble()),
            alt: d.girisKg > 0 ? 'giriş ${kg(d.girisKg)}' : 'giriş tarihi döküm ayında'),
        GostergeKarti(ikon: Icons.account_balance_outlined, renk: Renk.amber, baslik: 'Kayıtlı değer', deger: d.deger > 0 ? tl(d.deger) : '—',
            alt: ort == null ? 'kayan ortalama fiyat' : 'baş başına ${tl(ort)}'),
        if (d.duranVarlik > 0)
          GostergeKarti(ikon: Icons.inventory_outlined, renk: Renk.soluk, baslik: 'Duran varlıkta', deger: sayi(d.duranVarlik.toDouble()),
              alt: 'duran varlık kaydı olan baş'),
        if (d.cikis > 0)
          GostergeKarti(ikon: Icons.logout, renk: Renk.kirmizi, baslik: 'Çıkışlı kayıt', deger: sayi(d.cikis.toDouble()),
              alt: d.satisKg > 0 ? 'satış ${kg(d.satisKg)}' : 'dökümde çıkış tarihi olan'),
      ]),
      if (onceki != null) ..._karsilastirma(SuruFarki(onceki, d)),
      const BolumBasligi('Cins dağılımı', ikon: Icons.category_outlined),
      _Dagilim(veri: d.cins, toplam: d.toplam.toDouble()),
      const BolumBasligi('Yaş grubu', ikon: Icons.cake_outlined, aciklama: 'Doğum tarihine göre, döküm tarihi itibarıyla'),
      _Dagilim(veri: d.yas, toplam: d.toplam.toDouble(), sira: yasGruplari),
      for (final e in siraliSayilar(d.cins))
        if ((d.cinsYas[e.key]?.length ?? 0) > 1) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 8, 2, 4),
            child: Text('${e.key} — yaş grubu', style: const TextStyle(fontWeight: FontWeight.w600, color: Renk.yazi)),
          ),
          _Dagilim(veri: d.cinsYas[e.key]!, toplam: e.value, sira: yasGruplari),
        ],
      const BolumBasligi('Rasyon grubu', ikon: Icons.grass_outlined),
      _Dagilim(veri: d.rasyon, toplam: d.toplam.toDouble()),
      const BolumBasligi('Irk', ikon: Icons.label_outline),
      _Dagilim(veri: d.irk, toplam: d.toplam.toDouble()),
      const BolumBasligi('Cinsiyet ve menşei', ikon: Icons.wc_outlined),
      _Dagilim(veri: d.cinsiyet, toplam: d.toplam.toDouble()),
      const SizedBox(height: 8),
      _Dagilim(veri: d.mensei, toplam: d.toplam.toDouble()),
      const BolumBasligi('SAP durum kodu', ikon: Icons.qr_code_2_outlined, aciklama: 'Envanterdeki "Durum" sütunu, kod olarak'),
      _Dagilim(veri: d.durum, toplam: d.toplam.toDouble()),
      if (d.deger > 0) ...[
        const BolumBasligi('Kayıtlı değer (cins bazında)', ikon: Icons.account_balance_outlined, renk: Renk.amber),
        for (final e in siraliSayilar(d.degerCins))
          _Satir(sol: e.key, sag: '${tl(e.value)}  ·  baş başına ${tl((d.cins[e.key] ?? 0) == 0 ? null : e.value / d.cins[e.key]!)}'),
      ],
      if (d.cikis > 0) ...[
        const BolumBasligi('Çıkışlı kayıtlar', ikon: Icons.logout, renk: Renk.kirmizi),
        _Dagilim(veri: d.cikisCins, toplam: d.cikis.toDouble()),
        if (d.olum.isNotEmpty) ...[
          const Padding(padding: EdgeInsets.fromLTRB(2, 8, 2, 4), child: Text('Ölüm sebebi', style: TextStyle(fontWeight: FontWeight.w600))),
          _Dagilim(veri: d.olum, toplam: d.cikis.toDouble()),
        ],
      ],
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text('Dosya: ${d.ad}', style: const TextStyle(fontSize: 12, color: Renk.soluk)),
      ),
    ];
  }

  List<Widget> _karsilastirma(SuruFarki f) => [
        BolumBasligi('Önceki dökümle karşılaştırma', ikon: Icons.compare_arrows,
            aciklama: '${f.onceki.tarih == null ? f.onceki.ad : tarihKisa(f.onceki.tarih!)} → '
                '${f.son.tarih == null ? f.son.ad : tarihKisa(f.son.tarih!)}${f.gun > 0 ? ' (${f.gun} gün)' : ''}. '
                'Cinsler arası geçişler (buzağı → dana, düve → inek) de farka yansır.'),
        VeriTablosu(
          basliklar: const ['Cins', 'Önceki', 'Son', 'Fark'],
          vurguluSonSatir: true,
          satirlar: [
            for (final (c, o, s, fk) in f.cinsler) [c, sayi(o.toDouble()), sayi(s.toDouble()), fark(fk.toDouble())],
            ['Toplam', sayi(f.onceki.toplam.toDouble()), sayi(f.son.toplam.toDouble()), fark(f.toplamFark.toDouble())],
          ],
        ),
      ];
}

class _Satir extends StatelessWidget {
  const _Satir({required this.sol, required this.sag});
  final String sol, sag;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
        child: Row(children: [
          Expanded(child: Text(sol, style: const TextStyle(color: Renk.yazi))),
          Text(sag, style: const TextStyle(color: Renk.yazi, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// Yatay çubuklu dağılım: etiket, çubuk, baş ve oran.
class _Dagilim extends StatelessWidget {
  const _Dagilim({required this.veri, required this.toplam, this.sira});
  final Map<String, double> veri;
  final double toplam;
  final List<String>? sira;

  @override
  Widget build(BuildContext context) {
    var l = siraliSayilar(veri);
    if (sira != null) {
      l = [
        for (final k in sira!) if (veri.containsKey(k)) MapEntry(k, veri[k]!),
        for (final e in l) if (!sira!.contains(e.key)) e,
      ];
    }
    if (l.isEmpty) return const Text('Veri yok', style: TextStyle(color: Renk.soluk));
    return Column(children: [
      for (final e in l)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(children: [
            SizedBox(width: 130, child: Text(e.key, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: toplam <= 0 ? 0 : (e.value / toplam).clamp(0, 1),
                  minHeight: 10,
                  backgroundColor: Renk.cizgi,
                  color: Renk.ana,
                ),
              ),
            ),
            SizedBox(
              width: 92,
              child: Text('${sayi(e.value)}  %${sayi(toplam <= 0 ? 0 : e.value / toplam * 100)}',
                  textAlign: TextAlign.right, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            ),
          ]),
        ),
    ]);
  }
}
