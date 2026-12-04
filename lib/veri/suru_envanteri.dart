/// Sürü Envanteri: SAP "Dinamik liste çıktısı" hayvan envanterlerinin (… env dosyaları) çiftlik ve tarih bazında
/// toplu özeti. Sunucu yalnızca sayıları gönderir; küpe numarası ve kişi bilgisi uygulamaya hiç gelmez.
library;

Map<String, double> _sayilar(Object? o) {
  if (o is! Map) return const {};
  return {for (final e in o.entries) '${e.key}': (e.value is num) ? (e.value as num).toDouble() : double.tryParse('${e.value}') ?? 0};
}

class SuruDokumu {
  SuruDokumu({
    required this.ad,
    required this.ciftlik,
    required this.tarih,
    required this.toplam,
    required this.cins,
    required this.irk,
    required this.cinsiyet,
    required this.durum,
    required this.mensei,
    required this.rasyon,
    required this.yas,
    required this.cinsYas,
    required this.deger,
    required this.degerCins,
    required this.duranVarlik,
    required this.girisAy,
    required this.girisKg,
    required this.dogumAy,
    required this.cikis,
    required this.cikisCins,
    required this.olum,
    required this.satisKg,
    this.capraz = const {},
    this.cinsRasyon = const {},
    this.maliyet = const {},
    this.aylik = const {},
    this.gecmis = false,
    this.tarihsizCikis = 0,
  });

  factory SuruDokumu.json(Map<String, dynamic> j) => SuruDokumu(
        ad: '${j['ad'] ?? ''}',
        ciftlik: '${j['ciftlik'] ?? 'Belirsiz'}',
        tarih: DateTime.tryParse('${j['tarih'] ?? ''}'),
        toplam: (j['toplam'] as num?)?.toInt() ?? 0,
        cins: _sayilar(j['cins']),
        irk: _sayilar(j['irk']),
        cinsiyet: _sayilar(j['cinsiyet']),
        durum: _sayilar(j['durum']),
        mensei: _sayilar(j['mensei']),
        rasyon: _sayilar(j['rasyon']),
        yas: _sayilar(j['yas']),
        cinsYas: {
          if (j['cinsYas'] is Map)
            for (final e in (j['cinsYas'] as Map).entries) '${e.key}': _sayilar(e.value),
        },
        deger: (j['deger'] as num?)?.toDouble() ?? 0,
        degerCins: _sayilar(j['degerCins']),
        duranVarlik: (j['duranVarlik'] as num?)?.toInt() ?? 0,
        girisAy: (j['girisAy'] as num?)?.toInt() ?? 0,
        girisKg: (j['girisKg'] as num?)?.toDouble() ?? 0,
        dogumAy: (j['dogumAy'] as num?)?.toInt() ?? 0,
        cikis: (j['cikis'] as num?)?.toInt() ?? 0,
        cikisCins: _sayilar(j['cikisCins']),
        olum: _sayilar(j['olum']),
        satisKg: (j['satisKg'] as num?)?.toDouble() ?? 0,
        capraz: _sayilar(j['capraz']),
        cinsRasyon: _sayilar(j['cinsRasyon']),
        maliyet: _sayilar(j['maliyet']),
        aylik: {
          if (j['aylik'] is Map)
            for (final e in (j['aylik'] as Map).entries) '${e.key}': _sayilar(e.value),
        },
        gecmis: j['gecmis'] == true,
        tarihsizCikis: (j['tarihsizCikis'] as num?)?.toInt() ?? 0,
      );

  final String ad, ciftlik;
  final DateTime? tarih;
  final int toplam, duranVarlik, girisAy, dogumAy, cikis;
  final Map<String, double> cins, irk, cinsiyet, durum, mensei, rasyon, yas, degerCins, cikisCins, olum;
  final Map<String, Map<String, double>> cinsYas;

  /// SAP sınıflaması: "CİNS|CİNSİYET|MENŞEİ" → hayvan sayısı (ör. "DANA|ERKEK|İTHAL").
  final Map<String, double> capraz;

