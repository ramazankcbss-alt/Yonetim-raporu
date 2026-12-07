"""Araç Takip'ten alınan sayfalar: MALZEME TALEPLERİ, BAKIM KAYIT; ARAÇLAR'a Plaka/şase no ve Sınıf; BAKIM PLANI son yapılan = BAKIM KAYIT'tan."""
import json
from arac_kur import kol
DOSYA = '1TdtlBTCtC2FLakjQybrU0F1RpEI9GRzIfnoQzJMWfXM'
LISTE = 1371077301; ARACLAR = 887201406; PLAN = 641641449; OZET = 1537345343
YESIL = {'red': 0.239, 'green': 0.478, 'blue': 0.333}; GRI_B = {'red': 0.42, 'green': 0.45, 'blue': 0.44}; GRI = {'red': 0.95, 'green': 0.95, 'blue': 0.95}
R = []
def v(x):
    if x in (None, ''): return {}
    if isinstance(x, (int, float)): return {'userEnteredValue': {'numberValue': x}}
    return {'userEnteredValue': {'formulaValue' if x.startswith('=') else 'stringValue': x}}
def hucre(sid, r, c, rows):
    R.append({'updateCells': {'start': {'sheetId': sid, 'rowIndex': r, 'columnIndex': c}, 'rows': [{'values': [v(x) for x in row]} for row in rows], 'fields': 'userEnteredValue'}})
def bas(sid, c0, basliklar, gri=()):
    hucre(sid, 0, c0, [basliklar])
    R.append({'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': 0, 'endRowIndex': 1, 'startColumnIndex': c0, 'endColumnIndex': c0 + len(basliklar)},
              'cell': {'userEnteredFormat': {'backgroundColorStyle': {'rgbColor': YESIL}, 'wrapStrategy': 'WRAP', 'verticalAlignment': 'MIDDLE', 'horizontalAlignment': 'CENTER',
                       'textFormat': {'bold': True, 'fontSize': 9, 'foregroundColorStyle': {'rgbColor': {'red': 1, 'green': 1, 'blue': 1}}}}},
              'fields': 'userEnteredFormat.backgroundColorStyle,userEnteredFormat.wrapStrategy,userEnteredFormat.verticalAlignment,userEnteredFormat.horizontalAlignment,userEnteredFormat.textFormat'}})
    for c in gri:
        R.append({'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': 0, 'endRowIndex': 1, 'startColumnIndex': c, 'endColumnIndex': c + 1},
                  'cell': {'userEnteredFormat': {'backgroundColorStyle': {'rgbColor': GRI_B}}}, 'fields': 'userEnteredFormat.backgroundColorStyle'}})
def gen(sid, c0, ws):
    for i, w in enumerate(ws):
        R.append({'updateDimensionProperties': {'range': {'sheetId': sid, 'dimension': 'COLUMNS', 'startIndex': c0 + i, 'endIndex': c0 + i + 1}, 'properties': {'pixelSize': w}, 'fields': 'pixelSize'}})
def nf(sid, c, f, son):
    R.append({'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': 1, 'endRowIndex': son, 'startColumnIndex': c, 'endColumnIndex': c + 1},
              'cell': {'userEnteredFormat': {'numberFormat': f}}, 'fields': 'userEnteredFormat.numberFormat'}})
def formul(sid, c, f, son, bicim=None):
    hucre(sid, 1, c, [[f]])
    R.append({'copyPaste': {'source': {'sheetId': sid, 'startRowIndex': 1, 'endRowIndex': 2, 'startColumnIndex': c, 'endColumnIndex': c + 1},
              'destination': {'sheetId': sid, 'startRowIndex': 2, 'endRowIndex': son, 'startColumnIndex': c, 'endColumnIndex': c + 1}, 'pasteType': 'PASTE_FORMULA'}})
    fmt = {'backgroundColorStyle': {'rgbColor': GRI}}
    if bicim: fmt['numberFormat'] = bicim
    R.append({'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': 1, 'endRowIndex': son, 'startColumnIndex': c, 'endColumnIndex': c + 1},
              'cell': {'userEnteredFormat': fmt}, 'fields': ','.join('userEnteredFormat.' + k for k in fmt)}})
