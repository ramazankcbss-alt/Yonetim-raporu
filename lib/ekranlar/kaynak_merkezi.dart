/// Kaynak Merkezi: Drive'daki bütün dosyaların uygulamadaki durumu; işlenmemiş dosyaları "Sisteme dahil et" ile
/// tamamen okuma ve genel analiz. Yalnızca sahibine özeldir.
import 'package:flutter/material.dart';

import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/kaynak_merkezi.dart';
import 'bilesenler.dart';

class KaynakMerkeziEkran extends StatefulWidget {
  const KaynakMerkeziEkran({super.key});
  @override
  State<KaynakMerkeziEkran> createState() => _KaynakMerkeziEkranState();
}

class _KaynakMerkeziEkranState extends State<KaynakMerkeziEkran> {
  late Future<KmListe> _f = _yukle();
  String _durum = 'islenmedi', _ara = '';
  final Set<String> _isleniyor = {};

  /// Bu oturumda sisteme alınan dosyalar: liste yenilenmeden önce de bulunduğu süzgeçten hemen çıkar.
  final Set<String> _alinan = {};
  final Set<String> _cikarilan = {};

  Future<void> _cikar(KmDosya d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sistemden çıkar'),
        content: Text('"${d.ad}" dosyasından alınan bütün bilgiler sistemden kaldırılacak ve dosya otomatik olarak yeniden alınmayacak. '
            'Drive\'daki asıl dosyaya dokunulmaz.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Çıkar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final j = await VeriDeposu.ben.kmCikar(d.id);
      _cikarilan.add(d.id);
      _alinan.remove(d.id);
      if (mounted) bildir(context, '${j['mesaj']}');
      _yenile();
    } catch (e) {
      if (mounted) bildir(context, '$e');
    }
  }

  Future<KmListe> _yukle() async => KmListe.json(await VeriDeposu.ben.kmListe());

  void _yenile() => setState(() => _f = _yukle());

  Future<void> _tara({bool yeniden = false}) async {
    try {
      final j = await VeriDeposu.ben.kmTara(yeniden: yeniden);
      if (mounted) bildir(context, '${j['mesaj'] ?? 'Tarama başladı.'}');
      _yenile();
    } catch (e) {
      if (mounted) bildir(context, '$e');
    }
  }

  Future<void> _dahilEt(KmDosya d) async {
    setState(() => _isleniyor.add(d.id));
    try {
      final j = await VeriDeposu.ben.kmDahilEt(d.id);
      _alinan.add(d.id);
      if (mounted) bildir(context, '${d.ad}: ${j['mesaj'] ?? 'Sisteme dahil edildi.'}');
      _yenile();
    } catch (e) {
      if (mounted) bildir(context, '$e');
    } finally {
      if (mounted) setState(() => _isleniyor.remove(d.id));
    }
  }

