import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/ciftlik_rapor.dart';
import '../veri/gelisim.dart';
import '../veri/hastalik.dart';
import '../veri/kritik.dart';
import '../veri/model.dart';
import '../veri/ozel.dart';
import '../veri/sureme.dart';
import 'bilesenler.dart';
import 'urun_karlilik.dart' show maliyetTakipVerisi;

/// Yönetici Gelişimi: başarı durumu, eksikler, göz ardı edilenler, üst yönetim ve ekip ilişkileri,
/// ilerleme ve öneriler. Yalnızca sahibine özeldir; PIN arkasındadır, paylaşılmaz ve gönderilmez.
class GelisimEkran extends StatefulWidget {
  const GelisimEkran({super.key, required this.veri});
  final RaporVerisi veri;

  @override
  State<GelisimEkran> createState() => _GelisimEkranState();
}

class _GelisimEkranState extends State<GelisimEkran> {
  late Future<(OzelVeri, KritikSonuc?)> _f = _yukle();

  Future<(OzelVeri, KritikSonuc?)> _yukle() async {
    final ozel = await VeriDeposu.ben.ozelGetir();
    KritikSonuc? k;
    try {
      final v = VeriDeposu.ben.veri ?? widget.veri;
      final r = await CiftlikRaporu.yukle().then<CiftlikRaporu?>((x) => x).catchError((Object _) => null);
      final h = await hastalikYukle(v.gecmis).catchError((Object _) => <HastalikKaydi>[]);
      k = kritikHesapla(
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
    } catch (_) {}
    return (ozel, k);
  }

  void _yenile() => setState(() => _f = _yukle());

  Future<void> _ekle() async {
    final tamam = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => const _KayitFormu(),
    );
    if (tamam == true && mounted) {
      bildir(context, 'Kaydedildi.');
      _yenile();
    }
  }

  Future<void> _guncelle(GelisimKaydi k) async {
    final tamam = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => _GuncelleFormu(k),
    );
    if (tamam == true && mounted) {
      bildir(context, 'Güncellendi.');
      _yenile();
    }
  }

  Future<void> _anketKur() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ekip Görüş Anketi'),
        content: const Text('İsimsiz bir Google Formu oluşturulacak: e-posta toplanmaz, giriş istenmez, açık uçlu soru yoktur. '
            'Bağlantıyı ekibinizle siz paylaşırsınız; sonuçlar yalnızca en az 5 yanıt geldiğinde ortalama olarak görünür.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Oluştur')),
        ],
      ),
    );
    if (onay != true || !mounted) return;
    try {
      await VeriDeposu.ben.anketKur();
      if (mounted) bildir(context, 'Anket oluşturuldu.');
      _yenile();
    } catch (e) {
      if (mounted) bildir(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Yönetici Gelişimi'),
            actions: [IconButton(tooltip: 'Yenile', onPressed: _yenile, icon: const Icon(Icons.refresh))],
            bottom: const TabBar(tabs: [Tab(text: 'Durum'), Tab(text: 'Yönlendirme'), Tab(text: 'Kayıtlar')]),
          ),
          floatingActionButton: FloatingActionButton.extended(onPressed: _ekle, icon: const Icon(Icons.add), label: const Text('Kayıt ekle')),
          body: FutureBuilder<(OzelVeri, KritikSonuc?)>(
            future: _f,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
              if (snap.hasError) return HataGovde(mesaj: '${snap.error}', yenile: _yenile);
              final (ozel, kritik) = snap.data!;
              final d = gelisimDegerlendir(kayitlar: ozel.gelisim, kritik: kritik, bugun: DateTime.now(), anket: ozel.anket);
              return TabBarView(children: [
                _Durum(d, anketKur: _anketKur),
                _Yonlendirme(d),
                _Kayitlar(ozel.gelisim, onTap: _guncelle),
              ]);
            },
          ),
        ),
      );
}

(Color, Color) _renk(Duzey d) => switch (d) {
      Duzey.guclu => (Renk.yesil, Renk.yesilAcik),
      Duzey.iyi => (Renk.mavi, Renk.maviAcik),
      Duzey.gelisiyor => (Renk.amber, Renk.amberAcik),
      Duzey.zayif => (Renk.kirmizi, Renk.kirmiziAcik),
      Duzey.veriYok => (Renk.soluk, Renk.cizgi),
    };

