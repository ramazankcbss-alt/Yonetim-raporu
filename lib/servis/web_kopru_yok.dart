/// Android / test: köprü yok.
bool get webKopruVar => false;

/// Panel sahibi (uygulamanın tamamı) olarak mı açıldı.
bool get webSahip => false;

Future<String> webKopru(String islem, String govde) => Future.error(UnsupportedError('Web köprüsü yok'));
