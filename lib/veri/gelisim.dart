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
  'Yetki devri',
  'Takdir / geri bildirim',
  'İş geliştirme / iyileştirme',
  'Eğitim / gelişim',
  'Alınan geri bildirim',
  'Öz eleştiri',
  'Öz değerlendirme',
];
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
  'Personel memnuniyeti',
  'Üst yönetime raporlama',
  'Karar ve uygulama',
];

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
  });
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
}) {
  final gun = DateTime(bugun.year, bugun.month, bugun.day);
  bool son(GelisimKaydi k, int g) => k.tarih != null && !k.tarih!.isBefore(gun.subtract(Duration(days: g))) && !k.tarih!.isAfter(gun);
  Iterable<GelisimKaydi> tur(String t) => kayitlar.where((k) => k.turNormal == t);
  int say(String t, int g) => tur(t).where((k) => son(k, g)).length;
  final gecikmis = [for (final k in kayitlar) if (k.acik && k.takip != null && k.takip!.isBefore(gun)) k];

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

  // 5–6. Tarla ve çiftlik
  final tarla30 = say('Tarla kontrolü', 30), ciftlik30 = say('Çiftlik ziyareti', 30);
  ekle(
    'Tarla kontrolleri',
    tarla30 >= 4 ? Duzey.guclu : tarla30 >= 2 ? Duzey.iyi : tarla30 == 1 ? Duzey.gelisiyor : Duzey.zayif,
    [('Tarla kontrolü (son 30 gün)', '$tarla30')],
    'Haftada bir tarla kontrolü (30 günde 4) güçlü sayılır.',
    tarla30 >= 4 ? 'Kontrollerde gördüklerinizi karar ya da açık konu olarak kaydetmeye devam edin.' : 'Haftada bir gün tarla kontrolüne ayırın; özellikle ekim, sulama ve hasat dönemlerinde.',
  );
  ekle(
    'Çiftlik ziyaretleri',
    ciftlik30 >= 5 ? Duzey.guclu : ciftlik30 >= 3 ? Duzey.iyi : ciftlik30 >= 1 ? Duzey.gelisiyor : Duzey.zayif,
    [('Çiftlik ziyareti (son 30 gün)', '$ciftlik30')],
    'Haftada en az bir çiftlik ziyareti (30 günde 5) güçlü sayılır.',
    ciftlik30 >= 5 ? 'Ziyaretlerde sağım, yemlik ve sürü sağlığı noktalarını sırayla kontrol edin.' : 'Haftada en az bir çiftlik ziyareti planlayın; sağımhane ve yemlik kontrolünü ziyaretin parçası yapın.',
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
  final buPzt = gun.subtract(Duration(days: gun.weekday - 1));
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

  return GelisimDegerlendirme(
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