class _Rozet extends StatelessWidget {
  const _Rozet(this.d);
  final Duzey d;
  @override
  Widget build(BuildContext context) {
    final (on, arka) = _renk(d);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: arka, borderRadius: BorderRadius.circular(8)),
      child: Text(duzeyAdi(d), style: TextStyle(fontSize: 11.5, color: on, fontWeight: FontWeight.w600)),
    );
  }
}

class _Kart extends StatelessWidget {
  const _Kart({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Renk.kart, borderRadius: BorderRadius.circular(12), border: Border.all(color: Renk.cizgi)),
        child: child,
      );
}

class _Satir extends StatelessWidget {
  const _Satir(this.a, this.b);
  final String a, b;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(a, style: const TextStyle(fontSize: 13, color: Renk.soluk))),
          Text(b, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ]),
      );
}

class _Durum extends StatelessWidget {
  const _Durum(this.d, {required this.anketKur});
  final GelisimDegerlendirme d;
  final VoidCallback anketKur;

  @override
  Widget build(BuildContext context) {
    final enb = d.haftalar.fold(1, (m, h) => h.toplam > m ? h.toplam : m);
    return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
      _Kart(
        child: Row(children: [
          const Expanded(child: Text('Genel düzey', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          _Rozet(d.genel),
        ]),
      ),
      for (final a in d.alanlar)
        _Kart(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text(a.ad, style: const TextStyle(fontWeight: FontWeight.w700))), _Rozet(a.duzey)]),
            const SizedBox(height: 4),
            Text(a.durum, style: const TextStyle(fontSize: 13.5)),
            const SizedBox(height: 2),
            Text('Ölçüt: ${a.olcut}', style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
          ]),
        ),
      const SizedBox(height: 6),
      const Text('Üst yönetimle ilişki', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      const SizedBox(height: 6),
      _Kart(child: Column(children: [for (final (a, b) in d.ustYonetim) _Satir(a, b)])),
      const Text('Ekiple ilişki', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      const SizedBox(height: 6),
      _Kart(child: Column(children: [for (final (a, b) in d.ekip) _Satir(a, b)])),
      const Text('Alınan geri bildirimler', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      const SizedBox(height: 6),
      _Kart(child: Column(children: [for (final (a, b) in d.geriBildirim) _Satir(a, b)])),
      const Text('Öz değerlendirme ve ölçülen düzey', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      const SizedBox(height: 4),
      Text(
          d.ozTarih == null
              ? 'Henüz öz değerlendirme yok. "Kayıt ekle" › "Öz değerlendirme" ile ayda bir kendinize puan verin.'
              : 'Son öz değerlendirme: ${d.ozTarih!.day}.${d.ozTarih!.month}.${d.ozTarih!.year}. Puanlar 1–5; ölçülen düzey kayıtlardan hesaplanır.',
          style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
      const SizedBox(height: 6),
      _Kart(
        child: Column(children: [
          for (final (alan, oz, olc) in d.ozKarsilastirma)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(child: Text(alan, style: const TextStyle(fontSize: 13))),
                SizedBox(width: 44, child: Text(oz == null ? '—' : '$oz/5', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600))),
                _Rozet(olc),
              ]),
            ),
        ]),
      ),
      const Text('Ekip görüş anketi', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      const SizedBox(height: 6),
      _Kart(child: _Anket(d.anket, anketKur: anketKur)),
      const Text('İlerleme (son 8 hafta)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      const SizedBox(height: 4),
      const Text('Haftalık yönetim faaliyeti: karar, üst yönetim, ekip ve saha kayıtları. Koyu bölüm sonuçlanan karar ve konular.',
          style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
      const SizedBox(height: 8),
      SizedBox(
        height: 140,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final h in d.haftalar)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  Text('${h.toplam}', style: const TextStyle(fontSize: 10, color: Renk.soluk)),
                  Container(height: 90 * h.toplam / enb + 1, color: Renk.ana.withValues(alpha: 0.35)),
                  Container(height: 90 * h.tamamlanan / enb, color: Renk.anaKoyu),
                  const SizedBox(height: 4),
                  Text('${h.bas.day}.${h.bas.month}', style: const TextStyle(fontSize: 9.5, color: Renk.soluk)),
                ]),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 12),
      const Text('KVKK: kişi adı tutulmaz; ilişkiler yalnızca etkileşim türü, sayısı ve sonucu olarak izlenir.',
          style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
    ]);
  }
}

