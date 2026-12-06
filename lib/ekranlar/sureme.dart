import 'package:flutter/material.dart';

import '../bicim.dart';
import '../tema.dart';
import '../veri/hastalik.dart' show aylar;
import '../servis/veri_servisi.dart';
import '../veri/ciftlik_rapor.dart' show CiftlikRaporu;
import '../veri/karne_sapma.dart' show sutAyi;
import '../veri/rasyon.dart' as rs;
import '../veri/sureme.dart';
import 'gonder.dart';
import 'koordinasyon.dart';
import 'rasyon.dart' show RasyonEkran;

/// Sürü Sağlığı ve Üreme: doğum, tohumlama, gebelik muayenesi, senkronizasyon, sürü durumu,
/// aşı, gelen hayvan, hayvan satışı, süt analizi ve diğer veteriner uygulamaları.
/// Kaynak: Drive › SAĞLIK RAPORLARI veteriner uygulama dosyaları (yalnızca sayılar).
class SuremeEkran extends StatefulWidget {
  const SuremeEkran({super.key});

  @override
  State<SuremeEkran> createState() => _SuremeEkranState();
}

double _top(Iterable<SuremeSatir> l, String k) => l.fold(0.0, (s, x) => s + x.v(k));
String _s(double v) => sayi(v);
String _yuzde(double a, double b) => b <= 0 ? '—' : '%${sayi(a / b * 100, ondalik: 1)}';

Map<String, double> _grupla(Iterable<SuremeSatir> l, String Function(SuremeSatir) a, String k) {
  final m = <String, double>{};
  for (final x in l) {
    m.update(a(x), (n) => n + x.v(k), ifAbsent: () => x.v(k));
  }
  return m;
}

String _liste(Map<String, double> m, {String son = ''}) {
  final e = m.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
  return e.map((x) => '${x.key} ${_s(x.value)}$son').join(' · ');
}

/// Dönem seçimi: 0 günlük, 1 haftalık, 2 aylık, 3 yıllık (tüm sekmelere uygulanır).
class _Donem extends InheritedWidget {
  const _Donem({required this.donem, required super.child});
  final int donem;
  static int of(BuildContext c) => c.dependOnInheritedWidgetOfExactType<_Donem>()?.donem ?? 2;
  @override
  bool updateShouldNotify(_Donem old) => old.donem != donem;
}

class _SuremeEkranState extends State<SuremeEkran> {
  late final SuremeArsiv _a = SuremeArsiv.yukle();
  int _donem = 0;
  int? _yil;
  String? _ciftlik;

  List<SuremeSatir> _suz(List<SuremeSatir> l) =>
      [for (final x in l) if ((_yil == null || x.t.year == _yil) && (_ciftlik == null || x.ciftlik == _ciftlik)) x];

  @override
  Widget build(BuildContext context) {
    final a = _a;
    const sekmeler = [
      'Doğum', 'Tohumlama', 'Gebelik Muayenesi', 'Senkronizasyon', 'Sürü Durumu',
      'Aşı', 'Gelen Hayvan', 'Hayvan Satışı', 'Süt Analizi', 'Diğer Uygulamalar',
    ];
    return DefaultTabController(
      length: sekmeler.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Sürü Sağlığı ve Üreme'),
          bottom: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [for (final s in sekmeler) Tab(text: s)]),
        ),
        body: a.bosMu
            ? const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                    child: Text('Sürü sağlığı ve üreme arşivi henüz yüklenmedi. Verileri yenileyip tekrar deneyin.',
                        textAlign: TextAlign.center)))
            : Column(children: [
                _filtreler(a),
                Expanded(
                  child: _Donem(
                    donem: _donem,
                    child: TabBarView(children: [
                      for (final (i, s) in sekmeler.indexed)
                        GonderAlani(konu: 'Sürü Sağlığı ve Üreme – $s (${_donemAd[_donem]})', child: _sekme(i, a)),
                    ]),
                  ),
                ),
              ]),
      ),
    );
  }

  Widget _sekme(int i, SuremeArsiv a) => switch (i) {
        0 => _Dogum(l: _suz(a.dogum)),
        1 => _Tohumlama(l: _suz(a.tohumlama), boga: _suz(a.boga)),
        2 => _Gebelik(l: _suz(a.gebelik)),
        3 => _Senk(l: _suz(a.senk)),
        4 => _Suru(l: _ciftlik == null || _ciftlik == 'Şekersüt' ? _suz(a.suru) : const []),
        5 => _Asi(l: _suz(a.asi)),
        6 => _Gelen(l: _suz(a.gelen)),
        7 => _Satis(l: _suz(a.satis)),
        8 => _Sut(l: _suz(a.sut)),
        _ => _Diger(l: _suz(a.diger)),
      };

  Widget _filtreler(SuremeArsiv a) {
    final tum = [...a.dogum, ...a.tohumlama, ...a.gebelik, ...a.senk, ...a.asi, ...a.gelen, ...a.satis, ...a.sut, ...a.diger, ...a.suru];
    final yillar = tum.map((x) => x.t.year).toSet().toList()..sort((x, y) => y.compareTo(x));
    final cf = tum.map((x) => x.ciftlik).toSet().toList()..sort();
    Widget satir<T>(List<T?> l, T? sec, String Function(T?) ad, ValueChanged<T?> deg) => SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: [
              for (final x in l)
                Padding(
                  padding: const EdgeInsets.only(right: 6, top: 4),
                  child: ChoiceChip(
                    label: Text(ad(x)),
                    selected: sec == x,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => deg(x)),
                  ),
                ),
            ],
          ),
        );
    return Material(
      color: Renk.kart,
      child: Column(children: [
        satir<int>([null, ...yillar], _yil, (y) => y?.toString() ?? 'Tüm yıllar', (y) => _yil = y),
        satir<String>([null, ...cf], _ciftlik, (c) => c ?? 'Tüm çiftlikler', (c) => _ciftlik = c),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [for (var i = 0; i < 4; i++) ButtonSegment(value: i, label: Text(_donemAd[i]))],
              selected: {_donem},
              onSelectionChanged: (s) => setState(() => _donem = s.first),
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Divider(height: 1),
      ]),
    );
  }
}

const _donemAd = ['Günlük', 'Haftalık', 'Aylık', 'Yıllık'];
const _gunAd = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

/// Kayıtları seçilen döneme (gün, hafta, ay, yıl) göre gruplar; her dönem bir kart
/// (başlık + özet), açılınca ayrıntı. Günlük ve haftalıkta üst başlık ay/yıl, aylıkta yıl.
class _AyListe extends StatelessWidget {
  const _AyListe({
    required this.l,
    required this.ozet,
    required this.detay,
    this.not,
    this.yilOzet,
  });
  final List<SuremeSatir> l;
  final String Function(List<SuremeSatir>) ozet;
  final List<Widget> Function(List<SuremeSatir>) detay;
  final String? Function(List<SuremeSatir>)? yilOzet;
  final String? not;

