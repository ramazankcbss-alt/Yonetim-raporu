"""Araç sayfaları için geçici xlsx (Bakım Onarım Kayıtları 2027'ye sayfa sayfa kopyalanır). xlsx formüllerinde ','."""
import json
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment
from openpyxl.worksheet.datavalidation import DataValidation
from openpyxl.formatting.rule import CellIsRule
from openpyxl.utils import get_column_letter as kol
from arac_kur import ARACLAR, IS_ALANI, AYLAR, YIL, LST, tur

YESIL = PatternFill('solid', fgColor='3D7A55'); GRI_B = PatternFill('solid', fgColor='6B7370')
GRI = PatternFill('solid', fgColor='F2F2F2'); OZ = PatternFill('solid', fgColor='E0F0E6')
BEYAZ = Font(bold=True, color='FFFFFF', size=9); ORTA = Alignment(horizontal='center', vertical='center', wrap_text=True)
TL = '#,##0.00 ₺'; SAYI = '#,##0.##'

def baslik(ws, bas, gri=(), gen=()):
    for c, b in enumerate(bas, 1):
        h = ws.cell(1, c, b); h.fill = GRI_B if c - 1 in gri else YESIL; h.font = BEYAZ; h.alignment = ORTA
    ws.row_dimensions[1].height = 32
    for c, w in enumerate(gen, 1): ws.column_dimensions[kol(c)].width = w / 7

def liste(ws, L, rng, son):
    dv = DataValidation(type='list', formula1=rng, allow_blank=True, showErrorMessage=False)
    dv.add('%s2:%s%d' % (L, L, son)); ws.add_data_validation(dv)

LK = {a: "Listeler!$%s$2:$%s$40" % (kol(8 + i), kol(8 + i)) for i, (a, _) in enumerate(LST)}
LK['Çiftlik'] = 'Listeler!$A$2:$A$40'

wb = Workbook()
ls = wb.active; ls.title = 'Listeler'   # yalnızca doğrulama başvuruları için; hedefe kopyalanmaz
for i, (a, x) in enumerate(LST):
    ls.cell(1, 8 + i, a)
    for r, y in enumerate(x, 2): ls.cell(r, 8 + i, y)

# ARAÇLAR
ws = wb.create_sheet('ARAÇLAR'); ws.freeze_panes = 'B2'
baslik(ws, ['Araç kodu (SAP)', 'Araç', 'Tür', 'Mülkiyet', 'Çiftlik', 'Model yılı', 'Güncel çalışma saati / km', 'Araç durumu', 'Not'],
       gen=[120, 230, 150, 85, 110, 75, 110, 100, 260])
for r, (k, ad, ia) in enumerate(ARACLAR, 2):
    ws.cell(r, 1, k).number_format = '@'
    if ad: ws.cell(r, 2, ad)
    if tur(ad): ws.cell(r, 3, tur(ad))
    if ad: ws.cell(r, 4, 'Kiralık' if 'KİRALIK' in ad.upper() else 'Özmal')
    if IS_ALANI.get(ia): ws.cell(r, 5, IS_ALANI[ia])
for r in range(2, 201):
    ws.cell(r, 1).number_format = '@'; ws.cell(r, 7).number_format = SAYI
for L, a in (('C', 'Tür'), ('D', 'Mülkiyet'), ('E', 'Çiftlik'), ('H', 'Araç durumu')): liste(ws, L, LK[a], 200)
ws.auto_filter.ref = 'A1:I200'

# ARAÇ MASRAFLARI
ws = wb.create_sheet('ARAÇ MASRAFLARI'); ws.freeze_panes = 'B2'
baslik(ws, ['Belge tarihi', 'Dönem', 'Araç kodu (SAP)', 'Araç', 'Çiftlik', 'Ana hesap', 'Tanım', 'Satıcı adı', 'Belge numarası', 'Referans',
            'İş alanı', 'Matrah', 'KDV dahil tutar', 'Metin', 'Bakım kayıt no'], gri=(1, 3, 4),
       gen=[90, 100, 120, 200, 100, 95, 230, 210, 110, 150, 65, 100, 110, 260, 95])
for r in range(2, 1001):
    ws.cell(r, 1).number_format = 'dd.mm.yyyy'
    for c in (3, 6, 9, 10, 11, 15): ws.cell(r, c).number_format = '@'
    ws.cell(r, 12).number_format = TL; ws.cell(r, 13).number_format = TL
    for c, f in ((2, '=IF(A{r}="","",PROPER(TEXT(A{r},"mmmm yyyy")))'),
                 (4, "=IF(C{r}=\"\",\"\",IFERROR(VLOOKUP(C{r},'ARAÇLAR'!$A:$B,2,FALSE),\"Listede yok\"))"),
                 (5, "=IF(AND(C{r}=\"\",K{r}=\"\"),\"\",IFERROR(VLOOKUP(K{r}&\"\",Listeler!$K$2:$L$40,2,FALSE),IFERROR(VLOOKUP(C{r},'ARAÇLAR'!$A:$E,5,FALSE),\"\")))")):
        h = ws.cell(r, c, f.format(r=r)); h.fill = GRI
