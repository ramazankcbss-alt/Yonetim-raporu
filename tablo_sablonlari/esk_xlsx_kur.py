"""2027 TAŞAĞIL - ESK BESİ TAKİBİ.xlsx (Google E-Tablolar'a dönüştürülerek yüklenir; xlsx formüllerinde ',' kullanılır)."""
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment
from openpyxl.worksheet.datavalidation import DataValidation
from openpyxl.utils import get_column_letter as kol
from esk_kur import SAYFALAR, LISTELER, YIL, SATIR

YESIL = PatternFill('solid', fgColor='3D7A55')
GRI_B = PatternFill('solid', fgColor='6B7370')
GRI = PatternFill('solid', fgColor='F2F2F2')
SARI = PatternFill('solid', fgColor='FFF2CC')
OZ = PatternFill('solid', fgColor='E0F0E6')
BEYAZ = Font(bold=True, color='FFFFFF', size=9)
ORTA = Alignment(horizontal='center', vertical='center', wrap_text=True)
NF = {'t': 'dd.mm.yyyy', 's': '#,##0.##', 'k': '@', 'm': '@'}

def xf(f):  # tr ';' → xlsx ','
    return f.replace(';', ',')

def baslik(ws, basliklar, gri=()):
    for c, b in enumerate(basliklar, 1):
        h = ws.cell(1, c, b)
        h.fill = GRI_B if c - 1 in gri else YESIL
        h.font = BEYAZ
        h.alignment = ORTA
    ws.row_dimensions[1].height = 34
    ws.freeze_panes = 'B2'

wb = Workbook()
ac = wb.active
ac.title = 'Açıklama'

liste_kol = {ad: i for i, (ad, _) in enumerate(LISTELER)}
for ad, sid, kolon in SAYFALAR:
    if not kolon:
        continue
    ws = wb.create_sheet(ad)
    gri = [i for i, k in enumerate(kolon) if k[1] == 'f']
    baslik(ws, [k[0] for k in kolon], gri)
    for c, k in enumerate(kolon, 1):
        L = kol(c)
        ws.column_dimensions[L].width = k[3] / 7
        for r in range(2, SATIR + 1):
            h = ws.cell(r, c)
            if k[2]:
                h.value = xf(k[2].format(r=r))
                h.fill = GRI
                h.number_format = '@' if k[0] == 'DÖNEM' else '#,##0.##'
            else:
                h.number_format = NF[k[1]]
        if k[0] in liste_kol and k[1] == 'm':
            Lk = kol(liste_kol[k[0]] + 1)
            dv = DataValidation(type='list', formula1="Listeler!$%s$2:$%s$40" % (Lk, Lk), allow_blank=True, showErrorMessage=False)
            dv.add('%s2:%s%d' % (L, L, SATIR))
            ws.add_data_validation(dv)
    ws.auto_filter.ref = 'A1:%s%d' % (kol(len(kolon)), SATIR)

# GÜNLÜK BAKIM
ws = wb.create_sheet('GÜNLÜK BAKIM', index=[s for s, _, _ in SAYFALAR].index('GÜNLÜK BAKIM') + 1)
gb = [('TARİH', 95), ('DÖNEM', 105), ('GELEN HAYVAN SAYISI (BAŞ)', 90), ('KESİLEN HAYVAN SAYISI PANAGRO (BAŞ)', 105),
      ('KESİME SEVK EDİLİP YOLDA ÖLEN', 95), ('KESİLEN HAYVAN SAYISI DİĞER KESİMHANE (BAŞ)', 115), ('PADOKTA ÖLEN HAYVAN SAYISI (BAŞ)', 100),
      ('AHIRDA KALAN (BAKILAN) HAYVAN SAYISI', 110), ('BAKIM BİRİM FİYATI (₺ / BAŞ / GÜN)', 105), ('UYGULANAN BİRİM FİYAT', 95),
      ('GÜNLÜK TOPLAM BAKIM GİDERİ', 125)]