  @override
  Widget build(BuildContext context) {
    final ust = <Widget>[
      if (not != null) Text(not!, style: const TextStyle(fontSize: 12, color: Renk.soluk)),
      if (not != null) const SizedBox(height: 8),
    ];
    if (l.isEmpty) {
      return ListView(padding: const EdgeInsets.all(12), children: [
        ...ust,
        const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Bu seçimde kayıt yok'))),
      ]);
    }
    final donem = _Donem.of(context);
    DateTime anahtarOf(DateTime t) => switch (donem) {
          0 => DateTime(t.year, t.month, t.day),
          1 => DateTime(t.year, t.month, t.day).subtract(Duration(days: t.weekday - 1)),
          2 => DateTime(t.year, t.month),
          _ => DateTime(t.year),
        };
    int ustAnahtar(DateTime k) => switch (donem) { 0 => k.year * 100 + k.month, 1 || 2 => k.year, _ => -1 };
    final grp = <DateTime, List<SuremeSatir>>{};
    for (final x in l) {
      grp.putIfAbsent(anahtarOf(x.t), () => []).add(x);
    }
    final anahtar = grp.keys.toList()..sort((a, b) => b.compareTo(a));
    final ogeler = <Object>[];
    int? onceki;
    for (final k in anahtar) {
      if (ustAnahtar(k) != onceki && ustAnahtar(k) >= 0) {
        onceki = ustAnahtar(k);
        ogeler.add(ustAnahtar(k));
      }
      ogeler.add(k);
    }
    String etiket(DateTime k) {
      switch (donem) {
        case 0:
          return '${k.day} ${aylar[k.month - 1]} ${k.year}, ${_gunAd[k.weekday - 1]}';
        case 1:
          final b = k.add(const Duration(days: 6));
          return '${k.day} ${aylar[k.month - 1]} – ${b.day} ${aylar[b.month - 1]} ${b.year}';
        case 2:
          return '${aylar[k.month - 1]} ${k.year}';
        default:
          return '${k.year}';
      }
    }

    List<Widget> yillikDetay(List<SuremeSatir> kl) {
      final ay = <int, List<SuremeSatir>>{};
      for (final x in kl) {
        ay.putIfAbsent(x.t.month, () => []).add(x);
      }
      final a = ay.keys.toList()..sort((x, y) => y.compareTo(x));
      return [
        for (final m in a)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 70, child: Text(aylar[m - 1], style: const TextStyle(fontWeight: FontWeight.w600))),
              Expanded(child: Text(ozet(ay[m]!..sort((x, y) => y.t.compareTo(x.t))))),
            ]),
          ),
      ];
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: ust.length + ogeler.length,
      itemBuilder: (context, i) {
        if (i < ust.length) return ust[i];
        final oo = ogeler[i - ust.length];
        if (oo is int) {
          final o = oo;
          final yl = o > 10000
              ? l.where((x) => x.t.year == o ~/ 100 && x.t.month == o % 100).toList()
              : l.where((x) => x.t.year == o).toList();
          yl.sort((a, b) => b.t.compareTo(a.t));
          final yo = (o > 10000 ? ozet : (yilOzet ?? ozet))(yl);
          return Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o > 10000 ? '${aylar[o % 100 - 1]} ${o ~/ 100}' : '$o',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(width: 10),
              if (yo != null) Expanded(child: Text(yo, style: const TextStyle(color: Renk.soluk, fontSize: 12.5))),
            ]),
          );
        }
        final k = oo as DateTime;
        final kl = grp[k]!..sort((a, b) => b.t.compareTo(a.t));
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ExpansionTile(
            title: Text(etiket(k), style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(ozet(kl), style: const TextStyle(fontSize: 12.5)),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: donem == 3 ? yillikDetay(kl) : detay(kl),
          ),
        );
      },
    );
  }
}

/// Gün bazında ayrıntı satırları: tarih · çiftlik · metin.
List<Widget> _gunluk(List<SuremeSatir> l, String Function(List<SuremeSatir>) metin, {bool ciftlikGoster = true}) {
  final g = <String, List<SuremeSatir>>{};
  for (final x in l) {
    g.putIfAbsent('${x.t.toIso8601String()}|${x.ciftlik}', () => []).add(x);
  }
  final k = g.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final a in k)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 46, child: Text(gunAy(g[a]!.first.t), style: const TextStyle(fontWeight: FontWeight.w600))),
          if (ciftlikGoster) SizedBox(width: 74, child: Text(g[a]!.first.ciftlik, style: const TextStyle(color: Renk.soluk))),
          Expanded(child: Text(metin(g[a]!))),
        ]),
      ),
  ];
}

Widget _baslik(String s) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Text(s, style: const TextStyle(fontWeight: FontWeight.w700, color: Renk.anaKoyu)),
    );

class _Dogum extends StatelessWidget {
  const _Dogum({required this.l});
  final List<SuremeSatir> l;

  static String _ozet(List<SuremeSatir> l) {
    final t = _top(l, 'dogum');
    final s = _grupla(l, (x) => x.tur, 'dogum');
    final sorunlu = (s['Müdahale/güç doğum'] ?? 0) + (s['Abort'] ?? 0) + (s['Ölü doğum'] ?? 0);
    return [
      '${_s(t)} kayıt',
      _liste(s),
      if (_top(l, 'ikiz') > 0) 'İkiz ${_s(_top(l, 'ikiz'))}',
      'Buzağı: dişi ${_s(_top(l, 'disi'))}, erkek ${_s(_top(l, 'erkek'))}${_top(l, 'olu') > 0 ? ', ölü ${_s(_top(l, 'olu'))}' : ''}',
      'Sorunlu doğum oranı ${_yuzde(sorunlu, t)}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) => _AyListe(
        l: l,
        not: 'Doğum şekli: normal, müdahale/güç doğum, günsüz, ölü doğum, abort. Şekersüt 2022–2024 kayıtları doğan buzağı '
            'listesinden alındığı için her buzağı bir kayıttır; diğer kayıtlarda her satır bir doğumdur. Sorunlu doğum oranı = '
            '(müdahale + ölü doğum + abort) / toplam.',
        ozet: _ozet,
        detay: (k) => [
          if (_grupla(k, (x) => x.alt, 'dogum').length > 1) Text('Anne: ${_liste(_grupla(k, (x) => x.alt, 'dogum'))}'),
          _baslik('Günlük'),
          ..._gunluk(k, (g) => _liste(_grupla(g, (x) => x.tur, 'dogum'))),
        ],
      );
}

class _Tohumlama extends StatelessWidget {
  const _Tohumlama({required this.l, required this.boga});
  final List<SuremeSatir> l, boga;

  static String _ozet(List<SuremeSatir> l) {
    final t = _top(l, 'adet');
    final grup = _grupla(l, (x) => x.alt.split('|').first, 'adet');
    final sira = _grupla(l, (x) => x.alt.split('|').last, 'adet')..remove('Bilinmiyor');
    final yontem = _grupla(l, (x) => x.tur, 'adet')..remove('Belirtilmemiş');
    return [
      '${_s(t)} tohumlama',
      _liste(grup..remove('Belirtilmemiş')),
      if (sira.isNotEmpty) _liste(sira),
      if (yontem.isNotEmpty) _liste(yontem),
    ].where((s) => s.isNotEmpty).join(' · ');
  }

