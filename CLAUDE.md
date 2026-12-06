# CLAUDE.md — Yönetim Raporu

Bu dosya, bu repoda çalışan yapay zekâ kodlama asistanının (Claude Code) uyacağı çalışma kurallarını içerir.
Kurallar yalnızca bundan sonraki çalışmalara uygulanır; mevcut kod kendiliğinden değiştirilmez.

## Proje kuralları

- Uygulama ekranlarında, etiketlerde, raporlarda ve dokümanlarda kurumsal/profesyonel terminoloji kullanılır.
- Uydurma rakam kullanılmaz; tüm veriler gerçek kaynak dosyalarına dayanır.
- KVKK: Kişisel veri toplayan, işleyen, saklayan veya dışarı gönderen her adım uygulanmadan önce kullanıcıya bildirilir.
- Kaynak dosyalar okunurken satır, sütun veya sayfa sınırı konmaz; dosyanın tamamı okunur.

## Kodlama ilkeleri

Kaynak: [forrestchang/andrej-karpathy-skills](https://github.com/forrestchang/andrej-karpathy-skills) (MIT lisansı, commit 2c60614), Türkçeye uyarlanmıştır.

Bu ilkeler hız yerine dikkati öne alır. Çok basit işlerde makul ölçüde esnek uygulanır.

### 1. Kodlamadan önce düşün

**Varsayımda bulunma. Belirsizliği gizleme. Seçenekleri ortaya koy.**

Uygulamaya geçmeden önce:
- Varsayımlarını açıkça belirt. Emin değilsen sor.
- Talep birden fazla şekilde yorumlanabiliyorsa seçenekleri sun; sessizce birini seçme.
- Daha basit bir yol varsa söyle. Gerektiğinde itiraz et.
- Anlaşılmayan bir nokta varsa dur, neyin belirsiz olduğunu söyle ve sor.

### 2. Önce sadelik

**Sorunu çözen en az kod. Tahmine dayalı ek yok.**

- İstenenin dışında özellik ekleme.
- Tek yerde kullanılacak kod için soyutlama kurma.
- İstenmemiş "esneklik" veya "ayarlanabilirlik" ekleme.
- Olası olmayan durumlar için hata yönetimi yazma.
- 200 satırlık iş 50 satırda yapılabiliyorsa yeniden yaz.

Kendine sor: "Kıdemli bir yazılımcı bunu gereğinden karmaşık bulur mu?" Bulursa sadeleştir.

### 3. Yalnızca gereken yere dokun

**Sadece değişmesi gerekeni değiştir. Sadece kendi oluşturduğun dağınıklığı temizle.**

Mevcut kodu düzenlerken:
- Komşu kodu, yorumları veya biçimlendirmeyi "iyileştirme".
- Bozuk olmayanı yeniden yapılandırma.
- Farklı yapacak olsan bile mevcut kod stiline uy.
- İlgisiz kullanılmayan kod görürsen belirt; silme.

Değişikliğin artık kullanılmayan öğeler bırakırsa:
- Yalnızca SENİN değişikliğinin kullanılmaz hale getirdiği import, değişken ve fonksiyonları kaldır.
- İstenmedikçe önceden var olan kullanılmayan kodu kaldırma.

Ölçüt: Değişen her satır doğrudan kullanıcının talebine bağlanabilmelidir.

### 4. Hedefe odaklı çalış

**Başarı ölçütünü tanımla. Doğrulanana kadar devam et.**

İşleri doğrulanabilir hedeflere dönüştür:
- "Doğrulama ekle" → "Geçersiz girdiler için test yaz, sonra testleri geçir"
- "Hatayı düzelt" → "Hatayı tekrar üreten bir test yaz, sonra geçir"
- "Yeniden yapılandır" → "Testlerin öncesinde ve sonrasında geçtiğini doğrula"

Çok adımlı işlerde kısa bir plan yaz:
```
1. [Adım] → doğrulama: [kontrol]
2. [Adım] → doğrulama: [kontrol]
3. [Adım] → doğrulama: [kontrol]
```

## Arayüz tasarımı

Ekran, renk, yazı tipi, grafik veya bileşen tasarımı gerektiren işlerde `.claude/skills/ui-ux-pro-max` becerisi kullanılır
(kaynak: [nextlevelbuilder/ui-ux-pro-max-skill](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill), MIT lisansı, commit 10c9400).
Bu proje Flutter ile geliştirildiği için beceri `flutter` yığını ile çalıştırılır.
Beceri yalnızca yerel veri dosyalarını okur; dışarıya veri göndermez.
