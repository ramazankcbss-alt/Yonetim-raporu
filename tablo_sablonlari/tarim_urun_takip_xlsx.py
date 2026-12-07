"""TARIM GÜNLÜK İCMAL 2027: ürün takip sayfaları (gelişim, stok hareketi, satış, stok durumu). xlsx formüllerinde ','."""
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment
from openpyxl.worksheet.datavalidation import DataValidation
from openpyxl.utils import get_column_letter as kol

YESIL = PatternFill('solid', fgColor='3D7A55'); GRI_B = PatternFill('solid', fgColor='6B7370')
GRI = PatternFill('solid', fgColor='F2F2F2'); OZ = PatternFill('solid', fgColor='E0F0E6')
BEYAZ = Font(bold=True, color='FFFFFF', size=9); ORTA = Alignment(horizontal='center', vertical='center', wrap_text=True)
TL = '#,##0.00 ₺'; DA = '#,##0.00'; KG = '#,##0'; TR = 'dd.mm.yyyy'; SON = 1000

DONEM = ['Toprak hazırlığı', 'Ekildi', 'Çıkış', 'Gelişme', 'Çiçeklenme / başaklanma', 'Olgunlaşma', 'Hasat ediliyor', 'Hasat edildi', 'Ekilmedi / iptal']
HAREKET = ['Devir (önceki yıldan)', 'İşletme kullanımı (yem)', 'Tohumluk ayırma', 'Fire / kayıp', 'Sayım farkı (+/-)', 'Diğer çıkış']
ALICI = ['Şeker fabrikası / kooperatif', 'TMO', 'Tüccar', 'Grup içi (hayvancılık)', 'Diğer']
LST = [('Gelişim dönemi', DONEM), ('Stok hareketi', HAREKET), ('Alıcı türü', ALICI)]   # hedef Listeler E, F, G
LK = {'Ürün': 'Listeler!$A$2:$A$40', 'Çiftlik': 'Listeler!$B$2:$B$40', 'Gelişim dönemi': 'Listeler!$E$2:$E$40',
      'Stok hareketi': 'Listeler!$F$2:$F$40', 'Alıcı türü': 'Listeler!$G$2:$G$40'}

def baslik(ws, bas, gri=(), gen=()):
    for c, b in enumerate(bas, 1):
        h = ws.cell(1, c, b); h.fill = GRI_B if c - 1 in gri else YESIL; h.font = BEYAZ; h.alignment = ORTA
    ws.row_dimensions[1].height = 34
    for c, w in enumerate(gen, 1): ws.column_dimensions[kol(c)].width = w / 7
    ws.freeze_panes = 'B2'

def liste(ws, L, ad, son=SON):
    dv = DataValidation(type='list', formula1=LK[ad], allow_blank=True, showErrorMessage=False)
    dv.add('%s2:%s%d' % (L, L, son)); ws.add_data_validation(dv)

def bicim(ws, cols, nf, son=SON):
    for c in cols:
        for r in range(2, son + 1): ws.cell(r, c).number_format = nf

def formul(ws, c, f, son=SON, nf=None):
    for r in range(2, son + 1):
        h = ws.cell(r, c, f.format(r=r)); h.fill = GRI
        if nf: h.number_format = nf

wb = Workbook()
ls = wb.active; ls.title = 'Listeler'
ls.cell(1, 1, 'Ürün'); ls.cell(1, 2, 'Çiftlik')
for i, c in enumerate(['ŞEKERSÜT', 'ASLIM', 'TAŞAĞIL', 'TAŞAĞIL ORMANLIK ALANI', 'FİDANLIK'], 2): ls.cell(i, 2, c)
for i, (a, x) in enumerate(LST):
    ls.cell(1, 5 + i, a)
    for r, y in enumerate(x, 2): ls.cell(r, 5 + i, y)

