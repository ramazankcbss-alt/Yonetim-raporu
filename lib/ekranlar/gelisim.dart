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
import '../veri/tarla.dart';
import 'bilesenler.dart';
import 'urun_karlilik.dart' show maliyetTakipVerisi;

/// Yönetici Gelişimi: kişisel liderlik boyutları (Durum), teknik konuların takibi (Yönlendirme), gruplara göre
/// öz eleştiri ve kayıtlar. Yalnızca sahibine özeldir; PIN arkasındadır, paylaşılmaz ve gönderilmez.
class GelisimEkran extends StatefulWidget {
  const GelisimEkran({super.key, required this.veri});
  final RaporVerisi veri;

  @override
  State<GelisimEkran> createState() => _GelisimEkranState();
}

class _GelisimEkranState extends State<GelisimEkran> {
  late Future<(OzelVeri, KritikSonuc?)> _f = _yukle();
  SahaKapsami? _saha;
  List<String> _gostergeler = const [];

  /// Tarla haritasından içinde bulunulan sezonun ekili parselleri (ekim dışı alanlar hariç).
  Future<SahaKapsami?> _sahaYukle(RaporVerisi v) async {
    try {
      final paket = await TarlaSezonu.yukle();
      final l = tarlaSezonlari(paket, VeriDeposu.ben.sezonParselleri(v),
          sinirlar: VeriDeposu.ben.parselSinirleri(v), ekSezonlar: VeriDeposu.ben.tarlaEkSezonlari(v), adlar: v.parselAdi);
      final ad = tarimSezonu(DateTime.now());
      final s = l.where((x) => x.sezon == ad).firstOrNull;
      if (s == null) return SahaKapsami(ad, const {});
      final m = <String, List<String>>{};
      for (final c in s.ciftlikler) {
        final p = [
          for (final x in c.parseller)
            if (!x.girilmedi && x.urunler.isNotEmpty && x.urunler.any((u) => !ekimDisi(u.$1))) x.ad,
        ];
        if (p.isNotEmpty) m[c.ad] = p;
      }
      return SahaKapsami(ad, m);
    } catch (_) {
      return null;
    }
  }

  Future<(OzelVeri, KritikSonuc?)> _yukle() async {
    final ozel = await VeriDeposu.ben.ozelGetir();
    _saha = await _sahaYukle(VeriDeposu.ben.veri ?? widget.veri);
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
    _gostergeler = [for (final g in k?.gostergeler ?? const <KGosterge>[]) g.ad];
    return (ozel, k);
  }

  void _yenile() => setState(() => _f = _yukle());