  /// "CİNS|RASYON" → hayvan sayısı (SAP'teki rasyon ataması).
  final Map<String, double> cinsRasyon;

  /// SAP maliyet tipi (duran varlık, besi, damızlık, yavru, besi-YOY) → mevcut baş.
  final Map<String, double> maliyet;

  /// Geçmiş envanter raporu: "yyyy-MM" → doğum / giriş / kesim / ölüm / imha sayıları.
  final Map<String, Map<String, double>> aylik;

  /// Rapor tarihi itibarıyla mevcut + bütün giriş / çıkış geçmişi (Çiftlik Geçmiş Envanter Raporu).
  final bool gecmis;

  /// SAP'ta durumu kesim / ölüm / imha olup çıkış tarihi girilmemiş kayıt sayısı (mevcuda katılmaz).
  final int tarihsizCikis;

  /// SAP sınıflamasına göre sayım. cinsiyet: 'D' / 'E', mensei: 'I' / 'Y' (boşsa hepsi).
  double say(List<String> cinsler, {String? cinsiyet, String? mensei}) {
    String a(String t) => t.replaceAll('İ', 'I').replaceAll('Ş', 'S').replaceAll('Ğ', 'G').replaceAll('Ü', 'U').replaceAll('Ö', 'O').replaceAll('Ç', 'C').toUpperCase().trim();
    final cl = cinsler.map(a).toSet();
    var t = 0.0;
    for (final e in capraz.entries) {
      final p = e.key.split('|');
      if (p.length < 3 || !cl.contains(a(p[0]))) continue;
      if (cinsiyet != null && !a(p[1]).startsWith(cinsiyet)) continue;
      if (mensei != null && !a(p[2]).startsWith(mensei)) continue;
      t += e.value;
    }
    return t;
  }
  final double deger, girisKg, satisKg;

  /// Hayvan başına ortalama kayıtlı değer (kayan ortalama fiyat), TL.
  double? get ortalamaDeger => toplam == 0 || deger == 0 ? null : deger / toplam;
}

/// Bir çiftliğin iki dökümü arasındaki fark (cins bazında).
class SuruFarki {
  SuruFarki(this.onceki, this.son);
  final SuruDokumu onceki, son;

  int get toplamFark => son.toplam - onceki.toplam;

  /// Cins → (önceki, son, fark); iki dökümdeki bütün cinsler.
  List<(String, int, int, int)> get cinsler {
    final k = {...onceki.cins.keys, ...son.cins.keys}.toList()..sort();
    return [
      for (final c in k) (c, (onceki.cins[c] ?? 0).round(), (son.cins[c] ?? 0).round(), ((son.cins[c] ?? 0) - (onceki.cins[c] ?? 0)).round()),
    ];
  }

  int get gun => son.tarih == null || onceki.tarih == null ? 0 : son.tarih!.difference(onceki.tarih!).inDays;
}

/// Bir ayın ölüm / zorunlu kesim / imha özeti (SAP detaylı ölüm raporu).
class OlumAyi {
  OlumAyi.json(Map<String, dynamic> j)
      : n = _sayi(j['n']),
        olum = _sayi(j['olum']),
        kesim = _sayi(j['kesim']),
        imha = _sayi(j['imha']),
        sigortali = _sayi(j['sigortali']),
        yasT = _sayi(j['yas_t']),
        yasN = _sayi(j['yas_n']),
        grup = _sayilar(j['grup']),
        neden = _sayilar(j['neden']),
        cins = _sayilar(j['cins']);
  final double n, olum, kesim, imha, sigortali, yasT, yasN;
  final Map<String, double> grup, neden, cins;
  static double _sayi(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
}

class SuruEnvanteri {
  SuruEnvanteri({required this.dokumler, required this.hatalar, required this.eksik, required this.dosyaSayisi, this.olum = const {}, this.vetDogum = const {}, this.gunluk = const {}});