  @override
  Widget build(BuildContext context) => _AyListe(
        l: l,
        not: 'Tohumlama sırası hayvanın kaçıncı tohumlaması olduğunu gösterir; yöntem kızgınlık gözlemi veya senkronizasyon '
            'programıdır. Aynı hayvanın aynı gün iki kez yazılan kaydı bir kez sayılır.',
        ozet: _ozet,
        detay: (k) {
          final y = k.first.t.year, a = k.first.t.month;
          final b = boga.where((x) => x.t.year == y && x.t.month == a && k.any((z) => z.ciftlik == x.ciftlik));
          return [
            if (b.isNotEmpty) ...[_baslik('Kullanılan boğa'), Text(_liste(_grupla(b, (x) => x.tur, 'adet')))],
            _baslik('Günlük'),
            ..._gunluk(k, (g) => '${_s(_top(g, 'adet'))} tohumlama · ${_liste(_grupla(g, (x) => x.alt.split('|').first, 'adet'))}'),
          ];
        },
      );
}

class _Gebelik extends StatelessWidget {
  const _Gebelik({required this.l});
  final List<SuremeSatir> l;

  static String _ozet(List<SuremeSatir> l) {
    final t = _top(l, 'adet');
    final s = _grupla(l, (x) => x.tur, 'adet');
    return ['${_s(t)} muayene', _liste(s), 'Gebelik oranı ${_yuzde(s['Gebe'] ?? 0, t)}'].join(' · ');
  }

  @override
  Widget build(BuildContext context) => _AyListe(
        l: l,
        not: 'Gebelik oranı = gebe çıkan / muayene edilen. "Boş (kist)" foliküler veya luteal kist tespit edilen boş hayvanlardır.',
        ozet: _ozet,
        detay: (k) => [
          if (_grupla(k, (x) => x.alt, 'adet').length > 1) Text('Grup: ${_liste(_grupla(k, (x) => x.alt, 'adet'))}'),
          _baslik('Günlük'),
          ..._gunluk(k, (g) => _liste(_grupla(g, (x) => x.tur, 'adet'))),
        ],
      );
}

class _Senk extends StatelessWidget {
  const _Senk({required this.l});
  final List<SuremeSatir> l;

  @override
  Widget build(BuildContext context) => _AyListe(
        l: l,
        not: 'Senkronizasyon (kızgınlık eşitleme) programları; tarih programın ilk uygulama günüdür, sayı programa alınan hayvan sayısıdır.',
        ozet: (k) => '${_s(_top(k, 'program'))} program · ${_s(_top(k, 'hayvan'))} hayvan',
        detay: (k) => _gunluk(k, (g) => '${_s(_top(g, 'hayvan'))} hayvan programa alındı'),
      );
}

class _Suru extends StatelessWidget {
  const _Suru({required this.l});
  final List<SuremeSatir> l;

  static const _alan = [
    ('sagmal', 'Sağmal'), ('bos_inek', 'Boş inek'), ('tohumlu_inek', 'Tohumlu inek'), ('gebe_inek', 'Gebe inek'),
    ('kuru_gebe', 'Kuru gebe'), ('genc_duve', 'Genç düve'), ('bos_duve', 'Boş düve'), ('uygun_duve', 'Tohuma uygun boş düve'),
    ('tohumlu_duve', 'Tohumlu düve'), ('gebe_duve', 'Gebe düve'),
  ];

  static String _durum(SuremeSatir x) =>
      [for (final (k, ad) in _alan) if (x.d.containsKey(k)) '$ad ${_s(x.v(k))}'].join(' · ');

  @override
  Widget build(BuildContext context) => _AyListe(
        l: l,
        not: 'Şekersüt İşletmesi günlük tohumlama bilgisi. Ay kartında ayın son kayıtlı günündeki sürü durumu ve ay içinde '
            'tohumlanan inek/düve toplamı yer alır.',
        ozet: (k) {
          final son = k.first;
          return '${gunAy(son.t)} itibarıyla: ${_durum(son)} · Ay içinde tohumlanan inek ${_s(_top(k, 'toh_inek'))}, düve ${_s(_top(k, 'toh_duve'))}';
        },
        yilOzet: (k) => 'Yıl içinde tohumlanan inek ${_s(_top(k, 'toh_inek'))}, düve ${_s(_top(k, 'toh_duve'))}',
        detay: (k) => [
          for (final x in k)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 46, child: Text(gunAy(x.t), style: const TextStyle(fontWeight: FontWeight.w600))),
                Expanded(
                    child: Text('${_durum(x)} · Tohumlanan inek ${_s(x.v('toh_inek'))}, düve ${_s(x.v('toh_duve'))}'
                        '${x.v('kizginlik') > 0 ? ' · Kızgınlık ${_s(x.v('kizginlik'))}' : ''}')),
              ]),
            ),
        ],
      );
}

class _Asi extends StatelessWidget {
  const _Asi({required this.l});
  final List<SuremeSatir> l;

  @override
  Widget build(BuildContext context) => _AyListe(
        l: l,
        not: 'Aşı uygulamaları: aşı adı ve uygulanan grup/bölüm. Hayvan bazında tutulan listelerde kayıt sayısı ayrıca belirtilir.',
        ozet: (k) => '${k.length} uygulama · ${k.map((x) => x.tur).toSet().take(4).join(', ')}',
        detay: (k) => _gunluk(
            k,
            (g) => g
                .map((x) => '${x.tur}${x.alt.isNotEmpty ? ' (${x.alt})' : ''}${x.v('kayit') > 1 ? ' – ${_s(x.v('kayit'))} kayıt' : ''}')
                .join('; ')),
      );
}

class _Gelen extends StatelessWidget {
  const _Gelen({required this.l});
  final List<SuremeSatir> l;

  static String _ozet(List<SuremeSatir> k) {
    final a = _top(k, 'adet'), kg = _top(k, 'kg');
    return '${_s(a)} baş · ${_liste(_grupla(k, (x) => x.tur, 'adet'))}${kg > 0 && a > 0 ? ' · ortalama ${_s(kg / a)} kg' : ''}';
  }

  @override
  Widget build(BuildContext context) => _AyListe(
        l: l,
        not: 'Çiftliğe gelen hayvanlar (adet, cins, ortalama canlı ağırlık). Geldiği yer ve araç plakası alınmaz.',
        ozet: _ozet,
        detay: (k) => _gunluk(k, _ozet),
      );
}

class _Satis extends StatelessWidget {
  const _Satis({required this.l});
  final List<SuremeSatir> l;

  static String _ozet(List<SuremeSatir> k) {
    final a = _top(k, 'adet'), kg = _top(k, 'kg'), t = _top(k, 'tutar');
    return [
      '${_s(a)} baş',
      _liste(_grupla(k, (x) => x.tur, 'adet')),
      if (t > 0) '${_s(t)} TL',
      if (kg > 0 && a > 0) 'ortalama ${_s(kg / a)} kg',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) => _AyListe(
        l: l,
        not: 'Hayvan satışları (adet, tutar, ortalama canlı ağırlık). Alıcı bilgisi alınmaz.',
        ozet: _ozet,
        detay: (k) => _gunluk(k, _ozet),
      );
}

class _Sut extends StatelessWidget {
  const _Sut({required this.l});
  final List<SuremeSatir> l;

  static const _alan = [
    ('yag', 'Yağ %', 2), ('protein', 'Protein %', 2), ('tkm', 'Kuru madde %', 2), ('ykm', 'YKM %', 2),
    ('ph', 'pH', 2), ('laktik', 'Laktik asit', 2), ('shs', 'Somatik hücre', 0), ('bakteri', 'Bakteri', 0), ('miktar', 'Süt (lt)', 0),
  ];