class _Yonlendirme extends StatelessWidget {
  const _Yonlendirme(this.d);
  final GelisimDegerlendirme d;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
        const Text('Yapmanız gerekenler', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 6),
        if (d.oneriler.isEmpty) const Text('Şu an öneri yok.', style: TextStyle(color: Renk.soluk)),
        for (final o in d.oneriler)
          _Kart(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(o.oncelik == 1 ? Icons.priority_high : o.oncelik == 2 ? Icons.arrow_upward : Icons.lightbulb_outline,
                  size: 20, color: o.oncelik == 1 ? Renk.kirmizi : o.oncelik == 2 ? Renk.amber : Renk.mavi),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.baslik, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(o.aciklama, style: const TextStyle(fontSize: 13, height: 1.35)),
                ]),
              ),
            ]),
          ),
        const SizedBox(height: 10),
        const Text('Göz ardı edilenler', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 4),
        const Text('14 günden uzun süredir ele alınmayan açık konular ve hiç ölçülmeyen göstergeler.',
            style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
        const SizedBox(height: 6),
        if (d.gozArdi.isEmpty) const Text('Göz ardı edilen konu yok.', style: TextStyle(color: Renk.soluk)),
        for (final (k, a) in d.gozArdi)
          _Kart(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(a, style: const TextStyle(fontSize: 13, height: 1.35)),
            ]),
          ),
      ]);
}

class _Kayitlar extends StatelessWidget {
  const _Kayitlar(this.l, {required this.onTap});
  final List<GelisimKaydi> l;
  final void Function(GelisimKaydi) onTap;

  @override
  Widget build(BuildContext context) {
    if (l.isEmpty) {
      return const BosDurum(ikon: Icons.flag_outlined, yazi: 'Henüz kayıt yok.\nSağ alttan karar, açık konu veya etkileşim ekleyin.');
    }
    final sirali = [...l]..sort((a, b) {
        if (a.acik != b.acik) return a.acik ? -1 : 1;
        return (b.tarih ?? DateTime(2000)).compareTo(a.tarih ?? DateTime(2000));
      });
    String t(DateTime? d) => d == null ? '' : '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
    return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
      for (final k in sirali)
        InkWell(
          onTap: k.satir > 0 ? () => onTap(k) : null,
          child: _Kart(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(k.konu, style: const TextStyle(fontWeight: FontWeight.w700))),
                Text(k.durum, style: TextStyle(fontSize: 12, color: k.acik ? Renk.amber : Renk.yesil, fontWeight: FontWeight.w600)),
              ]),
              Text('${k.tur} · ${t(k.tarih)}${k.takip == null ? '' : ' · takip ${t(k.takip)}'}', style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
              if (k.aciklama.isNotEmpty) ...[const SizedBox(height: 4), Text(k.aciklama, style: const TextStyle(fontSize: 13, height: 1.35))],
              if (k.sonuc.isNotEmpty) ...[const SizedBox(height: 4), Text('Sonuç: ${k.sonuc}', style: const TextStyle(fontSize: 13, color: Renk.anaKoyu))],
              if (k.etiket.isNotEmpty) ...[const SizedBox(height: 4), Text(k.etiket, style: const TextStyle(fontSize: 11.5, color: Renk.soluk))],
            ]),
          ),
        ),
    ]);
  }
}