  Future<void> _tumunuDahilEt(List<KmDosya> l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Tümünü dahil et'),
        content: Text('${l.length} dosya sırayla okunacak. Büyük dosyalarda uzun sürebilir; ekranı açık tutun.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Başlat')),
        ],
      ),
    );
    if (ok != true) return;
    for (final d in l) {
      if (!mounted) return;
      await _dahilEt(d);
    }
  }

  Color _renk(String durum) => switch (durum) {
        'kullaniliyor' => const Color(0xFF0F6E56),
        'dahil' => const Color(0xFF185FA5),
        'guncellenmis' => const Color(0xFF854F0B),
        'envanterde' => const Color(0xFFA8622B),
        'kvkk' => const Color(0xFF5F5E5A),
        'kopya' || 'uretilen' => const Color(0xFF534AB7),
        'desteklenmiyor' || 'kapsamdisi' => const Color(0xFF888780),
        'bugun' => const Color(0xFF0C447C),
        'haric' => const Color(0xFF993556),
        _ => const Color(0xFFA32D2D),
      };

  IconData _ikon(KmDosya d) => switch (d.turAdi) {
        'E-Tablo' || 'Excel' || 'CSV' => Icons.table_chart_outlined,
        'PDF' => Icons.picture_as_pdf_outlined,
        'Görsel' => Icons.image_outlined,
        'Belge' => Icons.description_outlined,
        _ => Icons.insert_drive_file_outlined,
      };

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Kaynak Merkezi'), actions: [
          IconButton(tooltip: 'Drive\'ı yeniden tara', onPressed: () => _tara(yeniden: true), icon: const Icon(Icons.travel_explore)),
          IconButton(tooltip: 'Yenile', onPressed: _yenile, icon: const Icon(Icons.refresh)),
        ]),
        body: FutureBuilder<KmListe>(
          future: _f,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (s.hasError) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('${s.error}', textAlign: TextAlign.center)));
            final v = s.data!;
            if (!v.hazir) {
              return ListView(padding: const EdgeInsets.all(20), children: [
                Text(v.taraniyor ? 'Drive taranıyor; birkaç dakika sonra yenileyin.' : 'Drive henüz taranmadı.',
                    style: const TextStyle(fontSize: 15)),
                const SizedBox(height: 12),
                if (!v.taraniyor) FilledButton.icon(onPressed: () => _tara(yeniden: true), icon: const Icon(Icons.travel_explore), label: const Text('Drive\'ı tara')),
              ]);
            }
            final say = <String, int>{};
            for (final d in v.dosyalar) {
              final x = _cikarilan.contains(d.id) ? 'haric' : _alinan.contains(d.id) ? 'dahil' : d.durum;
              say[x] = (say[x] ?? 0) + 1;
              if (_alinan.contains(d.id) || d.bugunAlindi) say['bugun'] = (say['bugun'] ?? 0) + 1;
            }
            final ara = _ara.toLowerCase();
            final l = v.dosyalar
                .map((d) => _cikarilan.contains(d.id) && d.durum == 'dahil'
                    ? KmDosya(id: d.id, ad: d.ad, tur: d.tur, klasor: d.klasor, guncelleme: d.guncelleme, boyut: d.boyut, durum: 'haric', konu: d.konu)
                    : _alinan.contains(d.id) && d.durum != 'dahil'
                        ? KmDosya(
                            id: d.id, ad: d.ad, tur: d.tur, klasor: d.klasor, guncelleme: d.guncelleme, boyut: d.boyut, durum: 'dahil', konu: d.konu, dahilTarih: DateTime.now())
                        : d)
                .where((d) => (_durum == 'hepsi' || (_durum == 'bugun' ? d.bugunAlindi : d.durum == _durum)) && (ara.isEmpty || '${d.ad} ${d.klasor} ${d.konu}'.toLowerCase().contains(ara)))
                .toList()
              ..sort((a, b) => (b.guncelleme ?? DateTime(2000)).compareTo(a.guncelleme ?? DateTime(2000)));
            final dahilEdilecek = l.where((d) => d.dahilEdilebilir && d.durum != 'okunamadi' && d.okunabilir && !_isleniyor.contains(d.id)).toList();
            return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 30), children: [
              GrupKarti(baslik: 'Drive dosyaları (${v.dosyalar.length})', ikon: Icons.folder_special_outlined, palet: GrupPaleti.mavi, ogeler: [
                for (final e in const ['bugun', 'islenmedi', 'guncellenmis', 'envanterde', 'okunamadi', 'dahil', 'kullaniliyor', 'kopya', 'uretilen', 'kapsamdisi', 'haric', 'kvkk'])
                  MenuIkonu(e == 'bugun' ? 'Bugün eklenenler' : kmDurumAdlari[e]!, _durumIkon(e), _renk(e), () => setState(() => _durum = e), rozet: () => '${say[e] ?? 0}'),
              ]),
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: SwitchListTile(
                  value: v.otoAcik,
                  onChanged: (x) async {
                    try {
                      final j = await VeriDeposu.ben.kmOto(x);
                      if (context.mounted) bildir(context, '${j['mesaj']}');
                      _yenile();
                    } catch (e) {
                      if (context.mounted) bildir(context, '$e');
                    }
                  },
                  title: const Text('Otomatik dahil etme', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(v.otoSon == null
                      ? 'Her sabahki taramadan sonra yeni ve güncellenen bütün dosyalar kendiliğinden sisteme alınır.'
                      : 'Son çalışma: ${v.otoSon!.toLocal().day.toString().padLeft(2, '0')}.${v.otoSon!.toLocal().month.toString().padLeft(2, '0')} '
                          '${v.otoSon!.toLocal().hour.toString().padLeft(2, '0')}:${v.otoSon!.toLocal().minute.toString().padLeft(2, '0')} · '
                          '${v.otoAlinan} dosya alındı${v.otoHatali > 0 ? ', ${v.otoHatali} okunamadı' : ''}${v.otoKalan > 0 ? ', ${v.otoKalan} sırada (sürüyor)' : ''}'),
                ),
              ),
              if (v.taraniyor) const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Tarama arka planda sürüyor; liste tamamlanınca güncellenir.', style: TextStyle(color: Renk.soluk))),
              TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Dosya, klasör ya da konu ara', border: OutlineInputBorder()),
                onChanged: (t) => setState(() => _ara = t),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [
                for (final e in ['hepsi', 'bugun', ...kmDurumAdlari.keys])
                  ChoiceChip(
                    label: Text(e == 'hepsi' ? 'Hepsi' : e == 'bugun' ? 'Bugün eklenenler' : kmDurumAdlari[e]!),
                    selected: _durum == e,
                    onSelected: (_) => setState(() => _durum = e),
                  ),
              ]),
              const SizedBox(height: 8),
              if (dahilEdilecek.length > 1)
                OutlinedButton.icon(
                    onPressed: () => _tumunuDahilEt(dahilEdilecek),
                    icon: const Icon(Icons.playlist_add_check),
                    label: Text('Listedeki ${dahilEdilecek.length} dosyayı sisteme dahil et')),
              const SizedBox(height: 6),
              if (l.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Bu durumda dosya yok.', style: TextStyle(color: Renk.soluk))),
              for (final d in l.take(400))
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Icon(_ikon(d), color: _renk(d.durum)),
                    title: Text(d.ad, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        '${d.klasor}\n${d.turAdi} · ${d.konu} · ${kmDurumAdlari[d.durum] ?? d.durum}${d.kullanim.isEmpty ? '' : ' · ${d.kullanim}'}'
                        '${d.hata.isEmpty ? '' : '\nOkunamadı: ${d.hata}'}',
                        maxLines: 5,
                        style: const TextStyle(fontSize: 12)),
                    isThreeLine: true,
                    trailing: _isleniyor.contains(d.id)
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                        : _durum == 'bugun'
                            ? IconButton(tooltip: 'Sistemden çıkar', icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFA32D2D)), onPressed: () => _cikar(d))
                        : d.durum == 'dahil' || d.durum == 'guncellenmis'
                            ? IconButton(
                                tooltip: d.durum == 'guncellenmis' ? 'Yeniden dahil et' : 'İçeriği aç',
                                icon: Icon(d.durum == 'guncellenmis' ? Icons.sync : Icons.chevron_right),
                                onPressed: () => d.durum == 'guncellenmis' ? _dahilEt(d) : _ac(d))
                            : d.dahilEdilebilir && d.okunabilir
                                ? FilledButton.tonal(onPressed: () => _dahilEt(d), child: const Text('Dahil et'))
                                : null,
                    onTap: d.durum == 'dahil' || d.durum == 'guncellenmis' ? () => _ac(d) : null,
                  ),
                ),
              if (l.length > 400) Text('İlk 400 dosya gösteriliyor; aramayla daraltın (${l.length} dosya).', style: const TextStyle(color: Renk.soluk)),
              const SizedBox(height: 8),
              const Text(
                  'Kapsam: yalnızca Excel ve E-Tablolar işlenir; PDF, fotoğraf, belge ve teklif / sipariş dosyaları sisteme alınmaz.\n'
                  'KVKK: Kişi bilgisi sayfaları okunmaz; ad soyad, TC, telefon, IBAN, plaka, adres, e-posta, küpe / hayvan numarası ve kişi bazında '
                  'ücretler maskelenir. Adı kişisel dosya olduğunu gösteren dosyalar (personel, bordro, özlük…) dahil edilemez.',
                  style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
            ]);
          },
        ),
      );

  IconData _durumIkon(String e) => switch (e) {
        'islenmedi' => Icons.pending_outlined,
        'guncellenmis' => Icons.sync_problem,
        'envanterde' => Icons.visibility_outlined,
        'dahil' => Icons.download_done,
        'kullaniliyor' => Icons.check_circle_outline,
        'kopya' => Icons.copy_all_outlined,
        'bugun' => Icons.today_outlined,
        'haric' => Icons.remove_circle_outline,
        'okunamadi' => Icons.error_outline,
        'desteklenmiyor' || 'kapsamdisi' => Icons.block,
        'uretilen' => Icons.settings_suggest_outlined,
        _ => Icons.lock_outline,
      };

  void _ac(KmDosya d) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _IcerikEkran(d: d, cikarildi: _yenile)));
}