  static String _ort(List<SuremeSatir> k) => [
        for (final (a, ad, o) in _alan)
          if (k.any((x) => x.d.containsKey(a)))
            '$ad ${sayi(k.where((x) => x.d.containsKey(a)).fold(0.0, (s, x) => s + x.v(a)) / k.where((x) => x.d.containsKey(a)).length, ondalik: o)}',
      ].join(' · ');

  @override
  Widget build(BuildContext context) => _AyListe(
        l: l,
        not: 'Süt analiz sonuçları; ay kartında ayın ortalaması, ayrıntıda analiz günleri yer alır.',
        ozet: (k) => '${k.length} analiz · ortalama: ${_ort(k)}',
        detay: (k) => _gunluk(k, _ort),
      );
}

class _Diger extends StatelessWidget {
  const _Diger({required this.l});
  final List<SuremeSatir> l;

  @override
  Widget build(BuildContext context) => _AyListe(
        l: l,
        not: 'Tırnak bakımı, mıknatıs uygulaması ve boynuz köreltme gibi rutin veteriner uygulamaları (hayvan sayısı).',
        ozet: (k) => _liste(_grupla(k, (x) => x.tur, 'adet')),
        detay: (k) => _gunluk(k, (g) => _liste(_grupla(g, (x) => x.tur, 'adet'))),
      );
}


// ---------------------------------------------------------------------------------------------------------------------
// Sağlık ve Beslenme: rasyon grupları (yem tüketimi küpe listeleri) × SAP envanteri × veteriner kayıtları × metabolik profil.
// Sürü Sağlığı ve Üreme ekranıyla aynı düzen: yıl, çiftlik ve günlük / haftalık / aylık / yıllık seçimi.

class SaglikBeslenmeEkran extends StatefulWidget {
  const SaglikBeslenmeEkran({super.key});
  @override
  State<SaglikBeslenmeEkran> createState() => _SaglikBeslenmeState();
}

class _SbVeri {
  _SbVeri(this.r) {
    for (final t in r.tuketimler.where((t) => t.saglikVar)) {
      for (final e in t.saglikGun.entries) {
        final g = DateTime.tryParse(e.key);
        if (g != null) olay.add(SuremeSatir(g, t.ciftlik, 'olay', e.value));
      }
      final son = DateTime(t.yil, t.ay + 1, 0);
      donem.add(SuremeSatir(son, t.ciftlik, 'donem', {
        for (final d in t.donemler) ...{
          'toplam|${d.etiket}': d.toplam.toDouble(),
          if (d.beklenen.isNotEmpty) 'farkli|${d.etiket}': (d.toplam - d.uygun).toDouble(),
          for (final x in d.gruplar.entries) 'grup|${d.etiket}|${x.key}': x.value,
          if (d.beklenen.isNotEmpty) for (final b in d.beklenen) 'bek|${d.etiket}|$b': 1,
        },
      }));
      grup.add(SuremeSatir(son, t.ciftlik, 'grup', {
        for (final g in t.kupeGruplar) ...{
          'liste|${g.ad}': g.liste.toDouble(),
          'bulunan|${g.ad}': g.bulunan.toDouble(),
          'cikmis|${g.ad}': g.cikmis.toDouble(),
          'yok|${g.ad}': g.bulunamayan.toDouble(),
          'mukerrer|${g.ad}': g.mukerrer.toDouble(),
          for (final x in g.sinif.entries) 'sinif|${g.ad}|${x.key}': x.value,
        },
      }, alt: t.sapTarih));
    }
    for (final cf in r.performans.entries) {
      for (final a in cf.value.entries) {
        final p = a.key.split('-');
        if (p.length < 2) continue;
        final y = int.tryParse(p[0]), m = int.tryParse(p[1]);
        if (y == null || m == null) continue;
        performans.add(SuremeSatir(DateTime(y, m + 1, 0), cf.key, 'pf', a.value));
      }
    }
    for (final m in r.metabolik) {
      final p = m.tarih.split('.');
      if (p.length != 3) continue;
      final t = DateTime.tryParse('${p[2]}-${p[1]}-${p[0]}');
      if (t == null) continue;
      metabolik.add(SuremeSatir(t, m.ciftlik, 'mp', {
        for (final g in m.gruplar) ...{
          'n|${g.harf}': g.n.toDouble(),
          for (final q in m.referans)
            if (g.disari(q.kod) > 0) 'disari|${q.ad}|${g.harf}': g.disari(q.kod).toDouble(),
          for (final q in m.referans)
            if ((g.yuksek[q.kod] ?? 0) > 0) 'yuksek|${q.ad}|${g.harf}': g.yuksek[q.kod]!,
          for (final q in m.referans)
            if (g.ort[q.kod] != null) 'ort|${q.ad}|${g.harf}': g.ort[q.kod]!,
        },
      }, alt: m.raporNo));
      mpRapor[t] = m;
    }
  }
  final rs.Rasyonlar r;
  final olay = <SuremeSatir>[], donem = <SuremeSatir>[], grup = <SuremeSatir>[], metabolik = <SuremeSatir>[], performans = <SuremeSatir>[];
  final mpRapor = <DateTime, rs.MpRapor>{};
}

/// "tür|a|b" anahtarlarının toplamı: önek eşleşen, [parca] numaralı parçaya göre.
Map<String, double> _sbTopla(Iterable<SuremeSatir> l, String onek, int parca) {
  final m = <String, double>{};
  for (final x in l) {
    for (final e in x.d.entries) {
      if (!e.key.startsWith('$onek|')) continue;
      final p = e.key.split('|');
      if (p.length <= parca) continue;
      m.update(p[parca], (v) => v + e.value, ifAbsent: () => e.value);
    }
  }
  return m;
}

class _SaglikBeslenmeState extends State<SaglikBeslenmeEkran> {
  late Future<_SbVeri> _f = _yukle();
  int _donem = 2;
  int? _yil;
  String? _ciftlik;

  Future<_SbVeri> _yukle({String mod = 'hizli'}) async => _SbVeri(rs.Rasyonlar.json(await VeriDeposu.ben.rasyon(mod: mod)));

  List<SuremeSatir> _suz(List<SuremeSatir> l) =>
      [for (final x in l) if ((_yil == null || x.t.year == _yil) && (_ciftlik == null || x.ciftlik == _ciftlik)) x];

