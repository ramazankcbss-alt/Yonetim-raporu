import 'package:flutter/material.dart';

import '../bicim.dart';
import 'bilesenler.dart';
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
import 'kaynak_merkezi.dart';
import 'kilit.dart';
import 'koordinasyon.dart';
import 'mali.dart';
import 'mutabakat.dart';
import 'rasyon.dart';
import 'sureme.dart';
import 'suru_envanteri.dart';
import 'tarla.dart';
import 'toplanti.dart';
import 'uretim_karlilik.dart';
import 'veteriner.dart';

/// Asistan sekmesi: bütün bölümlere açılan ana menü. Bölümler gruplara ayrılmış renkli kartlarda,
/// telefon ana ekranı gibi sıralı ikonlar hâlinde durur.
class AsistanEkran extends StatelessWidget {
  const AsistanEkran({super.key, required this.veri});

  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) {
    final sahip = VeriDeposu.ben.paylasim == null;
    void ac(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));
    final eskiKaynak = veri.kaynakTarihleri.where((k) => k.eski).length;
    final maliUyari = veri.mali.kontrol.where((k) => k.bolum == 'Tutarsızlık' || k.bolum == 'Uyarı').length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        const _AnlikGuncelle(),
        GrupKarti(baslik: 'Yönetim', ikon: Icons.work_outline, palet: GrupPaleti.yesil, ogeler: [
          MenuIkonu('Yönetim Özeti', Icons.bar_chart_rounded, const Color(0xFF0F6E56), () => ac(YonetimOzetiEkran(veri: veri))),
          if (sahip) MenuIkonu('Kritik Göstergeler', Icons.track_changes, const Color(0xFFA32D2D), () => ac(KritikEkran(veri: veri))),
          if (sahip)
            MenuIkonu('Yönetici Gelişimi', Icons.explore_outlined, const Color(0xFF534AB7),
                () => ac(KilitKapisi(baslik: 'Yönetici Gelişimi', child: GelisimEkran(veri: veri)))),
          if (sahip)
            MenuIkonu('Bildirimler', Icons.notifications_none, const Color(0xFF185FA5), () => ac(BildirimlerEkran(veri: veri)),
                rozet: () => BildirimServisi.ben.okunmamis > 0 ? '${BildirimServisi.ben.okunmamis}' : null),
          if (sahip)
            MenuIkonu('Kaynak Merkezi', Icons.folder_special_outlined, const Color(0xFF0C447C), () => ac(const KaynakMerkeziEkran())),
          if (sahip)
            MenuIkonu('Koordinasyon Merkezi', Icons.hub_outlined, const Color(0xFF2C7469), () => ac(const KoordinasyonEkran())),
          if (sahip) MenuIkonu('Mutabakat', Icons.rule, const Color(0xFF1F5F7A), () => ac(const MutabakatEkran())),
          MenuIkonu('Soru Sor', Icons.question_answer_outlined, const Color(0xFF3C4C6E), () => ac(GenelSoruEkran(veri: veri))),
          if (sahip)
            MenuIkonu('Veri Kalitesi', Icons.fact_check_outlined, const Color(0xFFA8622B), () => ac(VeriKalitesiEkran(veri: veri)),
                rozet: () => eskiKaynak > 0 ? '$eskiKaynak' : null),
        ]),
        GrupKarti(baslik: 'Mali', ikon: Icons.account_balance_outlined, palet: GrupPaleti.amber, ogeler: [
          MenuIkonu('Mali Raporlar', Icons.account_balance_wallet_outlined, const Color(0xFF854F0B), () => ac(MaliEkran(veri: veri)),
              rozet: () => maliUyari > 0 ? '$maliUyari' : null),
        ]),
        GrupKarti(baslik: 'Ziraat', ikon: Icons.grass_outlined, palet: GrupPaleti.cimen, ogeler: [
          MenuIkonu('Ürün Takibi', Icons.insights_outlined, const Color(0xFF3B6D11), () => ac(UretimKarlilikEkran(veri: veri))),
          MenuIkonu('Tarla Haritası', Icons.map_outlined, const Color(0xFF0F6E56), () => ac(TarlaEkran(veri: veri))),
        ]),
        GrupKarti(baslik: 'Hayvancılık', ikon: Icons.pets_outlined, palet: GrupPaleti.mavi, ogeler: [
          MenuIkonu('Çiftlik Sonuçları', Icons.query_stats_outlined, const Color(0xFF185FA5), () => ac(const CiftlikRaporEkran())),
          MenuIkonu('Stok ve Sürü', Icons.inventory_2_outlined, const Color(0xFF5F5E5A), () => ac(StokSuruEkran(veri: veri))),
          MenuIkonu('Rasyon ve Yem', Icons.grass_outlined, const Color(0xFF3B6D11), () => ac(const RasyonEkran())),
          MenuIkonu('Sürü Envanteri', Icons.fact_check_outlined, const Color(0xFF0F6E56), () => ac(const SuruEnvanteriEkran())),
          MenuIkonu('Sağlık ve Beslenme', Icons.health_and_safety_outlined, const Color(0xFF7A2E8C), () => ac(const SaglikBeslenmeEkran())),
          MenuIkonu('Sürü Sağlığı ve Üreme', Icons.monitor_heart_outlined, const Color(0xFF3B6D11), () => ac(const SuremeEkran())),
          MenuIkonu('Sağlık ve Veteriner', Icons.vaccines_outlined, const Color(0xFF993C1D), () => ac(_SaglikVeteriner(veri: veri))),
          MenuIkonu('ESK', Icons.agriculture_outlined, const Color(0xFF993556), () => ac(EskEkran(veri: veri))),
        ]),
        GrupKarti(baslik: 'Ortak', ikon: Icons.handyman_outlined, palet: GrupPaleti.gri, ogeler: [
          MenuIkonu('Makine ve Bakım', Icons.agriculture, const Color(0xFF5F5E5A), () => ac(_MakineBakim(veri: veri))),
        ]),
        GrupKarti(baslik: 'Arşiv ve notlar', ikon: Icons.folder_open_outlined, palet: GrupPaleti.mor, ogeler: [
          MenuIkonu('Geçmiş Yıllar', Icons.history_edu_outlined, const Color(0xFF2C7469), () => ac(GecmisEkran(veri: veri))),
          MenuIkonu('Toplantı Notları', Icons.groups_outlined, const Color(0xFF534AB7), () => ac(const ToplantiEkran())),
          MenuIkonu('Günlük', Icons.menu_book_outlined, const Color(0xFF854F0B),
              () => ac(const KilitKapisi(baslik: 'Günlük', child: GunceEkran()))),
        ]),
      ],
    );
  }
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
            borderRadius: BorderRadius.circular(18),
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










