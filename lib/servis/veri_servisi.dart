import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../veri/model.dart';
import '../veri/dosyalar.dart';
import 'web_kopru.dart';
import '../veri/ozel.dart';
import '../veri/yil_ayikla.dart';
import 'donem.dart';

/// Rapor PDF'inde görünen bilgiler (Ayarlar ekranından).
class RaporAyari {
  const RaporAyari({
    this.baslik = 'Çiftlikler Yönetim Raporu',
    this.hazirlayan = '',
    this.unvan = '',
    this.alici = '',
  });

  final String baslik;
  final String hazirlayan;
  final String unvan;

  /// Örn. "Sayın Genel Müdürüm" — PDF'in başında hitap olarak yazılır.
  final String alici;
}

class VeriHatasi implements Exception {
  VeriHatasi(this.mesaj);
  final String mesaj;
  @override
  String toString() => mesaj;
}

/// Bağlantı linki biçim kontrolü: Apps Script web uygulaması + anahtar.
String? linkKontrol(String link) {
  final s = link.trim();
  if (s.isEmpty) return 'Bağlantı linkini yapıştırın.';
  final u = Uri.tryParse(s);
  if (u == null || u.scheme != 'https' || u.host != 'script.google.com') {
    return 'Link "https://script.google.com/..." ile başlamalı.';
  }
  if (!u.path.endsWith('/exec')) {
    return 'Link "…/exec?anahtar=…" biçiminde olmalı. Kurulum e-postasındaki linkin tamamını kopyalayın.';
  }
  if ((u.queryParameters['anahtar'] ?? '').length < 16) {
    return 'Linkte anahtar eksik. Kurulum e-postasındaki linkin tamamını kopyalayın.';
  }
  return null;
}

/// Uygulamanın tek veri kaynağı: rapor verisini çeker, saklar, dağıtır.
class VeriDeposu extends ChangeNotifier {
  VeriDeposu._();
  static final VeriDeposu ben = VeriDeposu._();

  static const _kLink = 'baglanti_linki';
  static const _kOnbellek = 'veri_onbellek';
  static const _kOnbellekZaman = 'veri_onbellek_zaman';
  static const _kBaslik = 'rapor_baslik';
  static const _kHazirlayan = 'rapor_hazirlayan';
  static const _kUnvan = 'rapor_unvan';
  static const _kAlici = 'rapor_alici';

  String? link;

  /// Seçili çalışma yılına göre ayıklanmış veri (ekranlar bunu kullanır; başka yılın kaydı yoktur).
  RaporVerisi? veri;

  /// Ayıklanmamış veri: yalnızca Yıllar ekranındaki karşılaştırma, arşiv ve bildirimler için.
  RaporVerisi? tumVeri;
  Map<String, dynamic>? _sonJson;
  bool _donemDinleniyor = false;

  /// Sunucu verisinden tam ve seçili yıla göre ayıklanmış veriyi kurar.
  RaporVerisi _kur(Map<String, dynamic> j) {
    _sonJson = j;
    final t = RaporVerisi.json(j);
    tumVeri = t;
    final y = Donem.secili.value;
    veri = y == null ? t : RaporVerisi.json(yilAyikla(j, y));
    if (!_donemDinleniyor) {
      _donemDinleniyor = true;
      Donem.secili.addListener(() {
        if (_sonJson == null) return;
        _kur(_sonJson!);
        notifyListeners();
      });
    }
    return t;
  }

  /// Haritadan yapılan, sunucudan henüz geri gelmemiş parsel girişleri (anında görünsün diye).
  final List<(DateTime, SezonParsel)> _yerelParsel = [];

  /// Yenileme sürerken gelen ikinci istek: bitince bir kez daha çekilir.
  bool _tekrarYenile = false;

  /// Sezon parsel girişleri: sunucudaki kayıtlar + henüz yansımamış yerel girişler (son giriş geçerlidir).
  final List<(DateTime, ParselSinir)> _yerelSinir = [];

  /// Parsel sınırları: sunucudakiler ve bu oturumda kaydedilip henüz gelmeyenler.
  List<ParselSinir> parselSinirleri(RaporVerisi v) =>
      _yerelSinir.isEmpty ? v.parselSinir : [...v.parselSinir, for (final e in _yerelSinir) e.$2];

  /// Karşılaştırmadan yapılan, sunucudan henüz geri gelmemiş düzeltmeler (anında görünsün diye).
  final List<(DateTime, EkimDuzeltme)> _yerelDuzeltme = [];

  /// Ekim düzeltmeleri: sunucudakiler ve bu oturumda kaydedilip henüz gelmeyenler (son kayıt geçerlidir).
  List<EkimDuzeltme> ekimDuzeltmeleri(RaporVerisi v) =>
      _yerelDuzeltme.isEmpty ? v.ekimDuzeltme : [...v.ekimDuzeltme, for (final e in _yerelDuzeltme) e.$2];

