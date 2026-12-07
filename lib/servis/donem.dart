import 'package:flutter/foundation.dart';

/// Çalışma yılı: uygulama açılışında seçilir; bütün ekranlar bu yıla göre çalışır.
/// Tarım sezonu, yılın hasadını kapsayan sezondur (2026 → 2025-2026 sezonu).
abstract final class Donem {
  static final secili = ValueNotifier<int?>(null);

  /// Seçili yıl (seçim yapılmadıysa içinde bulunulan yıl).
  static int get yil => secili.value ?? DateTime.now().year;

  /// Seçili yılın tarım sezonu ("2025-2026").
  static String get sezon => '${yil - 1}-$yil';

  /// Uygulamada seçilebilen yıllar: 2025'ten gelecek yıla kadar.
  static List<int> get yillar => [for (var y = 2025; y <= DateTime.now().year + 1; y++) y];
}
