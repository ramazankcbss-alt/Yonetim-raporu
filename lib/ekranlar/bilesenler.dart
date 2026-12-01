import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../servis/veri_servisi.dart';

import '../bicim.dart';
import '../tema.dart';
import '../veri/model.dart';

/// Gösterge kartı: başlık, büyük değer, isteğe bağlı alt yazı.
class GostergeKarti extends StatelessWidget {
  const GostergeKarti({
    super.key,
    required this.baslik,
    required this.deger,
    required this.ikon,
    this.renk = Renk.ana,
    this.alt,
  });

  final String baslik;
  final String deger;
  final IconData ikon;
  final Color renk;
  final String? alt;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: Color.alphaBlend(renk.withValues(alpha: 0.07), Colors.white),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: renk.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: renk,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(ikon, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(baslik,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5, color: Renk.soluk, height: 1.2)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(deger,
                maxLines: 1,
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Renk.yazi)),
          ),
          if (alt != null) ...[
            const SizedBox(height: 2),
            Text(alt!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Renk.soluk)),
          ],
        ],
      ),
    );
  }
}

/// Gösterge grupları arasında ayırıcı başlık.
class BolumBasligi extends StatelessWidget {
  const BolumBasligi(this.baslik, {super.key, this.ikon, this.renk = Renk.ana, this.aciklama});

  final String baslik;
  final IconData? ikon;
  final Color renk;
  final String? aciklama;

  @override
  Widget build(BuildContext context) {
    // Ana menüdeki grup kartı başlıklarıyla aynı düzen: dolu renkli küçük ikon ve kalın başlık.
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 2, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            if (ikon != null) ...[
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(9)),
                child: Icon(ikon, size: 16, color: Colors.white),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(baslik, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: renk)),
            ),
          ]),
          if (aciklama != null) ...[
            const SizedBox(height: 3),
            Text(aciklama!, style: const TextStyle(fontSize: 12.5, color: Renk.soluk)),
          ],
        ],
      ),
    );
  }
}

/// ESK-Taşağıl Çiftliği (besi) göstergeleri: çiftliklerimizden ayrı bölüm.
class EskBolumu extends StatelessWidget {
  const EskBolumu({super.key, required this.g, this.kesilenAlt, this.olenDana});

  final Gostergeler g;
  final String? kesilenAlt;

  /// İşletme raporundan ölen dana (varsa özet yerine kullanılır).
  final double? olenDana;

  @override
  Widget build(BuildContext context) {
    if (!g.eskVar) return const SizedBox.shrink();
    final pers = g.eskPersonel ?? 0, tas = g.eskTaseron ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const BolumBasligi('ESK-Taşağıl Çiftliği (Besi)',
            ikon: Icons.agriculture_outlined,
            renk: Renk.turuncu,
            aciklama: 'Çiftliklerimiz toplamına dahil değildir.'),
        GostergeIzgarasi(kartlar: [
          GostergeKarti(
            baslik: 'Besi Hayvanı',
            deger: sayi(g.eskBesiHayvan),
            ikon: Icons.pets,
            renk: Renk.turuncu,
          ),
          GostergeKarti(
            baslik: 'Kesilen Dana',
            deger: sayi(g.eskKesilen),
            ikon: Icons.content_cut,
            renk: Renk.turuncu,
            alt: kesilenAlt,
          ),
          GostergeKarti(
            baslik: 'Gelen Hayvan',
            deger: sayi(g.eskGelen),
            ikon: Icons.local_shipping_outlined,
            renk: Renk.yesil,
            alt: kesilenAlt ?? 'Dışarıdan alınan',
          ),
          if (g.eskSonKesim != null && (g.eskKesilen ?? 0) == 0)
            GostergeKarti(
              baslik: 'Son Kesim',
              deger: sayi(g.eskSonKesim!.adet),
              ikon: Icons.history,
              renk: Renk.turuncu,
              alt: tarihKisa(g.eskSonKesim!.tarih),
            ),
          if (g.eskSonGelen != null && (g.eskGelen ?? 0) == 0)
            GostergeKarti(
              baslik: 'Son Gelen Hayvan',
              deger: sayi(g.eskSonGelen!.adet),
              ikon: Icons.history,
              renk: Renk.yesil,
              alt: tarihKisa(g.eskSonGelen!.tarih),
            ),
          if ((olenDana ?? g.eskOlenDana ?? 0) > 0)
            GostergeKarti(
              baslik: 'Ölen Dana',
              deger: sayi(olenDana ?? g.eskOlenDana),
              ikon: Icons.heart_broken_outlined,
              renk: Renk.turuncu,
            ),
          if (pers > 0 || tas > 0)
            GostergeKarti(
              baslik: 'Personel / Taşeron',
              deger: '${sayi(pers)} / ${sayi(tas)}',
              ikon: Icons.groups_outlined,
              renk: Renk.amber,
            ),
        ]),
      ],
    );
  }
}

