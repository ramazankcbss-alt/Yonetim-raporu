"""TARIM GÜNLÜK İCMAL 2027'ye eklenecek sayfalar (geçici xlsx → sayfa sayfa kopyalanır). xlsx formüllerinde ','."""
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment
from openpyxl.worksheet.datavalidation import DataValidation
from openpyxl.utils import get_column_letter as kol

YESIL = PatternFill('solid', fgColor='3D7A55'); GRI_B = PatternFill('solid', fgColor='6B7370')
GRI = PatternFill('solid', fgColor='F2F2F2'); OZ = PatternFill('solid', fgColor='E0F0E6')
BEYAZ = Font(bold=True, color='FFFFFF', size=9); ORTA = Alignment(horizontal='center', vertical='center', wrap_text=True)
TL = '#,##0.00 ₺'; SAYI = '#,##0.##'; SON = 1000

# Listeler (hedef dosyada A: Ürün mevcut; B..D eklenir). Değerler 2026 dosyalarındaki gerçek adlardan.
CIFTLIK = ['ŞEKERSÜT', 'ASLIM', 'TAŞAĞIL', 'TAŞAĞIL ORMANLIK ALANI', 'FİDANLIK']
GIDER = ['Toprak hazırlığı (mazot)', 'Pulluk ile sürüm', 'Kürüm / merdane', 'Gübre serimi', 'Elektrik (sulama)', 'Taban gübresi',
         'Üst gübre (%46 üre)', 'Sıvı gübre', 'Makro-mikro element', 'İlaç ve ilaçlama', 'Tohum', 'Ekim bedeli', 'Biçim / hasat',
         'Balya basım', 'Nakliye', 'Sulama işçiliği', 'İşçilik', 'Tarla kira bedeli', 'Diğer']
GELIR = ['Sap balyası', 'Küspe bedeli', 'Kota tamamlama bedeli', 'Destekler', 'Pancar posası', 'Patates nakliye', 'Diğer']
LST = [('Çiftlik', CIFTLIK), ('Gider kalemi', GIDER), ('Gelir kalemi', GELIR)]   # hedefte B, C, D
LK = {'Ürün': 'Listeler!$A$2:$A$40', 'Çiftlik': 'Listeler!$B$2:$B$40', 'Gider kalemi': 'Listeler!$C$2:$C$40', 'Gelir kalemi': 'Listeler!$D$2:$D$40'}

def baslik(ws, bas, gri=(), gen=()):
    for c, b in enumerate(bas, 1):
        h = ws.cell(1, c, b); h.fill = GRI_B if c - 1 in gri else YESIL; h.font = BEYAZ; h.alignment = ORTA
    ws.row_dimensions[1].height = 34
    for c, w in enumerate(gen, 1): ws.column_dimensions[kol(c)].width = w / 7
    ws.freeze_panes = 'B2'

def liste(ws, L, ad, son=SON):
    dv = DataValidation(type='list', formula1=LK[ad], allow_blank=True, showErrorMessage=False)
    dv.add('%s2:%s%d' % (L, L, son)); ws.add_data_validation(dv)

def formul(ws, c, f, son=SON, nf=None):
    for r in range(2, son + 1):
        h = ws.cell(r, c, f.format(r=r)); h.fill = GRI
        if nf: h.number_format = nf

wb = Workbook()
ls = wb.active; ls.title = 'Listeler'
ls.cell(1, 1, 'Ürün')
for i, (a, x) in enumerate(LST):
    ls.cell(1, 2 + i, a)
    for r, y in enumerate(x, 2): ls.cell(r, 2 + i, y)

# AYLIK FAALİYET RAPORU
ws = wb.create_sheet('AYLIK FAALİYET RAPORU')
baslik(ws, ['AY', 'DÖNEM', 'ÇİFTLİK', 'ÜRÜN', 'ALAN (da)', 'TOPRAK HAZIRLIĞI', 'EKİM (ÇEŞİT)', 'SULAMA FAALİYETLERİ', 'GÜBRELEME FAALİYETLERİ',
            'İLAÇ', 'HASAT', 'DİĞER FAALİYETLER'], gri=(1,), gen=[85, 100, 150, 140, 70, 220, 160, 200, 230, 200, 160, 230])
for r in range(2, SON + 1):
    ws.cell(r, 1).number_format = 'mm.yyyy'; ws.cell(r, 5).number_format = SAYI
    for c in range(6, 13): ws.cell(r, c).alignment = Alignment(wrap_text=True, vertical='top')
