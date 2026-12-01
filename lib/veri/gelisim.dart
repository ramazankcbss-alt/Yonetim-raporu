// Yönetici Gelişimi: kişisel liderlik ve yönetim davranışlarının analizi (Durum), teknik konuların takibi
// (Yönlendirme) ve gruplara göre öz eleştiri (Öz eleştiri). Yalnızca uygulama sahibine özeldir.
// Değerlendirme yalnızca kayıtlara, Kritik Göstergeler'e, haftalık rapor dosyalarına ve isimsiz ekip anketine
// dayanır; ölçütler ekranda açıkça yazılır. Kayıt olmayan konuda değerlendirme yapılmaz.
// KVKK: kişi adı tutulmaz. Öz eleştiri kişi bazında değil, grup bazında (üst yönetim, diğer birim müdürleri,
// ekip yöneticileri, personel) ve karşı tarafın değil, kullanıcının kendi davranışı üzerine tutulur.

import 'kritik.dart';
import 'model.dart' show tarihEsnek;

const gelisimTurleri = [
  'Karar',
  'Açık konu',
  'Üst yönetime öneri',
  'Üst yönetim toplantısı',
  'Üst yönetim talebi',
  'Koordinasyon toplantısı',
  'Ekip toplantısı',
  'Çiftlik ziyareti',
  'Tarla kontrolü',
  'Diğer birim ziyareti',
  'Uzman görüşü',
  'Paydaş görüşmesi',
  'Yetki devri',
  'Takdir / geri bildirim',
  'İş geliştirme / iyileştirme',
  'Eğitim / gelişim',
  'Alınan geri bildirim',
  'Kurumsal gelişme',
  'Öz eleştiri',
  'Öz değerlendirme',
  'Haftalık faaliyet raporu',
  'Haftalık görev',
  'Görev tamamlandı',
];

/// Kayıt formunda seçilmeyen, Durum › Bu haftanın rutini'nden işaretlenen türler.
const rutinTurleri = {'Görev tamamlandı'};
const gelisimDurumlari = ['Açık', 'Uygulanıyor', 'Tamamlandı', 'Sonuç alındı', 'Onaylandı', 'Reddedildi', 'İptal'];
const _kapali = {'Tamamlandı', 'Sonuç alındı', 'Onaylandı', 'Reddedildi', 'İptal'};

/// Öz eleştiri grupları (kişi değil, grup).
const ozElestiriGruplari = ['Üst yönetim', 'Diğer birim müdürleri', 'Ekip yöneticileri', 'Personel'];

/// Öz eleştiride davranış alanları.
const davranisAlanlari = [
  'İletişim',
  'Samimiyet ve ulaşılabilirlik',
  'Dikkat ve özen',
  'Katılımcılık (otoriter tutumdan kaçınma)',
  'Motivasyon ve takdir',
  'İlgi ve takip',
  'Sabır ve öfke yönetimi',
  'Sözünü tutma',
];

/// Kişisel liderlik boyutları (Durum sekmesi; öz değerlendirmede de puanlanır).
const boyutlar = [
  'Öz gelişim',
  'İletişim ve samimiyet',
  'Dikkat ve özen',
  'Katılımcı yönetim',
  'Tarla kontrolleri',
  'Çiftlik ziyaretleri',
  'Birimler arası iş birliği',
  'Ekip çalışması',
  'Motivasyon ve takdir',
  'İş geliştirme',
  'Uzman görüşü ve dış ilişkiler',
  'Personel memnuniyeti',
  'Üst yönetime raporlama',
  'Karar ve uygulama',
];

/// Hayvancılık işletmeleri (haftalık ziyaret kapsamı).
const hayvancilikCiftlikleri = ['Şekersüt', 'Pan-Gev', 'Taşağıl', 'Aslım'];

/// Tarla haritasında sezon bilgisi yoksa kullanılan tarım işletmeleri.
const varsayilanTarimCiftlikleri = ['Şekersüt', 'Aslım', 'Taşağıl', 'Fidanlık'];

const ziyaretBolumleri = ['Hayvancılık', 'Tarım', 'Her ikisi'];

/// Uzman görüşü: kişi adı değil, uzmanlık alanı.
const uzmanliklar = [
  'Veteriner hekim',
  'Ziraat mühendisi',
  'Beslenme / rasyon uzmanı',
  'Zootekni / üreme uzmanı',
  'Toprak ve sulama uzmanı',
  'Bitki koruma uzmanı',
  'Makine / teknik servis',
  'Mali danışman',
  'Hukuk danışmanı',
  'Akademisyen / araştırma kurumu',
];

/// Dış paydaş türleri (ekstra görüşmeler).
const paydaslar = ['Tedarikçi', 'Süt alıcısı / müşteri', 'Kooperatif / birlik', 'Kamu kurumu', 'Sektör / fuar / üretici ziyareti', 'Banka / finans kurumu'];

/// Uyarıdaki göstergede görüş alınması önerilen uzmanlık.
const _gostergeUzman = {
  'Mastit': 'Veteriner hekim',
  'Süt kalitesi': 'Veteriner hekim',
  'Satılamayan süt': 'Veteriner hekim',
  'Gebelik oranı': 'Zootekni / üreme uzmanı',
  'Tekrarlayan tohumlama': 'Zootekni / üreme uzmanı',
  'Tohumlamaya uygun düve': 'Zootekni / üreme uzmanı',
  'Sağmal sayısı': 'Zootekni / üreme uzmanı',
  'Süt başına yem maliyeti': 'Beslenme / rasyon uzmanı',
  'Rasyon: yem tüketimi': 'Beslenme / rasyon uzmanı',
  'Kaba yem stoku': 'Ziraat mühendisi',
};

/// Tarla haritasından içinde bulunulan sezonun ekili parselleri (işletme → parsel adları).
class SahaKapsami {
  const SahaKapsami(this.sezon, this.parseller);
  final String sezon;
  final Map<String, List<String>> parseller;
  int get toplam => parseller.values.fold(0, (a, l) => a + l.length);
}

/// Tarım sezonu (1 Eylül – 31 Ağustos), ör. "2026-2027".
String tarimSezonu(DateTime t) => t.month >= 9 ? '${t.year}-${t.year + 1}' : '${t.year - 1}-${t.year}';
DateTime sezonBasi(DateTime t) => DateTime(t.month >= 9 ? t.year : t.year - 1, 9, 1);

enum RutinTur { ziyaret, rapor, koordinasyon, parsel, gorev }

/// Haftalık rutin kontrol listesi maddesi. Dokununca işaretlenir: [kayitTuru], [konu] ve [etiket] ile kayıt açılır;
/// işaret kaldırılırken bu haftaki [kayitlar] "İptal" yapılır.
class RutinMadde {
  const RutinMadde(this.baslik, this.tamam, this.aciklama,
      {this.tur = RutinTur.ziyaret, this.kayitTuru = '', this.konu = '', this.etiket = '', this.kayitlar = const [], this.tanim});
  final String baslik, aciklama;

  /// null: bu hafta beklenmiyor / ölçülemiyor
  final bool? tamam;
  final RutinTur tur;
  final String kayitTuru, konu, etiket;
  final List<GelisimKaydi> kayitlar;

  /// Kişisel haftalık görevin tanım kaydı (görevi kaldırmak için).
  final GelisimKaydi? tanim;
}

/// Kurumsal gelişmeler: kişi değil rol düzeyinde taraf (KVKK: kişi adı, görüş, aile ya da siyasi bağlantı yazılmaz).
const kurumsalTaraflar = ['Üst yönetim', 'Holding / üst kurul', 'Ekip yöneticileri', 'Ekip / personel', 'Diğer birimler', 'Dış paydaş'];
const kurumsalKonular = ['Bilgi akışı', 'Yetki ve karar', 'Güven ve ilişki', 'Uyum ve risk', 'Fırsat / iş birliği', 'Çatışma / gerginlik'];
const kurumsalEtkiler = ['Olumlu', 'Nötr', 'Olumsuz'];