# ÜRÜN GELİŞİM: çiftlik / ürün / parsel başına bir satır, sezon boyunca güncellenir
ws = wb.create_sheet('ÜRÜN GELİŞİM')
baslik(ws, ['ÇİFTLİK', 'ÜRÜN', 'PARSEL / TARLA', 'ÇEŞİT', 'EKİLEN DEKAR', 'EKİM TARİHİ', 'ÇIKIŞ TARİHİ', 'GELİŞİM DÖNEMİ',
            'SULAMA SAYISI', 'SON SULAMA TARİHİ', 'GÜBRELEME', 'İLAÇLAMA', 'BEKLENEN HASAT TARİHİ', 'HASAT TARİHİ',
            'HASAT EDİLEN DEKAR', 'ÇIKAN MİKTAR (KG)', 'VERİM (KG/da)', 'DURUM / GÖZLEM', 'SON GÜNCELLEME'],
       gri=(16,), gen=[150, 130, 130, 120, 85, 90, 90, 140, 70, 95, 200, 200, 95, 90, 85, 100, 85, 240, 95])
bicim(ws, (5, 15), DA, 500); bicim(ws, (16,), KG, 500); bicim(ws, (9,), '0', 500)
bicim(ws, (6, 7, 10, 13, 14, 19), TR, 500)
formul(ws, 17, '=IF(OR(P{r}="",N(O{r})+N(E{r})=0),"",P{r}/IF(N(O{r})>0,O{r},E{r}))', 500, KG)
for r in range(2, 501):
    for c in (11, 12, 18): ws.cell(r, c).alignment = Alignment(wrap_text=True, vertical='top')
liste(ws, 'A', 'Çiftlik', 500); liste(ws, 'B', 'Ürün', 500); liste(ws, 'H', 'Gelişim dönemi', 500)
ws.auto_filter.ref = 'A1:S500'

# ÜRÜN SATIŞ (alıcı adı yazılmaz; yalnızca alıcı türü)
ws = wb.create_sheet('ÜRÜN SATIŞ')
baslik(ws, ['SATIŞ TARİHİ', 'DÖNEM', 'ÇİFTLİK', 'ÜRÜN', 'ALICI TÜRÜ', 'MİKTAR (KG)', 'BİRİM FİYAT (₺/KG)', 'TUTAR (₺)',
            'FATURA / BELGE NO', 'VADE TARİHİ', 'TAHSİL EDİLEN (₺)', 'KALAN ALACAK (₺)', 'TAHSİLAT DURUMU', 'AÇIKLAMA'],
       gri=(1, 7, 11, 12), gen=[90, 100, 150, 130, 170, 100, 95, 120, 120, 90, 120, 120, 110, 240])
bicim(ws, (1, 10), TR); bicim(ws, (6,), KG); bicim(ws, (7,), '#,##0.00'); bicim(ws, (11,), TL); bicim(ws, (9,), '@')
formul(ws, 2, '=IF(A{r}="","",PROPER(TEXT(A{r},"mmmm yyyy")))', nf='@')
formul(ws, 8, '=IF(OR(F{r}="",G{r}=""),"",F{r}*G{r})', nf=TL)
formul(ws, 12, '=IF(H{r}="","",H{r}-N(K{r}))', nf=TL)
formul(ws, 13, '=IF(H{r}="","",IF(N(K{r})>=H{r},"Tahsil edildi",IF(N(K{r})>0,"Kısmi tahsil",IF(AND(J{r}<>"",J{r}<TODAY()),"Vadesi geçti","Bekliyor"))))')
liste(ws, 'C', 'Çiftlik'); liste(ws, 'D', 'Ürün'); liste(ws, 'E', 'Alıcı türü')
ws.auto_filter.ref = 'A1:N%d' % SON

# ÜRÜN STOK HAREKETİ (hasat ÜRÜN GELİŞİM'den, satış ÜRÜN SATIŞ'tan gelir; burada diğer hareketler)
ws = wb.create_sheet('ÜRÜN STOK HAREKETİ')
baslik(ws, ['TARİH', 'DÖNEM', 'ÇİFTLİK', 'ÜRÜN', 'HAREKET TÜRÜ', 'MİKTAR (KG)', 'DEPO / YER', 'BELGE NO', 'AÇIKLAMA'],
       gri=(1,), gen=[90, 100, 150, 130, 170, 100, 130, 110, 260])
bicim(ws, (1,), TR); bicim(ws, (6,), KG); bicim(ws, (8,), '@')
formul(ws, 2, '=IF(A{r}="","",PROPER(TEXT(A{r},"mmmm yyyy")))', nf='@')
liste(ws, 'C', 'Çiftlik'); liste(ws, 'D', 'Ürün'); liste(ws, 'E', 'Stok hareketi')
ws.auto_filter.ref = 'A1:I%d' % SON