  Future<void> _ekle([String tur = 'Karar']) async {
    final tamam = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => _KayitFormu(tur: tur, saha: _saha, gostergeler: _gostergeler),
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

  String _bugunMetin() => _tarihMetin(DateTime.now());

  Future<void> _rutin(RutinMadde r, {bool kaldir = false}) async {
    // Kişisel görevi listeden kaldır
    if (kaldir && r.tanim != null) {
      final ok = await _onay('Görevi kaldır', '"${r.baslik}" haftalık görev listesinden kaldırılsın mı? Geçmiş işaretler silinmez.', 'Kaldır');
      if (ok != true) return;
      return _calistir(() => VeriDeposu.ben.gelisimGuncelle(r.tanim!.satir, r.tanim!.konu, durum: 'İptal', sonuc: r.tanim!.sonuc), 'Görev kaldırıldı.');
    }
    if (r.tamam == true) {
      if (r.kayitlar.isEmpty) {
        bildir(context, r.tur == RutinTur.rapor ? 'Drive\'daki rapor dosyasından otomatik işaretlendi.' : 'Bu madde kayıtlardan otomatik işaretlendi.');
        return;
      }
      final ok = await _onay('İşareti kaldır', '"${r.baslik}" için bu haftaki ${r.kayitlar.length} kayıt iptal edilecek.', 'İşareti kaldır');
      if (ok != true) return;
      return _calistir(() async {
        for (final k in r.kayitlar.where((k) => k.satir > 0)) {
          await VeriDeposu.ben.gelisimGuncelle(k.satir, k.konu,
              durum: 'İptal', sonuc: k.sonuc, takip: k.takip == null ? '' : _tarihMetin(k.takip!));
        }
      }, 'İşaret kaldırıldı.');
    }
    if (r.tur == RutinTur.parsel) return _ekle('Tarla kontrolü');
    final not = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(r.baslik),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Bugün (${_bugunMetin()}) yapıldı olarak işaretlenecek.', style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 10),
          TextField(
            controller: not,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Gözlem / not (isteğe bağlı)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 6),
          const Text('KVKK: kişi adı yazmayın.', style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('İşaretle')),
        ],
      ),
    );
    if (ok != true) return;
    await _calistir(
        () => VeriDeposu.ben.gelisimEkle(tur: r.kayitTuru, konu: r.konu, aciklama: not.text.trim(), durum: 'Tamamlandı', etiket: r.etiket),
        'İşaretlendi.');
  }

  Future<void> _gorevEkle() async {
    final ad = TextEditingController(), ack = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Haftalık görev ekle'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: ad, decoration: const InputDecoration(labelText: 'Görev (ör. Sağımhane hijyen kontrolü)', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          TextField(controller: ack, decoration: const InputDecoration(labelText: 'Açıklama (isteğe bağlı)', border: OutlineInputBorder())),
          const SizedBox(height: 6),
          const Text('Görev her hafta listede çıkar; yaptığınız hafta işaretlersiniz. KVKK: kişi adı yazmayın.',
              style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ekle')),
        ],
      ),
    );
    if (ok != true || ad.text.trim().isEmpty) return;
    await _calistir(() => VeriDeposu.ben.gelisimEkle(tur: 'Haftalık görev', konu: ad.text.trim(), aciklama: ack.text.trim(), durum: 'Açık'), 'Görev eklendi.');
  }

  Future<bool?> _onay(String baslik, String metin, String dugme) => showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(baslik),
          content: Text(metin),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(dugme)),
          ],
        ),
      );

  Future<void> _calistir(Future<void> Function() f, String mesaj) async {
    try {
      await f();
      if (mounted) bildir(context, mesaj);
      _yenile();
    } catch (e) {
      if (mounted) bildir(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 5,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Yönetici Gelişimi'),
            actions: [IconButton(tooltip: 'Yenile', onPressed: _yenile, icon: const Icon(Icons.refresh))],
            bottom: const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
              Tab(text: 'Durum'),
              Tab(text: 'Yönlendirme'),
              Tab(text: 'Kurumsal'),
              Tab(text: 'Öz eleştiri'),
              Tab(text: 'Kayıtlar'),
            ]),
          ),
          floatingActionButton: FloatingActionButton.extended(onPressed: () => _ekle(), icon: const Icon(Icons.add), label: const Text('Kayıt ekle')),
          body: FutureBuilder<(OzelVeri, KritikSonuc?)>(
            future: _f,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
              if (snap.hasError) return HataGovde(mesaj: '${snap.error}', yenile: _yenile);
              final (ozel, kritik) = snap.data!;
              final d = gelisimDegerlendir(
                  kayitlar: ozel.gelisim, kritik: kritik, bugun: DateTime.now(), anket: ozel.anket, haftalikRaporlar: ozel.haftalikRapor, saha: _saha);
              return TabBarView(children: [
                _Durum(d, anketKur: _anketKur, rutin: _rutin, gorevEkle: _gorevEkle),
                _Yonlendirme(d),
                _Kurumsal(d, ekle: () => _ekle('Kurumsal gelişme')),
                _OzElestiri(d, ekle: () => _ekle('Öz eleştiri')),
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
        decoration: BoxDecoration(color: Renk.kart, borderRadius: BorderRadius.circular(18), border: Border.all(color: Renk.cizgi)),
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
  const _Durum(this.d, {required this.anketKur, required this.rutin, required this.gorevEkle});
  final GelisimDegerlendirme d;
  final VoidCallback anketKur, gorevEkle;
  final void Function(RutinMadde, {bool kaldir}) rutin;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
        _Kart(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(child: Text('Genel liderlik düzeyi', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
              _Rozet(d.genel),
            ]),
            const SizedBox(height: 4),
            Text(
                'Güçlü ${d.boyutlar.where((x) => x.duzey == Duzey.guclu).length} · İyi ${d.boyutlar.where((x) => x.duzey == Duzey.iyi).length} · '
                'Gelişiyor ${d.boyutlar.where((x) => x.duzey == Duzey.gelisiyor).length} · Zayıf ${d.boyutlar.where((x) => x.duzey == Duzey.zayif).length} · '
                'Ölçülmedi ${d.boyutlar.where((x) => x.duzey == Duzey.veriYok).length}',
                style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
            const SizedBox(height: 4),
            Text(
                d.ozTarih == null
                    ? 'Öz değerlendirme yok. "Kayıt ekle" › "Öz değerlendirme" ile ayda bir her boyuta 1–5 puan verin.'
                    : 'Son öz değerlendirme: ${d.ozTarih!.day}.${d.ozTarih!.month}.${d.ozTarih!.year}. Öz puan her boyutta ölçülen düzeyin yanında gösterilir.',
                style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
          ]),
        ),
        Row(children: [
          Expanded(
            child: Text('Bu haftanın rutini (${d.rutin.where((r) => r.tamam == true).length} / ${d.rutin.where((r) => r.tamam != null).length})',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          ),
          TextButton.icon(onPressed: gorevEkle, icon: const Icon(Icons.add_task, size: 18), label: const Text('Görev ekle')),
        ]),
        const Text('Yaptığınızı işaretlemek için maddeye dokunun; işareti kaldırmak için tekrar dokunun. Kendi görevinizi kaldırmak için basılı tutun.',
            style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
        const SizedBox(height: 6),
        _Kart(
          child: Column(children: [
            for (final r in d.rutin)
              InkWell(
                onTap: () => rutin(r),
                onLongPress: r.tanim == null ? null : () => rutin(r, kaldir: true),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(r.tamam == true ? Icons.check_circle : r.tamam == false ? Icons.radio_button_unchecked : Icons.remove_circle_outline,
                      size: 20, color: r.tamam == true ? Renk.yesil : r.tamam == false ? Renk.amber : Renk.soluk),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.baslik, style: const TextStyle(fontSize: 13.5)),
                      if (r.aciklama.isNotEmpty) Text(r.aciklama, style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
                    ]),
                  ),
                  if (r.tur == RutinTur.gorev) const Icon(Icons.repeat, size: 16, color: Renk.soluk),
                ]),
              ),
              ),
          ]),
        ),
        const SizedBox(height: 4),
        const Text('Kurumsal konum', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const Text('Kurumsal gelişmeler sekmesindeki kayıtlarınızdan ölçülür (son 90 gün).', style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
        const SizedBox(height: 6),
        for (final x in d.kurumsal) _BoyutKart(x),
        const SizedBox(height: 4),
        const Text('Liderlik boyutları', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 6),
        for (final x in d.boyutlar) _BoyutKart(x),
        const SizedBox(height: 4),
        const Text('Ekip görüş anketi', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 6),
        _Kart(child: _Anket(d.anket, anketKur: anketKur)),
        const SizedBox(height: 6),
        const Text('KVKK: kişi adı tutulmaz; ilişkiler yalnızca etkileşim türü, sayısı ve sonucu olarak izlenir. Anket isimsizdir ve 5 yanıttan azsa sonuç gösterilmez.',
            style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
      ]);
}