/// Sağlık ve Veteriner: Hastalık Dağılımı ve Veteriner Kontrol Paneli.
class _SaglikVeteriner extends StatelessWidget {
  const _SaglikVeteriner({required this.veri});
  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Sağlık ve Veteriner')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          GrupKarti(baslik: 'Sağlık ve Veteriner', ikon: Icons.vaccines_outlined, palet: GrupPaleti.mavi, ogeler: [
            MenuIkonu('Hastalık Dağılımı', Icons.coronavirus_outlined, const Color(0xFFA32D2D),
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HastalikEkran(veri: veri)))),
            MenuIkonu('Veteriner Kontrol Paneli', Icons.medical_services_outlined, const Color(0xFF185FA5),
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => VeterinerEkran(veri: veri))),
                rozet: () {
                  final n = veri.vetBildirimleri.where((b) => b.yeni).length;
                  return veri.vetPanelAcik && n > 0 ? '$n' : null;
                }),
          ]),
        ]),
      );
}

/// Makine ve Bakım: Araçlar, Bakım Onarım ve Araç Masrafları.
class _MakineBakim extends StatelessWidget {
  const _MakineBakim({required this.veri});
  final RaporVerisi veri;

  @override
  Widget build(BuildContext context) {
    final ariza = veri.arac.ariza.where((x) => !x.kapali).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Makine ve Bakım')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        GrupKarti(baslik: 'Makine ve Bakım', ikon: Icons.handyman_outlined, palet: GrupPaleti.gri, ogeler: [
          MenuIkonu('Araçlar', Icons.agriculture, const Color(0xFF0F6E56),
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AraclarEkran(veri: veri))),
              rozet: () => ariza > 0 ? '$ariza' : null),
          MenuIkonu('Bakım Onarım', Icons.build_outlined, const Color(0xFFA8622B),
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BakimOnarimEkran(veri: veri))),
              rozet: () => veri.bakimOnarim.onayBekleyen.isEmpty ? null : '${veri.bakimOnarim.onayBekleyen.length}'),
          MenuIkonu('Araç Masrafları', Icons.local_gas_station_outlined, const Color(0xFF5F5E5A),
              () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AracMasrafEkran(veri: veri)))),
        ]),
      ]),
    );
  }
}