  static const _sekmeler = [
    'Döl Verimi', 'Geçiş Dönemi', 'Buzağı', 'Süt ve Yem', 'Hastalık', 'Doğum ve Üreme', 'Ölüm', 'Dönem Uyumu', 'Grup ve SAP', 'Metabolik Profil',
    'Bölümler Arası',
  ];

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _sekmeler.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Sağlık ve Beslenme'),
          actions: [
            IconButton(
              tooltip: 'Aylık ayrıntı, yem farkı ve sağlık haritası',
              icon: const Icon(Icons.map_outlined),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RasyonEkran(saglik: true))),
            ),
            IconButton(
              tooltip: 'Yenile',
              icon: const Icon(Icons.refresh),
              onPressed: () => setState(() => _f = _yukle(mod: 'tara')),
            ),
          ],
          bottom: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [for (final s in _sekmeler) Tab(text: s)]),
        ),
        body: FutureBuilder<_SbVeri>(
          future: _f,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (s.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('${s.error}')));
            final v = s.data!;
            if (v.olay.isEmpty && v.metabolik.isEmpty && v.performans.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                    child: Text(
                        v.r.hazirlaniyor
                            ? 'Eşleştirme sunucuda arka planda sürüyor; birkaç dakika sonra yenileyin.'
                            : 'Henüz eşleştirilmiş veri yok. Yem tüketimi dosyalarındaki grup küpe listeleri, SAP envanteri ve veteriner kayıtlarıyla eşleştirildikçe burada görünür.',
                        textAlign: TextAlign.center)),
              );
            }
            return Column(children: [
              _filtreler(v),
              if (v.r.hazirlaniyor)
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 6, 12, 0),
                  child: Text('Sunucuda yeni aylar eşleştiriliyor; birkaç dakika sonra yenileyin.', style: TextStyle(fontSize: 12, color: Renk.soluk)),
                ),
              Expanded(
                child: _Donem(
                  donem: _donem,
                  child: TabBarView(children: [
                    for (final (i, sk) in _sekmeler.indexed)
                      GonderAlani(konu: 'Sağlık ve Beslenme – $sk (${_donemAd[_donem]})', child: _sekme(i, v)),
                  ]),
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _sekme(int i, _SbVeri v) => switch (i) {
        0 => _SbDolVerimi(l: _suz(v.performans)),
        1 => _SbGecis(l: _suz(v.performans)),
        2 => _SbBuzagi(l: _suz(v.performans)),
        3 => _SbSutYem(l: [for (final t in v.r.tuketimler) if ((_yil == null || t.yil == _yil) && (_ciftlik == null || t.ciftlik == _ciftlik)) t]),
        4 => _SbHastalik(l: _suz(v.olay)),
        5 => _SbUreme(l: _suz(v.olay)),
        6 => _SbOlum(l: _suz(v.olay)),
        7 => _SbDonem(l: _suz(v.donem)),
        8 => _SbGrup(l: _suz(v.grup)),
        9 => _SbMetabolik(l: _suz(v.metabolik), raporlar: v.mpRapor),
        // Sağlık ve Veteriner, Rasyon ve Yem ve Sürü Envanteri'nin ortak değerlendirmesi (Ortak Veri Merkezi).
        _ => ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
            KoordineliPanel(key: ValueKey(_ciftlik), tur: KoordineliTur.saglik, ciftlik: _ciftlik, acik: true),
          ]),
      };

  Widget _filtreler(_SbVeri v) {
    final tum = [...v.olay, ...v.donem, ...v.metabolik, ...v.performans];
    final yillar = tum.map((x) => x.t.year).toSet().toList()..sort((x, y) => y.compareTo(x));
    final cf = tum.map((x) => x.ciftlik).where((c) => c.isNotEmpty).toSet().toList()..sort();
    Widget satir<T>(List<T?> l, T? sec, String Function(T?) ad, ValueChanged<T?> deg) => SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: [
              for (final x in l)
                Padding(
                  padding: const EdgeInsets.only(right: 6, top: 4),
                  child: ChoiceChip(
                    label: Text(ad(x)),
                    selected: sec == x,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => deg(x)),
                  ),
                ),
            ],
          ),
        );
    return Material(
      color: Renk.kart,
      child: Column(children: [
        satir<int>([null, ...yillar], _yil, (y) => y?.toString() ?? 'Tüm yıllar', (y) => _yil = y),
        satir<String>([null, ...cf], _ciftlik, (c) => c ?? 'Tüm çiftlikler', (c) => _ciftlik = c),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [for (var i = 0; i < 4; i++) ButtonSegment(value: i, label: Text(_donemAd[i]))],
              selected: {_donem},
              onSelectionChanged: (s) => setState(() => _donem = s.first),
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Divider(height: 1),
      ]),
    );
  }
}

/// "onek|ara|grup" anahtarlarında belirli grup için ara değere göre toplam (ör. vaka|Mastit|SAĞMAL → Mastit).
Map<String, double> _sbAra(Iterable<SuremeSatir> l, String onek, String grup) {
  final m = <String, double>{};
  for (final x in l) {
    for (final e in x.d.entries) {
      final p = e.key.split('|');
      if (p.length == 3 && p[0] == onek && p[2] == grup) m.update(p[1], (v) => v + e.value, ifAbsent: () => e.value);
    }
  }
  return m;
}

/// Grup → metin satırları (ayrıntı).
List<Widget> _sbGrupSatirlari(Map<String, String> m) => [
      for (final e in m.entries)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 130, child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w600))),
            Expanded(child: Text(e.value)),
          ]),
        ),
    ];

class _SbHastalik extends StatelessWidget {
  const _SbHastalik({required this.l});
  final List<SuremeSatir> l;
  @override
  Widget build(BuildContext context) {
    final v = [for (final x in l) if (x.d.keys.any((k) => k.startsWith('vaka|'))) x];
    return _AyListe(
      l: v,
      not: 'Yeni vaka sayısı: aynı hayvanda aynı hastalık grubunda son 7 günde kayıt yoksa yeni vaka sayılır (revir listeleri günlüktür). '
          'Grup, o ayın yem tüketimi dosyasındaki küpe listesidir. Kaynak: veteriner uygulama ve revir-fresh dosyaları.',
      ozet: (k) => _liste(_sbTopla(k, 'vaka', 1)),
      detay: (k) {
        final gruplar = _sbTopla(k, 'vaka', 2).keys.toList()..sort();
        return _sbGrupSatirlari({for (final g in gruplar) g: _liste(_sbAra(k, 'vaka', g))});
      },
    );
  }
}

class _SbUreme extends StatelessWidget {
  const _SbUreme({required this.l});
  final List<SuremeSatir> l;
  @override
  Widget build(BuildContext context) {
    final v = [for (final x in l) if (x.d.keys.any((k) => RegExp(r'^(dogum|toh|gebe|bos)\|').hasMatch(k))) x];
    String ozet(List<SuremeSatir> k) {
      double t(String o) => _sbTopla(k, o, 1).values.fold(0.0, (a, b) => a + b);
      final gebe = t('gebe'), bos = t('bos');
      return [
        if (t('dogum') > 0) 'Doğum ${_s(t('dogum'))}',
        if (t('toh') > 0) 'Tohumlama ${_s(t('toh'))}',
        if (gebe + bos > 0) 'Gebelik muayenesi: gebe ${_s(gebe)}, boş ${_s(bos)} (${_yuzde(gebe, gebe + bos)})',
      ].join(' · ');
    }

    return _AyListe(
      l: v,
      not: 'Doğum, tohumlama ve gebelik muayenesi sonuçları hayvanın o ay bulunduğu rasyon grubuna göre. '
          'Doğumların close-up grubundan gelmesi beklenir.',
      ozet: ozet,
      detay: (k) {
        final gr = {..._sbTopla(k, 'dogum', 1).keys, ..._sbTopla(k, 'toh', 1).keys, ..._sbTopla(k, 'gebe', 1).keys, ..._sbTopla(k, 'bos', 1).keys}.toList()..sort();
        double t(String o, String g) => k.fold(0.0, (a, x) => a + x.v('$o|$g'));
        return _sbGrupSatirlari({
          for (final g in gr)
            g: [
              if (t('dogum', g) > 0) 'doğum ${_s(t('dogum', g))}',
              if (t('toh', g) > 0) 'tohumlama ${_s(t('toh', g))}',
              if (t('gebe', g) + t('bos', g) > 0) 'gebe ${_s(t('gebe', g))} / boş ${_s(t('bos', g))} (${_yuzde(t('gebe', g), t('gebe', g) + t('bos', g))})',
            ].join(' · '),
        });
      },
    );
  }
}