liste(ws, 'G', LK['Tanım'], 1000); liste(ws, 'K', LK['İş alanı'], 1000)
ws.auto_filter.ref = 'A1:O1000'

# BAKIM PLANI
ws = wb.create_sheet('BAKIM PLANI'); ws.freeze_panes = 'B2'
baslik(ws, ['Araç kodu (SAP)', 'Araç', 'Bakım türü', 'Periyot (saat / km)', 'Son yapılan (saat / km)', 'Son yapılan tarih',
            'Güncel saat / km', 'Sonraki bakım (saat / km)', 'Kalan (saat / km)', 'Uyarı'], gri=(1, 6, 7, 8, 9),
       gen=[120, 210, 150, 95, 105, 95, 95, 105, 90, 150])
for r in range(2, 401):
    ws.cell(r, 1).number_format = '@'; ws.cell(r, 4).number_format = SAYI; ws.cell(r, 5).number_format = SAYI; ws.cell(r, 6).number_format = 'dd.mm.yyyy'
    for c, f in ((2, "=IF(A{r}=\"\",\"\",IFERROR(VLOOKUP(A{r},'ARAÇLAR'!$A:$B,2,FALSE),\"Listede yok\"))"),
                 (7, "=IF(A{r}=\"\",\"\",IFERROR(VLOOKUP(A{r},'ARAÇLAR'!$A:$G,7,FALSE)+0,\"\"))"),
                 (8, '=IF(OR(D{r}="",E{r}=""),"",E{r}+D{r})'),
                 (9, '=IF(OR(H{r}="",G{r}=""),"",H{r}-G{r})'),
                 (10, '=IF(I{r}="","",IF(I{r}<=0,"Bakım zamanı geçti",IF(I{r}<=D{r}*0.1,"Bakım yaklaşıyor","Normal")))')):
        h = ws.cell(r, c, f.format(r=r)); h.fill = GRI
        if c in (7, 8, 9): h.number_format = SAYI
liste(ws, 'C', LK['Bakım türü'], 400)
ws.conditional_formatting.add('J2:J400', CellIsRule(operator='equal', formula=['"Bakım zamanı geçti"'], fill=PatternFill('solid', fgColor='F5CCCC'), font=Font(bold=True)))
ws.conditional_formatting.add('J2:J400', CellIsRule(operator='equal', formula=['"Bakım yaklaşıyor"'], fill=PatternFill('solid', fgColor='FFF2CC')))
ws.auto_filter.ref = 'A1:J400'

# ARAÇ ÖZETİ
ws = wb.create_sheet('ARAÇ ÖZETİ'); ws.freeze_panes = 'C4'
b = ['Araç kodu (SAP)', 'Araç', 'Çiftlik']
for a in AYLAR: b += ['%s %d matrah' % (a, YIL), '%s %d KDV dahil' % (a, YIL)]
b += ['Toplam matrah', 'Toplam KDV dahil']
baslik(ws, b, gen=[120, 220, 100] + [95] * 26)
ws['A2'] = 'GENEL TOPLAM'; ws['A3'] = 'ARAÇ LİSTESİNDE OLMAYAN'
M = "'ARAÇ MASRAFLARI'!"
SON = 204
for i in range(12):
    ay = 'DATE(%d,%d,1)' % (YIL, i + 1)
    kosul = '%s$A:$A,">="&%s,%s$A:$A,"<="&EOMONTH(%s,0)' % (M, ay, M, ay)
    for j, k in enumerate(('L', 'M')):
        c = 4 + 2 * i + j; L = kol(c)
        ws.cell(2, c, '=SUMIFS(%s$%s:$%s,%s)' % (M, k, k, kosul))
        ws.cell(3, c, '=%s2-SUM(%s4:%s%d)' % (L, L, L, SON))
        for r in range(4, SON + 1):
            ws.cell(r, c, '=IF($A{r}="","",SUMIFS({M}${k}:${k},{M}$C:$C,$A{r},{kos}))'.format(r=r, M=M, k=k, kos=kosul)).number_format = TL
for j in range(2):
    c = 28 + j
    for r in range(2, SON + 1):
        t = '+'.join('%s%d' % (kol(4 + 2 * i + j), r) for i in range(12))
        ws.cell(r, c, ('=' + t) if r < 4 else '=IF($A%d="","",%s)' % (r, t)).number_format = TL
for r in range(4, SON + 1):
    for c, k in ((1, 'A'), (2, 'B'), (3, 'E')):
        ws.cell(r, c, "=IF('ARAÇLAR'!A{p}=\"\",\"\",'ARAÇLAR'!{k}{p})".format(p=r - 2, k=k))
for r in (2, 3):
    for c in range(1, 30):
        h = ws.cell(r, c); h.font = Font(bold=True); h.fill = OZ
        if c > 3: h.number_format = TL

wb.save('/home/claude/kopya/esk/arac_gecici.xlsx')
print('tamam')
