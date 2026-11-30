// Yönetici Gelişimi: başarı durumu, eksikler, göz ardı edilenler, üst yönetim ve ekip ilişkileri,
// ilerleme ve öneriler. Yalnızca uygulama sahibine özeldir (özel dosya; paylaşılmaz).
// Değerlendirme iki kaynağa dayanır: (1) Kritik Göstergeler'in sonuçları, (2) "Yönetici Gelişimi"
// sayfasına girilen kayıtlar (karar, açık konu, üst yönetime öneri, ekip toplantısı, saha ziyareti vb.).
// Ölçütler ekranda açıkça yazılır; kayıt yoksa değerlendirme yapılmaz, eksik olarak gösterilir.
// KVKK: kişi adı tutulmaz; ilişkiler yalnızca etkileşim türü, sayısı ve sonucu olarak izlenir.

import 'kritik.dart';
import 'model.dart' show tarihEsnek;

const gelisimTurleri = [
  'Karar',
  'Açık konu',
  'Üst yönetime öneri',
  'Üst yönetim toplantısı',
  'Üst yönetim talebi',
  'Ekip toplantısı',
  'Saha ziyareti',
  'Yetki devri',
  'Takdir / geri bildirim',
  'Alınan geri bildirim',
  'Öz değerlendirme',
  'Eğitim / gelişim',
];

/// Öz değerlendirmede puanlanan alanlar (sistemin ölçtüğü alanlarla aynı adlar).
const ozAlanlari = [
  'Teknik sonuçlar',
  'Hedef yönetimi',
  'Karar ve uygulama',
  'Üst yönetimle ilişki',
  'Ekip ve yetki devri',
  'Saha varlığı',
  'Açık konuların yönetimi',
];

/// "Alan=puan; Alan=puan" → {alan: puan}
Map<String, int> ozPuanlari(String etiket) => {
      for (final p in etiket.split(';'))
        if (p.contains('=') && int.tryParse(p.split('=').last.trim()) != null) p.split('=').first.trim(): int.parse(p.split('=').last.trim()),
    };

/// Ekip Görüş Anketi özeti (sunucudan; yalnızca dönem ortalamaları).
class AnketDonem {
  const AnketDonem(this.donem, this.n, this.ort);
  final String donem;
  final int n;
  final List<double>? ort;
}

class AnketOzet {
  const AnketOzet({this.url = '', this.sorular = const [], this.donemler = const []});
  final String url;
  final List<String> sorular;
  final List<AnketDonem> donemler;

  static AnketOzet? json(Object? v) {
    if (v is! Map) return null;
    return AnketOzet(
      url: '${v['url'] ?? ''}',
      sorular: [for (final x in (v['sorular'] as List? ?? const [])) '$x'],
      donemler: [
        for (final d in (v['donemler'] as List? ?? const []))
          if (d is Map)
            AnketDonem('${d['donem']}', (d['n'] as num?)?.toInt() ?? 0,
                d['ort'] is List ? [for (final x in d['ort'] as List) (x as num).toDouble()] : null),
      ],
    );
  }
}
const gelisimDurumlari = ['Açık', 'Uygulanıyor', 'Tamamlandı', 'Sonuç alındı', 'Onaylandı', 'Reddedildi', 'İptal'];
const _kapali = {'Tamamlandı', 'Sonuç alındı', 'Onaylandı', 'Reddedildi', 'İptal'};

class GelisimKaydi {
  const GelisimKaydi(
      {this.tarih, required this.tur, required this.konu, this.aciklama = '', this.takip, this.durum = 'Açık', this.sonuc = '', this.etiket = '', this.satir = 0});
  final DateTime? tarih, takip;
  final String tur, konu, aciklama, durum, sonuc, etiket;

  /// Üst yönetim talebinde, kapatıldığında sunucunun yazdığı yanıt tarihi.
  DateTime? get yanitTarihi {
    final m = RegExp(r'Yanıt:\s*(\S+)').firstMatch(etiket);
    return m == null ? null : tarihEsnek(m.group(1));
  }
  final int satir;
  bool get acik => !_kapali.contains(durum);