class _SbOlum extends StatelessWidget {
  const _SbOlum({required this.l});
  final List<SuremeSatir> l;
  @override
  Widget build(BuildContext context) {
    final v = [for (final x in l) if (x.d.keys.any((k) => k.startsWith('olum|'))) x];
    return _AyListe(
      l: v,
      not: 'Ölümler, ölüm kaydındaki sebep / otopsi sonucuna göre gruplanır; grup, hayvanın o ayki rasyon grubudur.',
      ozet: (k) => _liste(_sbTopla(k, 'olum', 1)),
      detay: (k) => _sbGrupSatirlari({for (final e in _sbTopla(k, 'olum', 2).entries) e.key: '${_s(e.value)} baş'}),
    );
  }
}

class _SbDonem extends StatelessWidget {
  const _SbDonem({required this.l});
  final List<SuremeSatir> l;
  @override
  Widget build(BuildContext context) {
    String ozet(List<SuremeSatir> k) {
      final son = (k..sort((a, b) => b.t.compareTo(a.t))).first;
      final top = _sbTopla([son], 'toplam', 1), fark = _sbTopla([son], 'farkli', 1);
      return [for (final e in top.entries) '${e.key} ${_s(e.value)}${(fark[e.key] ?? 0) > 0 ? ' (${_s(fark[e.key]!)} farklı grupta)' : ''}'].join(' · ');
    }

    return _AyListe(
      l: l,
      not: 'Ay sonu ölçümü: her hayvanın ay sonundaki dönemi (taze, sağmal, kuru, close-up, doğuma yakın gebe düve) veteriner '
          'kayıtlarından hesaplanır ve bulunduğu rasyon grubuyla karşılaştırılır. Günlük ve haftalık görünümde ay sonu tarihinde görünür; '
          'yıllık görünümde ay ay listelenir.',
      ozet: ozet,
      detay: (k) {
        final son = k.first;
        final top = _sbTopla([son], 'toplam', 1);
        return _sbGrupSatirlari({
          for (final d in top.keys)
            d: [
              for (final e in son.d.entries)
                if (e.key.startsWith('grup|$d|'))
                  '${e.key.split('|')[2]} ${_s(e.value)}${son.v('bek|$d|${e.key.split('|')[2]}') > 0 ? ' ✓' : ''}',
            ].join(' · '),
        })
          ..add(const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('✓ olması gereken grup. Yem farkı ve harita için sağ üstteki harita simgesi.', style: TextStyle(fontSize: 12, color: Renk.soluk))));
      },
    );
  }
}

class _SbGrup extends StatelessWidget {
  const _SbGrup({required this.l});
  final List<SuremeSatir> l;
  @override
  Widget build(BuildContext context) {
    String ozet(List<SuremeSatir> k) {
      final son = (k..sort((a, b) => b.t.compareTo(a.t))).first;
      double t(String o) => _sbTopla([son], o, 1).values.fold(0.0, (a, b) => a + b);
      return 'Listelerde ${_s(t('liste'))} küpe · SAP\'te aktif ${_s(t('bulunan'))}'
          '${t('cikmis') > 0 ? ' · çıkışı yapılmış ${_s(t('cikmis'))}' : ''}${t('yok') > 0 ? ' · SAP\'te yok ${_s(t('yok'))}' : ''}'
          '${t('mukerrer') > 0 ? ' · mükerrer ${_s(t('mukerrer'))}' : ''}${son.alt.isEmpty ? ' · SAP dökümü yok' : ''}';
    }

    return _AyListe(
      l: l,
      not: 'Yem tüketimi dosyasındaki grup küpe listeleri ay sonu SAP envanter dökümüyle eşleştirilir; her grubun SAP kategori, cinsiyet, '
          'menşei ve ırk dağılımı. SAP dişileri yaşa göre sınıflar: 0–6 ay buzağı, 6–12 ay dişi dana, 12–24 ay düve.',
      ozet: ozet,
      detay: (k) {
        final son = k.first;
        final gruplar = _sbTopla([son], 'liste', 1);
        return _sbGrupSatirlari({
          for (final g in gruplar.keys)
            '$g (${_s(gruplar[g]!)})': [
              for (final e in son.d.entries)
                if (e.key.startsWith('sinif|$g|')) '${rs.ytSinifAdi(e.key.substring('sinif|$g|'.length))} ${_s(e.value)}',
              if (son.v('cikmis|$g') > 0) 'çıkışı yapılmış ${_s(son.v('cikmis|$g'))}',
              if (son.v('yok|$g') > 0) 'SAP\'te yok ${_s(son.v('yok|$g'))}',
            ].join(' · '),
        });
      },
    );
  }
}

class _SbMetabolik extends StatelessWidget {
  const _SbMetabolik({required this.l, required this.raporlar});
  final List<SuremeSatir> l;
  final Map<DateTime, rs.MpRapor> raporlar;
  @override
  Widget build(BuildContext context) {
    String ozet(List<SuremeSatir> k) {
      final gruplar = _sbTopla(k, 'n', 1);
      return [
        for (final g in gruplar.keys)
          '${rs.mpGrupAdi(g)}: ${_liste(_sbAra(k, 'disari', g), son: ' aralık dışı').ifEmpty('tüm değerler aralıkta')}',
      ].join(' · ');
    }

    return _AyListe(
      l: l,
      not: 'Laboratuvar metabolik profil raporları (kan serumu). Referans aralıkları raporun kendisinden. Sonuç grup bazında okunur: '
          'grup numune kodunun sonundaki harften okunur: K, O, B = sağmal grubundan küçük, orta ve büyük cüsseli; harfsiz numuneler '
          'gebe grup. Numune ve hayvan numaraları saklanmaz.',
      ozet: ozet,
      detay: (k) => [
        for (final x in k)
          if (raporlar[x.t] case final m?)
            for (final g in m.gruplar) ...[
              _baslik('${g.ad} (${g.n} numune)'),
              for (final q in m.referans)
                if (g.ort[q.kod] != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      SizedBox(width: 110, child: Text(q.ad)),
                      SizedBox(width: 70, child: Text(sayi(g.ort[q.kod], ondalik: 2))),
                      Expanded(
                          child: Text(
                              '${q.aralik} ${q.birim}${g.disari(q.kod) > 0 ? '   ${(g.yuksek[q.kod] ?? 0) > 0 ? '▲' : '▼'} ${g.disari(q.kod)}/${(g.olculen[q.kod] ?? g.n).toInt()}' : ''}',
                              style: TextStyle(color: g.disari(q.kod) > 0 ? Renk.kirmizi : Renk.soluk))),
                    ]),
                  ),
            ],
      ],
    );
  }
}

extension on String {
  String ifEmpty(String y) => isEmpty ? y : this;
}