class _BoyutKart extends StatelessWidget {
  const _BoyutKart(this.b);
  final Boyut b;
  @override
  Widget build(BuildContext context) => _Kart(
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            dense: true,
            title: Row(children: [
              Expanded(child: Text(b.ad, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5))),
              if (b.oz != null) Padding(padding: const EdgeInsets.only(right: 6), child: Text('Öz ${b.oz}/5', style: const TextStyle(fontSize: 11.5, color: Renk.soluk))),
              _Rozet(b.duzey),
            ]),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(b.oneri, style: const TextStyle(fontSize: 12.5, height: 1.3, color: Renk.anaKoyu)),
            ),
            children: [
              for (final (e, v) in b.olcumler) _Satir(e, v),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Ölçüt: ${b.olcut}${b.yalnizOz ? ' Kayıt olmadığından düzey öz değerlendirmeden alınmıştır.' : ''}',
                    style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
      );
}

class _Yonlendirme extends StatelessWidget {
  const _Yonlendirme(this.d);
  final GelisimDegerlendirme d;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
        const Text('Teknik takip', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 4),
        const Text('Mastit, süt, yem, üreme ve stok göstergelerinden uyarıda olup karar alınmayanlar, takip tarihi geçen konular.',
            style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
        const SizedBox(height: 6),
        if (d.teknik.isEmpty) const Text('Şu an bekleyen teknik konu yok.', style: TextStyle(color: Renk.soluk)),
        for (final o in d.teknik)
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

class _OzElestiri extends StatelessWidget {
  const _OzElestiri(this.d, {required this.ekle});
  final GelisimDegerlendirme d;
  final VoidCallback ekle;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
        _Kart(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Kime nasıl davranmalıyım?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 4),
            const Text(
                'Kendi davranışınızı gruplara göre kaydedin: olumlu bulduğunuz ya da geliştirmeniz gereken bir tutum. '
                'Son 90 günün kayıtları analiz edilir; en sık geliştirilecek alanlara göre öneri sunulur.',
                style: TextStyle(fontSize: 13, height: 1.35)),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: ekle, icon: const Icon(Icons.edit_note), label: const Text('Öz eleştiri yaz')),
          ]),
        ),
        for (final g in d.gruplar)
          _Kart(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(g.grup, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                Text('Olumlu ${g.olumlu} · Geliştirilecek ${g.gelistirilecek}', style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
              ]),
              _Satir('Kayıtlı etkileşim (son 30 gün)', '${g.etkilesim}'),
              for (final (a, n) in g.oneAlanlar.take(3)) _Satir('Geliştirilecek: $a', '$n'),
              const SizedBox(height: 4),
              for (final o in g.oneriler)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.arrow_right, size: 18, color: Renk.anaKoyu),
                    Expanded(child: Text(o, style: const TextStyle(fontSize: 13, height: 1.35))),
                  ]),
                ),
            ]),
          ),
        const SizedBox(height: 6),
        const Text(
            'KVKK: Öz eleştiri kişi bazında değil, grup bazında tutulur ve yalnızca sizin davranışınızı içerir. '
            'Kişi adı, karşı tarafın kişiliği veya davranışı hakkında değerlendirme yazmayın.',
            style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
      ]);
}