baslik(ws, [b for b, _ in gb], [1, 2, 3, 4, 5, 6, 7, 9, 10])
for c, (_, w) in enumerate(gb, 1):
    ws.column_dimensions[kol(c)].width = w / 7
ws['A2'] = '=DATE(%d,1,1)-1' % YIL
ws['B2'] = 'AÇILIŞ (DEVİR)'
ws['J2'] = '=IF(I2="","",I2)'
for c in range(1, 12):
    ws.cell(2, c).fill = SARI
    ws.cell(2, c).font = Font(bold=True)
SON = 2 + 365
for r in range(3, SON + 1):
    p = r - 1
    f = ['=A%d+1' % p, '=IF(A{r}="","",PROPER(TEXT(A{r},"mmmm yyyy")))'.format(r=r),
         "=SUMIF('HAYVAN GELİŞ'!$A:$A,A{r},'HAYVAN GELİŞ'!$J:$J)".format(r=r),
         '=SUMIFS(KESİM!$E:$E,KESİM!$A:$A,A{r},KESİM!$I:$I,"PANAGRO*")'.format(r=r),
         '=COUNTIFS(ÖLÜM!$A:$A,A{r},ÖLÜM!$F:$F,"KESİME SEVK*")'.format(r=r),
         '=SUMIF(KESİM!$A:$A,A{r},KESİM!$E:$E)-D{r}'.format(r=r),
         '=COUNTIFS(ÖLÜM!$A:$A,A{r},ÖLÜM!$F:$F,"AHIRDA*")'.format(r=r),
         '=IF(H{p}="","",H{p}+C{r}-D{r}-E{r}-F{r}-G{r})'.format(r=r, p=p), None,
         '=IF(I{r}<>"",I{r},J{p})'.format(r=r, p=p), '=IF(OR(H{r}="",J{r}=""),"",H{r}*J{r})'.format(r=r)]
    for c, v in enumerate(f, 1):
        h = ws.cell(r, c)
        if v:
            h.value = v
            h.fill = GRI
for r in range(2, SON + 1):
    ws.cell(r, 1).number_format = 'dd.mm.yyyy'
    ws.cell(r, 2).number_format = '@'
    for c in range(3, 9):
        ws.cell(r, c).number_format = '#,##0'
    for c in (9, 10, 11):
        ws.cell(r, c).number_format = '#,##0.00 ₺'
ws.auto_filter.ref = 'A1:K%d' % SON

# ÖZET
oz_ws = wb.create_sheet('ÖZET', 1)
oz = [('AY', 105), ('GELEN HAYVAN (BAŞ)', 90), ('KESİLEN – BESİ SONU (BAŞ)', 95), ('KESİLEN – ACİL (BAŞ)', 90), ('KESİM SEFER SAYISI', 80),
      ('ÖLEN HAYVAN (BAŞ)', 80), ('AY SONU AHIRDA KALAN (BAŞ)', 100), ('GELEN YEM (KG)', 100), ('GELEN KABA YEM (KG)', 100),
      ('SAP BALYASI TÜKETİMİ (KG)', 105), ('GÜBRE ÇIKIŞI (KG)', 100), ('BAKILAN HAYVAN-GÜN', 105), ('BAKIM GİDERİ (₺)', 125)]
baslik(oz_ws, [b for b, _ in oz])
for c, (_, w) in enumerate(oz, 1):
    oz_ws.column_dimensions[kol(c)].width = w / 7
def s(tar, deg, a, e, ek=''):
    return 'SUMIFS(%s,%s,">="&%s,%s,"<="&%s%s)' % (deg, tar, a, tar, e, ek)