// ---- Performans göstergeleri: değer, hedef ve kaynak yan yana ----

double _sbT(Iterable<SuremeSatir> l, String k) => l.fold(0.0, (t, x) => t + x.v(k));

/// Gösterge satırı: ad, değer, hedef, durum (iyi / izle / alarm).
class _SbGosterge {
  const _SbGosterge(this.ad, this.deger, this.birim, {this.hedef = '', this.iyi, this.alarm, this.n = 0, this.ondalik = 0, this.yuksekIyi = false});
  final String ad, birim, hedef;
  final double? deger, iyi, alarm;
  final int n, ondalik;
  final bool yuksekIyi;

  /// 1 = hedefte, 0 = izlenmeli, -1 = alarm, null = hedef yok.
  int? get durum {
    final d = deger;
    if (d == null || iyi == null) return null;
    bool gecti(double e) => yuksekIyi ? d >= e : d <= e;
    if (gecti(iyi!)) return 1;
    if (alarm != null && !gecti(alarm!)) return -1;
    return 0;
  }

  String get metin => deger == null ? '—' : '${sayi(deger, ondalik: ondalik)}$birim';
}

String _sbOzet(List<_SbGosterge> l) => [
      for (final g in l)
        if (g.deger != null) '${g.ad} ${g.metin}${switch (g.durum) { 1 => ' ✓', -1 => ' ⚠', 0 => ' ·', _ => '' }}',
    ].join(' · ');

List<Widget> _sbDetay(List<_SbGosterge> l) => [
      for (final g in l)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 150, child: Text(g.ad, style: const TextStyle(fontWeight: FontWeight.w600))),
            SizedBox(
              width: 90,
              child: Text(g.metin,
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: switch (g.durum) { 1 => Renk.yesil, -1 => Renk.kirmizi, 0 => Renk.amber, _ => Renk.yazi })),
            ),
            Expanded(child: Text([if (g.hedef.isNotEmpty) 'Hedef ${g.hedef}', if (g.n > 0) '${g.n} kayıt'].join(' · '),
                style: const TextStyle(fontSize: 12, color: Renk.soluk))),
          ]),
        ),
    ];

double? _ort(Iterable<SuremeSatir> l, String k, [double bol = 1]) {
  final n = _sbT(l, '${k}_n');
  return n == 0 ? null : _sbT(l, '${k}_t') / n / bol;
}

double? _oran(double pay, double payda) => payda == 0 ? null : pay / payda * 100;

class _SbDolVerimi extends StatelessWidget {
  const _SbDolVerimi({required this.l});
  final List<SuremeSatir> l;

  static List<_SbGosterge> gostergeler(List<SuremeSatir> k) => [
        _SbGosterge('Servis periyodu (açık gün)', _ort(k, 'sp'), ' gün', hedef: '115–125 gün', iyi: 125, alarm: 160, n: _sbT(k, 'sp_n').toInt()),
        _SbGosterge('Buzağılama aralığı', _ort(k, 'ba', 30.4), ' ay', hedef: '13,0–13,3 ay', iyi: 13.3, alarm: 14.5, n: _sbT(k, 'ba_n').toInt(), ondalik: 1),
        _SbGosterge('Doğum – ilk tohumlama', _ort(k, 'itg'), ' gün', hedef: 'ortalama 75 gün', iyi: 75, alarm: 100, n: _sbT(k, 'itg_n').toInt()),
        _SbGosterge('İlk tohumlamada gebelik', _oran(_sbT(k, 'ilk_g'), _sbT(k, 'ilk_n')), ' %', hedef: '%45 üzeri', iyi: 45, alarm: 30,
            n: _sbT(k, 'ilk_n').toInt(), yuksekIyi: true),
        _SbGosterge('Gebelik başına tohumlama', _ort(k, 'gbt'), '', hedef: '1,8 altı', iyi: 1.8, alarm: 2.5, n: _sbT(k, 'gbt_n').toInt(), ondalik: 2),
        _SbGosterge('İlk buzağılama yaşı', _ort(k, 'iby'), ' ay', hedef: '22–24 ay', iyi: 24, alarm: 27.5, n: _sbT(k, 'iby_n').toInt(), ondalik: 1),
      ];

  @override
  Widget build(BuildContext context) => _AyListe(
        l: [for (final x in l) if (x.v('toh') > 0 || x.v('dogum') > 0) x],
        not: 'Döl verimi göstergeleri veteriner kayıtlarındaki doğum, tohumlama ve gebelik muayenesi tarihlerinden hayvan hayvan hesaplanır. '
            'Hedefler: Türk literatürü (Gökçe 2013; servis periyodu 115–125 gün, buzağılama aralığı 13,0–13,3 ay, ilk tohumlamada gebelik %45 üzeri, '
            'gebelik başına tohumlama 1,8 altı, ilk buzağılama yaşı 22–24 ay). Alarm eşikleri: Kentucky Üniversitesi müdahale düzeyleri '
            '(açık gün 160, buzağılama aralığı 14,5 ay, ilk tohumlama 100 gün, ilk tohumlamada gebelik %30) ve AHDB (ilk buzağılama 27,5 ay). '
            'Bir tohumlamanın sonucu, sonraki tohumlamadan önceki gebelik muayenesinden ya da 260–295 gün sonraki doğumdan bulunur; son 2–3 ayın '
            'tohumlamalarının sonucu henüz belli değildir. İlk buzağılama yaşı yalnızca doğum listesinde düvenin kendi doğum tarihi yazılıysa hesaplanır. '
            '21 günlük gebelik oranı hesaplanmıyor: sürüden çıkışlar (satış) veteriner kayıtlarında tam olmadığı için uygun inek sayısı bilinmiyor. '
            '✓ hedefte · ⚠ alarm eşiğinin ötesinde.',
        ozet: (k) => _sbOzet(gostergeler(k)),
        detay: (k) => _sbDetay(gostergeler(k)),
      );
}

class _SbGecis extends StatelessWidget {
  const _SbGecis({required this.l});
  final List<SuremeSatir> l;

  static List<_SbGosterge> gostergeler(List<SuremeSatir> k) {
    final d = _sbT(k, 'dogum');
    _SbGosterge g(String ad, String kod, {double? iyi, double? alarm, String hedef = ''}) =>
        _SbGosterge(ad, _oran(_sbT(k, 'gc_$kod'), d), ' %', hedef: hedef, iyi: iyi, alarm: alarm, n: _sbT(k, 'gc_$kod').toInt(), ondalik: 1);
    return [
      g('Son atılmaması (retensiyo)', 'retensiyo', iyi: 8, alarm: 10, hedef: '%8 altı (alarm %10)'),
      g('Süt humması', 'humma', iyi: 2, alarm: 5, hedef: '%2 altı (alarm %5)'),
      g('Şirden deplasmanı', 'abomazum', iyi: 3, alarm: 6, hedef: '%3 altı (alarm %6)'),
      g('Metrit', 'metrit'),
      g('Ketozis', 'ketoz'),
      g('Mastit (ilk 30 gün)', 'mastit'),
    ];
  }