/// Kurumsal konum boyutları (Durum sekmesi; öz değerlendirmede de puanlanır).
const kurumsalBoyutlar = [
  'Üst yönetimle güven',
  'Ekip içinde kabul',
  'Birimler arası ilişki',
  'Bilgi akışı',
  'Yetki ve sorumluluk dengesi',
  'Uyum ve risk yönetimi',
];

/// Kurumsal yapıda genel davranış ilkeleri (Kurumsal sekmesinin başında).
const kurumsalIlkeler = [
  'Taraflar arasında taraf olmayın; kurumun yöneticisi olarak sonuç üretin.',
  'Üst yönetimi bir tercih yapmak zorunda bırakacak açık çatışmadan kaçının; güveni şikâyete harcamayın.',
  'Üstünüzü atlamayın: seçenekleri siz hazırlayın, kararı yetkiliye bırakın; sürpriz yaşatmayın.',
  'Kurum içinde siyasi ve seçim tartışmalarına girmeyin; dış ilişkileri kurumsal ve kayıtlı yürütün.',
  'Sorumluluğu size yükleyecek yazılı onaylardan kaçının; sorunu süreç düzeyinde, kaynağında çözün.',
  'Önemli kararlarda tarafsız bir yazılı iz bırakın: kişiyi değil, olayı ve kararı yazın.',
  'Tanıdık ve akraba ilişkilerinde çıkar çatışmasını yazılı beyan edin; herkese aynı ölçüyü uygulayın.',
  'Bilgiyi kişilere değil sisteme bağlayın: gösterge, rapor, karar kaydı ve süreç talimatı.',
];

/// Taraf ve konu türüne göre öneri (önce taraf + konu, yoksa konu).
String kurumsalOneri(String taraf, String konu) {
  const ozel = {
    'Bilgi akışı|Üst yönetim':
        'Haftalık rapora "karar beklenen konular" bölümü ekleyin; önemli gelişmeleri sürprizsiz, kısa ve yazılı iletin; mümkünse ekip yöneticisiyle birlikte götürün.',
    'Bilgi akışı|Ekip yöneticileri':
        'İmzadan önce kısa bir bilgi notu düzenini birlikte kurun; bunu kontrol için değil, birbirinizi korumak için istediğinizi vurgulayın.',
    'Yetki ve karar|Üst yönetim': 'Kararı yetkiliye bırakın, seçenekleri ve önerinizi siz hazırlayın; üstünüzü atlamayın.',
    'Yetki ve karar|Ekip yöneticileri':
        'Günlük operasyonu ekip yöneticisine bırakıp strateji, bütçe ve dış ilişkileri üstlenin; bağımlılığı süreç ve kayıtla azaltın.',
    'Güven ve ilişki|Üst yönetim': 'Güveni şikâyete harcamayın; ortak başarıları ve uyumu üst yönetimin yanında anın.',
    'Güven ve ilişki|Holding / üst kurul': 'Yalnızca kendi biriminizin işini ve rakamlarını anlatın; kurum içi dengeler hakkında yorum yapmayın.',
    'Güven ve ilişki|Ekip / personel': 'Sahada dinleyin, küçük ama somut bir sorunu çözün ve verdiğiniz sözü tutun.',
    'Güven ve ilişki|Diğer birimler': 'Gündemsiz tanışma ziyaretleri yapın; "bizden kaynaklı ne aksıyor?" diye sorun.',
    'Fırsat / iş birliği|Dış paydaş':
        'Fırsatı önce üst yönetime götürün ve başarıyı paylaşın; çıkar çatışması ihtimali varsa yazılı beyan edin, kararı ilgili birime bırakın.',
  };
  const genel = {
    'Bilgi akışı': 'Bilgiyi kişilere değil düzene bağlayın: haftalık rapor, karar kaydı ve kısa yazılı bilgilendirme.',
    'Yetki ve karar': 'Yetkiyi bir güç aracı gibi kullanmayın; bilgisiz karar vermeyin, kararı da geciktirerek baskı kurmayın.',
    'Güven ve ilişki': 'Güveni sonuçla ve tutarlılıkla kazanın; söylediğinizin aynısını yapın.',
    'Uyum ve risk':
        'Sorumluluğu size yükleyecek yazılı onaylardan kaçının; sorunu kaynağında düzeltin ve kuralı İK ya da hukuk birimiyle teyit edin.',
    'Fırsat / iş birliği': 'Fırsatı kurumsal kanaldan, üst yönetimin bilgisi dahilinde yürütün; başarıyı paylaşın.',
    'Çatışma / gerginlik':
        'Taraf olmayın; kişiyi değil olayı ve çözümü konuşun, baş başa ve sakin kalın; dedikoduya katılmayın.',
  };
  return ozel['$konu|$taraf'] ?? genel[konu] ?? 'Olayı ve kararınızı tarafsız biçimde kaydedin; sonucunu takip edin.';
}

/// Bir konu türünün son 90 gündeki özeti.
class KurumsalKonuOzeti {
  const KurumsalKonuOzeti(this.konu, this.olumlu, this.olumsuz, this.notr, this.oneri);
  final String konu, oneri;
  final int olumlu, olumsuz, notr;
}

/// Eski adlar (önceki sürümün öz değerlendirmeleri) → yeni boyut.
const _eskiAd = {'Saha varlığı': 'Çiftlik ziyaretleri', 'Ekip ve yetki devri': 'Ekip çalışması', 'Üst yönetimle ilişki': 'Üst yönetime raporlama'};

/// "Ad=değer; Ad=değer" → {ad: değer}
Map<String, String> etiketAlanlari(String etiket) => {
      for (final p in etiket.split(';'))
        if (p.contains('=')) p.substring(0, p.indexOf('=')).trim(): p.substring(p.indexOf('=') + 1).trim(),
    };

/// Öz değerlendirme puanları ("Alan=puan; …").
Map<String, int> ozPuanlari(String etiket) => {
      for (final e in etiketAlanlari(etiket).entries)
        if (int.tryParse(e.value) != null) (_eskiAd[e.key] ?? e.key): int.parse(e.value),
    };

/// Ekip Görüş Anketi soruları (sunucudaki sıra ile aynı).
const anketSorulari = [
  'Hedefler ve öncelikler bana açık şekilde iletiliyor.',
  'Yöneticime rahatlıkla ulaşabiliyor, sorunlarımı açıkça konuşabiliyorum.',
  'Görüş ve önerilerim dikkate alınıyor.',
  'İyi yaptığım işler fark ediliyor ve takdir ediliyor.',
  'Ekip içinde iş birliği ve dayanışma iyi.',
  'İşimi yaparken ihtiyaç duyduğum desteği alıyorum.',
  'Kararlar zamanında alınıyor ve uygulanıyor.',
  'Bu işletmede çalışmaktan genel olarak memnunum.',
];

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

  /// Son geçerli (en az 5 yanıtlı) dönemde sorunun ortalaması.
  double? soru(String metin) {
    final i = sorular.indexOf(metin);
    final d = donemler.where((x) => x.ort != null).toList();
    if (i < 0 || d.isEmpty || i >= d.last.ort!.length) return null;
    return d.last.ort![i];
  }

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

/// Drive › haftalık faaliyet rapor dosyaları (Haftalik_Rapor_NN_Hafta_YYYY).
class HaftalikRaporDosyasi {
  const HaftalikRaporDosyasi(this.yil, this.hafta, this.olusturma);
  final int yil, hafta;
  final DateTime? olusturma;