formul(ws, 2, '=IF(A{r}="","",PROPER(TEXT(A{r},"mmmm yyyy")))', nf='@')
liste(ws, 'C', 'Çiftlik'); liste(ws, 'D', 'Ürün')
ws.auto_filter.ref = 'A1:L%d' % SON

# ÜRETİM SONUÇ (eski ÇİFTLİK BAZINDA; A:M sırası korunur)
ws = wb.create_sheet('ÜRETİM SONUÇ')
baslik(ws, ['ÇİFTLİK', 'ÜRÜN ADI', 'ÜRÜN TİCARİ İSİM (ÇEŞİT)', 'EKİLEN DEKAR', 'DEKARA VERİM (KG)', 'ÇIKAN TONAJ (KG)', 'BİRİM SATIŞ FİYATI (₺/KG)',
            'TOPLAM SATIŞ (₺)', 'DEKAR MALİYETİ (₺)', 'KG MALİYETİ (₺)', 'TOPLAM MALİYET (₺)', 'TOPLAM NET KAZANÇ (₺)', 'AÇIKLAMA'],
       gri=(4, 7, 8, 9, 10, 11), gen=[150, 140, 170, 85, 90, 100, 95, 120, 105, 90, 125, 130, 230])
for r in range(2, 301):
    ws.cell(r, 4).number_format = SAYI; ws.cell(r, 6).number_format = SAYI; ws.cell(r, 7).number_format = '#,##0.00'
M = "'ÜRÜN MALİYET'!"
formul(ws, 5, '=IF(OR(F{r}="",N(D{r})=0),"",F{r}/D{r})', 300, SAYI)
formul(ws, 8, '=IF(OR(F{r}="",G{r}=""),"",F{r}*G{r})', 300, TL)
formul(ws, 11, '=IF(OR(A{r}="",B{r}=""),"",SUMIFS(%s$F:$F,%s$A:$A,A{r},%s$B:$B,B{r}))' % (M, M, M), 300, TL)
formul(ws, 9, '=IF(OR(K{r}="",N(D{r})=0),"",K{r}/D{r})', 300, TL)
formul(ws, 10, '=IF(OR(K{r}="",N(F{r})=0),"",K{r}/F{r})', 300, '#,##0.00 ₺')
formul(ws, 12, '=IF(OR(A{r}="",B{r}=""),"",N(H{r})-N(K{r}))', 300, TL)
liste(ws, 'A', 'Çiftlik', 300); liste(ws, 'B', 'Ürün', 300)
ws.auto_filter.ref = 'A1:M300'

# ÜRÜN MALİYET (çiftlik maliyet sayfaları; kalem bazında)
ws = wb.create_sheet('ÜRÜN MALİYET')
baslik(ws, ['ÇİFTLİK', 'ÜRÜN', 'GİDER KALEMİ', 'MİKTAR', 'BİRİM', 'TUTAR (₺)', 'BİRİM FİYAT (₺)', 'AÇIKLAMA'], gri=(5,),
       gen=[150, 140, 190, 90, 70, 120, 105, 300])
for r in range(2, SON + 1):
    ws.cell(r, 4).number_format = SAYI; ws.cell(r, 7).number_format = TL
formul(ws, 6, '=IF(OR(D{r}="",G{r}=""),"",D{r}*G{r})', nf=TL)
liste(ws, 'A', 'Çiftlik'); liste(ws, 'B', 'Ürün'); liste(ws, 'C', 'Gider kalemi')
ws.auto_filter.ref = 'A1:H%d' % SON

# EK GELİRLER
ws = wb.create_sheet('EK GELİRLER')
baslik(ws, ['ÇİFTLİK', 'GELİR KALEMİ', 'ÜRÜN', 'MİKTAR', 'BİRİM FİYAT (₺)', 'TUTAR (₺)', 'AÇIKLAMA'], gri=(5,), gen=[150, 170, 140, 90, 105, 125, 300])
for r in range(2, 301):
    ws.cell(r, 4).number_format = SAYI; ws.cell(r, 5).number_format = TL
formul(ws, 6, '=IF(OR(D{r}="",E{r}=""),"",D{r}*E{r})', 300, TL)
liste(ws, 'A', 'Çiftlik', 300); liste(ws, 'B', 'Gelir kalemi', 300); liste(ws, 'C', 'Ürün', 300)
ws.auto_filter.ref = 'A1:G300'

