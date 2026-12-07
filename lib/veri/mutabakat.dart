/// Aylık mutabakat: her göstergede resmi kaynak ile kontrol kaynaklarının aynı rakamı verip vermediği.
///
/// Kurallar (07.12.2026 kararı, 2027 yılı kontrollü veri akışı):
/// * Her göstergenin tek bir resmi kaynağı vardır (Ortak Veri Merkezi); diğer dosyalar kontrol kaynağıdır.
/// * Sayılarda (baş) tolerans yoktur: 1 baş fark da "fark var" olur. Tutar ve miktarlarda yalnızca yuvarlama farkı
///   (binde 1) kabul edilir.
/// * SAP ay sonu kayıtları izleyen ayın 10'una kadar girilir; o güne kadar ay "kayıt süresi içinde" görünür.
/// * Uygulama farkı düzeltmez: fark kaynağında (SAP ya da ilgili dosyada) düzeltilir, uygulama kapandığını doğrular.
///
/// KVKK: yalnızca çiftlik ve ay toplamları; sorumlu olarak kişi değil rol yazılır.
library;

import 'koordinasyon.dart';

/// Mutabakata giren göstergeler (sıra ekrandaki sıradır).
const mutabakatGostergeleri = [G.hayvan, G.dogum, G.kesim, G.olum, G.sutLitre, G.sutMaliyet, G.sutFiyat, G.yemKg, G.yemTl];

/// Kaynağı tutan rol (kişi adı yazılmaz).
const kaynakSorumlusu = <Bolum, String>{
  Bolum.suruEnvanteri: 'SAP sürü kayıt sorumlusu',
  Bolum.gunlukRapor: 'Şube günlük rapor sorumlusu',
  Bolum.suruHareketleri: 'Sürü Hareketleri tablosu sorumlusu',
  Bolum.rasyonYem: 'Beslemeci (rasyon ve yem tüketim dosyası)',
  Bolum.ciftlikSonuclari: 'Muhasebe',
  Bolum.muhasebe: 'Muhasebe',
  Bolum.maliyetTakip: 'Maliyet takip tablosu sorumlusu',
  Bolum.saglikVeteriner: 'Veteriner hekim',
  Bolum.makineBakim: 'Bakım onarım formeni',
};

enum MDurum {
  mutabik('Mutabık'),
  fark('Fark var'),
  bekleniyor('Bekleniyor'),
  tekKaynak('Tek kaynak');

  const MDurum(this.ad);
  final String ad;
}

/// Kabul edilen fark: sayılarda sıfır, diğerlerinde binde 1 (yuvarlama).
bool mutabik(Gosterge g, double resmi, double diger) {
  if (g.birim == 'baş') return resmi.round() == diger.round();
  final esas = resmi.abs() < 1 ? 1.0 : resmi.abs();
  return (diger - resmi).abs() / esas <= 0.001;
}

/// Bir çiftlikte bir göstergenin mutabakatı.
class MKalem {
  MKalem(this.gosterge, this.ciftlik, this.resmi, this.kontrol, this.durum, this.aciklama);
  final Gosterge gosterge;
  final String ciftlik;
  final Olgu? resmi;
  final List<Olgu> kontrol;
  final MDurum durum;
  final String aciklama;

  /// Resmi kaynaktan farklı olan kontrol kaynakları.
  List<Olgu> get farkli => resmi == null ? const [] : [for (final o in kontrol) if (!mutabik(gosterge, resmi!.deger, o.deger)) o];
}

class MutabakatAyi {
  MutabakatAyi(this.donem, this.kalemler, {required this.kayitSuresi});
  final OrtakAy donem;
  final List<MKalem> kalemler;

  /// SAP ay sonu kayıt süresi (izleyen ayın 10'u) henüz dolmadı.
  final bool kayitSuresi;

  int say(MDurum d) => kalemler.where((k) => k.durum == d).length;

  /// Ay kapanışa hazır: fark ve bekleyen kalem yok.
  bool get hazir => kalemler.isNotEmpty && say(MDurum.fark) == 0 && say(MDurum.bekleniyor) == 0 && !kayitSuresi;
}

/// SAP ay sonu kayıtlarının son günü: izleyen ayın 10'u.
DateTime kayitSonGunu(OrtakAy a) => DateTime(a.yil, a.ay + 1, 10);

MutabakatAyi mutabakatHesapla(OrtakVeriMerkezi m, OrtakAy a, {DateTime? bugun, List<String> gostergeler = mutabakatGostergeleri}) {
  final simdi = bugun ?? DateTime.now();
  final sure = !simdi.isAfter(kayitSonGunu(a));
  final l = <MKalem>[];
  for (final c in ortakCiftlikler) {
    for (final k in gostergeler) {
      final g = gostergeTanimi(k);
      final hepsi = m.hepsi(k, c, a.yil, a.ay);
      if (hepsi.isEmpty) continue;
      final r = m.resmi(k, c, a.yil, a.ay);
      final kontrol = [for (final o in hepsi) if (o.bolum != g.resmi) o];
      if (r == null) {
        l.add(MKalem(g, c, null, kontrol, MDurum.bekleniyor,
            'Resmi kaynak (${g.resmi.ad}) bu ay için yok. ${sure ? 'Kayıt süresi ${_gun(kayitSonGunu(a))} tarihinde doluyor.' : 'Kayıt süresi doldu; ${kaynakSorumlusu[g.resmi] ?? g.resmi.ad} tarafından girilmesi gerekiyor.'}'));
        continue;
      }
      if (kontrol.isEmpty) {
        l.add(MKalem(g, c, r, kontrol, MDurum.tekKaynak, 'Yalnızca resmi kaynakta var; karşılaştırılacak kontrol kaynağı yok.'));
        continue;
      }
      final farkli = [for (final o in kontrol) if (!mutabik(g, r.deger, o.deger)) o];
      l.add(farkli.isEmpty
          ? MKalem(g, c, r, kontrol, MDurum.mutabik, 'Bütün kaynaklar aynı rakamı veriyor.')
          : MKalem(g, c, r, kontrol, MDurum.fark,
              'Fark: ${farkli.map((o) => '${o.bolum.ad} (${kaynakSorumlusu[o.bolum] ?? o.bolum.ad})').join(', ')}. '
              '${sure ? 'SAP kayıt süresi ${_gun(kayitSonGunu(a))} tarihinde doluyor; fark bu süre içinde kapanabilir.' : 'Farkın kaynağında düzeltilmesi gerekiyor.'}'));
    }
  }
  return MutabakatAyi(a, l, kayitSuresi: sure);
}

String _gun(DateTime t) => '${t.day.toString().padLeft(2, '0')}.${t.month.toString().padLeft(2, '0')}.${t.year}';