  static List<HaftalikRaporDosyasi> liste(Object? v) => [
        for (final x in (v is List ? v : const []))
          if (x is Map && x['hafta'] is num && x['yil'] is num)
            HaftalikRaporDosyasi((x['yil'] as num).toInt(), (x['hafta'] as num).toInt(), DateTime.tryParse('${x['olusturma'] ?? ''}')),
      ];
}

class GelisimKaydi {
  const GelisimKaydi(
      {this.tarih, required this.tur, required this.konu, this.aciklama = '', this.takip, this.durum = 'Açık', this.sonuc = '', this.etiket = '', this.satir = 0});
  final DateTime? tarih, takip;
  final String tur, konu, aciklama, durum, sonuc, etiket;
  final int satir;
  bool get acik => !_kapali.contains(durum);

  /// Üst yönetim talebinde, kapatıldığında sunucunun yazdığı yanıt tarihi.
  DateTime? get yanitTarihi {
    final m = RegExp(r'Yanıt:\s*(\S+)').firstMatch(etiket);
    return m == null ? null : tarihEsnek(m.group(1));
  }

  /// Etiketteki alan (ör. öz eleştiride Grup, Yön, Alan).
  String alan(String ad) => etiketAlanlari(etiket)[ad] ?? '';

  /// Tür adının eski karşılıkları.
  String get turNormal => tur == 'Saha ziyareti' ? 'Çiftlik ziyareti' : tur;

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
      Duzey.veriYok => 'Ölçülmedi',
    };

int _puan(Duzey d) => switch (d) { Duzey.guclu => 4, Duzey.iyi => 3, Duzey.gelisiyor => 2, Duzey.zayif => 1, Duzey.veriYok => 0 };
Duzey _duzey(double p) => p >= 3.5 ? Duzey.guclu : p >= 2.5 ? Duzey.iyi : p >= 1.75 ? Duzey.gelisiyor : Duzey.zayif;
Duzey _ort(Iterable<Duzey> l) {
  final p = [for (final d in l) if (d != Duzey.veriYok) _puan(d)];
  return p.isEmpty ? Duzey.veriYok : _duzey(p.reduce((a, b) => a + b) / p.length);
}

/// Anket ortalaması (1–5) → düzey.
Duzey _anketDuzey(double? o) => o == null ? Duzey.veriYok : o >= 4.2 ? Duzey.guclu : o >= 3.6 ? Duzey.iyi : o >= 3.0 ? Duzey.gelisiyor : Duzey.zayif;

/// Öz puan (1–5) → düzey (kayıt ve anket yoksa bilgi amaçlı).
Duzey _ozDuzey(int? p) => p == null ? Duzey.veriYok : p >= 5 ? Duzey.guclu : p == 4 ? Duzey.iyi : p == 3 ? Duzey.gelisiyor : Duzey.zayif;

/// Bir liderlik boyutunun analizi.
class Boyut {
  const Boyut(this.ad, this.duzey, this.olcumler, this.olcut, this.oneri, {this.oz, this.yalnizOz = false});
  final String ad, olcut, oneri;
  final Duzey duzey;

  /// (etiket, değer)
  final List<(String, String)> olcumler;
  final int? oz;

  /// Kayıt ve anket yok; düzey yalnızca öz değerlendirmeden.
  final bool yalnizOz;
}

/// Bir gruba yönelik öz eleştiri analizi.
class GrupAnalizi {
  const GrupAnalizi(this.grup, this.olumlu, this.gelistirilecek, this.oneAlanlar, this.etkilesim, this.oneriler);
  final String grup;
  final int olumlu, gelistirilecek;

  /// (davranış alanı, geliştirilecek sayısı) en çok olandan
  final List<(String, int)> oneAlanlar;

  /// Son 30 günde bu grupla kayıtlı etkileşim sayısı
  final int etkilesim;
  final List<String> oneriler;
}

class GelisimOneri {
  const GelisimOneri(this.oncelik, this.baslik, this.aciklama);
  final int oncelik;
  final String baslik, aciklama;
}

class GelisimDegerlendirme {
  const GelisimDegerlendirme({
    required this.genel,
    required this.boyutlar,
    required this.teknik,
    required this.gozArdi,
    required this.gruplar,
    this.ozTarih,
    this.anket,
    this.haftalikRaporSayisi = 0,
    this.rutin = const [],
    this.kurumsal = const [],
    this.kurumsalKonular = const [],
    this.kurumsalKayitlar = const [],
  });
  final List<Boyut> kurumsal;
  final List<KurumsalKonuOzeti> kurumsalKonular;

  /// Son kurumsal gelişmeler (yeniden eskiye)
  final List<GelisimKaydi> kurumsalKayitlar;
  final List<RutinMadde> rutin;
  final Duzey genel;
  final List<Boyut> boyutlar;

  /// Yönlendirme: teknik konuların (mastit, süt, yem…) takibi
  final List<GelisimOneri> teknik;
  final List<(String, String)> gozArdi;
  final List<GrupAnalizi> gruplar;
  final DateTime? ozTarih;
  final AnketOzet? anket;
  final int haftalikRaporSayisi;
}