class _IcerikEkran extends StatefulWidget {
  const _IcerikEkran({required this.d, required this.cikarildi});
  final KmDosya d;
  final VoidCallback cikarildi;
  @override
  State<_IcerikEkran> createState() => _IcerikEkranState();
}

class _IcerikEkranState extends State<_IcerikEkran> {
  late final Future<KmIcerik> _f = VeriDeposu.ben.kmIcerik(widget.d.id).then(KmIcerik.json);

  Future<void> _cikar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Sistemden çıkar'),
        content: const Text('Sisteme alınan kopya silinir; Drive\'daki asıl dosyaya dokunulmaz.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Çıkar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await VeriDeposu.ben.kmCikar(widget.d.id);
      widget.cikarildi();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) bildir(context, '$e');
    }
  }

  String _s(double x) => (x == x.roundToDouble() ? x.toStringAsFixed(0) : x.toStringAsFixed(2)).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(widget.d.ad, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [IconButton(tooltip: 'Sistemden çıkar', onPressed: _cikar, icon: const Icon(Icons.remove_circle_outline))]),
        body: FutureBuilder<KmIcerik>(
          future: _f,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (s.hasError) return Center(child: Text('${s.error}'));
            final c = s.data!;
            return ListView(padding: const EdgeInsets.all(12), children: [
              Text('Konu: ${c.konu} · ${widget.d.klasor}', style: const TextStyle(color: Renk.soluk)),
              const SizedBox(height: 8),
              if (c.metin != null) ...[
                const BolumBasligi('Bulunan değerler', ikon: Icons.analytics_outlined),
                for (final (e, v) in kmMetinDegerleri(c.metin!).take(200))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [Expanded(child: Text(e, style: const TextStyle(fontSize: 13))), Text(v, style: const TextStyle(fontWeight: FontWeight.w700))]),
                  ),
                const BolumBasligi('Tam metin', ikon: Icons.subject),
                SelectableText(c.metin!, style: const TextStyle(fontSize: 13, height: 1.4)),
              ],
              for (final sf in c.sayfalar) _SayfaKart(sf, _s),
            ]);
          },
        ),
      );
}

