import 'package:flutter/material.dart';

import '../bicim.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/model.dart';
import 'araclar.dart';
import 'arac_masraf.dart';
import 'bakim_onarim.dart';
import 'ciftlik_rapor.dart';
import 'esk.dart';
import 'gecmis.dart';
import 'genel_soru.dart';
import 'veri_kalitesi.dart';
import 'yonetim_ozeti.dart';
import 'bildirimler.dart';
import '../servis/bildirim_servisi.dart';
import 'stok_suru.dart';
import 'hastalik.dart';
import 'kritik.dart';
import 'gelisim.dart';
import 'gunce.dart';
import 'kilit.dart';
import 'mali.dart';
import 'paylasim.dart';
import 'sureme.dart';
import 'tarla.dart';
import 'toplanti.dart';
import 'uretim_karlilik.dart';
import 'veteriner.dart';

/// Asistan sekmesi: bütün bölümlere açılan ana menü. Üstte günün özet göstergeleri,
/// altında gruplara ayrılmış renkli bölüm kutuları.
class AsistanEkran extends StatelessWidget {
  const AsistanEkran({super.key, required this.veri});

  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) {
    final sahip = VeriDeposu.ben.paylasim == null;
    void ac(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));
    final eskiKaynak = veri.kaynakTarihleri.where((k) => k.eski).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        _Ust(veri: veri),
        const SizedBox(height: 12),
        const _AnlikGuncelle(),
        const _Grup('Yönetim'),
        _Izgara([
          _Kutu('📊', 'Yönetim Özeti', 'Net sonuç · karne', _Paleti.yesil, () => ac(YonetimOzetiEkran(veri: veri))),
          if (sahip) _Kutu('🎯', 'Kritik Göstergeler', 'Size özel takip', _Paleti.kirmizi, () => ac(KritikEkran(veri: veri))),
          if (sahip)
            _Kutu('🧭', 'Yönetici Gelişimi', 'Rutin · öz eleştiri', _Paleti.mor,
                () => ac(KilitKapisi(baslik: 'Yönetici Gelişimi', child: GelisimEkran(veri: veri)))),
          if (sahip)
            _BildirimKutusu(ac: () => ac(BildirimlerEkran(veri: veri))),
          _Kutu('💬', 'Soru Sor', 'Veriden cevap', _Paleti.lacivert, () => ac(GenelSoruEkran(veri: veri))),
          if (sahip)
            _Kutu('✅', 'Veri Kalitesi', eskiKaynak > 0 ? '$eskiKaynak kaynak eski' : 'Kaynaklar güncel', _Paleti.turuncu,
                () => ac(VeriKalitesiEkran(veri: veri)),
                rozet: eskiKaynak > 0 ? '$eskiKaynak' : null),
          if (sahip) _Kutu('🤝', 'Paylaşım', 'Menü · yetki', _Paleti.camgobegi, () => ac(const PaylasimEkrani())),
        ]),
        const _Grup('Mali'),
        _Izgara([
          _Kutu('💰', 'Mali Raporlar', veri.mali.bos ? 'Fatura · bakiye' : '${veri.mali.faturalar.length} fatura', _Paleti.altin,
              () => ac(MaliEkran(veri: veri)),
              rozet: veri.mali.kontrol.where((k) => k.bolum == 'Tutarsızlık' || k.bolum == 'Uyarı').isEmpty
                  ? null
                  : '${veri.mali.kontrol.where((k) => k.bolum == 'Tutarsızlık' || k.bolum == 'Uyarı').length} uyarı'),
        ]),
        const _Grup('Ziraat'),
        _Izgara([
          _Kutu('🌾', 'Ürün Takibi', veri.tarimsalUretim.bos ? 'Ekim · satış' : '${sayi(veri.tarimsalUretim.genelToplam.dekar)} da',
              _Paleti.yesilAcik, () => ac(UretimKarlilikEkran(veri: veri))),
          _Kutu('🗺️', 'Tarla Haritası', 'Parsel · ekiliş', _Paleti.yesil, () => ac(TarlaEkran(veri: veri))),
        ]),
        const _Grup('Hayvancılık'),
        _Izgara([
          _Kutu('📈', 'Çiftlik Sonuçları', 'Kâr · birim maliyet', _Paleti.mavi, () => ac(const CiftlikRaporEkran())),
          _Kutu('📦', 'Stok ve Sürü', veri.stokSayimi.donem.isEmpty ? 'Sürü · sayım' : '${veri.stokSayimi.donem} sayımı', _Paleti.lacivert,
              () => ac(StokSuruEkran(veri: veri))),
          _Kutu('🐄', 'Sürü Sağlığı ve Üreme', 'Doğum · tohumlama', _Paleti.yesilAcik, () => ac(const SuremeEkran())),
          _Kutu('💉', 'Sağlık ve Veteriner', 'Hastalık · panel', _Paleti.kirmizi, () => ac(_SaglikVeteriner(veri: veri))),
          _Kutu('🥩', 'ESK', 'Et ve Süt Kurumu', _Paleti.bordo, () => ac(EskEkran(veri: veri))),
        ]),
        const _Grup('Ortak'),
        _Izgara([
          _Kutu('🚜', 'Makine ve Bakım', 'Araç · arıza', _Paleti.toprak, () => ac(_MakineBakim(veri: veri))),
        ]),
        const _Grup('Arşiv ve notlar'),
        _Izgara([
          _Kutu('📚', 'Geçmiş Yıllar', veri.gecmis.isEmpty ? '2018–2026' : '${veri.gecmis.length} kayıt', _Paleti.camgobegi,
              () => ac(GecmisEkran(veri: veri))),
          _Kutu('👥', 'Toplantı Notları', 'Kayıt · analiz', _Paleti.mor, () => ac(const ToplantiEkran())),
          _Kutu('📔', 'Günlük', 'Yalnızca size', _Paleti.altin, () => ac(const KilitKapisi(baslik: 'Günlük', child: GunceEkran()))),
        ]),
      ],
    );
  }
}