String _tarihMetin(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

class _KayitFormu extends StatefulWidget {
  const _KayitFormu();
  @override
  State<_KayitFormu> createState() => _KayitFormuState();
}

class _KayitFormuState extends State<_KayitFormu> {
  String _tur = 'Karar';
  final _konu = TextEditingController(), _aciklama = TextEditingController();
  DateTime? _takip;
  bool _gonderiliyor = false;
  String? _hata;
  String _kaynak = 'Üst yönetim', _yon = 'Geliştirilecek';
  final Map<String, int> _puan = {for (final a in ozAlanlari) a: 3};

  bool get _oz => _tur == 'Öz değerlendirme';
  bool get _gb => _tur == 'Alınan geri bildirim';
  bool get _etkilesim => !(_tur == 'Karar' || _tur == 'Açık konu' || _tur == 'Üst yönetime öneri' || _tur == 'Üst yönetim talebi' || _gb);

  static const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

  Future<void> _gonder() async {
    final simdi = DateTime.now();
    if (_oz && _konu.text.trim().isEmpty) _konu.text = 'Öz değerlendirme – ${_aylar[simdi.month - 1]} ${simdi.year}';
    if (_konu.text.trim().isEmpty) {
      setState(() => _hata = 'Konuyu yazın.');
      return;
    }
    setState(() {
      _gonderiliyor = true;
      _hata = null;
    });
    try {
      await VeriDeposu.ben.gelisimEkle(
        tur: _tur,
        konu: _konu.text.trim(),
        aciklama: _aciklama.text.trim(),
        takip: _takip == null ? '' : _tarihMetin(_takip!),
        durum: _gb ? (_yon == 'Olumlu' ? 'Tamamlandı' : 'Açık') : (_etkilesim ? 'Tamamlandı' : 'Açık'),
        etiket: _oz ? [for (final e in _puan.entries) '${e.key}=${e.value}'].join('; ') : (_gb ? '$_kaynak · $_yon' : ''),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() {
        _gonderiliyor = false;
        _hata = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Yeni kayıt', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _tur,
              decoration: const InputDecoration(labelText: 'Tür', border: OutlineInputBorder()),
              items: [for (final t in gelisimTurleri) DropdownMenuItem(value: t, child: Text(t))],
              onChanged: (v) => setState(() => _tur = v ?? _tur),
            ),
            const SizedBox(height: 10),
            if (_gb) ...[
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _kaynak,
                    decoration: const InputDecoration(labelText: 'Kaynak', border: OutlineInputBorder()),
                    items: const [DropdownMenuItem(value: 'Üst yönetim', child: Text('Üst yönetim')), DropdownMenuItem(value: 'Ekip', child: Text('Ekip'))],
                    onChanged: (v) => setState(() => _kaynak = v ?? _kaynak),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _yon,
                    decoration: const InputDecoration(labelText: 'Yön', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'Olumlu', child: Text('Olumlu')),
                      DropdownMenuItem(value: 'Geliştirilecek', child: Text('Geliştirilecek')),
                    ],
                    onChanged: (v) => setState(() => _yon = v ?? _yon),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
            ],
            if (_oz) ...[
              const Text('Her alanda kendinize 1 (zayıf) – 5 (güçlü) arası puan verin.', style: TextStyle(fontSize: 12.5, color: Renk.soluk)),
              for (final a in ozAlanlari)
                Row(children: [
                  Expanded(child: Text(a, style: const TextStyle(fontSize: 13))),
                  for (var p = 1; p <= 5; p++)
                    Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: ChoiceChip(
                        label: Text('$p'),
                        selected: _puan[a] == p,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _puan[a] = p),
                      ),
                    ),
                ]),
              const SizedBox(height: 10),
            ],
            if (!_oz) ...[
              TextField(
                  controller: _konu,
                  decoration: InputDecoration(
                      labelText: _gb ? 'Konu (kim söyledi değil, ne hakkında)' : _tur == 'Üst yönetim talebi' ? 'Talep konusu' : 'Konu',
                      border: const OutlineInputBorder())),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _aciklama,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                  labelText: _oz ? 'Notunuz (isteğe bağlı)' : _gb ? 'Ne yapacaksınız / ne yaptınız' : 'Açıklama (rakamlarıyla)',
                  border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            if (!_etkilesim)
              OutlinedButton.icon(
                icon: const Icon(Icons.event_outlined),
                label: Text(_takip == null
                    ? (_tur == 'Üst yönetim talebi' ? 'İstenen teslim tarihi' : 'Takip tarihi seç')
                    : '${_tur == 'Üst yönetim talebi' ? 'Teslim' : 'Takip'}: ${_tarihMetin(_takip!)}'),
                onPressed: () async {
                  final s = DateTime.now();
                  final d = await showDatePicker(context: context, initialDate: s.add(const Duration(days: 7)), firstDate: s, lastDate: DateTime(s.year + 2));
                  if (d != null) setState(() => _takip = d);
                },
              ),
            const SizedBox(height: 6),
            Text(
                _gb
                    ? 'KVKK: geri bildirimi verenin adını ve söylediği sözü yazmayın; yalnızca konuyu ve sizin aksiyonunuzu yazın.'
                    : 'KVKK: kişi adı yazmayın; konuyu ve sonucu süreç olarak yazın.',
                style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
            if (_hata != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_hata!, style: const TextStyle(color: Renk.kirmizi))),
            const SizedBox(height: 12),
            FilledButton(onPressed: _gonderiliyor ? null : _gonder, child: Text(_gonderiliyor ? 'Kaydediliyor…' : 'Kaydet')),
          ]),
        ),
      );
}