class _SayfaKart extends StatefulWidget {
  const _SayfaKart(this.s, this.bicim);
  final KmSayfa s;
  final String Function(double) bicim;
  @override
  State<_SayfaKart> createState() => _SayfaKartState();
}

class _SayfaKartState extends State<_SayfaKart> {
  int _bas = 0;
  static const _adet = 100;

  @override
  Widget build(BuildContext context) {
    final s = widget.s, a = kmSayfaAnalizi(s), b = widget.bicim;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        title: Text(s.ad, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(s.kvkk
            ? 'KVKK nedeniyle okunmadı'
            : '${a.satir} satır × ${a.sutun} sütun · ${a.dolu} dolu hücre${a.maskeliSutun > 0 ? ' · ${a.maskeliSutun} sütun maskeli' : ''}'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          if (a.sayisal.isNotEmpty) ...[
            const Align(alignment: Alignment.centerLeft, child: Text('Sayısal sütunlar', style: TextStyle(fontWeight: FontWeight.w700))),
            const SizedBox(height: 4),
            for (final x in a.sayisal)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  Expanded(child: Text(x.ad, style: const TextStyle(fontSize: 13))),
                  Text('Σ ${b(x.toplam)} · ort ${b(x.ortalama)} · ${b(x.min)}–${b(x.max)} (${x.adet})', style: const TextStyle(fontSize: 12)),
                ]),
              ),
            const Divider(),
          ],
          if (s.satirlar.isNotEmpty) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 0,
                dataRowMinHeight: 28,
                dataRowMaxHeight: 48,
                columns: [for (var j = 0; j < a.sutun; j++) DataColumn(label: Text('${j + 1}'))],
                rows: [
                  for (final r in s.satirlar.skip(_bas).take(_adet))
                    DataRow(cells: [for (var j = 0; j < a.sutun; j++) DataCell(Text(j < r.length ? r[j] : '', style: const TextStyle(fontSize: 12)))]),
                ],
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              TextButton(onPressed: _bas == 0 ? null : () => setState(() => _bas -= _adet), child: const Text('‹ Önceki')),
              Text('${_bas + 1}–${(_bas + _adet).clamp(0, s.satirlar.length)} / ${s.satirlar.length}', style: const TextStyle(fontSize: 12)),
              TextButton(onPressed: _bas + _adet >= s.satirlar.length ? null : () => setState(() => _bas += _adet), child: const Text('Sonraki ›')),
            ]),
          ],
          if (s.notlar.isNotEmpty) ...[
            const Divider(),
            const Align(alignment: Alignment.centerLeft, child: Text('Hücre notları', style: TextStyle(fontWeight: FontWeight.w700))),
            for (final (h, n) in s.notlar) Align(alignment: Alignment.centerLeft, child: Text('$h: $n', style: const TextStyle(fontSize: 12))),
          ],
        ],
      ),
    );
  }
}