/// Kartları telefonda 2, tablette 4 sütun dizer.
class GostergeIzgarasi extends StatelessWidget {
  const GostergeIzgarasi({super.key, required this.kartlar});

  final List<Widget> kartlar;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final sutun = c.maxWidth >= 640 ? 4 : 2;
      const bosluk = 10.0;
      final w = (c.maxWidth - bosluk * (sutun - 1)) / sutun;
      return Wrap(
        spacing: bosluk,
        runSpacing: bosluk,
        children: [for (final k in kartlar) SizedBox(width: w, child: k)],
      );
    });
  }
}

/// Yatay kaydırılabilir sade tablo.
class VeriTablosu extends StatelessWidget {
  const VeriTablosu({
    super.key,
    required this.basliklar,
    required this.satirlar,
    this.vurguluSonSatir = false,
    this.ilkSutunGenislik = 150,
    this.metinSutunlari = const {0},
  });

  final List<String> basliklar;
  final List<List<String>> satirlar;
  final bool vurguluSonSatir;
  final double ilkSutunGenislik;

  /// Sola yaslanacak sütunlar (diğerleri sayısal, sağa yaslı).
  final Set<int> metinSutunlari;

  @override
  Widget build(BuildContext context) {
    TableRow satir(List<String> h, {bool baslik = false, bool vurgu = false}) {
      return TableRow(
        decoration: BoxDecoration(
          color: baslik
              ? Renk.anaAcik
              : vurgu
                  ? const Color(0xFFF1F5F4)
                  : null,
          border: const Border(bottom: BorderSide(color: Renk.cizgi)),
        ),
        children: [
          for (var i = 0; i < basliklar.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Text(
                i < h.length ? h[i] : '',
                textAlign: metinSutunlari.contains(i)
                    ? TextAlign.left
                    : TextAlign.right,
                style: TextStyle(
                  fontSize: baslik ? 12 : 13,
                  fontWeight:
                      baslik || vurgu ? FontWeight.w700 : FontWeight.w400,
                  color: baslik ? Renk.anaKoyu : Renk.yazi,
                ),
              ),
            ),
        ],
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        columnWidths: {0: FixedColumnWidth(ilkSutunGenislik)},
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        children: [
          satir(basliklar, baslik: true),
          for (var i = 0; i < satirlar.length; i++)
            satir(satirlar[i],
                vurgu: vurguluSonSatir && i == satirlar.length - 1),
        ],
      ),
    );
  }
}

/// Günlük süt grafiği: Fethiye + Erentepe yığılmış sütunlar.
class SutGrafigi extends StatelessWidget {
  const SutGrafigi({super.key, required this.gunler});

  final List<GunlukSatir> gunler;

  static const fethiyeRenk = Renk.ana;
  static const erentepeRenk = Color(0xFF7CC4A0);

