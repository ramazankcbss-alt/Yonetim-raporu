/// Yıl sonu kapanış durumu (07.12.2026 kararı): yılın eksiksiz kapanması için beklenen kayıtlar tek listede.
///
/// * Aylık kaynaklarda her ay için: kayıt var → tamamlandı; yoksa ve kayıt süresi (izleyen ayın 10'u) dolmadıysa
///   → kayıt süresi içinde; süre dolduysa → gecikti. Gelecek aylar beklenmez.
/// * Kontrol kalemlerinde (dosya içi toplam, iki dosyada farklı alan, okunamayan dosya, mutabakat farkı) → fark var.
/// * Rakam tahmin edilmez; yalnızca kaynağın gelip gelmediği ve kaynakların birbirini tutup tutmadığı gösterilir.
/// KVKK: yalnızca dosya adı, ay, adet ve tutar; sorumlu olarak rol yazılır, kişi adı yazılmaz.
library;

import 'ciftlik_rapor.dart' show raporAylari;

enum KDurum {
  tamam('Tamamlandı'),
  sureIcinde('Kayıt süresi içinde'),
  gecikti('Gecikti'),
  fark('Fark var');

  const KDurum(this.ad);
  final String ad;
}

class KapanisKalemi {
  const KapanisKalemi({required this.baslik, required this.kaynak, required this.sorumlu, required this.durum, required this.aciklama});
  final String baslik, kaynak, sorumlu, aciklama;
  final KDurum durum;
}

/// Ayın kayıt süresinin son günü: izleyen ayın 10'u.
DateTime kapanisSonGunu(int yil, int ay) => DateTime(yil, ay + 1, 10);

String _araliklar(List<int> l) {
  if (l.isEmpty) return '';
  final parca = <String>[];
  var bas = l.first, onceki = l.first;
  void ekle() => parca.add(bas == onceki ? raporAylari[bas - 1] : '${raporAylari[bas - 1]}–${raporAylari[onceki - 1]}');
  for (final a in l.skip(1)) {
    if (a == onceki + 1) {
      onceki = a;
      continue;
    }
    ekle();
    bas = onceki = a;
  }
  ekle();
  return parca.join(', ');
}

/// Aylık bir kaynağın [yil] yılı kapsamı. [mevcut]: kaydı bulunan aylar (1–12).
KapanisKalemi aylikKapsam({
  required String baslik,
  required String kaynak,
  required String sorumlu,
  required int yil,
  required Set<int> mevcut,
  required DateTime bugun,
}) {
  final var_ = <int>[], sure = <int>[], gec = <int>[];
  for (var ay = 1; ay <= 12; ay++) {
    if (DateTime(yil, ay + 1, 1).isAfter(bugun)) break; // ay henüz bitmedi
    if (mevcut.contains(ay)) {
      var_.add(ay);
    } else if (!bugun.isAfter(kapanisSonGunu(yil, ay))) {
      sure.add(ay);
    } else {
      gec.add(ay);
    }
  }
  final durum = gec.isNotEmpty ? KDurum.gecikti : (sure.isNotEmpty ? KDurum.sureIcinde : KDurum.tamam);
  final p = <String>[
    if (var_.isNotEmpty) 'Kayıtlı: ${_araliklar(var_)}',
    if (gec.isNotEmpty) 'Gecikti: ${_araliklar(gec)} (kayıt süresi izleyen ayın 10\'unda doldu)',
    if (sure.isNotEmpty) 'Kayıt süresi içinde: ${_araliklar(sure)}',
    if (var_.isEmpty && gec.isEmpty && sure.isEmpty) 'Henüz biten ay yok',
  ];
  return KapanisKalemi(baslik: baslik, kaynak: kaynak, sorumlu: sorumlu, durum: durum, aciklama: '${p.join('. ')}.');
}