for r in range(2, 14):
    a, e = '$A%d' % r, 'EOMONTH($A%d,0)' % r
    row = ['=DATE(%d,%d,1)' % (YIL, r - 1),
           '=' + s("'HAYVAN GELİŞ'!$A:$A", "'HAYVAN GELİŞ'!$J:$J", a, e),
           '=' + s('KESİM!$A:$A', 'KESİM!$E:$E', a, e, ',KESİM!$F:$F,"BESİ SONU"'),
           '=' + s('KESİM!$A:$A', 'KESİM!$E:$E', a, e, ',KESİM!$F:$F,"ACİL*"'),
           '=COUNTIFS(KESİM!$A:$A,">="&%s,KESİM!$A:$A,"<="&%s)' % (a, e),
           '=COUNTIFS(ÖLÜM!$A:$A,">="&%s,ÖLÜM!$A:$A,"<="&%s)' % (a, e),
           "=IFERROR(VLOOKUP(%s,'GÜNLÜK BAKIM'!$A$3:$H$367,8,FALSE),\"\")" % e,
           '=' + s("'YEM GİRİŞİ'!$A:$A", "'YEM GİRİŞİ'!$F:$F", a, e),
           '=' + s("'KABA YEM GİRİŞİ'!$A:$A", "'KABA YEM GİRİŞİ'!$F:$F", a, e),
           '=' + s("'SAP BALYASI TÜKETİMİ'!$A:$A", "'SAP BALYASI TÜKETİMİ'!$E:$E", a, e),
           '=' + s("'GÜBRE ÇIKIŞI'!$A:$A", "'GÜBRE ÇIKIŞI'!$F:$F", a, e),
           '=' + s("'GÜNLÜK BAKIM'!$A$3:$A$367", "'GÜNLÜK BAKIM'!$H$3:$H$367", a, e),
           '=' + s("'GÜNLÜK BAKIM'!$A$3:$A$367", "'GÜNLÜK BAKIM'!$K$3:$K$367", a, e)]
    for c, v in enumerate(row, 1):
        h = oz_ws.cell(r, c, v)
        h.number_format = 'mmmm yyyy' if c == 1 else ('#,##0.00 ₺' if c == 13 else '#,##0')
    oz_ws.cell(r, 1).font = Font(bold=True)
oz_ws.cell(14, 1, 'YIL TOPLAMI')
for c in range(2, 14):
    L = kol(c)
    oz_ws.cell(14, c, '=G13' if c == 7 else '=SUM(%s2:%s13)' % (L, L)).number_format = '#,##0.00 ₺' if c == 13 else '#,##0'
for c in range(1, 14):
    oz_ws.cell(14, c).font = Font(bold=True)
    oz_ws.cell(14, c).fill = OZ

# Listeler
ls = wb.create_sheet('Listeler')
baslik(ls, [ad for ad, _ in LISTELER])
for c, (_, v) in enumerate(LISTELER, 1):
    ls.column_dimensions[kol(c)].width = 28
    for r, x in enumerate(v, 2):
        ls.cell(r, c, x)