class _Kurumsal extends StatelessWidget {
  const _Kurumsal(this.d, {required this.ekle});
  final GelisimDegerlendirme d;
  final VoidCallback ekle;

  String _t(DateTime x) => '${x.day.toString().padLeft(2, '0')}.${x.month.toString().padLeft(2, '0')}.${x.year}';

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
        GrupKarti(
          baslik: 'Kurumsal gelişmeler',
          ikon: Icons.account_tree_outlined,
          palet: GrupPaleti.mor,
          ogeler: [MenuIkonu('Gelişme yaz', Icons.edit_note, const Color(0xFF534AB7), ekle)],
        ),
        _Kart(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Davranış ilkeleri', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 6),
            for (final i in kurumsalIlkeler)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.check_circle_outline, size: 17, color: Renk.anaKoyu),
                  const SizedBox(width: 6),
                  Expanded(child: Text(i, style: const TextStyle(fontSize: 13, height: 1.35))),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 4),
        const Text('Konu türlerine göre (son 90 gün)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        const SizedBox(height: 6),
        for (final k in d.kurumsalKonular.where((k) => k.olumlu + k.olumsuz + k.notr > 0))
          _Kart(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(k.konu, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5))),
                Text('Olumlu ${k.olumlu} · Nötr ${k.notr} · Olumsuz ${k.olumsuz}', style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
              ]),
              const SizedBox(height: 4),
              Text(k.oneri, style: const TextStyle(fontSize: 13, height: 1.35, color: Renk.anaKoyu)),
            ]),
          ),
        if (d.kurumsalKonular.every((k) => k.olumlu + k.olumsuz + k.notr == 0))
          const Text('Henüz kayıt yok. Yaşanan önemli bir gelişmeyi "Gelişme yaz" ile rol düzeyinde kaydedin.', style: TextStyle(color: Renk.soluk)),
        const SizedBox(height: 4),
        if (d.kurumsalKayitlar.isNotEmpty) ...[
          const Text('Son gelişmeler', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 6),
          for (final k in d.kurumsalKayitlar)
            _Kart(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(k.konu, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14))),
                  Text(k.alan('Etki'),
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: k.alan('Etki') == 'Olumlu' ? Renk.yesil : k.alan('Etki') == 'Olumsuz' ? Renk.kirmizi : Renk.soluk)),
                ]),
                Text('${_t(k.tarih!)} · ${k.alan('Taraf')} · ${k.alan('Konu')}', style: const TextStyle(fontSize: 11.5, color: Renk.soluk)),
                if (k.aciklama.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(k.aciklama, style: const TextStyle(fontSize: 13))),
                if (k.sonuc.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text('Kararım: ${k.sonuc}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Öneri: ${kurumsalOneri(k.alan('Taraf'), k.alan('Konu'))}', style: const TextStyle(fontSize: 12.5, height: 1.35, color: Color(0xFF3C3489))),
                ),
              ]),
            ),
        ],
        const SizedBox(height: 6),
        const Text(
            'KVKK: Kayıtlar rol düzeyinde tutulur. Kişi adı, kişilerin görüşleri, aile ya da siyasi bağlantıları yazılmaz; yalnızca olay ve sizin kararınız.',
            style: TextStyle(fontSize: 11.5, color: Renk.soluk)),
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
  const _KayitFormu({this.tur = 'Karar', this.saha, this.gostergeler = const []});
  final String tur;
  final SahaKapsami? saha;
  final List<String> gostergeler;
  @override
  State<_KayitFormu> createState() => _KayitFormuState();
}