  factory SuruEnvanteri.json(Map<String, dynamic> j) => SuruEnvanteri(
        gunluk: {
          if (j['gunluk'] is Map)
            for (final c in (j['gunluk'] as Map).entries)
              if (c.value is Map)
                '${c.key}': {
                  for (final a in (c.value as Map).entries) '${a.key}': _sayilar(a.value),
                },
        },
        vetDogum: {
          if (j['vetDogum'] is Map)
            for (final e in (j['vetDogum'] as Map).entries) '${e.key}': _sayilar(e.value),
        },
        olum: {
          if (j['olum'] is Map)
            for (final c in (j['olum'] as Map).entries)
              if (c.value is Map)
                '${c.key}': {
                  for (final a in (c.value as Map).entries)
                    if (a.value is Map<String, dynamic>) '${a.key}': OlumAyi.json(a.value as Map<String, dynamic>),
                },
        },
        dokumler: [
          for (final x in (j['dokumler'] as List? ?? const [])) if (x is Map<String, dynamic>) SuruDokumu.json(x),
        ],
        hatalar: [
          for (final x in (j['hatalar'] as List? ?? const [])) if (x is Map) '${x['ad']}: ${x['hata']}',
        ],
        eksik: (j['eksik'] as num?)?.toInt() ?? 0,
        dosyaSayisi: (j['dosyaSayisi'] as num?)?.toInt() ?? 0,
      );

  final List<SuruDokumu> dokumler;
  final List<String> hatalar;

  /// Çiftlik günlük raporları (Hayvan_Detay): çiftlik → "yyyy-MM" → ilk / son (ay başı, ay sonu mevcut), doğum, giriş, nakilGelen,
  /// kesim, ölüm, satış, nakilGiden.
  final Map<String, Map<String, Map<String, double>>> gunluk;

  /// Çiftlik → "yyyy-MM" → veteriner doğum listesinde doğan buzağı sayısı (SAP doğum kaydıyla karşılaştırma).
  final Map<String, Map<String, double>> vetDogum;

  /// Çiftlik → "yyyy-MM" → ölüm / zorunlu kesim / imha özeti.
  final Map<String, Map<String, OlumAyi>> olum;
  final int eksik, dosyaSayisi;

  /// Çiftlikler (sabit sıra: Şekersüt, Pan-Gev, diğerleri).
  List<String> get ciftlikler {
    final l = {for (final d in dokumler) d.ciftlik, ...olum.keys}.toList();
    int sira(String c) => c == 'Şekersüt' ? 0 : c == 'Pan-Gev' ? 1 : 2;
    l.sort((a, b) => sira(a) != sira(b) ? sira(a) - sira(b) : a.compareTo(b));
    return l;
  }

  /// Çiftliğin dökümleri, en yeni önce.
  List<SuruDokumu> ciftlik(String c) {
    final l = dokumler.where((d) => d.ciftlik == c).toList();
    l.sort((a, b) => (b.tarih ?? DateTime(0)).compareTo(a.tarih ?? DateTime(0)));
    return l;
  }

  SuruDokumu? son(String c) {
    final l = ciftlik(c);
    return l.isEmpty ? null : l.first;
  }

  /// Son döküm ile bir önceki döküm arasındaki fark.
  SuruFarki? fark(String c) {
    final l = ciftlik(c);
    return l.length < 2 ? null : SuruFarki(l[1], l[0]);
  }

  /// Her çiftliğin son dökümünün toplamı.
  int get toplamMevcut => ciftlikler.fold(0, (t, c) => t + (son(c)?.toplam ?? 0));
}

/// Büyükten küçüğe sıralı (anahtar, değer) listesi.
List<MapEntry<String, double>> siraliSayilar(Map<String, double> m) => m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

/// Yaş gruplarının mantıksal sırası.
const yasGruplari = ['0–3 ay', '3–6 ay', '6–12 ay', '12–24 ay', '2–4 yaş', '4 yaş ve üzeri', 'Belirtilmemiş'];