  static GelisimKaydi? oku(Object? v) {
    if (v is! List) return null;
    String m(int i) => i < v.length ? '${v[i] ?? ''}'.trim() : '';
    if (m(1).isEmpty || m(2).isEmpty) return null;
    return GelisimKaydi(
      tarih: tarihEsnek(v.isNotEmpty ? v[0] : null),
      tur: m(1),
      konu: m(2),
      aciklama: m(3),
      takip: tarihEsnek(v.length > 4 ? v[4] : null),
      durum: m(5).isEmpty ? 'Açık' : m(5),
      sonuc: m(6),
      etiket: v.length > 8 ? m(7) : '',
      satir: v.length > 8 && v[8] is num ? (v[8] as num).toInt() : (v.length == 8 && v[7] is num ? (v[7] as num).toInt() : 0),
    );
  }
}

enum Duzey { guclu, iyi, gelisiyor, zayif, veriYok }

String duzeyAdi(Duzey d) => switch (d) {
      Duzey.guclu => 'Güçlü',
      Duzey.iyi => 'İyi',
      Duzey.gelisiyor => 'Gelişiyor',
      Duzey.zayif => 'Zayıf',
      Duzey.veriYok => 'Kayıt yok',
    };

class GelisimAlani {
  const GelisimAlani(this.ad, this.duzey, this.durum, this.olcut);
  final String ad, durum, olcut;
  final Duzey duzey;
}

class GelisimOneri {
  const GelisimOneri(this.oncelik, this.baslik, this.aciklama);

  /// 1 = en acil
  final int oncelik;
  final String baslik, aciklama;
}

class GelisimHafta {
  const GelisimHafta(this.bas, this.karar, this.tamamlanan, this.ustYonetim, this.ekip, this.saha);
  final DateTime bas;
  final int karar, tamamlanan, ustYonetim, ekip, saha;
  int get toplam => karar + ustYonetim + ekip + saha;
}

class GelisimDegerlendirme {
  const GelisimDegerlendirme({
    required this.genel,
    required this.alanlar,
    required this.oneriler,
    required this.gozArdi,
    required this.ustYonetim,
    required this.ekip,
    required this.haftalar,
    this.ozKarsilastirma = const [],
    this.ozTarih,
    this.geriBildirim = const [],
    this.anket,
  });

  /// (alan, öz puan 1–5 ya da null, ölçülen düzey)
  final List<(String, int?, Duzey)> ozKarsilastirma;
  final DateTime? ozTarih;

  /// (etiket, değer)
  final List<(String, String)> geriBildirim;
  final AnketOzet? anket;
  final Duzey genel;
  final List<GelisimAlani> alanlar;
  final List<GelisimOneri> oneriler;

  /// (konu, açıklama)
  final List<(String, String)> gozArdi;

  /// (etiket, değer)
  final List<(String, String)> ustYonetim, ekip;
  final List<GelisimHafta> haftalar;
}

Duzey _ortalama(Iterable<Duzey> l) {
  const puan = {Duzey.guclu: 4, Duzey.iyi: 3, Duzey.gelisiyor: 2, Duzey.zayif: 1};
  final p = [for (final d in l) if (puan.containsKey(d)) puan[d]!];
  if (p.isEmpty) return Duzey.veriYok;
  final o = p.reduce((a, b) => a + b) / p.length;
  return o >= 3.5 ? Duzey.guclu : o >= 2.5 ? Duzey.iyi : o >= 1.75 ? Duzey.gelisiyor : Duzey.zayif;
}

/// Gösterge adı → karar/konu metninde aranacak anahtar sözcükler (küçük harf).
const _anahtar = {
  'Satılamayan süt': ['satılamayan', 'süt fire', 'süt kaybı'],
  'Sağmal sayısı': ['sağmal', 'sürü yenileme'],
  'Mastit': ['mastit'],
  'Gebelik oranı': ['gebelik', 'tohumlama'],
  'Tekrarlayan tohumlama': ['tohumlama'],
  'Tohumlamaya uygun düve': ['düve'],
  'Süt başına yem maliyeti': ['yem maliyet', 'rasyon'],
  'Rasyon: yem tüketimi': ['rasyon', 'yem tüketim'],
  'Kaba yem stoku': ['silaj', 'yem stok', 'kaba yem', 'yonca'],
  'Süt kalitesi': ['süt analiz', 'somatik', 'süt kalite'],
};