class _KayitFormuState extends State<_KayitFormu> {
  late String _tur = widget.tur;
  final _konu = TextEditingController(), _aciklama = TextEditingController();
  DateTime? _takip;
  bool _gonderiliyor = false;
  String? _hata;
  String _kaynak = 'Üst yönetim', _yon = 'Geliştirilecek';
  final Map<String, int> _puan = {for (final a in [...boyutlar, ...kurumsalBoyutlar]) a: 3};
  bool get _kg => _tur == 'Kurumsal gelişme';
  String _kTaraf = kurumsalTaraflar.first, _kKonu = kurumsalKonular.first, _kEtki = 'Nötr';
  final _karar = TextEditingController();
  String _grup = ozElestiriGruplari.first, _alan = davranisAlanlari.first, _oeYon = 'Geliştirilecek';

  bool get _oz => _tur == 'Öz değerlendirme';
  bool get _oe => _tur == 'Öz eleştiri';
  bool get _cz => _tur == 'Çiftlik ziyareti';
  bool get _tk => _tur == 'Tarla kontrolü';
  bool get _uz => _tur == 'Uzman görüşü';
  bool get _pd => _tur == 'Paydaş görüşmesi';
  late final List<String> _ciftlikler = {
    ...hayvancilikCiftlikleri,
    ...(widget.saha?.parseller.keys ?? varsayilanTarimCiftlikleri),
  }.toList();
  late final List<String> _tarimCiftlikleri =
      widget.saha != null && widget.saha!.parseller.isNotEmpty ? widget.saha!.parseller.keys.toList() : varsayilanTarimCiftlikleri;
  late String _ciftlik = _ciftlikler.first, _tarla = _tarimCiftlikleri.first;
  String _bolum = 'Her ikisi', _uzman = uzmanliklar.first, _paydas = paydaslar.first, _gosterge = '';
  final Set<String> _parseller = {};
  bool get _gb => _tur == 'Alınan geri bildirim';
  bool get _etkilesim => !(_tur == 'Karar' || _tur == 'Açık konu' || _tur == 'Üst yönetime öneri' || _tur == 'Üst yönetim talebi' || _gb);

