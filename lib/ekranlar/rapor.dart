import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../bicim.dart';
import '../pdf/rapor_pdf.dart';
import '../servis/rapor_arsivi.dart';
import '../servis/veri_servisi.dart';
import '../tema.dart';
import '../veri/model.dart';
import 'ayarlar.dart';
import 'bilesenler.dart';

/// Üst yöneticiye gönderilecek PDF raporu: önizle, paylaş.
class RaporEkran extends StatefulWidget {
  const RaporEkran({super.key, required this.veri});

  final RaporVerisi veri;

  @override
  State<RaporEkran> createState() => _RaporEkranState();
}

class _RaporEkranState extends State<RaporEkran> {
  /// 0 günlük, 1 haftalık, 2 aylık.
  int _tur = 0;
  bool get _haftalik => _tur == 1;
  bool get _aylik => _tur == 2;
  bool _kaydediliyor = false;
  DateTime? _gun;
  DateTime? _hafta;
  DateTime? _ay;
  bool _mesgul = false;

  @override
  Widget build(BuildContext context) {
    final v = widget.veri;
    final ayar = VeriDeposu.ben.ayar;
    final gunler = v.gunler;
    final haftalar = v.haftalar;
    final gun = (_gun != null && gunler.contains(_gun))
        ? _gun
        : (v.sonGun != null && gunler.contains(v.sonGun)
            ? v.sonGun
            : (gunler.isEmpty ? null : gunler.first));
    final hafta = (_hafta != null && haftalar.contains(_hafta))
        ? _hafta
        : (haftalar.isEmpty ? null : haftalar.first);
    final aylar = <DateTime>{for (final d in gunler) DateTime(d.year, d.month)}.toList()
      ..sort((a, b) => b.compareTo(a));
    final ay = (_ay != null && aylar.contains(_ay)) ? _ay : (aylar.isEmpty ? null : aylar.first);
    final hazir = _aylik ? ay != null : (_haftalik ? hafta != null : gun != null);

    return ListView(
      key: const Key('rapor-liste'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
                value: 0,
                label: Text('Günlük'),
                icon: Icon(Icons.today_outlined)),
            ButtonSegment(
                value: 1,
                label: Text('Haftalık'),
                icon: Icon(Icons.date_range_outlined)),
            ButtonSegment(
                value: 2,
                label: Text('Aylık'),
                icon: Icon(Icons.calendar_month_outlined)),
          ],
          selected: {_tur},
          onSelectionChanged: (s) => setState(() => _tur = s.first),
        ),
        const SizedBox(height: 12),
        if (_tur == 0 && gun != null)
          Secici<DateTime>(
            secenekler: gunler,
            secili: gun,
            etiket: tarihUzun,
            degisti: (d) => setState(() => _gun = d),
          ),
        if (_haftalik && hafta != null)
          Secici<DateTime>(
            secenekler: haftalar,
            secili: hafta,
            etiket: haftaEtiketi,
            degisti: (d) => setState(() => _hafta = d),
          ),
        if (_aylik && ay != null)
          Secici<DateTime>(
            secenekler: aylar,
            secili: ay,
            etiket: ayEtiketi,
            degisti: (d) => setState(() => _ay = d),
          ),
        if (!hazir)
          const BilgiKutusu(
              uyari: true, yazi: 'Rapor oluşturmak için henüz veri yok.'),
        Panel(
          baslik: 'Raporun içeriği',
          child: Text(
            _aylik
                ? '• Özet göstergeler (aylık süt, ortalama verim, satılan süt, '
                    'personel, doğan buzağı, kayıplar, kesilen dana)\n'
                    '• Haftalara göre süt üretimi ve satılamayan süt\n'
                    '• İşletme bazlı canlı hayvan tablosu (ay toplamı)\n'
                    '• Sürüden çıkanlar, doğumlar ve girişler\n'
                    '• Fethiye / Erentepe ay başı–ay sonu sürü değişimi\n'
                    '• Ayın tarımsal faaliyetleri\n'
                    '• Ekim alanları, hasat/verim ve besi planı\n'
                    '• Günlük süt üretimi tablosu'
                : _haftalik
                ? '• Özet göstergeler (haftalık süt, ortalama verim, satılan süt, '
                    'personel, doğan buzağı, kesilen dana)\n'
                    '• Günlük süt üretimi tablosu\n'
                    '• İşletme bazlı canlı hayvan tablosu\n'
                    '• Fethiye / Erentepe sürü değişimi\n'
                    '• Haftanın tarımsal faaliyetleri\n'
                    '• Ekim alanları, hasat/verim ve besi planı'
                : '• Özet göstergeler (hayvan, sağılan, süt, satılan süt, '
                    'personel, doğan buzağı, kesilen dana)\n'
                    '• İşletme bazlı canlı hayvan tablosu\n'
                    '• Fethiye / Erentepe önceki günle karşılaştırma\n'
                    '• Günün tarımsal faaliyetleri',
            style: const TextStyle(fontSize: 14, height: 1.5, color: Renk.yazi),
          ),
        ),
        if (ayar.hazirlayan.trim().isEmpty || ayar.alici.trim().isEmpty)
          BilgiKutusu(
            yazi: 'Raporun başına hitap (ör. "Sayın Genel Müdürüm") ve sonuna '
                'adınız/ünvanınız eklenebilir. Ayarlar\'dan girin.',
          ),
        if (ayar.hazirlayan.trim().isEmpty || ayar.alici.trim().isEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const AyarlarEkran()));
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.settings_outlined),
              label: const Text('Rapor bilgilerini düzenle'),
            ),
          ),
        const SizedBox(height: 8),
        Buton(
          yazi: 'Önizle',
          ikon: Icons.visibility_outlined,
          renk: ButonRenk.ikincil,
          onTap: hazir ? () => _onizle(v, gun, hafta, ay, ayar) : null,
        ),
        if (_aylik) ...[
          const SizedBox(height: 10),
          Buton(
            yazi: 'Drive\'a kaydet (Haftalık Faaliyet Raporları)',
            ikon: Icons.cloud_upload_outlined,
            renk: ButonRenk.ikincil,
            mesgul: _kaydediliyor,
            onTap: hazir ? () => _aylikDriveKaydet(v, ay!, ayar) : null,
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(
              'Her ay için tek dosya tutulur; ay devam ederken tekrar kaydedilirse dosya güncellenir.',
              style: TextStyle(fontSize: 12, color: Renk.soluk),
            ),
          ),
        ],
        if (_haftalik) ...[
          const SizedBox(height: 10),
          Buton(
            yazi: 'Drive\'a kaydet (Haftalık Faaliyet Raporları)',
            ikon: Icons.cloud_upload_outlined,
            renk: ButonRenk.ikincil,
            mesgul: _kaydediliyor,
            onTap: hazir ? () => _driveKaydet(v, hafta!, ayar) : null,
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(
              'Bu haftanın raporu, yeni veri geldikçe Drive\'da otomatik güncellenir.',
              style: TextStyle(fontSize: 12, color: Renk.soluk),
            ),
          ),
          if (RaporArsivi.sonDurum != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
              child: Text('Son otomatik kayıt: ${RaporArsivi.sonDurum}',
                  style: const TextStyle(fontSize: 12, color: Renk.soluk)),
            ),
        ],
        const SizedBox(height: 10),
        Buton(
          yazi: 'Paylaş (e-posta, WhatsApp…)',
          ikon: Icons.share_outlined,
          mesgul: _mesgul,
          onTap: hazir ? () => _paylas(v, gun, hafta, ay, ayar) : null,
        ),
      ],
    );
  }

  Future<Uint8List> _olustur(RaporVerisi v, DateTime? gun, DateTime? hafta,
      DateTime? ay, RaporAyari a) {
    if (_aylik) return aylikRaporPdf(v, ay!, a);
    return _haftalik
        ? haftalikRaporPdf(v, hafta!, a)
        : gunlukRaporPdf(v, gun!, a);
  }

  String _dosyaAdi(DateTime? gun, DateTime? hafta, DateTime? ay) => _aylik
      ? aylikRaporDosyaAdi(ay!)
      : (_haftalik ? haftalikDosyaAdi(hafta!) : gunlukDosyaAdi(gun!));

  void _onizle(RaporVerisi v, DateTime? gun, DateTime? hafta, DateTime? ay,
      RaporAyari a) {
    final ad = _dosyaAdi(gun, hafta, ay);
    final baslik = _aylik
        ? ayEtiketi(ay!)
        : (_haftalik ? haftaEtiketi(hafta!) : tarihKisa(gun!));
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text('Önizleme · $baslik')),
        body: PdfPreview(
          build: (_) => _olustur(v, gun, hafta, ay, a),
          pdfFileName: ad,
          canChangePageFormat: false,
          canChangeOrientation: false,
          canDebug: false,
          allowPrinting: true,
          allowSharing: true,
        ),
      ),
    ));
  }

  Future<void> _driveKaydet(RaporVerisi v, DateTime hafta, RaporAyari a) async {
    try {
      final b = await haftalikRaporPdf(v, hafta, a);
      await _driveyeYaz(b, haftalikDosyaAdi(hafta));
    } catch (e) {
      if (mounted) bildir(context, 'Rapor oluşturulamadı: $e');
    }
  }

  Future<void> _aylikDriveKaydet(RaporVerisi v, DateTime ay, RaporAyari a) async {
    try {
      final b = await aylikRaporPdf(v, ay, a);
      await _driveyeYaz(b, aylikRaporDosyaAdi(ay));
    } catch (e) {
      if (mounted) bildir(context, 'Rapor oluşturulamadı: $e');
    }
  }

  Future<void> _driveyeYaz(Uint8List b, String ad) async {
    if (_kaydediliyor) return;
    setState(() => _kaydediliyor = true);
    try {
      final m = await VeriDeposu.ben.raporuDriveKaydet(ad, b);
      if (mounted) bildir(context, m);
    } catch (e) {
      if (mounted) bildir(context, 'Drive\'a kaydedilemedi: $e');
    } finally {
      if (mounted) setState(() => _kaydediliyor = false);
    }
  }

  Future<void> _paylas(RaporVerisi v, DateTime? gun, DateTime? hafta,
      DateTime? ay, RaporAyari a) async {
    setState(() => _mesgul = true);
    try {
      final b = await _olustur(v, gun, hafta, ay, a);
      // Haftalık rapor paylaşılırken Drive'daki arşive de otomatik kaydedilir.
      if (_haftalik) unawaited(_driveyeYaz(b, haftalikDosyaAdi(hafta!)));
      await Printing.sharePdf(bytes: b, filename: _dosyaAdi(gun, hafta, ay));
    } catch (e) {
      if (mounted) bildir(context, 'Rapor oluşturulamadı: $e');
    } finally {
      if (mounted) setState(() => _mesgul = false);
    }
  }
}