String _t(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

GelisimDegerlendirme gelisimDegerlendir({required List<GelisimKaydi> kayitlar, KritikSonuc? kritik, required DateTime bugun, AnketOzet? anket}) {
  final gun = DateTime(bugun.year, bugun.month, bugun.day);
  bool son(GelisimKaydi k, int g) => k.tarih != null && !k.tarih!.isBefore(gun.subtract(Duration(days: g))) && !k.tarih!.isAfter(gun);
  Iterable<GelisimKaydi> tur(String t) => kayitlar.where((k) => k.tur == t);
  int say(String t, int g) => tur(t).where((k) => son(k, g)).length;
  final gecikmis = [for (final k in kayitlar) if (k.acik && k.takip != null && k.takip!.isBefore(gun)) k];

  final alanlar = <GelisimAlani>[];

  // 1) Teknik sonuçlar
  if (kritik != null) {
    final g = kritik.gostergeler;
    final olculen = g.where((x) => x.durum != KDurum.veriYok).length;
    final uyari = g.where((x) => x.durum == KDurum.uyari).length;
    final oran = olculen == 0 ? null : (olculen - uyari) / olculen;
    alanlar.add(GelisimAlani(
      'Teknik sonuçlar',
      oran == null ? Duzey.veriYok : oran >= 0.8 ? Duzey.guclu : oran >= 0.6 ? Duzey.iyi : oran >= 0.4 ? Duzey.gelisiyor : Duzey.zayif,
      '$olculen ölçülen göstergenin $uyari tanesi uyarıda',
      'Uyarıda olmayan göstergelerin oranı: %80 ve üzeri güçlü, %60 iyi, %40 gelişiyor.',
    ));
    final hedefli = g.where((x) => x.hedef != null).length;
    alanlar.add(GelisimAlani(
      'Hedef yönetimi',
      hedefli >= 5 ? Duzey.guclu : hedefli >= 3 ? Duzey.iyi : hedefli >= 1 ? Duzey.gelisiyor : Duzey.zayif,
      hedefli == 0 ? 'Hiçbir göstergenin hedefi yok' : '${g.length} göstergenin $hedefli tanesinin hedefi var',
      'Hedefli gösterge sayısı: 5 ve üzeri güçlü, 3–4 iyi, 1–2 gelişiyor.',
    ));
  }

  // 2) Karar ve uygulama
  final karar28 = say('Karar', 28);
  final kararlar = tur('Karar').toList();
  final eskiKarar = kararlar.where((k) => k.tarih != null && k.tarih!.isBefore(gun.subtract(const Duration(days: 14)))).toList();
  final kapananEski = eskiKarar.where((k) => k.durum == 'Tamamlandı' || k.durum == 'Sonuç alındı').length;
  final gecikenKarar = gecikmis.where((k) => k.tur == 'Karar').length;
  Duzey kd;
  if (kararlar.isEmpty) {
    kd = Duzey.zayif;
  } else if (karar28 >= 4 && gecikenKarar == 0) {
    kd = Duzey.guclu;
  } else if (karar28 >= 2) {
    kd = gecikenKarar > 0 ? Duzey.gelisiyor : Duzey.iyi;
  } else {
    kd = Duzey.gelisiyor;
  }
  alanlar.add(GelisimAlani(
    'Karar ve uygulama',
    kd,
    kararlar.isEmpty
        ? 'Kayıtlı karar yok'
        : 'Son 4 haftada $karar28 karar · ${eskiKarar.isEmpty ? '' : '14 günü geçen ${eskiKarar.length} kararın $kapananEski tanesi sonuçlandı · '}$gecikenKarar geciken',
    'Haftada en az bir karar (4 haftada 4) ve geciken karar olmaması güçlü sayılır.',
  ));

  // 3) Üst yönetim
  final oneri30 = tur('Üst yönetime öneri').where((k) => son(k, 30)).toList();
  final ustTop30 = say('Üst yönetim toplantısı', 30);
  final onay = tur('Üst yönetime öneri').where((k) => k.durum == 'Onaylandı' || k.durum == 'Sonuç alındı').length;
  final red = tur('Üst yönetime öneri').where((k) => k.durum == 'Reddedildi').length;
  final bekleyen = tur('Üst yönetime öneri').where((k) => k.acik).length;
  alanlar.add(GelisimAlani(
    'Üst yönetimle ilişki',
    oneri30.isNotEmpty && onay > 0 ? Duzey.guclu : oneri30.isNotEmpty ? Duzey.iyi : ustTop30 > 0 ? Duzey.gelisiyor : Duzey.zayif,
    'Son 30 günde ${oneri30.length} yazılı öneri, $ustTop30 toplantı',
    'Rakamlı yazılı öneri sunulması ve onay alınması esas alınır; yalnızca toplantı gelişiyor sayılır.',
  ));

  // 3b) Üst yönetim talepleri: zamanında yanıt
  final talepler = tur('Üst yönetim talebi').toList();
  final talepKapali = [for (final k in talepler) if (!k.acik && k.takip != null && k.yanitTarihi != null) k];
  final zamaninda = talepKapali.where((k) => !k.yanitTarihi!.isAfter(k.takip!)).length;
  final talepGeciken = gecikmis.where((k) => k.tur == 'Üst yönetim talebi').length;
  final talepOran = talepKapali.isEmpty ? null : zamaninda / talepKapali.length;
  if (talepler.isNotEmpty) {
    var td = talepOran == null ? Duzey.gelisiyor : talepOran >= 0.9 ? Duzey.guclu : talepOran >= 0.75 ? Duzey.iyi : talepOran >= 0.5 ? Duzey.gelisiyor : Duzey.zayif;
    if (talepGeciken > 0 && (td == Duzey.guclu || td == Duzey.iyi)) td = Duzey.gelisiyor;
    alanlar.add(GelisimAlani(
      'Üst yönetim taleplerine yanıt',
      td,
      '${talepler.length} talep · ${talepOran == null ? 'sonuçlanan talep yok' : 'zamanında yanıt %${(talepOran * 100).round()}'} · $talepGeciken geciken',
      'İstenen tarihte ya da öncesinde yanıtlanan taleplerin oranı: %90 güçlü, %75 iyi, %50 gelişiyor; geciken talep varsa en fazla gelişiyor.',
    ));
  }

  // 4) Ekip
  final ekip30 = say('Ekip toplantısı', 30), yetki30 = say('Yetki devri', 30), takdir30 = say('Takdir / geri bildirim', 30);
  final ep = (ekip30 >= 2 ? 1 : 0) + (ekip30 >= 4 ? 1 : 0) + (yetki30 >= 1 ? 1 : 0) + (takdir30 >= 1 ? 1 : 0);
  alanlar.add(GelisimAlani(
    'Ekip ve yetki devri',
    ep >= 3 ? Duzey.guclu : ep == 2 ? Duzey.iyi : ep == 1 ? Duzey.gelisiyor : Duzey.zayif,
    'Son 30 günde $ekip30 ekip toplantısı, $yetki30 yetki devri, $takdir30 takdir / geri bildirim',
    'Haftalık ekip toplantısı, en az bir yetki devri ve bir takdir/geri bildirim güçlü sayılır.',
  ));

  // 4b) Ekip algısı: isimsiz anketin son geçerli dönemi (en az 5 yanıt)
  final gecerli = anket?.donemler.where((d) => d.ort != null).toList() ?? const <AnketDonem>[];
  if (gecerli.isNotEmpty) {
    final d = gecerli.last, ort = d.ort!.reduce((a, b) => a + b) / d.ort!.length;
    alanlar.add(GelisimAlani(
      'Ekip algısı (anket)',
      ort >= 4.2 ? Duzey.guclu : ort >= 3.6 ? Duzey.iyi : ort >= 3.0 ? Duzey.gelisiyor : Duzey.zayif,
      '${d.donem}: ${d.n} yanıt, ortalama ${ort.toStringAsFixed(2).replaceAll('.', ',')} / 5',
      'İsimsiz anketin beş sorusunun ortalaması: 4,2 ve üzeri güçlü, 3,6 iyi, 3,0 gelişiyor.',
    ));
  }

  // 5) Saha
  final saha30 = say('Saha ziyareti', 30);
  alanlar.add(GelisimAlani(
    'Saha varlığı',
    saha30 >= 5 ? Duzey.guclu : saha30 >= 3 ? Duzey.iyi : saha30 >= 1 ? Duzey.gelisiyor : Duzey.zayif,
    'Son 30 günde $saha30 saha ziyareti',
    'Haftada en az bir çiftlik ziyareti (30 günde 5) güçlü sayılır.',
  ));

  // 6) Açık konuların yönetimi
  final acikKonu = tur('Açık konu').where((k) => k.acik).toList();
  final gecikenKonu = gecikmis.where((k) => k.tur == 'Açık konu').length;
  alanlar.add(GelisimAlani(
    'Açık konuların yönetimi',
    acikKonu.isEmpty ? Duzey.guclu : gecikenKonu == 0 && acikKonu.length <= 5 ? Duzey.iyi : gecikenKonu <= 2 ? Duzey.gelisiyor : Duzey.zayif,
    '${acikKonu.length} açık konu · $gecikenKonu tanesinin takip tarihi geçti',
    'Takip tarihi geçen konu olmaması ve aynı anda en fazla beş açık konu iyi sayılır.',
  ));

  // Öz değerlendirme ile ölçülen düzeyin karşılaştırılması
  final ozler = tur('Öz değerlendirme').where((k) => k.tarih != null).toList()..sort((a, b) => a.tarih!.compareTo(b.tarih!));
  final sonOz = ozler.isEmpty ? null : ozler.last;
  final ozP = sonOz == null ? const <String, int>{} : ozPuanlari(sonOz.etiket);
  final ozK = <(String, int?, Duzey)>[
    for (final a in alanlar)
      if (ozAlanlari.contains(a.ad)) (a.ad, ozP[a.ad], a.duzey),
  ];
  int olcPuan(Duzey d) => switch (d) { Duzey.guclu => 5, Duzey.iyi => 4, Duzey.gelisiyor => 3, Duzey.zayif => 1, Duzey.veriYok => 0 };
  final farklar = [for (final x in ozK) if (x.$2 != null && x.$3 != Duzey.veriYok && (x.$2! - olcPuan(x.$3)).abs() >= 2) x];

  // Alınan geri bildirimler (son 90 gün)
  final gb = tur('Alınan geri bildirim').where((k) => son(k, 90)).toList();
  int gbSay(String kaynak, String yon) => gb.where((k) => k.etiket.contains(kaynak) && k.etiket.contains(yon)).length;
  final gelistirilecek = tur('Alınan geri bildirim').where((k) => k.etiket.contains('Geliştirilecek')).toList();
  final konuSay = <String, int>{};
  for (final k in gelistirilecek) {
    final key = k.konu.trim().toLowerCase();
    konuSay[key] = (konuSay[key] ?? 0) + 1;
  }
  final tekrar = [for (final e in konuSay.entries) if (e.value >= 2) gelistirilecek.firstWhere((k) => k.konu.trim().toLowerCase() == e.key).konu];
  final acikAksiyon = gelistirilecek.where((k) => k.acik).length;
  final geriBildirim = <(String, String)>[
    ('Üst yönetimden (son 90 gün)', '${gbSay('Üst yönetim', 'Olumlu')} olumlu · ${gbSay('Üst yönetim', 'Geliştirilecek')} geliştirilecek'),
    ('Ekipten (son 90 gün)', '${gbSay('Ekip', 'Olumlu')} olumlu · ${gbSay('Ekip', 'Geliştirilecek')} geliştirilecek'),
    ('Aksiyonu açık eleştiri', '$acikAksiyon'),
    if (tekrar.isNotEmpty) ('Tekrarlayan konu', tekrar.join(', ')),
  ];

  // Öneriler
  final o = <GelisimOneri>[];
  if (kritik != null) {
    for (final g in kritik.gostergeler.where((x) => x.durum == KDurum.uyari)) {
      final anahtarlar = _anahtar[g.ad] ?? [g.ad.toLowerCase()];
      bool ilgiliMi(GelisimKaydi k) => anahtarlar.any((a) => '${k.konu} ${k.aciklama}'.toLowerCase().contains(a));
      final ilgili = kayitlar.any((k) => (k.tur == 'Karar' || k.tur == 'Açık konu') && k.acik && ilgiliMi(k));
      final kararVar = kayitlar.any((k) => k.tur == 'Karar' && ilgiliMi(k) && son(k, 30));
      if (!kararVar) {
        o.add(GelisimOneri(1, '${g.ad}: uyarıda, kayıtlı karar yok',
            '${g.deger} (${g.alt}). ${ilgili ? 'Açık konu olarak kayıtlı; ' : ''}bu konuda bir karar alıp "Karar" olarak kaydedin ve takip tarihi verin.'));
      }
    }
    final hedefli = kritik.gostergeler.where((x) => x.hedef != null).length;
    if (hedefli < 5) {
      o.add(GelisimOneri(1, 'Göstergelere hedef koyun',
          '$hedefli göstergenin hedefi var. Ekibinizle birlikte en az beş göstergeye gerçekçi hedef belirleyip Takip_Girişleri sayfasına "Hedef: …" olarak girin.'));
    }
  }
  for (final k in gecikmis) {
    o.add(GelisimOneri(1, '${k.konu}: takip tarihi geçti', '${k.tur} · takip tarihi ${_t(k.takip!)} · durum: ${k.durum}. Sonucu kaydedin ya da yeni bir takip tarihi verin.'));
  }
  if (say('Karar', 7) == 0) {
    o.add(const GelisimOneri(2, 'Bu hafta kayıtlı karar yok', 'Haftada en az bir somut karar alın ve kaydedin; kararların uygulanması bir sonraki hafta burada takip edilir.'));
  }
  if (oneri30.isEmpty) {
    o.add(const GelisimOneri(2, 'Üst yönetime yazılı öneri götürün',
        'Son 30 günde kayıtlı yazılı öneri yok. Rakamla desteklenen bir öneri hazırlayın; örneğin sağmal sayısındaki düşüş ve sürü yenileme ya da süt satış fiyatı farkı.'));
  }
  if (say('Ekip toplantısı', 14) == 0) {
    o.add(const GelisimOneri(2, 'Ekip toplantısı yapın', 'Son iki haftada kayıtlı ekip toplantısı yok. Haftalık 30 dakikalık, yalnızca kritik göstergelere odaklanan bir toplantı önerilir.'));
  }
  if (say('Saha ziyareti', 14) == 0) {
    o.add(const GelisimOneri(2, 'Sahaya çıkın', 'Son iki haftada kayıtlı saha ziyareti yok. Haftada en az bir gün çiftlik ziyaretine ayırın.'));
  }
  if (yetki30 == 0) {
    o.add(const GelisimOneri(3, 'Bir işi devredin', 'Son 30 günde kayıtlı yetki devri yok. Rutin bir veri girişi ya da takip işini sorumlusuna devretmek sizin zamanınızı karara ayırır.'));
  }
  if (takdir30 == 0) {
    o.add(const GelisimOneri(3, 'İyi gideni takdir edin', 'Son 30 günde kayıtlı takdir veya geri bildirim yok. İyi giden bir sonucu (örneğin Pan-Gev\'in gebelik oranı) ekiple paylaşmak sahiplenmeyi artırır.'));
  }
  if (acikKonu.length > 5) {
    o.add(GelisimOneri(3, 'Odaklanın', 'Aynı anda ${acikKonu.length} açık konu var. En önemli üçünü seçip diğerlerini sonraya bırakın ya da devredin.'));
  }
  for (final f in farklar) {
    o.add(GelisimOneri(2, '${f.$1}: algı ile kayıt farklı',
        'Kendinize ${f.$2}/5 verdiniz; kayıtlara göre düzey ${duzeyAdi(f.$3).toLowerCase()}. ${f.$2! > olcPuan(f.$3) ? 'Bu alanda yaptıklarınızı kaydetmiyor olabilirsiniz ya da alan sandığınızdan zayıf.' : 'Bu alanda kendinizi olduğundan düşük görüyor olabilirsiniz.'}'));
  }
  if (sonOz == null || gun.difference(sonOz.tarih!).inDays > 35) {
    o.add(const GelisimOneri(2, 'Aylık öz değerlendirme yapın',
        'Altı alanda kendinize 1–5 arası puan verin; sistem puanlarınızı kayıtlardan ölçülen düzeyle karşılaştırır.'));
  }
  for (final t in tekrar) {
    o.add(GelisimOneri(1, 'Tekrarlayan eleştiri: $t', 'Bu konuda birden fazla kez geliştirilecek yön bildirildi. Kalıcı bir aksiyon belirleyip "Karar" olarak kaydedin.'));
  }
  if (acikAksiyon > 0) {
    o.add(GelisimOneri(2, 'Geri bildirimlere aksiyon belirleyin', '$acikAksiyon eleştiri için aksiyon tamamlanmadı. Her birine ne yaptığınızı "Sonuç" olarak yazın.'));
  }
  if (anket != null && anket.url.isNotEmpty) {
    final sonD = anket.donemler.isEmpty ? null : anket.donemler.last;
    if (sonD != null && sonD.ort == null) {
      o.add(GelisimOneri(3, 'Anket yanıtları yetersiz', '${sonD.donem} döneminde ${sonD.n} yanıt var; sonuçların gösterilmesi için en az 5 yanıt gerekiyor.'));
    }
  } else {
    o.add(const GelisimOneri(3, 'Ekip görüş anketini hazırlayın',
        'Hedef ve karar takibi birkaç hafta oturduktan sonra isimsiz anketi ekibinizle paylaşın. Anket, ekibin sizi nasıl gördüğünü doğrudan ölçer.'));
  }

  o.sort((a, b) => a.oncelik.compareTo(b.oncelik));

  // Göz ardı edilenler
  final goz = <(String, String)>[
    for (final k in acikKonu..sort((a, b) => (a.tarih ?? gun).compareTo(b.tarih ?? gun)))
      if (k.durum == 'Açık' && k.tarih != null && gun.difference(k.tarih!).inDays >= 14)
        (k.konu, '${gun.difference(k.tarih!).inDays} gündür ele alınmadı${k.aciklama.isEmpty ? '' : ' · ${k.aciklama}'}'),
    if (kritik != null)
      for (final g in kritik.gostergeler.where((x) => x.durum == KDurum.veriYok)) (g.ad, 'Ölçülmüyor: ${g.alt}'),
  ];

  // İlişkiler
  DateTime? sonTarih(Iterable<String> turler) {
    final l = [for (final k in kayitlar) if (turler.contains(k.tur) && k.tarih != null) k.tarih!]..sort();
    return l.isEmpty ? null : l.last;
  }

  final sonUst = sonTarih(['Üst yönetime öneri', 'Üst yönetim toplantısı', 'Üst yönetim talebi']), sonEkip = sonTarih(['Ekip toplantısı', 'Yetki devri', 'Takdir / geri bildirim']);
  final ust = <(String, String)>[
    ('Yazılı öneri (toplam)', '${tur('Üst yönetime öneri').length}'),
    ('Onaylanan / reddedilen / bekleyen', '$onay / $red / $bekleyen'),
    ('Toplantı (son 30 gün)', '$ustTop30'),
    ('Talep: toplam / açık / geciken', '${talepler.length} / ${talepler.where((k) => k.acik).length} / $talepGeciken'),
    ('Zamanında yanıt', talepOran == null ? '—' : '%${(talepOran * 100).round()}'),
    ('Son etkileşim', sonUst == null ? 'Kayıt yok' : _t(sonUst)),
  ];
  final ekip = <(String, String)>[
    ('Ekip toplantısı (son 30 gün)', '$ekip30'),
    ('Yetki devri (son 30 gün)', '$yetki30'),
    ('Takdir / geri bildirim (son 30 gün)', '$takdir30'),
    ('Son etkileşim', sonEkip == null ? 'Kayıt yok' : _t(sonEkip)),
  ];

  // İlerleme: son 8 hafta (Pazartesi başlangıçlı)
  final buPzt = gun.subtract(Duration(days: gun.weekday - 1));
  final haftalar = <GelisimHafta>[];
  for (var i = 7; i >= 0; i--) {
    final bas = buPzt.subtract(Duration(days: 7 * i)), bit = bas.add(const Duration(days: 7));
    bool ici(GelisimKaydi k) => k.tarih != null && !k.tarih!.isBefore(bas) && k.tarih!.isBefore(bit);
    int n(bool Function(GelisimKaydi) f) => kayitlar.where((k) => ici(k) && f(k)).length;
    haftalar.add(GelisimHafta(
      bas,
      n((k) => k.tur == 'Karar'),
      n((k) => (k.tur == 'Karar' || k.tur == 'Açık konu') && (k.durum == 'Tamamlandı' || k.durum == 'Sonuç alındı')),
      n((k) => k.tur.startsWith('Üst yönetim')),
      n((k) => k.tur == 'Ekip toplantısı' || k.tur == 'Yetki devri' || k.tur == 'Takdir / geri bildirim'),
      n((k) => k.tur == 'Saha ziyareti'),
    ));
  }

  return GelisimDegerlendirme(
    genel: _ortalama(alanlar.map((a) => a.duzey)),
    alanlar: alanlar,
    oneriler: o,
    gozArdi: goz,
    ustYonetim: ust,
    ekip: ekip,
    haftalar: haftalar,
    ozKarsilastirma: ozK,
    ozTarih: sonOz?.tarih,
    geriBildirim: geriBildirim,
    anket: anket,
  );
}