  @override
  Widget build(BuildContext context) {
    if (gunler.isEmpty) {
      return const BosDurum(
          ikon: Icons.bar_chart, yazi: 'Bu dönemde süt kaydı yok.');
    }
    final enCok = gunler.map((g) => g.sut).fold<double>(0, math.max);
    const yukseklik = 150.0;
    return Column(
      children: [
        SizedBox(
          height: yukseklik + 64,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final g in gunler)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        // Sütunlar, etiketlerden kalan yüksekliğe göre
                        // ölçeklenir; yazı büyük olsa da taşma olmaz.
                        Expanded(
                          child: LayoutBuilder(builder: (context, k) {
                            final h = math.max(0.0, k.maxHeight - 22);
                            return Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(sayi(g.sut),
                                      style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Renk.yazi)),
                                ),
                                const SizedBox(height: 4),
                                _cubuk(g.erentepe.sut, enCok, h, erentepeRenk,
                                    ust: true),
                                _cubuk(g.fethiye.sut, enCok, h, fethiyeRenk),
                              ],
                            );
                          }),
                        ),
                        const SizedBox(height: 6),
                        Text(gunKisa(g.tarih),
                            style: const TextStyle(
                                fontSize: 11, color: Renk.soluk)),
                        Text(gunAy(g.tarih),
                            style: const TextStyle(
                                fontSize: 10, color: Renk.soluk)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Lejant(renk: fethiyeRenk, yazi: 'Fethiye'),
            SizedBox(width: 16),
            _Lejant(renk: erentepeRenk, yazi: 'Erentepe'),
          ],
        ),
      ],
    );
  }

  Widget _cubuk(double v, double enCok, double h, Color renk,
      {bool ust = false}) {
    final y = enCok <= 0 ? 0.0 : (v / enCok) * h;
    return Container(
      height: y,
      decoration: BoxDecoration(
        color: renk,
        borderRadius: ust
            ? const BorderRadius.vertical(top: Radius.circular(4))
            : BorderRadius.zero,
      ),
    );
  }
}

class _Lejant extends StatelessWidget {
  const _Lejant({required this.renk, required this.yazi});
  final Color renk;
  final String yazi;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                  color: renk, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text(yazi, style: const TextStyle(fontSize: 12, color: Renk.soluk)),
        ],
      );
}

/// Önceki / sonraki okları olan açılır seçici (gün ya da hafta).
class Secici<T> extends StatelessWidget {
  const Secici({
    super.key,
    required this.secenekler,
    required this.secili,
    required this.etiket,
    required this.degisti,
  });

  /// Yeniden eskiye sıralı.
  final List<T> secenekler;
  final T secili;
  final String Function(T) etiket;
  final ValueChanged<T> degisti;

  @override
  Widget build(BuildContext context) {
    final i = secenekler.indexOf(secili);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Renk.kart,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Renk.cizgi),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Önceki',
            icon: const Icon(Icons.chevron_left),
            onPressed: i >= 0 && i < secenekler.length - 1
                ? () => degisti(secenekler[i + 1])
                : null,
          ),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                value: i >= 0 ? secili : null,
                isExpanded: true,
                alignment: Alignment.center,
                items: [
                  for (final s in secenekler)
                    DropdownMenuItem<T>(
                      value: s,
                      alignment: Alignment.center,
                      child: Text(etiket(s),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600)),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) degisti(v);
                },
              ),
            ),
          ),
          IconButton(
            tooltip: 'Sonraki',
            icon: const Icon(Icons.chevron_right),
            onPressed: i > 0 ? () => degisti(secenekler[i - 1]) : null,
          ),
        ],
      ),
    );
  }
}

Color ciftlikRengi(String c) {
  switch (c) {
    case 'Şekersüt':
      return Renk.mavi;
    case 'Aslım':
      return Renk.amber;
    case 'Taşağıl':
      return Renk.turuncu;
    case 'Fidanlık':
      return Renk.yesil;
  }
  return Renk.soluk;
}

/// Bir tarım faaliyeti satırı.
class FaaliyetSatiri extends StatelessWidget {
  const FaaliyetSatiri({super.key, required this.kayit, this.tarihGoster = true});

  final TarimKaydi kayit;
  final bool tarihGoster;