/// Renk çiftleri (degrade: açık → koyu).
class _Paleti {
  static const yesil = [Color(0xFF3F8F5F), Color(0xFF2E6B47)];
  static const yesilAcik = [Color(0xFF7BA548), Color(0xFF5C8436)];
  static const kirmizi = [Color(0xFFC65A55), Color(0xFF9E3F3B)];
  static const bordo = [Color(0xFFA34B5C), Color(0xFF7A3242)];
  static const mor = [Color(0xFF8B63C9), Color(0xFF6A47A6)];
  static const lacivert = [Color(0xFF55688F), Color(0xFF3C4C6E)];
  static const mavi = [Color(0xFF4F86C6), Color(0xFF3566A0)];
  static const camgobegi = [Color(0xFF3F9A8F), Color(0xFF2C7469)];
  static const turuncu = [Color(0xFFD08446), Color(0xFFA8622B)];
  static const altin = [Color(0xFFB59A3C), Color(0xFF8E7628)];
  static const toprak = [Color(0xFF7D6A4C), Color(0xFF5E4F37)];
}

/// Üst bölüm: başlık ve son günün göstergeleri (Hayvan_Günlük; yoksa "—").
class _Ust extends StatelessWidget {
  const _Ust({required this.veri});
  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) {
    final g = veri.gunluk.where((x) => x.sut > 0).lastOrNull;
    final satilamayan = g == null || g.sut <= 0 ? null : (g.sut - g.satilan) / g.sut * 100;
    String t(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
    return Column(children: [
      const SizedBox(height: 4),
      const Text('TARIM VE HAYVANCILIK',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 3, color: Renk.anaKoyu)),
      const SizedBox(height: 2),
      Text('YÖNETİM · ÜRETİM · ANALİZ${g == null ? '' : '  ·  ${t(g.tarih)}'}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 2, color: Renk.soluk)),
      const SizedBox(height: 12),
      ListenableBuilder(
        listenable: BildirimServisi.ben,
        builder: (context, _) => Row(children: [
          _Gosterge('🥛', g == null ? '—' : sayi(g.sut), 'SÜT (L)', const Color(0xFF3566A0)),
          const SizedBox(width: 8),
          _Gosterge('🐄', g == null ? '—' : sayi(g.sagmal), 'SAĞMAL', Renk.ana),
          const SizedBox(width: 8),
          _Gosterge('⚠️', satilamayan == null ? '—' : '%${satilamayan.toStringAsFixed(1).replaceAll('.', ',')}', 'SATILAMAYAN',
              Renk.turuncu),
          const SizedBox(width: 8),
          _Gosterge('🔔', '${BildirimServisi.ben.kritikOkunmamis}', 'KRİTİK',
              BildirimServisi.ben.kritikOkunmamis > 0 ? Renk.kirmizi : Renk.soluk),
        ]),
      ),
    ]);
  }
}

class _Gosterge extends StatelessWidget {
  const _Gosterge(this.emoji, this.deger, this.etiket, this.renk);
  final String emoji, deger, etiket;
  final Color renk;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: renk.withValues(alpha: 0.7), width: 2),
          ),
          child: Column(children: [
            Text(emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(deger, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Renk.yazi)),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(etiket, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: renk)),
            ),
          ]),
        ),
      );
}

