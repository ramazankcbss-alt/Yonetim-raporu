// Kaynak Merkezi: Drive'daki dosyaların uygulamadaki kullanım durumu ve sisteme dahil edilen dosyaların genel analizi.
// KVKK: içerik sunucuda maskelenmiş olarak gelir (kişi bilgisi, küpe / hayvan numarası, kişi bazında ücret).

class KmDosya {
  const KmDosya({
    required this.id,
    required this.ad,
    required this.tur,
    required this.klasor,
    this.guncelleme,
    this.boyut = 0,
    required this.durum,
    this.kullanim = '',
    this.konu = 'Genel',
    this.dahilTarih,
    this.hata = '',
  });
  final String id, ad, tur, klasor, durum, kullanim, konu, hata;
  final DateTime? guncelleme, dahilTarih;
  final int boyut;

  /// Sisteme dahil edilebilir mi (işlenmemiş ya da kaynak envanterinde olup kullanılmayan).
  bool get dahilEdilebilir =>
      durum == 'islenmedi' || durum == 'envanterde' || durum == 'guncellenmis' || durum == 'okunamadi' || durum == 'haric';

  /// Bugün sisteme alındı mı.
  bool get bugunAlindi {
    final t = dahilTarih?.toLocal(), n = DateTime.now();
    return (durum == 'dahil' || durum == 'guncellenmis') && t != null && t.year == n.year && t.month == n.month && t.day == n.day;
  }
  /// Kapsam: yalnızca Excel, E-Tablo ve CSV; teklif / sipariş dosyaları hariç.
  bool get okunabilir =>
      RegExp(r'google-apps\.spreadsheet|spreadsheetml|ms-excel|text/csv').hasMatch(tur) &&
      !RegExp(r'tekl[iı]f|sipar[iı][şs]|proforma').hasMatch(ad.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase());

  String get turAdi {
    if (tur.contains('google-apps.shortcut')) return 'Kısayol';
    if (tur.contains('google-apps.spreadsheet')) return 'E-Tablo';
    if (RegExp(r'spreadsheetml|ms-excel').hasMatch(tur)) return 'Excel';
    if (tur.contains('csv')) return 'CSV';
    if (tur.contains('pdf')) return 'PDF';
    if (tur.startsWith('image/')) return 'Görsel';
    if (RegExp(r'google-apps.document|msword|wordprocessing').hasMatch(tur)) return 'Belge';
    if (tur.contains('presentation')) return 'Sunum';
    if (tur.startsWith('video/')) return 'Video';
    return 'Diğer';
  }

  static KmDosya json(Map v) => KmDosya(
        id: '${v['id']}',
        ad: '${v['ad'] ?? ''}',
        tur: '${v['tur'] ?? ''}',
        klasor: '${v['klasor'] ?? ''}',
        guncelleme: DateTime.tryParse('${v['guncelleme'] ?? ''}'),
        boyut: (v['boyut'] as num?)?.toInt() ?? 0,
        durum: '${v['durum'] ?? 'islenmedi'}',
        kullanim: '${v['kullanim'] ?? v['kaynak'] ?? ''}',
        konu: '${v['konu'] ?? 'Genel'}',
        dahilTarih: DateTime.tryParse('${v['dahilTarih'] ?? ''}'),
        hata: '${v['hata'] ?? ''}',
      );
}

const kmDurumAdlari = {
  'kullaniliyor': 'Kullanılıyor',
  'dahil': 'Sisteme dahil',
  'guncellenmis': 'Güncelleme var',
  'envanterde': 'Okunuyor, kullanılmıyor',
  'okunamadi': 'Okunamadı',
  'desteklenmiyor': 'Desteklenmeyen tür',
  'haric': 'Sistemden çıkarıldı',
  'kapsamdisi': 'Kapsam dışı',
  'islenmedi': 'İşlenmedi',
  'kopya': 'Kopya / kısayol (asıl dosya okunuyor)',
  'uretilen': 'Uygulamanın dosyası',
  'kvkk': 'KVKK – dahil edilemez',
};

class KmListe {
  const KmListe(
      {this.hazir = false, this.taraniyor = false, this.olusturma, this.dosyalar = const [], this.otoAcik = true, this.otoSon, this.otoAlinan = 0, this.otoKalan = 0, this.otoHatali = 0});
  final bool hazir, taraniyor, otoAcik;
  final DateTime? otoSon;
  final int otoAlinan, otoKalan, otoHatali;
  final DateTime? olusturma;
  final List<KmDosya> dosyalar;

  static KmListe json(Map v) => KmListe(
        hazir: v['hazir'] == true,
        taraniyor: v['taraniyor'] == true,
        olusturma: DateTime.tryParse('${v['olusturma'] ?? ''}'),
        dosyalar: [for (final d in (v['dosyalar'] as List? ?? const [])) if (d is Map) KmDosya.json(d)],
        otoAcik: (v['oto'] as Map?)?['acik'] != false,
        otoSon: DateTime.tryParse('${((v['oto'] as Map?)?['son'] as Map?)?['tarih'] ?? ''}'),
        otoAlinan: ((((v['oto'] as Map?)?['son'] as Map?)?['alinan']) as num?)?.toInt() ?? 0,
        otoKalan: ((((v['oto'] as Map?)?['son'] as Map?)?['kalan']) as num?)?.toInt() ?? 0,
        otoHatali: ((((v['oto'] as Map?)?['son'] as Map?)?['hatali']) as num?)?.toInt() ?? 0,
      );
}

