/// Sürü Envanteri: Drive'daki "11 - Sürü Envanteri" klasörünün SAP raporlarından (çiftlik geçmiş envanter raporu, detaylı ölüm
/// raporu) çiftlik bazında mevcut, yaş ve rasyon grubu, maliyet tipi, aylık giriş / çıkış ve ölüm / zorunlu kesim nedenleri.
/// Yalnızca toplu sayılar gösterilir.
import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/stok_suru.dart' show SuruHareketleri;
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
  final Map<String, String> _mutAy = {};

  Future<SuruEnvanteri> _yukle({String mod = 'hizli'}) async => SuruEnvanteri.json(await VeriDeposu.ben.suruEnvanteri(mod: mod));

  void _yenile({String mod = 'tara'}) => setState(() => _f = _yukle(mod: mod));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sürü Envanteri'), actions: [
        IconButton(tooltip: 'Yenile', icon: const Icon(Icons.refresh), onPressed: _yenile),
        PopupMenuButton<String>(
          onSelected: (_) => _yenile(mod: 'yeniden'),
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
          if (v.dokumler.isEmpty && v.olum.isEmpty) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              const BilgiKutusu(
                  yazi: 'Drive\'daki "11 - Sürü Envanteri – SAP dökümleri" klasöründe okunabilir bir envanter ya da ölüm raporu bulunamadı.'),
              for (final h in v.hatalar) Padding(padding: const EdgeInsets.only(top: 8), child: BilgiKutusu(yazi: h, uyari: true)),
            ]);
          }
          final ciftlikler = v.ciftlikler;
          final c = ciftlikler.contains(_ciftlik) ? _ciftlik! : ciftlikler.first;
          final dokumler = v.ciftlik(c);
          final di = dokumler.isEmpty ? 0 : (_dokum[c] ?? 0).clamp(0, dokumler.length - 1);
          final d = dokumler.isEmpty ? null : dokumler[di];
          final onceki = di + 1 < dokumler.length ? dokumler[di + 1] : null;
          return RefreshIndicator(
            onRefresh: () async => _yenile(),
            child: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 28), children: [
              const BilgiKutusu(
                  yazi: 'Kaynak: Drive\'daki "11 - Sürü Envanteri – SAP dökümleri" klasörü (alt klasörler dahil): çiftlik geçmiş envanter '
                      'raporu ve detaylı ölüm raporu. '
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
                  if (v.son(x) != null)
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
              if (dokumler.length > 1)
                Secici<int>(
                  secenekler: [for (var i = 0; i < dokumler.length; i++) i],
                  secili: di,
                  etiket: (i) => dokumler[i].tarih == null ? dokumler[i].ad : '${tarihKisa(dokumler[i].tarih!)} dökümü',
                  degisti: (i) => setState(() => _dokum[c] = i),
                ),
              if (d != null) ..._dokumGovde(d, onceki),
              ..._mutabakat(v, c),
              if (d != null && d.aylik.isNotEmpty) ..._kayitKontrolu(d, v.vetDogum[c] ?? const {}),
              ..._olumBolumu(v.olum[c] ?? const {}),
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
      if (d.tarihsizCikis > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: BilgiKutusu(
              uyari: true,
              yazi: 'SAP\'ta ${d.tarihsizCikis} hayvanın durumu kesim / ölüm / imha olarak girilmiş, ancak çıkış tarihi boş. '
                  'Bu kayıtlar mevcuda katılmadı; SAP\'ta çıkış tarihinin tamamlanması gerekir.'),
        ),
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
      if (d.maliyet.isNotEmpty) ...[
        const BolumBasligi('Maliyet tipi', ikon: Icons.account_tree_outlined, aciklama: 'SAP maliyet tipi: duran varlık, besi, damızlık, yavru'),
        _Dagilim(veri: d.maliyet, toplam: d.toplam.toDouble()),
      ],
      const BolumBasligi('Hayvan durumu (SAP)', ikon: Icons.qr_code_2_outlined, aciklama: 'Yetişkin, genç, doğan hayvan, duran varlık'),
      _Dagilim(veri: d.durum, toplam: d.toplam.toDouble()),
      if (d.aylik.isNotEmpty) ..._aylikHareket(d),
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

  List<Widget> _aylikHareket(SuruDokumu d) {
    final aylar = d.aylik.keys.toList()..sort((a, b) => b.compareTo(a));
    String n(Map<String, double> m, String k) => (m[k] ?? 0) == 0 ? '—' : sayi(m[k]);
    return [
      const BolumBasligi('Aylık giriş ve çıkışlar', ikon: Icons.swap_vert,
          aciklama: 'Geçmiş envanter raporundaki tarihlere göre: doğan hayvanlar doğum, diğer girişler giriş tarihinde; kesim, ölüm '
              've imha çıkış tarihinde sayılır. Satışlar bu raporda yer almaz.'),
      VeriTablosu(
        basliklar: const ['Ay', 'Doğum', 'Giriş', 'Kesim', 'Ölüm', 'İmha'],
        ilkSutunGenislik: 90,
        satirlar: [
          for (final a in aylar)
            [_ayAdi(a), n(d.aylik[a]!, 'dogum'), n(d.aylik[a]!, 'giris'), n(d.aylik[a]!, 'kesim'), n(d.aylik[a]!, 'olum'), n(d.aylik[a]!, 'imha')],
        ],
      ),
    ];
  }

  List<Widget> _olumBolumu(Map<String, OlumAyi> m) {
    if (m.isEmpty) return const [];
    final aylar = m.keys.toList()..sort((a, b) => b.compareTo(a));
    final son12 = aylar.take(12).toList();
    final grup = <String, double>{}, neden = <String, double>{};
    var top = 0.0;
    for (final a in son12) {
      final x = m[a]!;
      top += x.n;
      x.grup.forEach((k, v) => grup[k] = (grup[k] ?? 0) + v);
      x.neden.forEach((k, v) => neden[k] = (neden[k] ?? 0) + v);
    }
    final enSik = siraliSayilar(neden).take(10);
    return [
      const BolumBasligi('Ölüm ve zorunlu kesim', ikon: Icons.monitor_heart_outlined, renk: Renk.kirmizi,
          aciklama: 'SAP detaylı ölüm raporu: çıkış tarihine göre aylık. Ortalama yaş ay olarak.'),
      VeriTablosu(
        basliklar: const ['Ay', 'Ölüm', 'Zor. kesim', 'İmha', 'Sigortalı', 'Ort. yaş'],
        ilkSutunGenislik: 90,
        satirlar: [
          for (final a in aylar)
            [
              _ayAdi(a),
              sayi(m[a]!.olum),
              sayi(m[a]!.kesim),
              m[a]!.imha == 0 ? '—' : sayi(m[a]!.imha),
              sayi(m[a]!.sigortali),
              m[a]!.yasN == 0 ? '—' : sayi(m[a]!.yasT / m[a]!.yasN),
            ],
        ],
      ),
      BolumBasligi('Neden grupları', ikon: Icons.pie_chart_outline, aciklama: 'Son ${son12.length} ayın toplamı (${sayi(top)} baş)'),
      _Dagilim(veri: grup, toplam: top),
      const BolumBasligi('En sık nedenler', ikon: Icons.format_list_numbered),
      _Dagilim(veri: {for (final e in enSik) e.key: e.value}, toplam: top),
    ];
  }

  /// SAP kayıt kontrolü: veteriner doğum listesinde doğan buzağı ile SAP'ye "doğan hayvan" olarak girilenler, ay ay.
  /// SAP girişleri ay sonu sayımına göre izleyen ayın ilk haftasında yapıldığından son ay "giriş sürüyor" olarak işaretlenir.
  List<Widget> _kayitKontrolu(SuruDokumu d, Map<String, double> vet) {
    final aylar = {...vet.keys, ...d.aylik.keys.where((a) => (d.aylik[a]!['dogum'] ?? 0) > 0)}.toList()..sort((a, b) => b.compareTo(a));
    if (aylar.isEmpty || vet.isEmpty) return const [];
    final bugun = DateTime.now();
    bool suruyor(String a) {
      final p = a.split('-');
      final y = int.tryParse(p[0]) ?? 0, m = int.tryParse(p.length > 1 ? p[1] : '') ?? 0;
      return bugun.isBefore(DateTime(y, m + 1, 10));
    }

    return [
      const BolumBasligi('SAP kayıt kontrolü', ikon: Icons.fact_check_outlined,
          aciklama: 'Veteriner doğum listesinde doğan buzağı ile SAP\'ye doğan hayvan olarak girilenler. Saha kayıtları SAP\'ye ay sonu '
              'sayımıyla izleyen ayın ilk haftasında girildiğinden, ayın 10\'una kadar fark olağandır. Son 4 ay gösterilir (büyüyen buzağı '
              'SAP\'te genç hayvan sınıfına geçtiğinden daha eski aylar karşılaştırılamaz).'),
      VeriTablosu(
        basliklar: const ['Ay', 'Veteriner', 'SAP', 'Fark', 'Durum'],
        ilkSutunGenislik: 90,
        satirlar: [
          for (final a in aylar.take(4))
            () {
              final ve = vet[a] ?? 0, sa = d.aylik[a]?['dogum'] ?? 0, f = sa - ve;
              return [
                _ayAdi(a),
                sayi(ve),
                sayi(sa),
                f == 0 ? '—' : (f > 0 ? '+' : '') + sayi(f),
                f == 0 ? 'Tamam' : suruyor(a) ? 'SAP girişi sürüyor' : 'Kontrol edilmeli',
              ];
            }(),
        ],
      ),
    ];
  }

  /// Kaynaklar arası mutabakat (resmî kaynak SAP): ay başı mevcut + hareketler = hesaplanan ay sonu; günlük rapor, SAP, Sürü Hareketleri
  /// ve veteriner kayıtları kalem kalem yan yana. Ayın 10'una kadar "SAP girişi sürüyor", sonrasında fark "mutabakat bekliyor".
  List<Widget> _mutabakat(SuruEnvanteri v, String c) {
    final g = v.gunluk[c] ?? const <String, Map<String, double>>{};
    final sapG = v.ciftlik(c).where((x) => x.gecmis).firstOrNull;
    final aylar = {...g.keys.where((a) => g[a]!.containsKey('son') || g[a]!.length > 1), ...?sapG?.aylik.keys}.toList()
      ..sort((a, b) => b.compareTo(a));
    final secenek = aylar.take(4).toList();
    if (secenek.isEmpty) return const [];
    final a = secenek.contains(_mutAy[c]) ? _mutAy[c]! : secenek.first;
    final p = a.split('-');
    final yil = int.parse(p[0]), ay = int.parse(p[1]);
    final ayBasi = DateTime(yil, ay, 1), aySonu = DateTime(yil, ay + 1, 0);
    String ak(DateTime t) => '${t.year}-${t.month.toString().padLeft(2, '0')}';
    final onceki = ak(DateTime(yil, ay - 1, 1));

    // SAP ay sonu / ay başı mevcut: tam o tarihteki döküm (ay sonu geçmiş envanter raporu) ya da rapor tarihi aynı günse güncel rapor.
    double? sapMevcut(DateTime t) {
      for (final x in v.ciftlik(c)) {
        if (x.tarih != null && x.tarih!.year == t.year && x.tarih!.month == t.month && x.tarih!.day == t.day) return x.toplam.toDouble();
      }
      return null;
    }

    final gm = g[a] ?? const <String, double>{}, sm = sapG?.aylik[a] ?? const <String, double>{};
    final SuruHareketleri? sh = VeriDeposu.ben.veri?.suruHareketleri;
    double? shK(bool Function(String) f) {
      if (sh == null) return null;
      var t = 0.0;
      var dolu = false;
      for (final k in sh.kalemler(c, yil)) {
        if (!f(k)) continue;
        final x = sh.deger(c, yil, ay, k);
        if (x != null) {
          t += x;
          dolu = true;
        }
      }
      return dolu ? t : null;
    }

    final gunAcilis = g[onceki]?['son'] ?? gm['ilk'];
    final kalemler = <(String, double?, double?, double?, double?)>[
      ('Ay başı mevcut', gunAcilis, sapMevcut(ayBasi.subtract(const Duration(days: 1))), null, null),
      ('Doğum', gm['dogum'] ?? 0.0, sapG == null ? null : sm['dogum'] ?? 0.0, shK((k) => k == 'DOĞUM'), v.vetDogum[c]?[a]),
      ('Giriş (alım, nakil)', (gm['giris'] ?? 0.0) + (gm['nakilGelen'] ?? 0.0), sapG == null ? null : sm['giris'] ?? 0.0,
          shK((k) => k.contains('GELEN') || k.contains('ALINAN')), null),
      ('Kesim', gm['kesim'] ?? 0.0, sapG == null ? null : sm['kesim'] ?? 0.0, shK((k) => k.contains('KESİM') || k.startsWith('KESİLEN')), null),
      ('Ölüm, imha', gm['olum'] ?? 0.0, sapG == null ? null : (sm['olum'] ?? 0.0) + (sm['imha'] ?? 0.0), shK((k) => k.startsWith('ÖLEN')), null),
      ('Çıkış (satış, nakil)', (gm['satis'] ?? 0.0) + (gm['nakilGiden'] ?? 0.0), sapG == null ? null : sm['cikis'] ?? 0.0,
          shK((k) => k.contains('GİDEN') || k.contains('SATILAN') || k.contains('GÖNDERİLEN')), null),
    ];
    double? hesap(int i) {
      final ac = i == 1 ? kalemler[0].$2 : kalemler[0].$3;
      if (ac == null) return null;
      double f(int j) => (i == 1 ? kalemler[j].$2 : kalemler[j].$3) ?? 0.0;
      return ac + f(1) + f(2) - f(3) - f(4) - f(5);
    }

    final gunHesap = hesap(1), gunSon = gm['son'], sapSon = sapMevcut(aySonu);
    final kapandi = !DateTime.now().isBefore(DateTime(yil, ay + 1, 10));
    String isaret(double? x, double? y) => x == null || y == null ? '' : (x == y ? '✓' : '⚠');
    final farkli = [
      for (final k in kalemler.skip(1)) if (k.$2 != null && k.$3 != null && k.$2 != k.$3) k.$1,
      if (gunSon != null && sapSon != null && gunSon != sapSon) 'Ay sonu mevcut',
    ];
    final durum = farkli.isEmpty
        ? (sapSon == null && !kapandi ? 'SAP girişi sürüyor' : 'Tamam')
        : (kapandi ? 'Mutabakat bekliyor: ${farkli.join(', ')}' : 'SAP girişi sürüyor (fark: ${farkli.join(', ')})');
    String n(double? x) => x == null ? '—' : sayi(x);
    return [
      const BolumBasligi('Kaynaklar arası mutabakat', ikon: Icons.rule_folder_outlined,
          aciklama: 'Resmî kaynak SAP. Günlük rapor: çiftlik günlük raporları; Sürü Hareketleri tablosu aylık ortalama mevcut yazdığından '
              'yalnızca hareketleri karşılaştırılır. Çiftlikler arası aynı gün, aynı sayıdaki giriş / çıkış nakil sayılır. ✓ günlük rapor ile SAP aynı · ⚠ farklı.'),
      Secici<String>(secenekler: secenek, secili: a, etiket: _ayAdi, degisti: (x) => setState(() => _mutAy[c] = x)),
      VeriTablosu(
        basliklar: const ['Kalem', 'Günlük rapor', 'SAP', 'Sürü Hrk.', 'Veteriner', ''],
        ilkSutunGenislik: 150,
        satirlar: [
          for (final k in kalemler) [k.$1, n(k.$2), n(k.$3), n(k.$4), n(k.$5), isaret(k.$2, k.$3)],
          ['Hesaplanan ay sonu', n(gunHesap), n(hesap(2)), '', '', ''],
          ['Ay sonu mevcut', n(gunSon), n(sapSon), '', '', isaret(gunSon, sapSon)],
        ],
      ),
      Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: BilgiKutusu(
          uyari: farkli.isNotEmpty && kapandi,
          yazi: '${_ayAdi(a)}: $durum.'
              '${gunHesap != null && gunSon != null && gunHesap != gunSon ? ' Günlük raporda hareketlerden hesaplanan ay sonu (${sayi(gunHesap)}) ile yazılan ay sonu (${sayi(gunSon)}) arasında ${sayi((gunSon - gunHesap).abs())} baş fark var.' : ''}'
              '${sapSon == null ? ' SAP ay sonu dökümü henüz yok; eklendiğinde kendiliğinden karşılaştırılır.' : ''}',
        ),
      ),
    ];
  }

  static const _aylarKisa = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
  String _ayAdi(String a) {
    final p = a.split('-');
    final m = p.length > 1 ? int.tryParse(p[1]) : null;
    return m == null || m < 1 || m > 12 ? a : '${_aylarKisa[m - 1]} ${p[0]}';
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