# Açıklama
metin = [
    ('2027 TAŞAĞIL - ESK BESİ TAKİBİ', None),
    (None, None),
    ('Dosya', 'Taşağıl çiftliğinde Et ve Süt Kurumu (ESK) adına bakılan ithal erkek danaların 2027 kayıtları. ESK dosyalarındaki (Kasaplık Hayvan Listesi, İthal Ölüm/Kesim, Maliyet Tablosu, Gelen Yemler, Sap Balyası Tüketimi, Mısır-Yonca-Sap Balyası, Hayvan Gübresi, Hayvan Sayıları) sütunlar korunarak tek dosyada toplanmıştır. Ay ay ayrı dosya ya da sayfa açılmaz; her kayıt türü tek sayfadır, her satır bir araç / bir hayvan / bir gündür.'),
    ('Nasıl doldurulur', 'Başlıklar 1. satırdadır, değiştirilmez. Araya ara başlık, toplam ya da boş satır konmaz; toplamlar ÖZET sayfasındadır. Tarih gg.aa.yyyy yazılır. Gri başlıklı sütunlar formüldür, elle doldurulmaz. Listeli sütunlarda listeden seçilir; listede olmayan değer de yazılabilir.'),
    ('HAYVAN GELİŞ', 'Limandan gelen her araç bir satır (eski Kasaplık Hayvan Listesi). PARTİ NO her satıra yazılır (ör. 33. PARTİ); parti başına ayrı sayfa açılmaz. ÇİFT. KANTAR NET = İLK TARTIM − SON TARTIM, ortalama kg ve FİRE kendiliğinden hesaplanır.'),
    ('PARTİ İCMALİ', 'Her partinin bir satırı (eski ESK Hayvan Sayıları). İCMAL ve fazla/eksik/ölen sayıları yazılır; TAŞAĞIL ÇİFTLİĞİ ve ESK LİMAN SAYISI, HAYVAN GELİŞ sayfasından parti numarasına göre toplanır.'),
    ('KESİM', 'Kesime giden her araç bir satır. KESİM NEDENİ: BESİ SONU ya da ACİL. KESİM YERİ listeden seçilir (PANAGRO ile başlayanlar Panagro kesimi sayılır).'),
    ('ÖLÜM', 'Ölen her hayvan bir satır. ÖLÜM YERİ listeden seçilir (AHIRDA / PADOKTA, LİMAN SEVKİYATINDA, KESİME SEVK SIRASINDA, KESİMHANEDE, KAZA); ölüm nedeni ya da otopsi sonucu yanındaki sütuna yazılır.'),
    ('GÜNLÜK BAKIM', 'Eski Maliyet Tablosu; yılın her günü bir satır, hazır gelir. Sarı satıra 31.12.2026 akşamı AHIRDA KALAN hayvan sayısı ve BAKIM BİRİM FİYATI yazılır. Gelen, kesilen ve ölen sayıları HAYVAN GELİŞ, KESİM ve ÖLÜM sayfalarından o güne göre kendiliğinden gelir; ahırda kalan ve günlük bakım gideri hesaplanır. Birim fiyat değiştiğinde yalnızca değiştiği günün satırına yeni fiyat yazılır; sonraki günler aynı fiyatı kullanır.'),
    ('YEM GİRİŞİ / KABA YEM GİRİŞİ', 'Gelen her araç bir satır (eski Gelen Yemler; Mısır-Yonca-Sap Balyası). Tonajlar kg olarak yazılır.'),
    ('SAP BALYASI TÜKETİMİ / GÜBRE ÇIKIŞI', 'Her tartım bir satır (eski Sap Balyası Tüketimi; Hayvan Gübresi, Cüruf, Konya Biyogaz sayfaları).'),
    ('ÖZET', 'Aylık toplamlar kendiliğinden hesaplanır: gelen, kesilen (besi sonu / acil), sefer sayısı, ölen, ay sonu ahırda kalan, yem, kaba yem, sap tüketimi, gübre çıkışı, bakılan hayvan-gün ve bakım gideri. ESK ile aylık mutabakat bu sayfadan yapılır.'),
    ('Ay ay görme', 'Her sayfada DÖNEM başlığının filtre simgesine basılıp ay seçilir (ör. Ocak 2027); filtre kaldırılınca bütün yıl görünür.'),
    ('Kolay giriş (menü)', 'Veteriner dosyalarındaki kod bu dosyaya da yapıştırılırsa üst menüde Veteriner İşlemleri › Kayıt gir ile kayıt türü seçilip form doldurulur. Menü yalnızca bilgisayarda görünür.'),
    ('Kişisel veri (KVKK)', 'Plaka, kulak küpesi ve şoför adı işin gereği bu dosyada tutulur. Dosya yalnızca Taşağıl ve ESK işlerini yürüten personelle paylaşılır; telefon, TC kimlik numarası ve adres yazılmaz.'),
]
for r, (a, b) in enumerate(metin, 1):
    if a: ac.cell(r, 1, a).font = Font(bold=True, size=14 if r == 1 else 10)
    if b:
        ac.cell(r, 2, b).alignment = Alignment(wrap_text=True, vertical='top')
        ac.cell(r, 1).alignment = Alignment(vertical='top')
ac.column_dimensions['A'].width = 30
ac.column_dimensions['B'].width = 120
ac.sheet_view.showGridLines = False

wb.save('/home/claude/kopya/esk/2027 TASAGIL ESK BESI TAKIBI.xlsx')
print([ws.title for ws in wb.worksheets])