  @override
  Widget build(BuildContext context) {
    final r = ciftlikRengi(kayit.ciftlik);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 4,
            height: 38,
            margin: const EdgeInsets.only(right: 10, top: 2),
            decoration: BoxDecoration(
                color: r, borderRadius: BorderRadius.circular(2)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tarihGoster
                      ? '${kayit.ciftlik} · ${tarihKisa(kayit.tarih)}'
                      : kayit.ciftlik,
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700, color: r),
                ),
                const SizedBox(height: 2),
                Text(kayit.faaliyet,
                    style: const TextStyle(
                        fontSize: 14, color: Renk.yazi, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Veri yokken gösterilen ince uyarı kutusu.
class BilgiKutusu extends StatelessWidget {
  const BilgiKutusu({super.key, required this.yazi, this.uyari = false});

  final String yazi;
  final bool uyari;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: uyari ? Renk.amberAcik : Renk.maviAcik,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(uyari ? Icons.warning_amber_rounded : Icons.info_outline,
                size: 20, color: uyari ? Renk.amber : Renk.mavi),
            const SizedBox(width: 8),
            Expanded(
                child: Text(yazi,
                    style: const TextStyle(fontSize: 13.5, color: Renk.yazi))),
          ],
        ),
      );
}

/// Veri alınamadığında gösterilen hata gövdesi (tekrar dene butonlu).
/// Hata metnini kullanıcıya uygun hale getirir: sunucu adresi ve erişim anahtarı ekranda gösterilmez,
/// bağlantı kopmaları anlaşılır cümleye çevrilir.
String hataMetni(String m) {
  var t = m.replaceAll(RegExp(r',?\s*uri=\S+'), '').replaceAll(RegExp(r'anahtar=[0-9a-fA-F]+'), 'anahtar=…').trim();
  if (RegExp(r'connection abort|Connection closed|SocketException|Failed host lookup|timed? ?out|ClientException', caseSensitive: false).hasMatch(t)) {
    t = 'Sunucuyla bağlantı koptu (internet bağlantısı ya da uzun süren işlem). Tekrar deneyin; işlem sunucuda sürüyorsa sonuç hazır olduğunda gelir.';
  }
  return t;
}

class HataGovde extends StatelessWidget {
  const HataGovde({super.key, required this.mesaj, required this.yenile});

  final String mesaj;
  final VoidCallback yenile;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 32),
          const Icon(Icons.cloud_off_outlined, size: 48, color: Renk.soluk),
          const SizedBox(height: 12),
          Text(hataMetni(mesaj),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14.5, color: Renk.yazi)),
          const SizedBox(height: 16),
          Center(
              child: Buton(
                  yazi: 'Tekrar dene', ikon: Icons.refresh, onTap: yenile)),
        ],
      );
}


/// "Eşitle" düğmesi: kaynak tablolardaki (canlı hayvan, tarım) yeni günleri
/// anında rapora çeker ve ekranı yeniler.
class EsitleButonu extends StatelessWidget {
  const EsitleButonu({super.key});

  Future<void> _esitle(BuildContext context) async {
    final d = VeriDeposu.ben;
    try {
      final mesaj = await d.esitle();
      if (context.mounted) bildir(context, mesaj);
    } on VeriHatasi catch (e) {
      if (context.mounted) bildir(context, e.mesaj);
    } catch (_) {
      if (context.mounted) {
        bildir(context, 'Eşitlenemedi. İnternet bağlantınızı kontrol edin.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = VeriDeposu.ben;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) => Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: OutlinedButton.icon(
            onPressed: d.esitleniyor ? null : () => _esitle(context),
            icon: d.esitleniyor
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.sync, size: 18),
            label: Text(d.esitleniyor ? 'Eşitleniyor…' : 'Güncelle / Eşitle'),
          ),
        ),
      ),
    );
  }
}


/// Sekreterlik ve İş Akışı ekranlarındaki "Güncelle" düğmesi: tablodaki en
/// son hali anında çeker. Otomatik görevlerin zamanlamasına dokunmaz.
class TabloGuncelleButonu extends StatelessWidget {
  const TabloGuncelleButonu({super.key});