def liste(sid, c, rng, son):
    R.append({'setDataValidation': {'range': {'sheetId': sid, 'startRowIndex': 1, 'endRowIndex': son, 'startColumnIndex': c, 'endColumnIndex': c + 1},
              'rule': {'condition': {'type': 'ONE_OF_RANGE', 'values': [{'userEnteredValue': '=' + rng}]}, 'strict': False, 'showCustomUi': True}}})
def yeni(sid, ad, idx, son, n):
    R.append({'addSheet': {'properties': {'sheetId': sid, 'title': ad, 'index': idx, 'gridProperties': {'rowCount': son, 'columnCount': n, 'frozenRowCount': 1, 'frozenColumnCount': 1}}}})
    R.append({'updateDimensionProperties': {'range': {'sheetId': sid, 'dimension': 'ROWS', 'startIndex': 0, 'endIndex': 1}, 'properties': {'pixelSize': 40}, 'fields': 'pixelSize'}})
TARIH = {'type': 'DATE', 'pattern': 'dd.mm.yyyy'}; METIN = {'type': 'TEXT'}; SAYI = {'type': 'NUMBER', 'pattern': '#,##0.##'}; TL = {'type': 'CURRENCY', 'pattern': '#,##0.00 ₺'}
L = lambda c: "Listeler!$%s$2:$%s$40" % (c, c)

# ARAÇ ÖZETİ adı
R.append({'updateSheetProperties': {'properties': {'sheetId': OZET, 'title': 'ARAÇ ÖZETİ', 'index': 7}, 'fields': 'title,index'}})
# Listeler: O..R
yeniL = [('Talep türü', ['Yedek parça', 'Sarf malzeme', 'Yağ / filtre', 'Lastik', 'Akü', 'Diğer']),
         ('Talep durumu', ['Açık', 'Sipariş edildi', 'Geldi', 'Teslim edildi', 'İptal']),
         ('Kayıt türü', ['Periyodik bakım', 'Arıza onarımı', 'Parça değişimi', 'Muayene', 'Lastik değişimi']),
         ('Birim', ['Adet', 'Litre', 'Kg', 'Takım', 'Metre'])]
uz = max(len(x) for _, x in yeniL)
hucre(LISTE, 0, 14, [[a for a, _ in yeniL]] + [[(x[i] if i < len(x) else '') for _, x in yeniL] for i in range(uz)])
R.append({'repeatCell': {'range': {'sheetId': LISTE, 'startRowIndex': 0, 'endRowIndex': 1, 'startColumnIndex': 14, 'endColumnIndex': 18},
          'cell': {'userEnteredFormat': {'textFormat': {'bold': True}}}, 'fields': 'userEnteredFormat.textFormat'}})

# ARAÇLAR: J Plaka / şase no, K Sınıf (Araç Takip'teki sütunlar; mevcut sütun sırası korunur)
bas(ARACLAR, 9, ['Plaka / şase no', 'Sınıf']); gen(ARACLAR, 9, [120, 100]); nf(ARACLAR, 9, METIN, 200)
R.append({'clearBasicFilter': {'sheetId': ARACLAR}})
R.append({'setBasicFilter': {'filter': {'range': {'sheetId': ARACLAR, 'startRowIndex': 0, 'endRowIndex': 200, 'startColumnIndex': 0, 'endColumnIndex': 11}}}})

ARAC_AD = "=IF({c}2=\"\";\"\";IFERROR(VLOOKUP({c}2;'ARAÇLAR'!$A:$B;2;FALSE);\"Listede yok\"))"
CIFT = "=IF({c}2=\"\";\"\";IFERROR(VLOOKUP({c}2;'ARAÇLAR'!$A:$E;5;FALSE);\"\"))"

# MALZEME TALEPLERİ
S5, SON = 305, 1000
yeni(S5, 'MALZEME TALEPLERİ', 5, SON, 16)
b5 = ['Talep no', 'Tarih', 'Dönem', 'Araç kodu (SAP)', 'Araç', 'Çiftlik', 'Talep türü', 'Parça / malzeme', 'Miktar', 'Birim', 'Açıklama',
      'Talep eden (görev)', 'Talep durumu', 'Kapanış tarihi', 'Bakım kayıt no', 'Not']