class _GuncelleFormu extends StatefulWidget {
  const _GuncelleFormu(this.k);
  final GelisimKaydi k;
  @override
  State<_GuncelleFormu> createState() => _GuncelleFormuState();
}

class _GuncelleFormuState extends State<_GuncelleFormu> {
  late String _durum = gelisimDurumlari.contains(widget.k.durum) ? widget.k.durum : 'Açık';
  late final _sonuc = TextEditingController(text: widget.k.sonuc);
  late DateTime? _takip = widget.k.takip;
  bool _gonderiliyor = false;
  String? _hata;

  Future<void> _gonder() async {
    setState(() {
      _gonderiliyor = true;
      _hata = null;
    });
    try {
      await VeriDeposu.ben.gelisimGuncelle(widget.k.satir, widget.k.konu,
          durum: _durum, sonuc: _sonuc.text.trim(), takip: _takip == null ? '' : _tarihMetin(_takip!));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() {
        _gonderiliyor = false;
        _hata = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.k.konu, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
            Text(widget.k.tur, style: const TextStyle(color: Renk.soluk)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _durum,
              decoration: const InputDecoration(labelText: 'Durum', border: OutlineInputBorder()),
              items: [for (final d in gelisimDurumlari) DropdownMenuItem(value: d, child: Text(d))],
              onChanged: (v) => setState(() => _durum = v ?? _durum),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _sonuc,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Sonuç (ne değişti, rakamıyla)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.event_outlined),
              label: Text(_takip == null ? 'Takip tarihi seç' : 'Takip: ${_tarihMetin(_takip!)}'),
              onPressed: () async {
                final s = DateTime.now();
                final d = await showDatePicker(
                    context: context, initialDate: (_takip != null && _takip!.isAfter(s)) ? _takip! : s.add(const Duration(days: 7)), firstDate: DateTime(s.year - 1), lastDate: DateTime(s.year + 2));
                if (d != null) setState(() => _takip = d);
              },
            ),
            if (_hata != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_hata!, style: const TextStyle(color: Renk.kirmizi))),
            const SizedBox(height: 12),
            FilledButton(onPressed: _gonderiliyor ? null : _gonder, child: Text(_gonderiliyor ? 'Kaydediliyor…' : 'Kaydet')),
          ]),
        ),
      );
}


class _Anket extends StatelessWidget {
  const _Anket(this.a, {required this.anketKur});
  final AnketOzet? a;
  final VoidCallback anketKur;

  @override
  Widget build(BuildContext context) {
    final a = this.a;
    if (a == null || a.url.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Ekibin sizi nasıl gördüğünü ölçen isimsiz, beş soruluk anket. Üç ayda bir paylaşılması önerilir.',
            style: TextStyle(fontSize: 13, height: 1.35)),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: anketKur, icon: const Icon(Icons.add_chart_outlined), label: const Text('Anketi oluştur')),
      ]);
    }
    final son = a.donemler.isEmpty ? null : a.donemler.last;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(child: Text('Anket bağlantısı hazır; ekibinizle siz paylaşırsınız.', style: TextStyle(fontSize: 13))),
        TextButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: a.url));
            if (context.mounted) bildir(context, 'Bağlantı kopyalandı.');
          },
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Kopyala'),
        ),
      ]),
      if (son == null) const Text('Henüz yanıt yok.', style: TextStyle(fontSize: 13, color: Renk.soluk)),
      if (son != null && son.ort == null)
        Text('${son.donem}: ${son.n} yanıt. Sonuçlar en az 5 yanıt gelince görünür.', style: const TextStyle(fontSize: 13, color: Renk.soluk)),
      if (son != null && son.ort != null) ...[
        Text('${son.donem} · ${son.n} yanıt', style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
        const SizedBox(height: 4),
        for (var i = 0; i < son.ort!.length && i < a.sorular.length; i++) _Satir(a.sorular[i], '${son.ort![i].toStringAsFixed(2).replaceAll('.', ',')} / 5'),
      ],
      if (a.donemler.where((d) => d.ort != null).length > 1) ...[
        const SizedBox(height: 6),
        const Text('Dönemlere göre ortalama', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        for (final d in a.donemler.where((d) => d.ort != null))
          _Satir(d.donem, '${(d.ort!.reduce((x, y) => x + y) / d.ort!.length).toStringAsFixed(2).replaceAll('.', ',')} / 5 (${d.n})'),
      ],
    ]);
  }
}