  Future<void> _guncelle(BuildContext context) async {
    final d = VeriDeposu.ben;
    await d.yenile();
    if (!context.mounted) return;
    bildir(
        context,
        d.hata ??
            'Güncellendi: tablodaki en son hali alındı'
                '${d.veri?.olusturma == null ? '' : ' (${zamanBicim(d.veri!.olusturma!)})'}.');
  }

  @override
  Widget build(BuildContext context) {
    final d = VeriDeposu.ben;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) => d.yukleniyor
          ? const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.4, color: Colors.white)),
            )
          : IconButton(
              tooltip: 'Güncelle / Eşitle',
              icon: const Icon(Icons.sync),
              onPressed: () => _guncelle(context),
            ),
    );
  }
}

/// Grup kartı renkleri: açık zemin, kenar ve koyu yazı (aynı renk ailesinden).
class GrupPaleti {
  const GrupPaleti(this.zemin, this.kenar, this.yazi);
  final Color zemin, kenar, yazi;

  static const yesil = GrupPaleti(Color(0xFFE1F5EE), Color(0xFF9FE1CB), Color(0xFF085041));
  static const amber = GrupPaleti(Color(0xFFFAEEDA), Color(0xFFFAC775), Color(0xFF633806));
  static const cimen = GrupPaleti(Color(0xFFEAF3DE), Color(0xFFC0DD97), Color(0xFF27500A));
  static const mavi = GrupPaleti(Color(0xFFE6F1FB), Color(0xFFB5D4F4), Color(0xFF0C447C));
  static const gri = GrupPaleti(Color(0xFFF1EFE8), Color(0xFFD3D1C7), Color(0xFF444441));
  static const mor = GrupPaleti(Color(0xFFEEEDFE), Color(0xFFCECBF6), Color(0xFF3C3489));
}

/// Menü ikonu: dolu renkli yuvarlak köşeli kare, beyaz simge, altında ad; isteğe bağlı sayı rozeti.
class MenuIkonu {
  const MenuIkonu(this.ad, this.ikon, this.renk, this.ac, {this.rozet});
  final String ad;
  final IconData ikon;
  final Color renk;
  final VoidCallback ac;

  /// Rozet metni (null: rozet yok). Her çizimde yeniden okunur.
  final String? Function()? rozet;
}

/// Renkli zeminli grup kartı: başlık ve telefon ana ekranı gibi sıralı ikonlar (telefonda satırda 4).
class GrupKarti extends StatelessWidget {
  const GrupKarti({super.key, required this.baslik, required this.ikon, required this.palet, required this.ogeler});
  final String baslik;
  final IconData ikon;
  final GrupPaleti palet;
  final List<MenuIkonu> ogeler;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 6),
        decoration: BoxDecoration(
          color: palet.zemin,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: palet.kenar),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
            child: Row(children: [
              Icon(ikon, size: 19, color: palet.yazi),
              const SizedBox(width: 7),
              Text(baslik, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: palet.yazi)),
            ]),
          ),
          LayoutBuilder(builder: (context, c) {
            final sutun = c.maxWidth >= 640 ? 6 : c.maxWidth >= 460 ? 5 : 4;
            final w = c.maxWidth / sutun;
            return Wrap(runSpacing: 6, children: [
              for (final o in ogeler) SizedBox(width: w, child: _MenuIkonuGorunum(o, palet.yazi)),
            ]);
          }),
        ]),
      );
}

class _MenuIkonuGorunum extends StatelessWidget {
  const _MenuIkonuGorunum(this.o, this.yazi);
  final MenuIkonu o;
  final Color yazi;

  @override
  Widget build(BuildContext context) {
    final r = o.rozet?.call();
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: o.ac,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(color: o.renk, borderRadius: BorderRadius.circular(16)),
              child: Icon(o.ikon, color: Colors.white, size: 27),
            ),
            if (r != null)
              Positioned(
                right: -6,
                top: -6,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 20),
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                      color: const Color(0xFFC62828), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 1.5)),
                  child: Text(r, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ),
          ]),
          const SizedBox(height: 6),
          Text(o.ad,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, height: 1.2, fontWeight: FontWeight.w600, color: yazi)),
        ]),
      ),
    );
  }
}