/// Üç sütunlu kutu ızgarası.
class _Izgara extends StatelessWidget {
  const _Izgara(this.kutular);
  final List<Widget> kutular;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        const ara = 10.0;
        final sutun = c.maxWidth >= 720 ? 5 : c.maxWidth >= 520 ? 4 : 3;
        final w = (c.maxWidth - ara * (sutun - 1)) / sutun;
        return Wrap(spacing: ara, runSpacing: ara, children: [
          for (final k in kutular) SizedBox(width: w, height: w * 1.12, child: k),
        ]);
      });
}

class _Kutu extends StatelessWidget {
  const _Kutu(this.emoji, this.baslik, this.alt, this.renkler, this.ac, {this.rozet});
  final String emoji, baslik, alt;
  final List<Color> renkler;
  final VoidCallback ac;
  final String? rozet;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: renkler),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [BoxShadow(color: renkler.last.withValues(alpha: 0.25), blurRadius: 6, offset: const Offset(0, 3))],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: ac,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(13)),
                    child: Text(emoji, style: const TextStyle(fontSize: 24)),
                  ),
                  const Spacer(),
                  if (rozet != null)
                    Flexible(
                      flex: 3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                            color: const Color(0xFFC62828), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 1.5)),
                        child: Text(rozet!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Colors.white)),
                      ),
                    ),
                ]),
                const Spacer(),
                Text(baslik,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, height: 1.15, fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 2),
                Text(alt,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.88))),
              ]),
            ),
          ),
        ),
      );
}

class _BildirimKutusu extends StatelessWidget {
  const _BildirimKutusu({required this.ac});
  final VoidCallback ac;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: BildirimServisi.ben,
        builder: (context, _) {
          final b = BildirimServisi.ben;
          return _Kutu('🔔', 'Bildirimler', b.kritikOkunmamis > 0 ? '${b.kritikOkunmamis} kritik uyarı' : 'Uyarı · hatırlatma',
              b.kritikOkunmamis > 0 ? _Paleti.kirmizi : _Paleti.mavi, ac,
              rozet: b.okunmamis > 0 ? '${b.okunmamis}' : null);
        },
      );
}


/// Asistan'ın en üstünde: kaynak tablolardaki yeni günleri rapora çeker
/// (Eşitle), ardından rapor ve özel bölümleri (danışmanlık, toplantı…)
/// yeniden okur. Son güncelleme saatini gösterir.
class _AnlikGuncelle extends StatefulWidget {
  const _AnlikGuncelle();

  @override
  State<_AnlikGuncelle> createState() => _AnlikGuncelleState();
}

class _AnlikGuncelleState extends State<_AnlikGuncelle> {
  bool _calisiyor = false;

  Future<void> _guncelle() async {
    final d = VeriDeposu.ben;
    setState(() => _calisiyor = true);
    String mesaj;
    try {
      mesaj = await d.esitle();
      try {
        await d.ozelGetir();
      } catch (_) {/* özel bölümler okunamazsa rapor yine güncel */}
    } catch (e) {
      // Eşitleme yapılamazsa en azından tablodaki son hali al.
      await d.yenile();
      mesaj = d.hata ?? 'Tablodaki son veri alındı (eşitleme yapılamadı: $e).';
    }
    if (!mounted) return;
    setState(() => _calisiyor = false);
    bildir(context, mesaj);
  }

  @override
  Widget build(BuildContext context) {
    final d = VeriDeposu.ben;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) {
        final mesgul = _calisiyor || d.yukleniyor || d.esitleniyor;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: mesgul ? null : _guncelle,
          child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: BoxDecoration(
            color: Renk.anaAcik,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(children: [
            const Icon(Icons.cloud_sync_outlined, color: Renk.anaKoyu),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Anlık güncelleme',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, color: Renk.anaKoyu)),
                Text(
                    mesgul
                        ? 'Yeni veriler çekiliyor…'
                        : d.sonAlinma == null
                            ? 'Henüz güncellenmedi'
                            : 'Son: ${zamanBicim(d.sonAlinma!)} · yeni veri için dokun',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Renk.soluk)),
              ]),
            ),
            mesgul
                ? const Padding(
                    padding: EdgeInsets.all(10),
                    child: SizedBox(
                        width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4)),
                  )
                : IconButton.filled(
                    tooltip: 'Şimdi güncelle',
                    onPressed: _guncelle,
                    icon: const Icon(Icons.sync),
                  ),
          ]),
        ),
        );
      },
    );
  }
}