  static const _aylar = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];

  Future<void> _gonder() async {
    final simdi = DateTime.now();
    if (_oz && _konu.text.trim().isEmpty) _konu.text = 'Öz değerlendirme – ${_aylar[simdi.month - 1]} ${simdi.year}';
    if (_oe && _konu.text.trim().isEmpty) _konu.text = '$_grup · $_alan';
    if (_cz && _konu.text.trim().isEmpty) _konu.text = '$_ciftlik · $_bolum';
    if (_tk && _konu.text.trim().isEmpty) _konu.text = '$_tarla · ${_parseller.isEmpty ? 'genel kontrol' : '${_parseller.length} parsel'}';
    if (_uz && _konu.text.trim().isEmpty) _konu.text = '$_uzman${_gosterge.isEmpty ? '' : ' · $_gosterge'}';
    if (_pd && _konu.text.trim().isEmpty) _konu.text = _paydas;
    if (_kg && _konu.text.trim().isEmpty) _konu.text = '$_kKonu · $_kTaraf';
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
        sonuc: _kg ? _karar.text.trim() : '',
        durum: _gb ? (_yon == 'Olumlu' ? 'Tamamlandı' : 'Açık') : (_etkilesim ? 'Tamamlandı' : 'Açık'),
        etiket: _oz
            ? [for (final e in _puan.entries) '${e.key}=${e.value}'].join('; ')
            : _oe
                ? 'Grup=$_grup; Yön=$_oeYon; Alan=$_alan'
                : _cz
                    ? 'Çiftlik=$_ciftlik; Bölüm=$_bolum'
                    : _tk
                        ? 'Çiftlik=$_tarla; Parseller=${_parseller.join('|')}'
                        : _uz
                            ? 'Uzman=$_uzman; Gösterge=$_gosterge'
                            : _pd
                                ? 'Paydaş=$_paydas'
                                : _kg
                                ? 'Taraf=$_kTaraf; Konu=$_kKonu; Etki=$_kEtki'
                                : (_gb ? '$_kaynak · $_yon' : ''),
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
              items: [for (final t in gelisimTurleri) if (!rutinTurleri.contains(t)) DropdownMenuItem(value: t, child: Text(t))],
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
            if (_cz) ...[
              DropdownButtonFormField<String>(
                initialValue: _ciftlik,
                decoration: const InputDecoration(labelText: 'İşletme', border: OutlineInputBorder()),
                items: [for (final c in _ciftlikler) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => setState(() => _ciftlik = v ?? _ciftlik),
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: [for (final b in ziyaretBolumleri) ButtonSegment(value: b, label: Text(b))],
                selected: {_bolum},
                onSelectionChanged: (v) => setState(() => _bolum = v.first),
              ),
              const SizedBox(height: 10),
            ],
            if (_tk) ...[
              DropdownButtonFormField<String>(
                initialValue: _tarla,
                decoration: const InputDecoration(labelText: 'İşletme', border: OutlineInputBorder()),
                items: [for (final c in _tarimCiftlikleri) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => setState(() {
                  _tarla = v ?? _tarla;
                  _parseller.clear();
                }),
              ),
              const SizedBox(height: 8),
              if ((widget.saha?.parseller[_tarla] ?? const []).isEmpty)
                Text('${widget.saha?.sezon ?? 'Bu'} sezonu için tarla haritasında ekili parsel girilmemiş; kontrol genel olarak kaydedilir.',
                    style: const TextStyle(fontSize: 12, color: Renk.soluk))
              else ...[
                Row(children: [
                  Expanded(child: Text('Kontrol edilen parseller (${_parseller.length})', style: const TextStyle(fontSize: 12.5, color: Renk.soluk))),
                  TextButton(
                      onPressed: () => setState(() => _parseller.length == widget.saha!.parseller[_tarla]!.length
                          ? _parseller.clear()
                          : _parseller.addAll(widget.saha!.parseller[_tarla]!)),
                      child: const Text('Tümü')),
                ]),
                Wrap(spacing: 6, runSpacing: 2, children: [
                  for (final p in widget.saha!.parseller[_tarla]!)
                    FilterChip(
                      label: Text(p),
                      selected: _parseller.contains(p),
                      visualDensity: VisualDensity.compact,
                      onSelected: (x) => setState(() => x ? _parseller.add(p) : _parseller.remove(p)),
                    ),
                ]),
              ],
              const SizedBox(height: 10),
            ],
            if (_uz) ...[
              DropdownButtonFormField<String>(
                initialValue: _uzman,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Uzmanlık alanı', border: OutlineInputBorder()),
                items: [for (final u in uzmanliklar) DropdownMenuItem(value: u, child: Text(u))],
                onChanged: (v) => setState(() => _uzman = v ?? _uzman),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _gosterge,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'İlgili gösterge', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Genel / diğer')),
                  for (final g in widget.gostergeler) DropdownMenuItem(value: g, child: Text(g)),
                ],
                onChanged: (v) => setState(() => _gosterge = v ?? ''),
              ),
              const SizedBox(height: 10),
            ],
            if (_pd) ...[
              DropdownButtonFormField<String>(
                initialValue: _paydas,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Paydaş türü', border: OutlineInputBorder()),
                items: [for (final p in paydaslar) DropdownMenuItem(value: p, child: Text(p))],
                onChanged: (v) => setState(() => _paydas = v ?? _paydas),
              ),
              const SizedBox(height: 10),
            ],
            if (_kg) ...[
              DropdownButtonFormField<String>(
                initialValue: _kTaraf,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Taraf (rol)', border: OutlineInputBorder()),
                items: [for (final t in kurumsalTaraflar) DropdownMenuItem(value: t, child: Text(t))],
                onChanged: (v) => setState(() => _kTaraf = v ?? _kTaraf),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _kKonu,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Konu türü', border: OutlineInputBorder()),
                items: [for (final t in kurumsalKonular) DropdownMenuItem(value: t, child: Text(t))],
                onChanged: (v) => setState(() => _kKonu = v ?? _kKonu),
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: [for (final e in kurumsalEtkiler) ButtonSegment(value: e, label: Text(e))],
                selected: {_kEtki},
                onSelectionChanged: (v) => setState(() => _kEtki = v.first),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFEEEDFE), borderRadius: BorderRadius.circular(14)),
                child: Text('Öneri: ${kurumsalOneri(_kTaraf, _kKonu)}', style: const TextStyle(fontSize: 12.5, height: 1.35, color: Color(0xFF3C3489))),
              ),
              const SizedBox(height: 10),
            ],
            if (_oe) ...[
              DropdownButtonFormField<String>(
                initialValue: _grup,
                decoration: const InputDecoration(labelText: 'Grup', border: OutlineInputBorder()),
                items: [for (final g in ozElestiriGruplari) DropdownMenuItem(value: g, child: Text(g))],
                onChanged: (v) => setState(() => _grup = v ?? _grup),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _alan,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Davranış alanı', border: OutlineInputBorder()),
                items: [for (final a in davranisAlanlari) DropdownMenuItem(value: a, child: Text(a, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() => _alan = v ?? _alan),
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'Olumlu', label: Text('Olumlu')),
                  ButtonSegment(value: 'Geliştirilecek', label: Text('Geliştirilecek')),
                ],
                selected: {_oeYon},
                onSelectionChanged: (v) => setState(() => _oeYon = v.first),
              ),
              const SizedBox(height: 10),
            ],
            if (_oz) ...[
              const Text('Her alanda kendinize 1 (zayıf) – 5 (güçlü) arası puan verin.', style: TextStyle(fontSize: 12.5, color: Renk.soluk)),
              for (final a in [...boyutlar, ...kurumsalBoyutlar])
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
                  labelText: _kg
                      ? 'Ne oldu (kısa özet, kişi adı olmadan)'
                      : _oz
                      ? 'Notunuz (isteğe bağlı)'
                      : _oe
                          ? 'Kendi davranışınız: ne yaptınız, bundan sonra ne yapacaksınız'
                          : _cz || _tk
                              ? 'Gözlem ve tespitler (rakamlarıyla)'
                              : _uz
                                  ? 'Alınan görüş ve uygulanacak öneri'
                          : _gb ? 'Ne yapacaksınız / ne yaptınız' : 'Açıklama (rakamlarıyla)',
                  border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            if (_kg) ...[
              TextField(
                controller: _karar,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Tutumum ve kararım', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
            ],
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
                _kg
                    ? 'KVKK: kişi adı, kişilerin görüşleri, aile ya da siyasi bağlantıları yazılmaz; yalnızca rol, olay ve sizin kararınız.'
                    : _oe
                    ? 'KVKK: kişi adı yazmayın ve karşı tarafı değerlendirmeyin; yalnızca kendi davranışınızı yazın.'
                    : _uz || _pd
                    ? 'KVKK: görüşülen kişinin adını ve iletişim bilgisini yazmayın; yalnızca uzmanlık alanını ve konuyu yazın.'
                    : _gb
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
        const Text('Ekibin sizi nasıl gördüğünü ölçen isimsiz, sekiz soruluk anket. Üç ayda bir paylaşılması önerilir.',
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