class KmSayfa {
  const KmSayfa(this.ad, this.satirlar, {this.baslikSatiri = -1, this.kvkk = false, this.maskeliSutun = 0, this.notlar = const []});
  final String ad;
  final List<List<String>> satirlar;
  final int baslikSatiri, maskeliSutun;
  final bool kvkk;
  final List<(String, String)> notlar;
}

class KmIcerik {
  const KmIcerik({required this.ad, this.konu = 'Genel', this.sayfalar = const [], this.metin, this.tarih});
  final String ad, konu;
  final List<KmSayfa> sayfalar;
  final String? metin;
  final DateTime? tarih;

  static KmIcerik json(Map v) => KmIcerik(
        ad: '${v['ad'] ?? ''}',
        konu: '${v['konu'] ?? 'Genel'}',
        tarih: DateTime.tryParse('${v['tarih'] ?? ''}'),
        metin: v['metin'] is String ? v['metin'] as String : null,
        sayfalar: [
          for (final s in (v['sayfalar'] as List? ?? const []))
            if (s is Map)
              KmSayfa(
                '${s['ad']}',
                [for (final r in (s['satirlar'] as List? ?? const [])) [for (final x in (r as List)) '${x ?? ''}']],
                baslikSatiri: (s['baslikSatiri'] as num?)?.toInt() ?? -1,
                kvkk: s['kvkk'] == true,
                maskeliSutun: (s['maskeliSutun'] as num?)?.toInt() ?? 0,
                notlar: [for (final n in (s['notlar'] as List? ?? const [])) if (n is List && n.length > 1) ('${n[0]}', '${n[1]}')],
              ),
        ],
      );
}

/// Türkçe biçimli sayı ("1.234,56", "%9,2", "15,54 ₺") → double.
double? kmSayi(String s) {
  var t = s.trim().replaceAll(RegExp(r'[%₺\s]|TL$|kg$|lt$|L$'), '');
  if (t.isEmpty || !RegExp(r'^-?[\d.,]+$').hasMatch(t)) return null;
  if (t.contains(',')) {
    t = t.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(t)) {
    t = t.replaceAll('.', '');
  }
  return double.tryParse(t);
}

class KmSutunOzeti {
  const KmSutunOzeti(this.ad, this.adet, this.toplam, this.min, this.max);
  final String ad;
  final int adet;
  final double toplam, min, max;
  double get ortalama => adet == 0 ? 0 : toplam / adet;
}

class KmSayfaAnalizi {
  const KmSayfaAnalizi(this.ad, this.satir, this.sutun, this.dolu, this.sayisal, {this.kvkk = false, this.maskeliSutun = 0});
  final String ad;
  final int satir, sutun, dolu, maskeliSutun;
  final bool kvkk;
  final List<KmSutunOzeti> sayisal;
}

/// Bir sayfanın genel analizi: boyut, dolu hücre ve sayısal sütunların özeti (başlık satırının altındaki bütün satırlar).
KmSayfaAnalizi kmSayfaAnalizi(KmSayfa s) {
  final sutun = s.satirlar.fold<int>(0, (a, r) => r.length > a ? r.length : a);
  final dolu = s.satirlar.fold<int>(0, (a, r) => a + r.where((x) => x.isNotEmpty).length);
  final bas = s.baslikSatiri;
  final l = <KmSutunOzeti>[];
  for (var j = 0; j < sutun; j++) {
    final ad = bas >= 0 && j < s.satirlar[bas].length && s.satirlar[bas][j].isNotEmpty ? s.satirlar[bas][j] : 'Sütun ${j + 1}';
    var adet = 0, metin = 0;
    double top = 0, mn = double.infinity, mx = -double.infinity;
    for (var i = bas + 1; i < s.satirlar.length; i++) {
      final r = s.satirlar[i];
      if (j >= r.length || r[j].isEmpty) continue;
      final v = kmSayi(r[j]);
      if (v == null) {
        metin++;
        continue;
      }
      adet++;
      top += v;
      if (v < mn) mn = v;
      if (v > mx) mx = v;
    }
    if (adet >= 2 && adet >= metin) l.add(KmSutunOzeti(ad, adet, top, mn, mx));
  }
  return KmSayfaAnalizi(s.ad, s.satirlar.length, sutun, dolu, l, kvkk: s.kvkk, maskeliSutun: s.maskeliSutun);
}

/// Metin (PDF / görsel / belge) içinden "etiket … sayı" satırları.
List<(String, String)> kmMetinDegerleri(String metin) {
  final o = <(String, String)>[];
  for (final satir in metin.split('\n')) {
    final m = RegExp(r'^\s*([A-Za-zÇĞİÖŞÜçğıöşü][^:\d]{2,60}?)\s*[:=]?\s*(-?\d[\d.,]*\s*(?:%|₺|TL|kg|lt|adet|da|dekar|ton)?)\s*$').firstMatch(satir);
    if (m != null) o.add((m.group(1)!.trim(), m.group(2)!.trim()));
  }
  return o;
}