  @override
  Widget build(BuildContext context) => _AyListe(
        l: [for (final x in l) if (x.v('dogum') > 0) x],
        not: 'Doğumdan sonraki 30 gün içinde görülen bozuklukların doğum sayısına oranı (her doğumda her bozukluk bir kez). Hedef ve alarm '
            'eşikleri: Cornell Üniversitesi geçiş dönemi ölçütleri (şirden deplasmanı %3 / %6, süt humması %2 / %5, son atılmaması %8 / %10). '
            'Metrit, ketozis ve mastit için aynı kaynakta eşik yok; oran gösterilir. Teşhis, veteriner ve revir kayıtlarındaki yazıdan çıkarılır. '
            'Ayın son 30 gününde doğuranların izleme süresi henüz dolmamıştır.',
        ozet: (k) => 'Doğum ${_s(_sbT(k, 'dogum'))} · ${_sbOzet(gostergeler(k))}',
        detay: (k) => _sbDetay(gostergeler(k)),
      );
}

class _SbBuzagi extends StatelessWidget {
  const _SbBuzagi({required this.l});
  final List<SuremeSatir> l;

  static List<_SbGosterge> gostergeler(List<SuremeSatir> k) {
    final dogan = _sbT(k, 'buzDogan');
    return [
      _SbGosterge('Doğan buzağı', dogan == 0 ? null : dogan, ''),
      _SbGosterge('Tedavi gören buzağı', _sbT(k, 'buzHasta'), ''),
      _SbGosterge('Ölen buzağı', _sbT(k, 'buzOlum'), ''),
      _SbGosterge('Hastalanma (tedavi / doğan)', _oran(_sbT(k, 'buzHasta'), dogan), ' %', hedef: '%25 altı', iyi: 25, ondalik: 1),
      _SbGosterge('Ölüm (ölen / doğan)', _oran(_sbT(k, 'buzOlum'), dogan), ' %', hedef: '%5 altı', iyi: 5, ondalik: 1),
    ];
  }

  @override
  Widget build(BuildContext context) => _AyListe(
        l: [for (final x in l) if (x.v('buzDogan') > 0 || x.v('buzHasta') > 0 || x.v('buzOlum') > 0) x],
        not: 'Doğan buzağı: doğum listesinde küpesi yazılan buzağılar. Tedavi gören: buzağılık tedavi kayıtları ile iglo / kulübe / buzağı '
            'grubundaki tedaviler (her buzağı ilk tedavi gördüğü ayda bir kez; dönem toplamı tedavi gören farklı buzağı sayısıdır). Ölen: ölüm listesinde buzağı grubu ya da 6 aydan küçük hayvanlar. Hedefler: '
            'Amerikan Buzağı ve Düve Derneği (DCHA) sütten kesime kadar hastalanma %25, ölüm %5. Oranlar aynı dönemde doğan buzağıya bölünür '
            '(yaklaşık; aynı buzağıların izlenmesi değildir).',
        ozet: (k) => _sbOzet(gostergeler(k)),
        detay: (k) => _sbDetay(gostergeler(k)),
      );
}

/// Süt ve yem: süt geliri ile laktasyondaki grupların yem maliyeti (inek başına günlük süt gelirinden yem maliyeti farkı).
class _SbSutYem extends StatefulWidget {
  const _SbSutYem({required this.l});
  final List<rs.RsOzet> l;
  @override
  State<_SbSutYem> createState() => _SbSutYemState();
}

class _SbSutYemState extends State<_SbSutYem> {
  static Future<CiftlikRaporu?>? _muh;

  @override
  void initState() {
    super.initState();
    _muh ??= CiftlikRaporu.yukle().then<CiftlikRaporu?>((r) => r).catchError((Object _) => null);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<CiftlikRaporu?>(
        future: _muh,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final r = s.data, v = VeriDeposu.ben.veri, tam = v?.ciftlikRaporTam;
          if (r == null || v == null || tam == null) {
            return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Muhasebe verisi yüklenemedi.')));
          }
          final satirlar = <SuremeSatir>[];
          for (final t in widget.l) {
            if (t.sagmalBas <= 0) continue;
            final f = rs.muhasebeFiyatlari(tam, t.ciftlik, t.yil, t.ay);
            final yemTl = t.sagmalKg.entries.fold(0.0, (a, e) => a + e.value * (f[e.key]?.fiyat ?? 0));
            final fiyatsizKg = t.sagmalKg.entries.where((e) => f[e.key] == null).fold(0.0, (a, e) => a + e.value);
            final sut = sutAyi(r, v.suruHareketleri, t.ciftlik, t.yil, t.ay);
            if (sut.litre == null || sut.fiyat == null || sut.sagmal == null || yemTl == 0) continue;
            final gun = DateTime(t.yil, t.ay + 1, 0).day.toDouble();
            satirlar.add(SuremeSatir(DateTime(t.yil, t.ay + 1, 0), t.ciftlik, 'sy', {
              'litre': sut.litre!,
              'gelir': sut.litre! * sut.fiyat!,
              'yem': yemTl,
              'sagmalGun': sut.sagmal! * gun,
              'fiyatsizKg': fiyatsizKg,
            }));
          }
          List<_SbGosterge> g(List<SuremeSatir> k) {
            final lt = _sbT(k, 'litre'), gelir = _sbT(k, 'gelir'), yem = _sbT(k, 'yem'), sg = _sbT(k, 'sagmalGun');
            return [
              _SbGosterge('Süt verimi', sg == 0 ? null : lt / sg, ' L/inek/gün', ondalik: 1),
              _SbGosterge('Süt geliri', sg == 0 ? null : gelir / sg, ' ₺/inek/gün', ondalik: 1),
              _SbGosterge('Yem maliyeti', sg == 0 ? null : yem / sg, ' ₺/inek/gün', ondalik: 1),
              _SbGosterge('Süt geliri − yem', sg == 0 ? null : (gelir - yem) / sg, ' ₺/inek/gün', ondalik: 1),
              _SbGosterge('Litre başına yem maliyeti', lt == 0 ? null : yem / lt, ' ₺/L', ondalik: 2),
              _SbGosterge('Yemin süt gelirine oranı', _oran(yem, gelir), ' %', hedef: '%60 ve altı', iyi: 60, ondalik: 1),
            ];
          }

          return _AyListe(
            l: satirlar,
            not: 'Süt üretimi ve satış fiyatı: muhasebe (Çiftlik Raporları); sağmal sayısı: Sürü Hareketleri; yem: yem tüketimi dosyasında '
                'laktasyondaki grupların (yüksek / orta verim, sağmal, taze; kuru ve close-up hariç) tüketimi × muhasebe birim fiyatı. '
                'İnek başına değerler sağmal inek-gününe bölünür. "Süt geliri − yem" sektörde kullanılan yem sonrası süt geliridir (IOFC). '
                'Referans: toplam yem maliyetinin brüt gelirin %60\'ını aşmaması önerilir (ABD süt işletmesi kıyaslamaları). Aylık ölçümdür.',
            ozet: (k) => _sbOzet(g(k)),
            detay: (k) => [
              ..._sbDetay(g(k)),
              if (_sbT(k, 'fiyatsizKg') > 0)
                Text('Muhasebede fiyatı bulunamayan ${_s(_sbT(k, 'fiyatsizKg'))} kg hammadde maliyete katılmadı.',
                    style: const TextStyle(fontSize: 12, color: Renk.soluk)),
            ],
          );
        },
      );
}