String _t(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
String _v(double x) => x.toStringAsFixed(2).replaceAll('.', ',');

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

/// Davranış alanı → gruba göre önerilen davranış (genel yönetim ilkeleri).
const _alanOnerisi = {
  'İletişim': {
    'Üst yönetim': 'Konuşmaya sonuçla başlayın: önce rakam, sonra neden, en son öneriniz. Ardından kısa bir yazılı özet bırakın.',
    'Diğer birim müdürleri': 'Ortak konularda karşı birimin ihtiyacını sorarak başlayın; varılan sonucu kısa bir notla teyit edin.',
    'Ekip yöneticileri': 'Talimatı amacıyla birlikte verin; anlaşıldığını kısa bir tekrarla kontrol edin.',
    'Personel': 'Basit ve net konuşun; teknik terim yerine yapılacak işi ve beklenen sonucu söyleyin.',
  },
  'Samimiyet ve ulaşılabilirlik': {
    'Üst yönetim': 'Sorun büyümeden haber verin; olumsuz gelişmeyi de rakamıyla ve çözüm önerisiyle zamanında iletin.',
    'Diğer birim müdürleri': 'Yalnızca sorun olduğunda değil, düzenli aralıklarla kısa görüşmeler yapın.',
    'Ekip yöneticileri': 'Haftada bir kısa birebir görüşme ayırın; soru sormalarını kolaylaştırın.',
    'Personel': 'Çiftlik ziyaretlerinde birkaç personelle işi hakkında kısa sohbet edin.',
  },
  'Dikkat ve özen': {
    'Üst yönetim': 'Gönderdiğiniz rapor ve rakamları göndermeden önce bir kez kaynağıyla karşılaştırın.',
    'Diğer birim müdürleri': 'Ortak işlerde verdiğiniz bilgilerin doğruluğunu ve tarihini teyit edin.',
    'Ekip yöneticileri': 'Verdiğiniz işlerin takip tarihini kaydedin ve o gün mutlaka sorun.',
    'Personel': 'Sahada gördüğünüz eksikleri not alın; düzeltilip düzeltilmediğini sonraki ziyarette kontrol edin.',
  },
  'Katılımcılık (otoriter tutumdan kaçınma)': {
    'Üst yönetim': 'Kararları tek seçenek olarak değil, seçenekleri ve etkileriyle birlikte sunun.',
    'Diğer birim müdürleri': 'Ortak kararları karşı birimin görüşünü alarak verin.',
    'Ekip yöneticileri': 'Karar vermeden önce görüşlerini sorun; uygulamanın yöntemini onlara bırakın.',
    'Personel': 'Sahadaki sorunun çözümünü önce personele sorun; uygulanabilir önerileri hayata geçirip sahibini takdir edin.',
  },
  'Motivasyon ve takdir': {
    'Üst yönetim': 'Ekibinizin başarılarını üst yönetime ekibin emeği olarak raporlayın.',
    'Diğer birim müdürleri': 'Destek aldığınız birimlere teşekkürünüzü açıkça iletin.',
    'Ekip yöneticileri': 'İyi giden bir göstergeyi toplantıda takdir edin; eleştiriyi birebir yapın.',
    'Personel': 'İyi yapılan işi o anda ve herkesin önünde takdir edin; eleştiriyi yalnızken yapın.',
  },
  'İlgi ve takip': {
    'Üst yönetim': 'Üst yönetimin taleplerini kaydedin ve istenen tarihten önce yanıtlayın.',
    'Diğer birim müdürleri': 'Ortak işlerin durumunu karşı tarafın sormasını beklemeden paylaşın.',
    'Ekip yöneticileri': 'Verdiğiniz işlerin sonucunu sorun; sonuç gelmediyse nedenini birlikte bulun.',
    'Personel': 'İletilen talep ve şikâyetlere geri dönüş yapın; yapılamayacaksa nedenini açıklayın.',
  },
  'Sabır ve öfke yönetimi': {
    'Üst yönetim': 'Gergin anlarda hemen yanıt vermek yerine "rakamlarla dönüş yapacağım" deyip zaman kazanın.',
    'Diğer birim müdürleri': 'Anlaşmazlığı kişiselleştirmeden konuya ve veriye odaklayın.',
    'Ekip yöneticileri': 'Hata karşısında önce nedenini sorun; sesinizi yükseltmeden sonraki adımı birlikte belirleyin.',
    'Personel': 'Hata yapan personeli başkalarının önünde eleştirmeyin; doğru yöntemi gösterin.',
  },
  'Sözünü tutma': {
    'Üst yönetim': 'Verdiğiniz tarihi kaydedin; yetişmeyecekse tarihten önce haber verin.',
    'Diğer birim müdürleri': 'Söz verdiğiniz desteği zamanında sağlayın; sağlayamayacaksanız erken bildirin.',
    'Ekip yöneticileri': 'Ekibe verdiğiniz sözleri (ekipman, izin, iyileştirme) yazılı takip edin.',
    'Personel': 'Personele verdiğiniz sözleri küçük de olsa yerine getirin; güven en çok burada kazanılır.',
  },
};

const _grupGenel = {
  'Üst yönetim': 'Üst yönetimle ilişkide güven; düzenli, rakamlı ve zamanında raporlamayla kurulur.',
  'Diğer birim müdürleri': 'Diğer birimlerle ilişkide karşılıklı bilgi paylaşımı ve verilen sözlerin tutulması belirleyicidir.',
  'Ekip yöneticileri': 'Ekip yöneticilerinde sorumluluk vermek, görüş almak ve sonucu takip etmek sahiplenmeyi artırır.',
  'Personel': 'Personelde görünür olmak, takdir etmek ve adil davranmak motivasyonun temelidir.',
};

GelisimDegerlendirme gelisimDegerlendir({
  required List<GelisimKaydi> kayitlar,
  KritikSonuc? kritik,
  required DateTime bugun,
  AnketOzet? anket,
  List<HaftalikRaporDosyasi> haftalikRaporlar = const [],
  SahaKapsami? saha,
}) {
  final gun = DateTime(bugun.year, bugun.month, bugun.day);
  bool son(GelisimKaydi k, int g) => k.tarih != null && !k.tarih!.isBefore(gun.subtract(Duration(days: g))) && !k.tarih!.isAfter(gun);
  Iterable<GelisimKaydi> tur(String t) => kayitlar.where((k) => k.turNormal == t && k.durum != 'İptal');
  int say(String t, int g) => tur(t).where((k) => son(k, g)).length;
  final gecikmis = [for (final k in kayitlar) if (k.acik && k.takip != null && k.takip!.isBefore(gun)) k];

  final buPzt = gun.subtract(Duration(days: gun.weekday - 1));

  // Çiftlik ziyaretleri: işletme × bölüm (hayvancılık / tarım) kapsamı
  final tarimC = saha != null && saha.parseller.isNotEmpty ? saha.parseller.keys.toList() : varsayilanTarimCiftlikleri;
  final birimler = [for (final c in hayvancilikCiftlikleri) (c, 'Hayvancılık'), for (final c in tarimC) (c, 'Tarım')];
  String ck(String x) => x.toLowerCase().replaceAll(RegExp(r'[\s\-]'), '');
  bool kapsar(GelisimKaydi k, String c, String bolum) {
    final ad = k.alan('Çiftlik').isEmpty ? k.konu : k.alan('Çiftlik');
    final b = k.alan('Bölüm');
    return ck(ad).contains(ck(c)) && (b.isEmpty || b == 'Her ikisi' || b == bolum);
  }
  bool buHaftada(GelisimKaydi k) => k.tarih != null && !k.tarih!.isBefore(buPzt) && !k.tarih!.isAfter(gun);
  Set<int> haftaKapsam(DateTime bas) {
    final son = bas.add(const Duration(days: 7));
    final l = tur('Çiftlik ziyareti').where((k) => k.tarih != null && !k.tarih!.isBefore(bas) && k.tarih!.isBefore(son)).toList();
    return {for (final (i, (c, b)) in birimler.indexed) if (l.any((k) => kapsar(k, c, b))) i};
  }

  // Tarla kontrolü: sezon içinde kontrol edilen parseller
  final sBas = sezonBasi(gun);
  final kontrol = <String, DateTime>{}; // "işletme|parsel" → son kontrol
  for (final k in tur('Tarla kontrolü').where((k) => k.tarih != null && !k.tarih!.isBefore(sBas))) {
    final c = k.alan('Çiftlik');
    for (final p in k.alan('Parseller').split('|').map((x) => x.trim()).where((x) => x.isNotEmpty)) {
      final a = '$c|$p';
      if (kontrol[a] == null || kontrol[a]!.isBefore(k.tarih!)) kontrol[a] = k.tarih!;
    }
  }
  final ekili = saha == null ? const <String>[] : [for (final e in saha.parseller.entries) for (final p in e.value) '${e.key}|$p'];
  final kontrolEdilen = ekili.where(kontrol.containsKey).length;
  final eskiKontrol = ekili.where((a) => kontrol[a] != null && gun.difference(kontrol[a]!).inDays > 30).length;

  final ozler = tur('Öz değerlendirme').where((k) => k.tarih != null).toList()..sort((a, b) => a.tarih!.compareTo(b.tarih!));
  final sonOz = ozler.isEmpty ? null : ozler.last;
  final ozP = sonOz == null ? const <String, int>{} : ozPuanlari(sonOz.etiket);

  final ozE = tur('Öz eleştiri').where((k) => son(k, 90)).toList();
  int ozEGel(bool Function(String) alan) => ozE.where((k) => k.alan('Yön') == 'Geliştirilecek' && alan(k.alan('Alan'))).length;

  final b = <Boyut>[];
  void ekle(String ad, Duzey olculen, List<(String, String)> olcumler, String olcut, String oneri) {
    final oz = ozP[ad];
    final yalnizOz = olculen == Duzey.veriYok && oz != null;
    b.add(Boyut(ad, yalnizOz ? _ozDuzey(oz) : olculen, olcumler, olcut, oneri, oz: oz, yalnizOz: yalnizOz));
  }

  // 1. Öz gelişim
  final egitim90 = say('Eğitim / gelişim', 90);
  ekle(
    'Öz gelişim',
    egitim90 >= 3 ? Duzey.guclu : egitim90 == 2 ? Duzey.iyi : egitim90 == 1 ? Duzey.gelisiyor : Duzey.zayif,
    [('Eğitim / gelişim kaydı (son 90 gün)', '$egitim90'), ('Son öz değerlendirme', sonOz == null ? 'Yok' : _t(sonOz.tarih!))],
    'Üç ayda en az üç gelişim faaliyeti (eğitim, seminer, kitap, uzman görüşmesi) güçlü sayılır.',
    egitim90 >= 3 ? 'Öğrendiklerinizi ekiple paylaşın ve bir uygulamaya dönüştürün.' : 'Bu ay bir eğitim, seminer ya da sektör uzmanıyla görüşme planlayıp kaydedin.',
  );

  // 2. İletişim ve samimiyet
  final a1 = anket?.soru(anketSorulari[0]), a2 = anket?.soru(anketSorulari[1]);
  final iletisimGel = ozEGel((a) => a == 'İletişim' || a.startsWith('Samimiyet'));
  ekle(
    'İletişim ve samimiyet',
    a1 != null && a2 != null ? _anketDuzey((a1 + a2) / 2) : Duzey.veriYok,
    [
      ('Anket: hedeflerin iletilmesi / ulaşılabilirlik', a1 == null || a2 == null ? 'Sonuç yok' : '${_v(a1)} / ${_v(a2)}'),
      ('Öz eleştiri: geliştirilecek (90 gün)', '$iletisimGel'),
    ],
    'İsimsiz anketin iletişim ve ulaşılabilirlik sorularının ortalaması; anket yoksa öz değerlendirme gösterilir.',
    iletisimGel > 0
        ? 'Öz eleştirilerinizde iletişim öne çıkıyor; Öz eleştiri sekmesindeki grup önerilerine bakın.'
        : 'Haftada bir ekip yöneticileriyle kısa birebir görüşme yapın ve kaydedin.',
  );

  // 3. Dikkat ve özen
  final acikTakipli = kayitlar.where((k) => k.acik && k.takip != null).length;
  ekle(
    'Dikkat ve özen',
    gecikmis.isEmpty ? (acikTakipli > 0 ? Duzey.guclu : Duzey.veriYok) : gecikmis.length <= 2 ? Duzey.gelisiyor : Duzey.zayif,
    [('Takip tarihi geçen kayıt', '${gecikmis.length}'), ('Takip tarihli açık kayıt', '$acikTakipli')],
    'Takip tarihi geçen kayıt olmaması güçlü; 1–2 gecikme gelişiyor, daha fazlası zayıf sayılır.',
    gecikmis.isEmpty ? 'Takip tarihlerine uymaya devam edin.' : 'Takip tarihi geçen ${gecikmis.length} kayıt var; sonucunu yazın ya da yeni tarih verin.',
  );

  // 4. Katılımcı yönetim
  final yetki30 = say('Yetki devri', 30), a3 = anket?.soru(anketSorulari[2]);
  final katilimGel = ozEGel((a) => a.startsWith('Katılımcılık'));
  final kd = a3 != null ? _anketDuzey(a3) : (yetki30 >= 2 ? Duzey.iyi : yetki30 == 1 ? Duzey.gelisiyor : Duzey.zayif);
  ekle(
    'Katılımcı yönetim',
    katilimGel >= 2 && (kd == Duzey.guclu || kd == Duzey.iyi) ? Duzey.gelisiyor : kd,
    [
      ('Yetki devri (son 30 gün)', '$yetki30'),
      ('Anket: görüşlerin dikkate alınması', a3 == null ? 'Sonuç yok' : _v(a3)),
      ('Öz eleştiri: otoriter tutum (90 gün)', '$katilimGel'),
    ],
    'Anket varsa "görüşlerim dikkate alınıyor" sorusu, yoksa yetki devri sayısı esas alınır. Otoriter tutum öz eleştirisi düzeyi düşürür.',
    'Kararlardan önce ekip yöneticilerinin görüşünü alın; en az bir işi sorumlusuna devredip kaydedin.',
  );

  // 5. Tarla kontrolleri: sezondaki tüm ekili parseller
  final tarla30 = say('Tarla kontrolü', 30);
  final kapsamOran = ekili.isEmpty ? null : kontrolEdilen / ekili.length;
  ekle(
    'Tarla kontrolleri',
    kapsamOran != null
        ? (kapsamOran >= 0.9 ? Duzey.guclu : kapsamOran >= 0.6 ? Duzey.iyi : kapsamOran >= 0.3 ? Duzey.gelisiyor : Duzey.zayif)
        : (tarla30 >= 4 ? Duzey.guclu : tarla30 >= 2 ? Duzey.iyi : tarla30 == 1 ? Duzey.gelisiyor : Duzey.zayif),
    [
      ('${saha?.sezon ?? tarimSezonu(gun)} sezonu: kontrol edilen ekili parsel', ekili.isEmpty ? 'Ekiliş bilgisi yok' : '$kontrolEdilen / ${ekili.length}'),
      ('Son kontrolü 30 günü geçen parsel', ekili.isEmpty ? '—' : '$eskiKontrol'),
      ('Tarla kontrolü kaydı (son 30 gün)', '$tarla30'),
    ],
    'Sezon içinde tarla haritasındaki tüm ekili parsellerin en az bir kez kontrol edilmesi esas alınır: %90 ve üzeri güçlü, %60 iyi, %30 gelişiyor. '
        'Ekiliş bilgisi yoksa haftada bir kontrol (30 günde 4) güçlü sayılır.',
    ekili.isNotEmpty && kontrolEdilen < ekili.length
        ? '${ekili.length - kontrolEdilen} ekili parsel bu sezon henüz kontrol edilmedi; tarla kontrolünü parsel seçerek kaydedin.'
        : 'Gelişim dönemlerinde (çıkış, sulama, hasat öncesi) her parseli yeniden kontrol edin.',
  );

  // 6. Çiftlik ziyaretleri: her hafta tüm işletmeler, hayvancılık ve tarım
  final son4 = [for (var i = 1; i <= 4; i++) haftaKapsam(buPzt.subtract(Duration(days: 7 * i))).length];
  final ort4 = son4.reduce((a, b) => a + b) / (4 * birimler.length);
  final buHafta = haftaKapsam(buPzt);
  ekle(
    'Çiftlik ziyaretleri',
    tur('Çiftlik ziyareti').isEmpty ? Duzey.zayif : (ort4 >= 0.9 ? Duzey.guclu : ort4 >= 0.7 ? Duzey.iyi : ort4 >= 0.4 ? Duzey.gelisiyor : Duzey.zayif),
    [
      ('Bu hafta ziyaret edilen birim', '${buHafta.length} / ${birimler.length}'),
      ('Son 4 hafta ortalama kapsam', '%${(ort4 * 100).round()}'),
      ('Haftalık birimler', [for (final (c, b) in birimler) '$c ${b == 'Hayvancılık' ? '(H)' : '(T)'}'].join(', ')),
    ],
    'Her hafta tüm işletmelerin hem hayvancılık (H) hem tarım (T) tarafının ziyaret edilmesi beklenir. Son dört haftanın ortalaması: %90 güçlü, %70 iyi, %40 gelişiyor.',
    buHafta.length < birimler.length
        ? 'Bu hafta ziyaret edilmeyenler: ${[for (final (i, (c, b)) in birimler.indexed) if (!buHafta.contains(i)) '$c ($b)'].join(', ')}.'
        : 'Bu haftanın ziyaretleri tamam; ziyaretlerde gördüklerinizi karar ya da açık konu olarak kaydedin.',
  );

  // 7. Birimler arası iş birliği
  final birim30 = say('Diğer birim ziyareti', 30);
  ekle(
    'Birimler arası iş birliği',
    birim30 >= 2 ? Duzey.guclu : birim30 == 1 ? Duzey.iyi : Duzey.zayif,
    [('Diğer birim müdürü ziyareti (son 30 gün)', '$birim30')],
    'Ayda en az iki farklı birim müdürüyle görüşme güçlü sayılır.',
    'Muhasebe, satın alma ve satış birimlerinin müdürleriyle ayda bir kısa görüşme planlayın.',
  );

  // 8. Ekip çalışması (Çiftlikler Koordinasyon Toplantısı iki haftada bir, Çarşamba)
  final koord28 = say('Koordinasyon toplantısı', 28) + tur('Ekip toplantısı').where((k) => son(k, 28) && k.konu.toLowerCase().contains('koordinasyon')).length;
  final ekip28 = tur('Ekip toplantısı').where((k) => son(k, 28) && !k.konu.toLowerCase().contains('koordinasyon')).length;
  final a5 = anket?.soru(anketSorulari[4]);
  ekle(
    'Ekip çalışması',
    a5 != null ? _anketDuzey(a5) : (koord28 >= 2 ? Duzey.guclu : koord28 == 1 || ekip28 > 0 ? Duzey.gelisiyor : Duzey.zayif),
    [
      ('Koordinasyon toplantısı (son 4 hafta; beklenen 2)', '$koord28'),
      ('Diğer ekip toplantıları (son 4 hafta)', '$ekip28'),
      ('Anket: iş birliği', a5 == null ? 'Sonuç yok' : _v(a5)),
    ],
    'Çiftlikler Koordinasyon Toplantısı iki haftada bir Çarşamba yapılır; dört haftada iki toplantı beklenir. Anket varsa iş birliği sorusu esas alınır.',
    koord28 >= 2 ? 'Toplantılarda yalnızca kritik göstergeleri ve önceki kararların sonucunu konuşun.' : 'Koordinasyon toplantısını aksatmayın ve her toplantıyı kaydedin.',
  );

  // 9. Motivasyon ve takdir
  final takdir30 = say('Takdir / geri bildirim', 30), a4 = anket?.soru(anketSorulari[3]);
  ekle(
    'Motivasyon ve takdir',
    a4 != null ? _anketDuzey(a4) : (takdir30 >= 3 ? Duzey.guclu : takdir30 >= 1 ? Duzey.iyi : Duzey.zayif),
    [('Takdir / geri bildirim (son 30 gün)', '$takdir30'), ('Anket: takdir', a4 == null ? 'Sonuç yok' : _v(a4))],
    'Anket varsa takdir sorusu; yoksa ayda en az üç takdir güçlü sayılır.',
    'İyi giden bir sonucu (örneğin Pan-Gev\'in gebelik oranı) ilgili ekiple paylaşıp takdir edin ve kaydedin.',
  );

  // 10. İş geliştirme
  final gelistirme90 = say('İş geliştirme / iyileştirme', 90), oneri90 = say('Üst yönetime öneri', 90);
  final ig = gelistirme90 + oneri90;
  ekle(
    'İş geliştirme',
    ig >= 3 ? Duzey.guclu : ig == 2 ? Duzey.iyi : ig == 1 ? Duzey.gelisiyor : Duzey.zayif,
    [('İyileştirme / proje (son 90 gün)', '$gelistirme90'), ('Üst yönetime yazılı öneri (son 90 gün)', '$oneri90')],
    'Üç ayda en az üç iyileştirme projesi veya yazılı öneri güçlü sayılır.',
    'Bir iyileştirme seçin (örneğin süt fiyat dökümü ya da sürü yenileme) ve rakamlı öneri olarak üst yönetime götürün.',
  );

  // Uzman görüşü ve dış ilişkiler
  final uzman90 = say('Uzman görüşü', 90), paydas90 = say('Paydaş görüşmesi', 90);
  final uyarilar = kritik == null ? const <KGosterge>[] : kritik.gostergeler.where((x) => x.durum == KDurum.uyari).toList();
  bool uzmanVar(String g) => tur('Uzman görüşü').any((k) => son(k, 60) && k.alan('Gösterge') == g);
  final uzmanli = uyarilar.where((g) => uzmanVar(g.ad)).length;
  final uo = uyarilar.isEmpty ? null : uzmanli / uyarilar.length;
  final sayimD = uzman90 >= 3 && paydas90 >= 1 ? Duzey.guclu : uzman90 >= 2 ? Duzey.iyi : uzman90 + paydas90 >= 1 ? Duzey.gelisiyor : Duzey.zayif;
  ekle(
    'Uzman görüşü ve dış ilişkiler',
    uo == null ? sayimD : _ort([sayimD, uo >= 0.8 ? Duzey.guclu : uo >= 0.5 ? Duzey.iyi : uo > 0 ? Duzey.gelisiyor : Duzey.zayif]),
    [
      ('Uzman görüşü (son 90 gün)', '$uzman90'),
      ('Uyarıdaki göstergede uzman görüşü (60 gün)', uyarilar.isEmpty ? 'Uyarı yok' : '$uzmanli / ${uyarilar.length}'),
      ('Dış paydaş görüşmesi (son 90 gün)', '$paydas90'),
    ],
    'Önemli konularda kararı uzman görüşüne dayandırmak esastır: uyarıdaki her gösterge için 60 gün içinde ilgili uzmandan görüş alınması ve üç ayda en az üç uzman, bir dış paydaş görüşmesi güçlü sayılır.',
    uyarilar.isNotEmpty && uzmanli < uyarilar.length
        ? 'Uyarıdaki göstergelerden ${uyarilar.length - uzmanli} tanesinde uzman görüşü yok; Yönlendirme sekmesinde hangi uzmana danışılacağı yazılıdır.'
        : 'Ayda bir sektör ziyareti, tedarikçi ya da araştırma kurumuyla görüşme planlayın.',
  );

  // 11. Personel memnuniyeti
  final a8 = anket?.soru(anketSorulari[7]), a6 = anket?.soru(anketSorulari[5]);
  ekle(
    'Personel memnuniyeti',
    a8 == null ? Duzey.veriYok : _anketDuzey(a6 == null ? a8 : (a8 + a6) / 2),
    [('Anket: genel memnuniyet / destek', a8 == null ? 'Sonuç yok' : '${_v(a8)} / ${a6 == null ? '—' : _v(a6)}')],
    'Yalnızca isimsiz ekip anketiyle ölçülür (genel memnuniyet ve destek soruları).',
    anket == null || anket.url.isEmpty
        ? 'Hedef ve karar takibi birkaç hafta oturduktan sonra isimsiz anketi en az 5 kişiye gönderin.'
        : 'Anket bağlantısını en az 5 kişiye ulaştırın; sonuçlar 5 yanıttan sonra görünür.',
  );

  // 12. Üst yönetime raporlama
  final sekizHafta = buPzt.subtract(const Duration(days: 56));
  final raporHaftalari = {
    for (final r in haftalikRaporlar)
      if (r.olusturma != null && !r.olusturma!.isBefore(sekizHafta)) '${r.yil}-${r.hafta}',
  };
  final talepler = tur('Üst yönetim talebi').toList();
  final talepKapali = [for (final k in talepler) if (!k.acik && k.takip != null && k.yanitTarihi != null) k];
  final zamaninda = talepKapali.where((k) => !k.yanitTarihi!.isAfter(k.takip!)).length;
  final talepGeciken = gecikmis.where((k) => k.tur == 'Üst yönetim talebi').length;
  final rd = haftalikRaporlar.isEmpty
      ? Duzey.veriYok
      : raporHaftalari.length >= 7
          ? Duzey.guclu
          : raporHaftalari.length >= 5
              ? Duzey.iyi
              : raporHaftalari.length >= 3
                  ? Duzey.gelisiyor
                  : Duzey.zayif;
  final td = talepKapali.isEmpty ? Duzey.veriYok : _duzey(1 + 3 * zamaninda / talepKapali.length);
  var ud = _ort([rd, td]);
  if (talepGeciken > 0 && (ud == Duzey.guclu || ud == Duzey.iyi)) ud = Duzey.gelisiyor;
  ekle(
    'Üst yönetime raporlama',
    ud,
    [
      ('Haftalık faaliyet raporu (son 8 hafta)', haftalikRaporlar.isEmpty ? 'Dosya bulunamadı' : '${raporHaftalari.length} / 8 hafta'),
      ('Talep: zamanında yanıt', talepKapali.isEmpty ? 'Sonuçlanan talep yok' : '$zamaninda / ${talepKapali.length}'),
      ('Geciken talep', '$talepGeciken'),
      ('Yazılı öneri (son 30 gün)', '${say('Üst yönetime öneri', 30)}'),
    ],
    'Her Pazartesi genel müdüre gönderilen haftalık faaliyet raporunun düzeni (Drive\'daki rapor dosyaları) ve taleplerin zamanında yanıtlanması.',
    talepGeciken > 0
        ? 'Geciken üst yönetim talebi var; bugün yanıtlayın ya da gecikmeyi nedeniyle birlikte bildirin.'
        : 'Haftalık rapora "karar beklenen konular" başlığı ekleyin; üst yönetimden karar ve destek istemeyi rutin hâline getirin.',
  );

  // 13. Karar ve uygulama
  final karar28 = say('Karar', 28), gecikenKarar = gecikmis.where((k) => k.tur == 'Karar').length, kararlar = tur('Karar').length;
  ekle(
    'Karar ve uygulama',
    kararlar == 0 ? Duzey.zayif : karar28 >= 4 && gecikenKarar == 0 ? Duzey.guclu : karar28 >= 2 ? (gecikenKarar > 0 ? Duzey.gelisiyor : Duzey.iyi) : Duzey.gelisiyor,
    [('Karar (son 4 hafta)', '$karar28'), ('Geciken karar', '$gecikenKarar')],
    'Haftada en az bir karar (4 haftada 4) ve geciken karar olmaması güçlü sayılır.',
    'Her koordinasyon toplantısından en az bir karar çıkarın ve takip tarihiyle kaydedin.',
  );

  // Yönlendirme: teknik konuların takibi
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
    for (final g in uyarilar) {
      final u = _gostergeUzman[g.ad];
      if (u != null && !uzmanVar(g.ad)) {
        o.add(GelisimOneri(2, '${g.ad}: uzman görüşü alın', '$u ile ${g.ad.toLowerCase()} konusunu rakamlarıyla değerlendirin; görüşmeyi "Uzman görüşü" olarak ilgili göstergeyi seçerek kaydedin.'));
      }
    }
    final hedefli = kritik.gostergeler.where((x) => x.hedef != null).length;
    if (hedefli < 5) {
      o.add(GelisimOneri(1, 'Göstergelere hedef koyun',
          '$hedefli göstergenin hedefi var. Ekibinizle birlikte en az beş göstergeye gerçekçi hedef belirleyip Takip_Girişleri sayfasına "Hedef: …" olarak girin.'));
    }
  }
  for (final k in gecikmis.where((k) => k.tur == 'Karar' || k.tur == 'Açık konu' || k.tur == 'Üst yönetim talebi')) {
    o.add(GelisimOneri(1, '${k.konu}: takip tarihi geçti', '${k.tur} · takip tarihi ${_t(k.takip!)} · durum: ${k.durum}. Sonucu kaydedin ya da yeni bir takip tarihi verin.'));
  }
  final acikKonu = tur('Açık konu').where((k) => k.acik).toList();
  if (acikKonu.length > 5) {
    o.add(GelisimOneri(3, 'Odaklanın', 'Aynı anda ${acikKonu.length} açık konu var. En önemli üçünü seçip diğerlerini sonraya bırakın ya da devredin.'));
  }
  o.sort((a, b) => a.oncelik.compareTo(b.oncelik));

  final goz = <(String, String)>[
    for (final k in acikKonu..sort((a, b) => (a.tarih ?? gun).compareTo(b.tarih ?? gun)))
      if (k.durum == 'Açık' && k.tarih != null && gun.difference(k.tarih!).inDays >= 14)
        (k.konu, '${gun.difference(k.tarih!).inDays} gündür ele alınmadı${k.aciklama.isEmpty ? '' : ' · ${k.aciklama}'}'),
    if (kritik != null)
      for (final g in kritik.gostergeler.where((x) => x.durum == KDurum.veriYok)) (g.ad, 'Ölçülmüyor: ${g.alt}'),
  ];

  // Öz eleştiri: grup analizi
  const grupEtkilesim = {
    'Üst yönetim': ['Üst yönetime öneri', 'Üst yönetim toplantısı', 'Üst yönetim talebi'],
    'Diğer birim müdürleri': ['Diğer birim ziyareti'],
    'Ekip yöneticileri': ['Koordinasyon toplantısı', 'Ekip toplantısı', 'Yetki devri'],
    'Personel': ['Çiftlik ziyareti', 'Tarla kontrolü', 'Takdir / geri bildirim'],
  };
  final gruplar = <GrupAnalizi>[];
  for (final g in ozElestiriGruplari) {
    final l = ozE.where((k) => k.alan('Grup') == g).toList();
    final olumlu = l.where((k) => k.alan('Yön') == 'Olumlu').length;
    final gel = l.where((k) => k.alan('Yön') == 'Geliştirilecek').toList();
    final sayac = <String, int>{};
    for (final k in gel) {
      final a = k.alan('Alan');
      if (a.isNotEmpty) sayac[a] = (sayac[a] ?? 0) + 1;
    }
    final one = sayac.entries.toList()..sort((x, y) => y.value.compareTo(x.value));
    final etk = kayitlar.where((k) => grupEtkilesim[g]!.contains(k.turNormal) && son(k, 30)).length;
    final oneriler = <String>[
      for (final e in one.take(2)) _alanOnerisi[e.key]?[g] ?? '',
      if (one.isEmpty) _grupGenel[g]!,
      if (etk == 0) 'Son 30 günde bu grupla kayıtlı etkileşim yok; ilişki düzenli temasla güçlenir.',
    ]..removeWhere((x) => x.isEmpty);
    gruplar.add(GrupAnalizi(g, olumlu, gel.length, [for (final e in one) (e.key, e.value)], etk, oneriler));
  }

  // Kurumsal konum (son 90 gün, rol düzeyinde kayıtlar)
  final kg = tur('Kurumsal gelişme').where((k) => son(k, 90)).toList();
  final kb = <Boyut>[];
  void kurumsalEkle(String ad, bool Function(GelisimKaydi) f, String olcut, String oneriIyi, String oneriZayif, [List<(String, String)> ek = const []]) {
    final l = kg.where(f).toList();
    final o = l.where((k) => k.alan('Etki') == 'Olumlu').length, n = l.where((k) => k.alan('Etki') == 'Olumsuz').length;
    final d = o + n == 0 ? Duzey.veriYok : _duzey(1 + 3 * o / (o + n));
    final oz = ozP[ad];
    final yalnizOz = d == Duzey.veriYok && oz != null;
    kb.add(Boyut(ad, yalnizOz ? _ozDuzey(oz) : d, [('Olumlu / olumsuz gelişme (90 gün)', '$o / $n'), ('Toplam kayıt', '${l.length}'), ...ek], olcut,
        d == Duzey.guclu || d == Duzey.iyi ? oneriIyi : oneriZayif,
        oz: oz, yalnizOz: yalnizOz));
  }

  const oranOlcut = 'Son 90 günde kaydettiğiniz kurumsal gelişmelerde olumlu olanların oranı: %75 ve üzeri güçlü, %50 iyi, %25 gelişiyor.';
  kurumsalEkle('Üst yönetimle güven', (k) => const {'Üst yönetim', 'Holding / üst kurul'}.contains(k.alan('Taraf')), oranOlcut,
      kurumsalOneri('Üst yönetim', 'Güven ve ilişki'), 'Sürprizsiz, rakamlı ve çözüm önerili iletişim kurun; kararı üst yönetime bırakın, seçenekleri siz hazırlayın.');
  kurumsalEkle('Ekip içinde kabul', (k) => const {'Ekip yöneticileri', 'Ekip / personel'}.contains(k.alan('Taraf')), oranOlcut,
      'Ekip yöneticilerine görünür bir alan bırakmaya ve başarıları paylaşmaya devam edin.', kurumsalOneri('Ekip / personel', 'Güven ve ilişki'));
  kurumsalEkle('Birimler arası ilişki', (k) => k.alan('Taraf') == 'Diğer birimler', oranOlcut,
      'Ortak işlerde verdiğiniz sözleri zamanında tutmaya devam edin.', kurumsalOneri('Diğer birimler', 'Güven ve ilişki'),
      [('Diğer birim ziyareti (90 gün)', '${say('Diğer birim ziyareti', 90)}')]);
  kurumsalEkle('Bilgi akışı', (k) => k.alan('Konu') == 'Bilgi akışı', oranOlcut,
      'Bilgi akışı düzeni oturuyor; karar kaydı ve haftalık raporla sürdürün.', kurumsalOneri('Ekip yöneticileri', 'Bilgi akışı'));
  kurumsalEkle('Yetki ve sorumluluk dengesi', (k) => k.alan('Konu') == 'Yetki ve karar', oranOlcut,
      'Yetki dağılımı dengeli; operasyon ve strateji ayrımını koruyun.', kurumsalOneri('Ekip yöneticileri', 'Yetki ve karar'));
  kurumsalEkle('Uyum ve risk yönetimi', (k) => k.alan('Konu') == 'Uyum ve risk',
      'Uyum ve risk konularında "Olumlu": riskin önlendiği ya da sürecin düzeltildiği olay; "Olumsuz": sorumluluğun size kaldığı ya da riskin gerçekleştiği olay.',
      'Kuralları süreç talimatına dönüştürmeye devam edin.', kurumsalOneri('', 'Uyum ve risk'));

  final konuOzet = [
    for (final c in kurumsalKonular)
      () {
        final l = kg.where((k) => k.alan('Konu') == c).toList();
        final taraflar = <String, int>{};
        for (final k in l.where((k) => k.alan('Etki') == 'Olumsuz')) {
          taraflar[k.alan('Taraf')] = (taraflar[k.alan('Taraf')] ?? 0) + 1;
        }
        final enCok = (taraflar.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).firstOrNull?.key ?? '';
        return KurumsalKonuOzeti(c, l.where((k) => k.alan('Etki') == 'Olumlu').length, l.where((k) => k.alan('Etki') == 'Olumsuz').length,
            l.where((k) => k.alan('Etki') == 'Nötr').length, kurumsalOneri(enCok, c));
      }(),
  ];
  final kurumsalSon = tur('Kurumsal gelişme').where((k) => k.tarih != null).toList()..sort((a, b) => b.tarih!.compareTo(a.tarih!));

  // Haftalık rutin
  final koordlar = [
    ...tur('Koordinasyon toplantısı'),
    ...tur('Ekip toplantısı').where((k) => k.konu.toLowerCase().contains('koordinasyon')),
  ].where((k) => k.tarih != null).toList()
    ..sort((a, b) => a.tarih!.compareTo(b.tarih!));
  final buHaftaKoord = koordlar.any((k) => !k.tarih!.isBefore(buPzt));
  final sonKoord = koordlar.where((k) => k.tarih!.isBefore(buPzt)).lastOrNull;
  final koordBekleniyor = sonKoord == null ? null : buPzt.difference(sonKoord.tarih!).inDays >= 10;
  final raporDosya = haftalikRaporlar.any((r) => r.olusturma != null && !r.olusturma!.isBefore(buPzt));
  final raporKayit = tur('Haftalık faaliyet raporu').where(buHaftada).toList();
  final rutin = <RutinMadde>[
    for (final (i, (c, b)) in birimler.indexed)
      RutinMadde('$c – $b ziyareti', buHafta.contains(i), '',
          kayitTuru: 'Çiftlik ziyareti',
          konu: '$c · $b',
          etiket: 'Çiftlik=$c; Bölüm=$b',
          kayitlar: tur('Çiftlik ziyareti').where((k) => buHaftada(k) && kapsar(k, c, b)).toList()),
    RutinMadde(
        'Haftalık faaliyet raporu (Pazartesi)',
        raporDosya || raporKayit.isNotEmpty,
        raporDosya
            ? 'Drive\'da bu haftanın dosyası var'
            : raporKayit.isNotEmpty
                ? 'Gönderildi olarak işaretlendi'
                : 'Bu haftanın dosyası bulunamadı',
        tur: RutinTur.rapor,
        kayitTuru: 'Haftalık faaliyet raporu',
        konu: 'Haftalık faaliyet raporu – ${_t(buPzt)} haftası',
        kayitlar: raporKayit),
    RutinMadde(
        'Çiftlikler koordinasyon toplantısı (Çarşamba)',
        buHaftaKoord ? true : koordBekleniyor == true ? false : null,
        buHaftaKoord
            ? 'Kaydedildi'
            : sonKoord == null
                ? 'Önceki toplantı kayıtlı değil; iki haftalık düzen ilk kayıttan sonra izlenir'
                : koordBekleniyor!
                    ? 'Bu hafta bekleniyor (önceki: ${_t(sonKoord.tarih!)})'
                    : 'Gelecek hafta (önceki: ${_t(sonKoord.tarih!)})',
        tur: RutinTur.koordinasyon,
        kayitTuru: 'Koordinasyon toplantısı',
        konu: 'Çiftlikler koordinasyon toplantısı',
        kayitlar: koordlar.where(buHaftada).toList()),
    if (ekili.isNotEmpty)
      RutinMadde('Sezon parsel kontrolü', kontrolEdilen == ekili.length, '$kontrolEdilen / ${ekili.length} ekili parsel kontrol edildi',
          tur: RutinTur.parsel, kayitTuru: 'Tarla kontrolü'),
    for (final g in tur('Haftalık görev').where((k) => k.acik))
      () {
        final l = tur('Görev tamamlandı').where((k) => buHaftada(k) && k.alan('Görev') == g.konu).toList();
        return RutinMadde(g.konu, l.isNotEmpty, g.aciklama,
            tur: RutinTur.gorev, kayitTuru: 'Görev tamamlandı', konu: g.konu, etiket: 'Görev=${g.konu}', kayitlar: l, tanim: g);
      }(),
  ];

  return GelisimDegerlendirme(
    kurumsal: kb,
    kurumsalKonular: konuOzet,
    kurumsalKayitlar: kurumsalSon.take(30).toList(),
    rutin: rutin,
    genel: _ort(b.map((x) => x.duzey)),
    boyutlar: b,
    teknik: o,
    gozArdi: goz,
    gruplar: gruplar,
    ozTarih: sonOz?.tarih,
    anket: anket,
    haftalikRaporSayisi: raporHaftalari.length,
  );
}