  List<SezonParsel> sezonParselleri(RaporVerisi v) =>
      _yerelParsel.isEmpty ? v.sezonParsel : [...v.sezonParsel, for (final e in _yerelParsel) e.$2];
  DateTime? sonAlinma;
  bool yukleniyor = false;
  String? hata;
  RaporAyari ayar = const RaporAyari();

  /// Testlerde ağ yerine kullanılır.
  @visibleForTesting
  Future<String> Function(Uri adres)? sahteIstek;

  /// Testlerde POST yerine kullanılır.
  @visibleForTesting
  Future<String> Function(Uri adres, String govde)? sahteGonder;

  Future<void> baslat() async {
    final p = await SharedPreferences.getInstance();
    link = p.getString(_kLink);
    ayar = RaporAyari(
      baslik: p.getString(_kBaslik) ?? const RaporAyari().baslik,
      hazirlayan: p.getString(_kHazirlayan) ?? '',
      unvan: p.getString(_kUnvan) ?? '',
      alici: p.getString(_kAlici) ?? '',
    );
    final ham = p.getString(_kOnbellek);
    if (ham != null) {
      try {
        final j = jsonDecode(ham) as Map<String, dynamic>;
        _kur(j);
        UygulamaDosyalari.guncelle(j['dosyalar']);
        final z = p.getInt(_kOnbellekZaman);
        sonAlinma = z == null ? null : DateTime.fromMillisecondsSinceEpoch(z);
      } catch (_) {
        veri = null;
        tumVeri = null;
        _sonJson = null;
      }
    }
    notifyListeners();
  }

  /// Web sürümü (şirket paneli içinde): veri ve işlemler panelin köprüsüyle (google.script.run) yapılır.
  /// KVKK: web sürümünde veri tarayıcıda saklanmaz; her açılışta sunucudan yüklenir.
  bool kopru = false;

  void webKopruKur() {
    kopru = true;
    // Sahibi olarak açıldıysa uygulamanın tamamı (paylaşım değil) gösterilir.
    link = webSahip ? 'kopru://panel?anahtar=sahip' : 'kopru://panel?anahtar=pkopru-sirket-paneli';
    veri = null;
    tumVeri = null;
    _sonJson = null;
    UygulamaDosyalari.temizle();
    notifyListeners();
  }