String _vetOzet(RaporVerisi veri) {
  if (!veri.vetPanelAcik) return 'Panel erişime kapalı · açmak için dokunun';
  final yeni = veri.vetBildirimleri.where((b) => b.yeni).length;
  final aktif = veri.vetKodlari.where((k) => k.aktif).length;
  if (veri.vetKodlari.isEmpty) {
    return 'Veteriner hekimler kodla girip hayvancılık ve hastalık analizini kontrol eder';
  }
  return '${yeni > 0 ? '$yeni yeni bildirim · ' : ''}${veri.vetBildirimleri.length} bildirim · $aktif aktif kod';
}






class _Bolum extends StatelessWidget {
  const _Bolum({
    required this.ikon,
    required this.baslik,
    required this.aciklama,
    required this.renk,
    this.ac,
    this.yakinda = false,
  });

  final IconData ikon;
  final String baslik;
  final String aciklama;
  final Color renk;
  final VoidCallback? ac;
  final bool yakinda;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Renk.kart,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Renk.cizgi),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: yakinda
              ? () => bildir(context, '$baslik bölümü yakında eklenecek.')
              : ac,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: renk.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(ikon, color: renk, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(baslik,
                                style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: Renk.yazi)),
                          ),
                          if (yakinda) ...[
                            const SizedBox(width: 8),
                            const _Yakinda(),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(aciklama,
                          style: const TextStyle(
                              fontSize: 13, color: Renk.soluk, height: 1.3)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(yakinda ? Icons.hourglass_empty : Icons.chevron_right,
                    color: Renk.soluk, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Yakinda extends StatelessWidget {
  const _Yakinda();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
            color: Renk.amberAcik, borderRadius: BorderRadius.circular(6)),
        child: const Text('Yakında',
            style: TextStyle(
                fontSize: 10.5, fontWeight: FontWeight.w700, color: Renk.amber)),
      );
}

/// Sağlık ve Veteriner: Hastalık Dağılımı ve Veteriner Kontrol Paneli.
class _SaglikVeteriner extends StatelessWidget {
  const _SaglikVeteriner({required this.veri});
  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sağlık ve Veteriner')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
            _Bolum(
              ikon: Icons.vaccines_outlined,
              baslik: 'Hastalık Dağılımı',
              aciklama: 'Aylara göre hastalıklar; çiftlik, cins ve ölüm/kalım/kuru/kesim/imha + önleme tedbirleri',
              renk: Renk.kirmizi,
              ac: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => HastalikEkran(veri: veri))),
            ),
            _Bolum(
              ikon: Icons.medical_services_outlined,
              baslik: 'Veteriner Kontrol Paneli',
              aciklama: _vetOzet(veri),
              renk: Renk.mavi,
              ac: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => VeterinerEkran(veri: veri))),
            ),
        ]),
      );
}

/// Makine ve Bakım: Araçlar ve Bakım Onarım.
class _MakineBakim extends StatelessWidget {
  const _MakineBakim({required this.veri});
  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Makine ve Bakım')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
            _Bolum(
              ikon: Icons.agriculture_outlined,
              baslik: 'Araçlar',
              aciklama: veri.arac.bos
                  ? 'Araç Takip: kullanım, bakım ve arıza'
                  : '${veri.arac.araclar.length} araç · ${veri.arac.aktif.length} aktif kullanım · '
                      '${veri.arac.ariza.where((x) => !x.kapali).length} açık arıza',
              renk: Renk.anaKoyu,
              ac: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => AraclarEkran(veri: veri))),
            ),
            _Bolum(
              ikon: Icons.build_outlined,
              baslik: 'Bakım Onarım',
              aciklama: veri.bakimOnarim.bos
                  ? 'Günlük Tarım Bildirimi formundan gelen bakım onarım kayıtları'
                  : '${veri.bakimOnarim.onayli.length} onaylı · '
                      '${veri.bakimOnarim.onayBekleyen.length} onay bekleyen · '
                      '${veri.bakimOnarim.acik.length} açık iş',
              renk: Renk.turuncu,
              ac: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => BakimOnarimEkran(veri: veri))),
            ),
            _Bolum(
              ikon: Icons.local_gas_station_outlined,
              baslik: 'Araç Masrafları',
              aciklama: () {
                final d = aracMasrafVerisi(veri);
                return d == null || d.bos
                    ? 'Muhasebe araç gider listesi: araç, üretim yeri ve ay kırılımı'
                    : '${d.donem} · ${d.araclar.length} araç · ${tl(d.araclarToplami)}';
              }(),
              renk: Renk.anaKoyu,
              ac: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => AracMasrafEkran(veri: veri))),
            ),
        ]),
      );
}

class _Grup extends StatelessWidget {
  const _Grup(this.ad);
  final String ad;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 8, 0, 8),
        child: Text(ad.toUpperCase(),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Renk.soluk)),
      );
}