# ÜRÜN STOK DURUMU
ws = wb.create_sheet('ÜRÜN STOK DURUMU')
G, S, H = "'ÜRÜN GELİŞİM'!", "'ÜRÜN SATIŞ'!", "'ÜRÜN STOK HAREKETİ'!"
ws.cell(1, 1, 'ÇİFTLİK').font = Font(bold=True); ws.cell(1, 2, 'TÜMÜ').fill = OZ
dv = DataValidation(type='list', formula1='"TÜMÜ,ŞEKERSÜT,ASLIM,TAŞAĞIL,TAŞAĞIL ORMANLIK ALANI,FİDANLIK"', allow_blank=False); dv.add('B1'); ws.add_data_validation(dv)
ws.cell(1, 3, 'Çiftlik seçilir; TÜMÜ tüm çiftliklerin toplamıdır. Tamamı formüldür.').font = Font(italic=True, size=9)
bas = ['ÜRÜN', 'DEVİR (KG)', 'HASAT (KG)', 'SATIŞ (KG)', 'İŞLETME KULLANIMI (KG)', 'TOHUMLUK (KG)', 'FİRE / KAYIP (KG)',
       'SAYIM FARKI (KG)', 'DİĞER ÇIKIŞ (KG)', 'KALAN STOK (KG)', 'SATIŞ TUTARI (₺)', 'TAHSİL EDİLEN (₺)', 'KALAN ALACAK (₺)']
for j, b in enumerate(bas, 1):
    h = ws.cell(3, j, b); h.fill = YESIL; h.font = BEYAZ; h.alignment = ORTA
ws.row_dimensions[3].height = 34
for j, w in enumerate([150, 95, 100, 100, 110, 95, 95, 95, 95, 110, 125, 125, 125], 1): ws.column_dimensions[kol(j)].width = w / 7
K = 'IF($B$1="TÜMÜ","*",$B$1)'
def har(r, tur): return '=IF($A{r}="","",SUMIFS({h}$F:$F,{h}$D:$D,$A{r},{h}$C:$C,{k},{h}$E:$E,"{t}"))'.format(r=r, h=H, k=K, t=tur)
for k in range(25):
    r = 4 + k
    ws.cell(r, 1, '=IF(Listeler!A%d="","",Listeler!A%d)' % (k + 2, k + 2))
    ws.cell(r, 2, har(r, HAREKET[0]))
    ws.cell(r, 3, '=IF($A{r}="","",SUMIFS({g}$P:$P,{g}$B:$B,$A{r},{g}$A:$A,{k}))'.format(r=r, g=G, k=K))
    ws.cell(r, 4, '=IF($A{r}="","",SUMIFS({s}$F:$F,{s}$D:$D,$A{r},{s}$C:$C,{k}))'.format(r=r, s=S, k=K))
    for j, t in ((5, HAREKET[1]), (6, HAREKET[2]), (7, HAREKET[3]), (8, HAREKET[4]), (9, HAREKET[5])): ws.cell(r, j, har(r, t))
    ws.cell(r, 10, '=IF($A{r}="","",B{r}+C{r}-D{r}-E{r}-F{r}-G{r}+H{r}-I{r})'.format(r=r))
    for j, col in ((11, 'H'), (12, 'K'), (13, 'L')):
        ws.cell(r, j, '=IF($A{r}="","",SUMIFS({s}${c}:${c},{s}$D:$D,$A{r},{s}$C:$C,{k}))'.format(r=r, s=S, c=col, k=K))
    for j in range(2, 11): ws.cell(r, j).number_format = KG
    for j in range(11, 14): ws.cell(r, j).number_format = TL
t = 29
ws.cell(t, 1, 'TOPLAM').font = Font(bold=True)
for j in range(2, 14):
    h = ws.cell(t, j, '=SUM(%s4:%s28)' % (kol(j), kol(j))); h.font = Font(bold=True); h.fill = OZ
    h.number_format = KG if j < 11 else TL
ws.cell(t, 1).fill = OZ
ws.freeze_panes = 'B4'

wb.save('/home/claude/kopya/esk/tarim_gecici2.xlsx')
print('tamam', [w.title for w in wb.worksheets])