  Future<void> ayarKaydet(RaporAyari a) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kBaslik, a.baslik);
    await p.setString(_kHazirlayan, a.hazirlayan);
    await p.setString(_kUnvan, a.unvan);
    await p.setString(_kAlici, a.alici);
    ayar = a;
    notifyListeners();
  }

  /// Linki dener; çalışırsa kaydeder ve veriyi yükler.
  Future<void> linkKaydet(String yeniLink) async {
    final temiz = yeniLink.trim();
    final h = linkKontrol(temiz);
    if (h != null) throw VeriHatasi(h);
    await _getir(temiz);
    final p = await SharedPreferences.getInstance();
    await p.setString(_kLink, temiz);
    link = temiz;
    notifyListeners();
  }

  Future<void> linkSil() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kLink);
    await p.remove(_kOnbellek);
    await p.remove(_kOnbellekZaman);
    link = null;
    veri = null;
    tumVeri = null;
    _sonJson = null;
    UygulamaDosyalari.temizle();
    sonAlinma = null;
    hata = null;
    notifyListeners();
  }

  /// Güncel veriyi çeker. Hata olursa eldeki (önbellek) veri korunur.
  /// Varsayılan olarak sunucunun saatlik hazırladığı veri gelir (birkaç saniye);
  /// [canli] (kayıt/eşitleme sonrası) veriyi o anda toplatır.
  Future<void> yenile({bool canli = false}) async {
    final l = link;
    if (l == null) return;
    if (yukleniyor) {
      _tekrarYenile = true;
      _tekrarCanli = _tekrarCanli || canli;
      return;
    }
    yukleniyor = true;
    hata = null;
    notifyListeners();
    try {
      await _getir(l, canli: canli);
    } catch (e) {
      hata = e is VeriHatasi
          ? e.mesaj
          : e is TimeoutException
              ? 'Bağlantı zaman aşımına uğradı. İnternet bağlantınızı kontrol edin.'
              : 'Veri alınamadı. İnternet bağlantınızı kontrol edin.';
    } finally {
      yukleniyor = false;
      notifyListeners();
    }
    if (_tekrarYenile) {
      final c = _tekrarCanli;
      _tekrarYenile = false;
      _tekrarCanli = false;
      await yenile(canli: c);
    }
  }

  bool _tekrarCanli = false;

  Future<void> _getir(String l, {bool canli = false}) async {
    final baslangic = DateTime.now();
    final u = Uri.parse(l);
    // Web paneli linki (panel=tarla) uygulamaya yapıştırılırsa veri adresi olarak kullanılır.
    final adres = u.replace(queryParameters: {
      ...Map.of(u.queryParameters)..remove('panel'),
      'gun': '400',
      if (canli) 'canli': '1',
    });
    final govde = kopru
        ? await webKopru('veri', '')
        : sahteIstek != null
            ? await sahteIstek!(adres)
            : await _istek(adres, sure: canli ? 150 : 45);
    final ham = govde.trimLeft();
    if (ham.startsWith('<')) {
      throw VeriHatasi(
          'Bağlantı Google girişi istiyor. Apps Script\'te dağıtım ayarı '
          '"Erişimi olanlar: Herkes" olmalı (Dağıt → Dağıtımları yönet).');
    }
    final Object? j;
    try {
      j = jsonDecode(ham);
    } catch (_) {
      throw VeriHatasi('Bağlantıdan anlaşılmayan bir cevap geldi.');
    }
    if (j is! Map<String, dynamic>) {
      throw VeriHatasi('Bağlantıdan anlaşılmayan bir cevap geldi.');
    }
    if (j['ok'] != true) {
      // Paylaşım kapatıldıysa önbellekteki harita verisi de silinir.
      if (j['paylasimKapali'] == true) await _paylasimKapandi();
      throw VeriHatasi((j['hata'] ?? 'Veri alınamadı.').toString());
    }
    final v = _kur(j);
    UygulamaDosyalari.guncelle(j['dosyalar']);
    final simdi = DateTime.now();
    if (!kopru) {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kOnbellek, ham);
      await p.setInt(_kOnbellekZaman, simdi.millisecondsSinceEpoch);
    }
    sonAlinma = simdi;
    hata = null;
    // Verinin hazırlanmasından önce kaydedilen yerel girişler artık sunucu verisinde
    // (hazır veri saatlik hazırlandığı için çekim zamanı değil hazırlanma zamanı esas alınır).
    final esas = v.olusturma != null && v.olusturma!.isBefore(baslangic) ? v.olusturma! : baslangic;
    _yerelParsel.removeWhere((e) => e.$1.isBefore(esas));
    _yerelSinir.removeWhere((e) => e.$1.isBefore(esas));
    _yerelDuzeltme.removeWhere((e) => e.$1.isBefore(esas));
    _yerelSezonlar = null;
    final kanca = veriGeldi;
    if (kanca != null && v.paylasim == null) unawaited(kanca(v, ham));
  }

  /// Paylaşım linkiyle açılmış uygulamada mı (yalnızca Tarla Haritası).
  Paylasim? get paylasim => veri?.paylasim;

  /// Kayıtlı link bir paylaşım linki mi (paylaşım anahtarları "p" ile başlar; veri gelmeden de bilinir).
  bool get paylasimLinki => paylasim != null || (link?.contains('anahtar=p') ?? false);

  Future<void> _paylasimKapandi() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kOnbellek);
    await p.remove(_kOnbellekZaman);
    veri = null;
    tumVeri = null;
    _sonJson = null;
    UygulamaDosyalari.temizle();
    sonAlinma = null;
    paylasimKapali = true;
    notifyListeners();
  }

  /// Paylaşım sahibince kapatıldı (önbellek silindi).
  bool paylasimKapali = false;

  /// Tarla Haritası paylaşımı (yalnızca sahibin uygulamasından): ekle, yetki, kapat, aç, sil.
  Future<String> paylasimYonet(String tur,
      {String id = '', String etiket = '', String yetki = 'gor', List<String>? menuler, bool? maliDetay, int? sure}) async {
    final j = await _islem(tur, {
      'id': id, 'etiket': etiket, 'yetki': yetki,
      if (menuler != null) 'menuler': menuler.join(','),
      if (maliDetay != null) 'maliDetay': '$maliDetay',
      if (sure != null) 'sure': '$sure',
    });
    await yenile(canli: true);
    return (j['mesaj'] ?? 'Kaydedildi.').toString();
  }

  /// Yeni veri alındığında çağrılır (uygulamada haftalık raporu Drive
  /// arşivine kaydetmek için kullanılır; testlerde boş kalır).
  Future<void> Function(RaporVerisi v, String ham)? veriGeldi;

  static Future<String> _istek(Uri adres, {int sure = 45}) async {
    final r = await http.get(adres).timeout(Duration(seconds: sure));
    if (r.statusCode == 404) {
      throw VeriHatasi(
          'Bağlantı adresi bulunamadı. Apps Script dağıtımı silinmiş olabilir.');
    }
    if (r.statusCode == 401 || r.statusCode == 403) {
      throw VeriHatasi(
          'Bağlantıya izin verilmedi. Apps Script dağıtımında "Erişimi olanlar: Herkes" seçili olmalı.');
    }
    if (r.statusCode != 200) {
      throw VeriHatasi('Sunucu hatası (${r.statusCode}). Biraz sonra tekrar deneyin.');
    }
    return utf8.decode(r.bodyBytes);
  }

  // --- Özel bölümler (Danışmanlık, Toplantı, Özel Notlar, Günlük) ---
  // Diske yazılmaz; her açılışta çekilir.

  /// Son çekilen özel veri (yalnızca bellekte; diske yazılmaz).
  OzelVeri? ozelBellek;

  Future<OzelVeri> ozelGetir() async {
    final l = link;
    if (l == null) throw VeriHatasi('Bağlantı linki yok.');
    final u = Uri.parse(l);
    final adres = u.replace(queryParameters: {
      ...u.queryParameters,
      'bolum': 'ozel',
    });
    final ham = (kopru
            ? await webKopru('ozel', '')
            : sahteIstek != null
                ? await sahteIstek!(adres)
                : await _istek(adres))
        .trimLeft();
    if (ham.startsWith('<')) {
      throw VeriHatasi(
          'Bağlantı Google girişi istiyor. Apps Script dağıtımı "Herkes" olmalı.');
    }
    final Object? j;
    try {
      j = jsonDecode(ham);
    } catch (_) {
      throw VeriHatasi('Bağlantıdan anlaşılmayan bir cevap geldi.');
    }
    if (j is! Map<String, dynamic> || j['ok'] != true) {
      final h = j is Map ? j['hata'] : null;
      throw VeriHatasi((h ?? 'Özel veri alınamadı.').toString());
    }
    final o = OzelVeri.json(j);
    ozelBellek = o;
    return o;
  }

  Future<void> ozelGonder(String tur, Map<String, String> alan) async {
    await _islem(tur, alan);
  }

  /// Danışmanlık sorusunu değiştirir; soru yeniden "Yeni" olur, eski
  /// değerlendirme silinir. [eskiSoru] yanlış satırı değiştirmemek içindir.
  Future<void> danismaDuzenle(int satir, String eskiSoru, String konu, String soru) =>
      _islem('danismanlikDuzenle', {
        'satir': '$satir',
        'eskiSoru': eskiSoru,
        'konu': konu,
        'soru': soru,
      });

  /// Yönetici Gelişimi: yeni kayıt (karar, açık konu, üst yönetim / ekip etkileşimi, saha ziyareti…).
  /// KVKK: kişi adı gönderilmez.
  Future<void> gelisimEkle(
          {required String tur, required String konu, String aciklama = '', String takip = '', String durum = 'Açık', String etiket = '', String sonuc = ''}) =>
      _islem('gelisimEkle',
          {'kayitTuru': tur, 'konu': konu, 'aciklama': aciklama, 'takip': takip, 'durum': durum, 'etiket': etiket, 'sonuc': sonuc});

  /// Ekip Görüş Anketi'ni (isimsiz Google Formu) oluşturur; bağlantıyı döndürür.
  Future<String> anketKur() async {
    final j = await _islem('anketKur', const {});
    return (j['url'] ?? '').toString();
  }

  /// Yönetici Gelişimi: kaydın durumunu, sonucunu ve takip tarihini günceller. [eskiKonu] yanlış satırı değiştirmemek içindir.
  Future<void> gelisimGuncelle(int satir, String eskiKonu, {required String durum, String sonuc = '', String takip = ''}) =>
      _islem('gelisimGuncelle', {'satir': '$satir', 'eskiKonu': eskiKonu, 'durum': durum, 'sonuc': sonuc, 'takip': takip});

  /// Danışmanlık sorusunu tablodan siler.
  Future<void> danismaSil(int satir, String eskiSoru) =>
      _islem('danismanlikSil', {'satir': '$satir', 'eskiSoru': eskiSoru});

  /// Kaynak Kapsamı: bütün kaynak dosyaların sayfa / sütun / not envanteri.
  Future<Map<String, dynamic>> kaynakEnvanteri() => _islem('kaynakEnvanteri', const {});

  /// Rasyon ve Yem Tüketimi: aylık rasyon dosyalarının grup bazında özeti.
  /// [mod]: hizli (her sabah hazırlanan sonuç), tara (yeni / değişen dosyalar), yeniden (bütün dosyalar baştan).
  /// [tum]: yıl ayıklaması uygulanmaz (yalnızca açılış devri ve mutabakat için).
  Future<Map<String, dynamic>> rasyon({String mod = 'hizli', bool tum = false}) => _islem('rasyon', {'mod': mod}, tum: tum);

  /// Seçilen çiftlik ve ayın grup / hammadde ayrıntısı.
  Future<Map<String, dynamic>> rasyonAy(String ciftlik, int yil, int ay, {String tur = 'rasyon'}) =>
      _islem('rasyonAy', {'ciftlik': ciftlik, 'yil': '$yil', 'ay': '$ay', 'dosyaTuru': tur});

  /// Sürü Envanteri: SAP hayvan envanteri dökümlerinin toplu özeti (küpe ve kişi bilgisi gelmez).
  Future<Map<String, dynamic>> suruEnvanteri({String mod = 'hizli', bool tum = false}) => _islem('suruEnvanteri', {'mod': mod}, tum: tum);

  /// Mali Raporlar › SAP maliyet: SAP Çiftlik Maliyet Raporu toplamları ('tara': yeniden okumayı başlatır).
  Future<Map<String, dynamic>> sapMaliyet({String mod = 'hizli', bool tum = false}) => _islem('sapMaliyet', {'mod': mod}, tum: tum);

  /// Yıl açılış devri: onaylanan 31 Aralık rakamlarını uygulamanın kendi tablosuna kaydeder (kaynaklara yazılmaz).
  Future<String> acilisKaydet(int yil, List<List<Object>> satirlar) async {
    final j = await _islem('acilisKaydet', {'yil': '$yil', 'kalemler': jsonEncode(satirlar)});
    await yenile(canli: true);
    return (j['mesaj'] ?? 'Kaydedildi.').toString();
  }

  /// Aylık kilit: mutabık ayın resmi rakamlarını kapanış olarak uygulamanın kendi tablosuna kaydeder.
  Future<String> ayKapat(int yil, int ay, List<List<Object>> satirlar) async {
    final j = await _islem('ayKapat', {'yil': '$yil', 'ay': '$ay', 'kalemler': jsonEncode(satirlar)});
    await yenile(canli: true);
    return (j['mesaj'] ?? 'Kaydedildi.').toString();
  }

  /// Kaynak Merkezi: Drive dizini ve kullanım durumu.
  Future<Map<String, dynamic>> kmListe() => _islem('kmListe', const {});
  Future<Map<String, dynamic>> kmTara({bool yeniden = false}) => _islem('kmTara', {'yeniden': yeniden ? '1' : '0'});
  Future<Map<String, dynamic>> kmDahilEt(String id) => _islem('kmDahilEt', {'id': id});
  Future<Map<String, dynamic>> kmIcerik(String id) => _islem('kmIcerik', {'id': id});
  Future<Map<String, dynamic>> kmCikar(String id) => _islem('kmCikar', {'id': id});
  Future<Map<String, dynamic>> kmOto(bool acik) => _islem('kmOto', {'acik': acik ? '1' : '0'});

  /// Kaynak Gezgini: bir kaynak sayfanın satırları (KVKK maskeli), [bas]'tan itibaren [adet] satır.
  Future<Map<String, dynamic>> kaynakSayfa(String dosya, String sayfa, {int bas = 0, int adet = 500}) =>
      _islem('kaynakSayfa', {'dosya': dosya, 'sayfa': sayfa, 'bas': '$bas', 'adet': '$adet'});

  /// Apps Script'e bir işlem gönderir; cevabı (ok: true) döndürür.
  Future<Map<String, dynamic>> _islem(
      String tur, Map<String, String> alan, {bool tum = false}) async {
    final l = link;
    if (l == null) throw VeriHatasi('Bağlantı linki yok.');
    final govde = jsonEncode({'tur': tur, ...alan});
    final u = Uri.parse(l);
    final ham = (kopru
            ? await webKopru(tur, govde)
            : sahteGonder != null
                ? await sahteGonder!(u, govde)
                : await _gonder(u, govde))
        .trimLeft();
    if (ham.startsWith('<')) {
      throw VeriHatasi('Bağlantıdan anlaşılmayan bir cevap geldi. Apps Script '
          'kodunu güncelleyip yeni sürüm olarak dağıttığınızdan emin olun.');
    }
    final Object? j;
    try {
      j = jsonDecode(ham);
    } catch (_) {
      throw VeriHatasi('İşlem sırasında anlaşılmayan bir cevap geldi.');
    }
    if (j is! Map<String, dynamic> || j['ok'] != true) {
      if (j is Map && j['paylasimKapali'] == true) await _paylasimKapandi();
      final h = j is Map ? j['hata'] : null;
      throw VeriHatasi((h ?? 'İşlem yapılamadı.').toString());
    }
    // Yıla bağlı bölüm verileri seçili çalışma yılına göre ayıklanır (yıllar birbirine karışmaz).
    return _yillik.contains(tur) && !tum ? yilAyikla(j, Donem.secili.value) : j;
  }

  static const _yillik = {'rasyon', 'rasyonAy', 'suruEnvanteri', 'sapMaliyet'};

  /// "Eşitle": kaynak tablolardaki yeni günleri rapora çeker, sonra veriyi
  /// yeniler. Kullanıcıya gösterilecek özet mesajı döndürür.
  bool esitleniyor = false;

  /// Uygulama açılışında: son eşitlemeden 3 saat geçtiyse kaynak tabloları
  /// (canlı hayvan, işletme raporları, tarım) arka planda rapora çeker.
  Future<void> otomatikEsitle() async {
    if (link == null || esitleniyor || sahteGonder != null || paylasim != null) return;
    final p = await SharedPreferences.getInstance();
    final son = p.getInt('son_otomatik_esitle');
    final simdi = DateTime.now().millisecondsSinceEpoch;
    if (son != null && simdi - son < 3 * 3600 * 1000) return;
    await p.setInt('son_otomatik_esitle', simdi);
    try {
      await esitle();
    } catch (_) {
      // Sessiz: kullanıcı isterse Eşitle düğmesiyle tekrar dener.
    }
  }

  Future<String> esitle() async {
    if (esitleniyor) return 'Eşitleme zaten sürüyor.';
    esitleniyor = true;
    notifyListeners();
    try {
      final c = await _islem('esitle', const {});
      final notlar = (c['notlar'] is List)
          ? (c['notlar'] as List).map((e) => e.toString()).toList()
          : const <String>[];
      await yenile(canli: true);
      final mesaj = (c['mesaj'] ?? 'Eşitlendi.').toString();
      return notlar.isEmpty ? mesaj : '$mesaj\n${notlar.join('\n')}';
    } finally {
      esitleniyor = false;
      notifyListeners();
    }
  }

  /// Veteriner Kontrol Paneli'ni erişime açar ya da kapatır.
  Future<void> vetPanelDurum({required bool acik}) async {
    await _islem('vetPanelDurum', {'acik': acik ? '1' : '0'});
    await yenile(canli: true);
  }

  /// Veteriner Kontrol Paneli: yeni erişim kodu üretir (etiket: görev/rol).
  Future<String> vetKodEkle(String etiket) async {
    final j = await _islem('vetKodEkle', {'etiket': etiket});
    await yenile(canli: true);
    return (j['kod'] ?? '').toString();
  }

  /// Kodu kapatır (panel o kodla açılmaz) ya da yeniden açar.
  Future<void> vetKodDurum(String kod, {required bool acik}) async {
    await _islem(acik ? 'vetKodAc' : 'vetKodKapat', {'kod': kod});
    await yenile(canli: true);
  }

  /// Veteriner bildiriminin durumunu (Görüldü, Düzeltildi, Katılmıyorum) ve
  /// isteğe bağlı yanıtı kaydeder.
  Future<void> vetBildirimDurum(VetBildirim b, String durum, {String? yanit}) async {
    await _islem('vetBildirimDurum', {
      'satir': '${b.satir}',
      'kod': b.kod,
      'durum': durum,
      if (yanit != null) 'yanit': yanit,
    });
    await yenile(canli: true);
  }

  /// Panel adresi: bağlantı linkinin anahtarsız hâli + ?panel=veteriner.
  String? get vetPanelAdresi {
    final l = link;
    if (l == null) return null;
    final u = Uri.parse(l);
    return u.replace(queryParameters: {'panel': 'veteriner'}).toString();
  }

  /// Haftalık rapor PDF'ini Drive'daki "Haftalık Faaliyet Raporları"
  /// klasörüne kaydeder; sunucunun bilgi mesajını döner.
  Future<String> raporuDriveKaydet(String ad, List<int> pdf) async {
    final j = await _islem('raporKaydet', {'ad': ad, 'pdf': base64Encode(pdf)});
    return (j['mesaj'] ?? 'Rapor Drive\'a kaydedildi.').toString();
  }

  /// ÇKS belgesini (PDF ya da fotoğraf) Drive'daki "ÇKS Belgeleri" klasörüne
  /// yükler; sunucunun bilgi mesajını döner.
  Future<String> cksYukle(List<int> bayt, String mime, {String sezon = ''}) async {
    final j = await _islem('cksYukle', {'veri': base64Encode(bayt), 'mime': mime, 'sezon': sezon});
    return (j['mesaj'] ?? 'ÇKS belgesi Drive\'a kaydedildi.').toString();
  }

  /// Tarla Haritası karşılaştırmasındaki bir farkı düzeltir (ya da geri alır)
  /// ve veriyi yeniler.
  Future<String> ekimDuzelt({required String sezon, required String ciftlik, required String urun,
      String secim = '', double? deger, String aciklama = '', bool geriAl = false}) async {
    // Ekran beklemeden değişsin: düzeltme önce yerelde işlenir, sunucuya sonra yazılır.
    final yerel = (
      DateTime.now(),
      EkimDuzeltme(
          sezon: sezon, ciftlik: ciftlik, urun: urun, secim: secim, deger: deger, aciklama: aciklama,
          durum: geriAl ? 'Geri alındı' : 'Aktif'),
    );
    _yerelDuzeltme.add(yerel);
    notifyListeners();
    try {
      final j = await _islem(geriAl ? 'ekimDuzeltGeriAl' : 'ekimDuzelt', {
        'sezon': sezon, 'ciftlik': ciftlik, 'urun': urun, 'secim': secim,
        'deger': deger == null ? '' : '$deger'.replaceAll('.', ','), 'aciklama': aciklama,
      });
      unawaited(yenile(canli: true));
      return (j['mesaj'] ?? 'Kaydedildi.').toString();
    } catch (_) {
      _yerelDuzeltme.remove(yerel);
      notifyListeners();
      rethrow;
    }
  }

  /// Tarla Haritası'nda bir parselin yeni sezon ürününü ve alanını kaydeder
  /// (ya da girişi geri alır) ve veriyi yeniler.
  Future<String> sezonParselKaydet({required String sezon, required String ciftlik, required String parsel,
      String urun = '', double? alan, bool geriAl = false, bool yenilensin = true, bool cesitKoru = false}) async {
    // Harita beklemeden değişsin: giriş önce yerelde işlenir; sunucu yanıtı (ör. korunan tohum) gelince güncellenir.
    SezonParsel kayit(String u) => SezonParsel(
        sezon: sezon, ciftlik: ciftlik, parsel: parsel, urun: u, alan: alan, durum: geriAl ? 'Geri alındı' : 'Aktif');
    var yerel = (DateTime.now(), kayit(urun));
    _yerelParsel.add(yerel);
    notifyListeners();
    try {
      final j = await _islem(geriAl ? 'sezonParselGeriAl' : 'sezonParsel', {
        'sezon': sezon, 'ciftlik': ciftlik, 'parsel': parsel, 'urun': urun,
        'alan': alan == null ? '' : '$alan'.replaceAll('.', ','),
        if (cesitKoru) 'cesitKoru': '1',
      });
      final sunucu = (j['urun'] ?? urun).toString();
      if (!geriAl && sunucu != urun) {
        final i = _yerelParsel.indexOf(yerel);
        if (i >= 0) _yerelParsel[i] = yerel = (yerel.$1, kayit(sunucu));
        notifyListeners();
      }
      if (yenilensin) unawaited(yenile(canli: true));
      return (j['mesaj'] ?? 'Kaydedildi.').toString();
    } catch (_) {
      _yerelParsel.remove(yerel);
      notifyListeners();
      rethrow;
    }
  }

  /// Tarla Haritası: parsel sınırını kaydeder (yeni parsel de olabilir) ya da KMZ sınırına döndürür.
  /// Yalnızca çiftlik, parsel adı ve koordinat gönderilir; kişisel veri yoktur.
  Future<String> parselSinirKaydet(
      {required String ciftlik, required String parsel, List<(double, double)> koord = const [], bool geriAl = false}) async {
    final j = await _islem(geriAl ? 'parselSinirGeriAl' : 'parselSinir',
        {'ciftlik': ciftlik, 'parsel': parsel, 'koord': ParselSinir.koordYaz(koord)});
    _yerelSinir.add((
      DateTime.now(),
      ParselSinir(ciftlik: ciftlik, parsel: parsel, koord: koord, durum: geriAl ? 'Geri alındı' : 'Aktif'),
    ));
    notifyListeners();
    unawaited(yenile(canli: true));
    return (j['mesaj'] ?? 'Kaydedildi.').toString();
  }

  /// Tarla Haritası: yeni sezon açar ya da kaydı olmayan sezonu kaldırır (sunucuda TARLA_SEZONLARI).
  Future<String> tarlaSezon(String sezon, {bool sil = false, bool kayitlarla = false}) async {
    final j = await _islem(sil ? 'tarlaSezonSil' : 'tarlaSezonEkle', {'sezon': sezon, if (kayitlarla) 'kayitlarla': '1'});
    final l = j['tarlaSezonlari'];
    if (l is List) _yerelSezonlar = [for (final x in l) '$x'];
    notifyListeners();
    unawaited(yenile(canli: true));
    return (j['mesaj'] ?? 'Kaydedildi.').toString();
  }

  List<String>? _yerelSezonlar;

  /// ÇKS_Parseller'den bir satırı siler (yalnızca harita sahibi).
  Future<String> cksSil(CksParsel x) async {
    final j = await _islem('cksSil', {
      'sezon': x.sezon, 'ciftlik': x.ciftlik, 'ada': x.ada, 'parsel': x.parsel, 'urun': x.urun,
      'alan': x.alan == null ? '' : '${x.alan}'.replaceAll('.', ','),
    });
    await yenile(canli: true);
    return (j['mesaj'] ?? 'Silindi.').toString();
  }

  /// Açılan sezonlar: son işlemin sonucu (yenileme gelene kadar) ya da sunucu verisi.
  List<String> tarlaEkSezonlari(RaporVerisi v) => _yerelSezonlar ?? v.tarlaSezonlari;

  /// Ürün Takibi: elle teslimat / satış kaydı ekler ve veriyi yeniler.
  /// Miktarlar kg, fiyat TL/kg. Kişi adı gönderilmez.
  Future<String> teslimatKaydet({required DateTime tarih, required String ciftlik, required String urun,
      required double teslim, double kesinti = 0, String alici = '', double? fiyat, String aciklama = ''}) async {
    String g(double v) => '$v'.replaceAll('.', ',');
    final j = await _islem('teslimatEkle', {
      'tarih': '${tarih.year}-${tarih.month.toString().padLeft(2, '0')}-${tarih.day.toString().padLeft(2, '0')}',
      'ciftlik': ciftlik, 'urun': urun, 'teslim': g(teslim), 'kesinti': g(kesinti),
      'alici': alici, 'fiyat': fiyat == null ? '' : g(fiyat), 'aciklama': aciklama,
    });
    await yenile(canli: true);
    return (j['mesaj'] ?? 'Kaydedildi.').toString();
  }

  /// Ürünün (ya da "Tümü") hasat durumunu kaydeder: tamamlandı / devam ediyor.
  Future<String> hasatDurumuKaydet({required int sezon, required String urun, required bool tamam}) async {
    final j = await _islem('hasatDurumu', {'sezon': '$sezon', 'urun': urun, 'tamam': '$tamam'});
    await yenile(canli: true);
    return (j['mesaj'] ?? 'Kaydedildi.').toString();
  }

  /// ESK eksik belge / kontrol maddesini çözüldü olarak işaretler (ya da [ac] ile yeniden açar); çözüm notu açıklamaya eklenir.
  Future<String> eskBilgiCoz(String baslik, String cozum, {bool ac = false}) async {
    final j = await _islem(ac ? 'eskBilgiAc' : 'eskBilgiCoz', {'baslik': baslik, 'cozum': cozum});
    await yenile(canli: true);
    return (j['mesaj'] ?? 'Kaydedildi.').toString();
  }

  /// Uygulamadan girilmiş teslimat kaydını siler (tabloda "Silindi" olarak işaretlenir).
  Future<String> teslimatSil(int satir) async {
    final j = await _islem('teslimatSil', {'satir': '$satir'});
    await yenile(canli: true);
    return (j['mesaj'] ?? 'Silindi.').toString();
  }

  /// Kişiler sayfasındaki kişiye uygulamanın sahibi adına e-posta gönderir.
  Future<void> epostaGonder(String ad, String konu, String metin) async {
    await _islem('mesaj', {'ad': ad, 'konu': konu, 'metin': metin});
  }

  /// Kişinin telefonunu / e-postasını kaydeder (yoksa yeni kişi ekler) ve
  /// veriyi yeniler.
  Future<void> kisiKaydet(String ad,
      {required String telefon,
      required String eposta,
      String birim = '',
      bool yenilensin = true}) async {
    await _islem('kisi', {
      'ad': ad,
      'telefon': telefon,
      'eposta': eposta,
      'birim': birim,
      'anahtar': ad,
    });
    if (yenilensin) await yenile(canli: true);
  }

  /// Kişi olayını Olumlu (düzeltildi) ya da Olumsuz yapar; özel veriyi yeniler.
  Future<void> olayDurumu(String kimlik, {required bool olumlu}) async {
    await _islem('olay', {'kimlik': kimlik, 'durum': olumlu ? 'Olumlu' : 'Olumsuz'});
    await ozelGetir();
    notifyListeners();
  }

  static Future<String> _gonder(Uri adres, String govde) async {
    var r = await http
        .post(adres,
            body: govde,
            headers: {'Content-Type': 'text/plain;charset=utf-8'})
        .timeout(const Duration(seconds: 330)); // eşitleme uzun sürebilir (Apps Script en çok 6 dk)
    // Apps Script, POST cevabını bir yönlendirme (302) ile verir; cevabı
    // yönlendirilen adresten GET ile okuruz.
    final yer = r.headers['location'];
    if ((r.statusCode == 302 || r.statusCode == 303) && yer != null) {
      r = await http
          .get(adres.resolve(yer))
          .timeout(const Duration(seconds: 45));
    }
    if (r.statusCode != 200) {
      throw VeriHatasi('Sunucu hatası (${r.statusCode}). Biraz sonra tekrar deneyin.');
    }
    return utf8.decode(r.bodyBytes);
  }
}