bas(S5, 0, b5, (2, 4)); gen(S5, 0, [85, 85, 95, 120, 200, 100, 110, 220, 65, 65, 240, 130, 110, 90, 95, 200])
for c, f in ((0, METIN), (1, TARIH), (3, METIN), (8, SAYI), (13, TARIH), (14, METIN)): nf(S5, c, f, SON)
formul(S5, 2, '=IF(B2="";"";PROPER(TEXT(B2;"mmmm yyyy")))', SON, METIN)
formul(S5, 4, ARAC_AD.format(c='D'), SON)
for c, r in ((5, L('A')), (6, L('O')), (9, L('R')), (11, L('B')), (12, L('P'))): liste(S5, c, r, SON)
R.append({'setBasicFilter': {'filter': {'range': {'sheetId': S5, 'startRowIndex': 0, 'endRowIndex': SON, 'startColumnIndex': 0, 'endColumnIndex': 16}}}})

# BAKIM KAYIT
S6 = 306
yeni(S6, 'BAKIM KAYIT', 6, SON, 17)
b6 = ['Bakım kayıt no', 'Tarih', 'Dönem', 'Araç kodu (SAP)', 'Araç', 'Çiftlik', 'Kayıt türü', 'Bakım türü', 'Motor saati / km', 'Yapılan iş',
      'Değişen parça', 'Firma / atölye', 'Tutar (TL)', 'Belge no', 'Sonraki bakım tarihi', 'Sonraki bakım saati / km', 'Talep no']
bas(S6, 0, b6, (2, 4, 5)); gen(S6, 0, [95, 85, 95, 120, 200, 100, 120, 140, 95, 240, 200, 170, 100, 110, 100, 105, 85])
for c, f in ((0, METIN), (1, TARIH), (3, METIN), (8, SAYI), (12, TL), (13, METIN), (14, TARIH), (15, SAYI), (16, METIN)): nf(S6, c, f, SON)
formul(S6, 2, '=IF(B2="";"";PROPER(TEXT(B2;"mmmm yyyy")))', SON, METIN)
formul(S6, 4, ARAC_AD.format(c='D'), SON)
formul(S6, 5, CIFT.format(c='D'), SON)
liste(S6, 6, L('Q'), SON); liste(S6, 7, L('N'), SON)
R.append({'setBasicFilter': {'filter': {'range': {'sheetId': S6, 'startRowIndex': 0, 'endRowIndex': SON, 'startColumnIndex': 0, 'endColumnIndex': 17}}}})

# BAKIM PLANI: Son yapılan saat/km ve tarih BAKIM KAYIT'tan (aynı araç + bakım türü, en son kayıt)
K = "'BAKIM KAYIT'!"
formul(PLAN, 4, "=IF(OR(A2=\"\";C2=\"\");\"\";IFERROR(1/(1/MAXIFS(%s$I:$I;%s$D:$D;A2;%s$H:$H;C2));\"\"))" % (K, K, K), 400, SAYI)
formul(PLAN, 5, "=IF(OR(A2=\"\";C2=\"\");\"\";IFERROR(1/(1/MAXIFS(%s$B:$B;%s$D:$D;A2;%s$H:$H;C2));\"\"))" % (K, K, K), 400, TARIH)
R.append({'repeatCell': {'range': {'sheetId': PLAN, 'startRowIndex': 0, 'endRowIndex': 1, 'startColumnIndex': 4, 'endColumnIndex': 6},
          'cell': {'userEnteredFormat': {'backgroundColorStyle': {'rgbColor': GRI_B}}}, 'fields': 'userEnteredFormat.backgroundColorStyle'}})

s = json.dumps(R, ensure_ascii=False, separators=(',', ':'))
open('/home/claude/kopya/esk/arac_ek.json', 'w').write(s)
print(len(R), 'istek', len(s), 'karakter')