# PARSEL
ws = wb.create_sheet('PARSEL')
baslik(ws, ['ÇİFTLİK', 'İLÇE', 'KÖY', 'ADA', 'PARSEL', 'ALAN (da)', 'ÜRÜN', 'AÇIKLAMA'], gen=[150, 90, 110, 70, 70, 85, 140, 230])
for r in range(2, 501):
    ws.cell(r, 4).number_format = '@'; ws.cell(r, 5).number_format = '@'; ws.cell(r, 6).number_format = SAYI
liste(ws, 'A', 'Çiftlik', 500); liste(ws, 'G', 'Ürün', 500)
ws.auto_filter.ref = 'A1:H500'

# ÜRETİM ÖZETİ
ws = wb.create_sheet('ÜRETİM ÖZETİ')
U, E = "'ÜRETİM SONUÇ'!", "'EK GELİRLER'!"
bas = ['ÇİFTLİK', 'EKİM ALANI (da)', 'ÇIKAN TONAJ (KG)', 'ÜRÜN SATIŞI (₺)', 'EK GELİRLER (₺)', 'TOPLAM MALİYET (₺)', 'NET KAZANÇ (₺)', 'DEKAR BAŞI NET (₺)']
baslik(ws, bas, gen=[190, 100, 115, 130, 120, 130, 130, 110])
for i, c in enumerate(CIFTLIK, 2):
    ws.cell(i, 1, c)
    for j, col in ((2, 'D'), (3, 'F'), (4, 'H'), (6, 'K')):
        ws.cell(i, j, '=SUMIF(%s$A:$A,$A%d,%s$%s:$%s)' % (U, i, U, col, col))
    ws.cell(i, 5, '=SUMIF(%s$A:$A,$A%d,%s$F:$F)' % (E, i, E))
    ws.cell(i, 7, '=D%d+E%d-F%d' % (i, i, i)); ws.cell(i, 8, '=IF(N(B%d)=0,"",G%d/B%d)' % (i, i, i))
t = 2 + len(CIFTLIK)
ws.cell(t, 1, 'TOPLAM')
for j in range(2, 8): ws.cell(t, j, '=SUM(%s2:%s%d)' % (kol(j), kol(j), t - 1))
ws.cell(t, 8, '=IF(N(B%d)=0,"",G%d/B%d)' % (t, t, t))
u0 = t + 3
for j, b in enumerate(['ÜRÜN', 'EKİM ALANI (da)', 'ÇIKAN TONAJ (KG)', 'ÜRÜN SATIŞI (₺)', 'EK GELİRLER (₺)', 'TOPLAM MALİYET (₺)', 'NET KAZANÇ (₺)', 'DEKAR BAŞI NET (₺)'], 1):
    h = ws.cell(u0, j, b); h.fill = YESIL; h.font = BEYAZ; h.alignment = ORTA
for k in range(25):
    r = u0 + 1 + k
    ws.cell(r, 1, '=IF(Listeler!A%d="","",Listeler!A%d)' % (k + 2, k + 2))
    for j, col in ((2, 'D'), (3, 'F'), (4, 'H'), (6, 'K')):
        ws.cell(r, j, '=IF($A%d="","",SUMIF(%s$B:$B,$A%d,%s$%s:$%s))' % (r, U, r, U, col, col))
    ws.cell(r, 5, '=IF($A%d="","",SUMIF(%s$C:$C,$A%d,%s$F:$F))' % (r, E, r, E))
    ws.cell(r, 7, '=IF($A%d="","",D%d+E%d-F%d)' % (r, r, r, r)); ws.cell(r, 8, '=IF(OR($A%d="",N(B%d)=0),"",G%d/B%d)' % (r, r, r, r))
for r in list(range(2, t + 1)) + list(range(u0 + 1, u0 + 26)):
    ws.cell(r, 2).number_format = SAYI; ws.cell(r, 3).number_format = SAYI
    for j in range(4, 9): ws.cell(r, j).number_format = TL
for j in range(1, 9):
    ws.cell(t, j).font = Font(bold=True); ws.cell(t, j).fill = OZ
ws.cell(u0 - 1, 1, 'ÜRÜN BAZINDA (ürün adı ÜRETİM SONUÇ ve EK GELİRLER sayfasındaki adla aynı olmalıdır)').font = Font(italic=True, size=9)

wb.save('/home/claude/kopya/esk/tarim_gecici.xlsx')
print('tamam', [w.title for w in wb.worksheets])
