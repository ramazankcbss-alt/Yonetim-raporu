"""Bakım Onarım Kayıtları 2027 dosyasına araç sayfalarını ekleyen tek batchUpdate (tr_TR: formüllerde ';').
Kayıtlar sayfasına dokunulmaz (uygulama bu sayfayı başlık adıyla okur)."""
import json, re

ARACLAR = json.load(open('/home/claude/kopya/esk/araclar.json'))  # 2026 GENEL LİSTE + DETAY iş alanı (gerçek veri)
IS_ALANI = {'1605': 'Aslım', '1604': 'Taşağıl', '1613': 'Şekersüt', '1611': 'Tarımsal Alan', '1614': 'Pan-Gev'}
SATIR = 1000
YIL = 2027
AYLAR = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık']
LISTE_SID = 1371077301
KAYIT_SID = 1891955309

def kol(i):
    s = ''; i += 1
    while i:
        i, r = divmod(i - 1, 26); s = chr(65 + r) + s
    return s

def tur(ad):
    a = ad.upper()
    if 'TRAKTÖR' in a: return 'Traktör'
    if 'KAMYON' in a: return 'Kamyon'
    if 'TANKER' in a: return 'Tanker / arazöz'
    if any(k in a for k in ('MANITOU', 'JCB', 'GEHL', 'CATERPILLAR', 'KAZICI', 'YÜKLEYİCİ')): return 'İş makinesi / yükleyici'
    if any(k in a for k in ('PİCK UP', 'FİORİNO', 'CAREVELLE', 'TOURNEO', 'DUSTER', 'MEGANE')): return 'Binek / hafif ticari'
    return ''

def v(x):
    if x is None or x == '': return {}
    if isinstance(x, (int, float)): return {'userEnteredValue': {'numberValue': x}}
    if isinstance(x, str) and x.startswith('='): return {'userEnteredValue': {'formulaValue': x}}
    return {'userEnteredValue': {'stringValue': x}}

YESIL = {'red': 0.239, 'green': 0.478, 'blue': 0.333}
GRI_B = {'red': 0.42, 'green': 0.45, 'blue': 0.44}
GRI = {'red': 0.95, 'green': 0.95, 'blue': 0.95}

R = []
def ekle_sayfa(sid, ad, idx, satir, sutun, donuk_sutun=1):
    R.append({'addSheet': {'properties': {'sheetId': sid, 'title': ad, 'index': idx,
              'gridProperties': {'rowCount': satir, 'columnCount': sutun, 'frozenRowCount': 1, 'frozenColumnCount': donuk_sutun}}}})

def baslik(sid, bas, gri=()):
    R.append({'updateCells': {'start': {'sheetId': sid, 'rowIndex': 0, 'columnIndex': 0}, 'rows': [{'values': [v(b) for b in bas]}], 'fields': 'userEnteredValue'}})
    R.append({'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': 0, 'endRowIndex': 1, 'startColumnIndex': 0, 'endColumnIndex': len(bas)},
              'cell': {'userEnteredFormat': {'backgroundColorStyle': {'rgbColor': YESIL}, 'wrapStrategy': 'WRAP', 'verticalAlignment': 'MIDDLE',
                       'horizontalAlignment': 'CENTER', 'textFormat': {'bold': True, 'fontSize': 9, 'foregroundColorStyle': {'rgbColor': {'red': 1, 'green': 1, 'blue': 1}}}}},
              'fields': 'userEnteredFormat.backgroundColorStyle,userEnteredFormat.wrapStrategy,userEnteredFormat.verticalAlignment,userEnteredFormat.horizontalAlignment,userEnteredFormat.textFormat'}})
    for c in gri:
        R.append({'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': 0, 'endRowIndex': 1, 'startColumnIndex': c, 'endColumnIndex': c + 1},
                  'cell': {'userEnteredFormat': {'backgroundColorStyle': {'rgbColor': GRI_B}}}, 'fields': 'userEnteredFormat.backgroundColorStyle'}})
    R.append({'updateDimensionProperties': {'range': {'sheetId': sid, 'dimension': 'ROWS', 'startIndex': 0, 'endIndex': 1}, 'properties': {'pixelSize': 40}, 'fields': 'pixelSize'}})

def genislik(sid, ws):
    for c, w in enumerate(ws):
        R.append({'updateDimensionProperties': {'range': {'sheetId': sid, 'dimension': 'COLUMNS', 'startIndex': c, 'endIndex': c + 1}, 'properties': {'pixelSize': w}, 'fields': 'pixelSize'}})

def formul(sid, c, f2, son, ilk=1, bicim=None):
    """f2: satır `ilk+1` için formül; aşağı doğru kopyalanır."""
    R.append({'updateCells': {'start': {'sheetId': sid, 'rowIndex': ilk, 'columnIndex': c}, 'rows': [{'values': [v(f2)]}], 'fields': 'userEnteredValue'}})
    R.append({'copyPaste': {'source': {'sheetId': sid, 'startRowIndex': ilk, 'endRowIndex': ilk + 1, 'startColumnIndex': c, 'endColumnIndex': c + 1},
              'destination': {'sheetId': sid, 'startRowIndex': ilk + 1, 'endRowIndex': son, 'startColumnIndex': c, 'endColumnIndex': c + 1}, 'pasteType': 'PASTE_FORMULA'}})
    fmt = {'backgroundColorStyle': {'rgbColor': GRI}}
    if bicim: fmt['numberFormat'] = bicim
    R.append({'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': ilk, 'endRowIndex': son, 'startColumnIndex': c, 'endColumnIndex': c + 1},
              'cell': {'userEnteredFormat': fmt}, 'fields': ','.join('userEnteredFormat.' + k for k in fmt)}})

def bicim(sid, c, nf, son=SATIR, ilk=1):
    R.append({'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': ilk, 'endRowIndex': son, 'startColumnIndex': c, 'endColumnIndex': c + 1},
              'cell': {'userEnteredFormat': {'numberFormat': nf}}, 'fields': 'userEnteredFormat.numberFormat'}})

def liste(sid, c, lk, son=SATIR):
    R.append({'setDataValidation': {'range': {'sheetId': sid, 'startRowIndex': 1, 'endRowIndex': son, 'startColumnIndex': c, 'endColumnIndex': c + 1},
              'rule': {'condition': {'type': 'ONE_OF_RANGE', 'values': [{'userEnteredValue': '=%s' % lk}]}, 'strict': False, 'showCustomUi': True}}})

def filtre(sid, n, son=SATIR):
    R.append({'setBasicFilter': {'filter': {'range': {'sheetId': sid, 'startRowIndex': 0, 'endRowIndex': son, 'startColumnIndex': 0, 'endColumnIndex': n}}}})

TARIH = {'type': 'DATE', 'pattern': 'dd.mm.yyyy'}
METIN = {'type': 'TEXT'}
SAYI = {'type': 'NUMBER', 'pattern': '#,##0.##'}
TL = {'type': 'CURRENCY', 'pattern': '#,##0.00 ₺'}

# ---- Listeler'e yeni sütunlar (H..N); mevcut A..G değişmez
LST = [('Tür', ['Traktör', 'Kamyon', 'İş makinesi / yükleyici', 'Binek / hafif ticari', 'Tanker / arazöz']),
       ('Mülkiyet', ['Özmal', 'Kiralık']),
       ('Araç durumu', ['Aktif', 'Serviste', 'Pasif', 'Satıldı / iade']),
       ('İş alanı', list(IS_ALANI.keys())),
       ('İş alanı çiftliği', [IS_ALANI[k] for k in IS_ALANI]),
       ('Tanım', ['TAŞIT TAMİR BAKIM ONARIM GİDERLERİ', 'TAŞIT AKARYAKIT GİDERLERİ', 'ARAÇ KİRA GİDERLERİ', 'TAŞIT ZORUNLU MUAYENE GİDERLERİ']),
       ('Bakım türü', ['Motor yağı', 'Hava filtresi', 'Yakıt filtresi', 'Hidrolik yağı', 'Gresleme', 'Radyatör / antifriz', 'Genel periyodik bakım'])]
uz = max(len(x) for _, x in LST)
rows = [{'values': [v(a) for a, _ in LST]}] + [{'values': [v(x[i] if i < len(x) else '') for _, x in LST]} for i in range(uz)]
R.append({'updateCells': {'start': {'sheetId': LISTE_SID, 'rowIndex': 0, 'columnIndex': 7}, 'rows': rows, 'fields': 'userEnteredValue'}})
R.append({'repeatCell': {'range': {'sheetId': LISTE_SID, 'startRowIndex': 0, 'endRowIndex': 1, 'startColumnIndex': 7, 'endColumnIndex': 7 + len(LST)},
          'cell': {'userEnteredFormat': {'textFormat': {'bold': True}}}, 'fields': 'userEnteredFormat.textFormat'}})
LK = {a: "Listeler!$%s$2:$%s$40" % (kol(7 + i), kol(7 + i)) for i, (a, _) in enumerate(LST)}
LK['Çiftlik'] = 'Listeler!$A$2:$A$40'

# ---- ARAÇLAR
S1 = 301
ekle_sayfa(S1, 'ARAÇLAR', 3, 200, 9)
b1 = ['Araç kodu (SAP)', 'Araç', 'Tür', 'Mülkiyet', 'Çiftlik', 'Model yılı', 'Güncel çalışma saati / km', 'Araç durumu', 'Not']
baslik(S1, b1); genislik(S1, [120, 230, 150, 85, 110, 75, 110, 100, 260])
veri = []
for kod, ad, ia in ARACLAR:
    veri.append({'values': [v(kod), v(ad), v(tur(ad)), v('Kiralık' if 'KİRALIK' in ad.upper() else ('Özmal' if ad else '')), v(IS_ALANI.get(ia, '')), {}, {}, {}, {}]})
R.append({'updateCells': {'start': {'sheetId': S1, 'rowIndex': 1, 'columnIndex': 0}, 'rows': veri, 'fields': 'userEnteredValue'}})
bicim(S1, 0, METIN, 200); bicim(S1, 6, SAYI, 200)
for c, a in ((2, 'Tür'), (3, 'Mülkiyet'), (4, 'Çiftlik'), (7, 'Araç durumu')):
    liste(S1, c, LK[a], 200)
filtre(S1, 9, 200)

# ---- ARAÇ MASRAFLARI (SAP satırları; yıl boyu tek sayfa)
S2 = 302
ekle_sayfa(S2, 'ARAÇ MASRAFLARI', 4, SATIR, 15)
b2 = ['Belge tarihi', 'Dönem', 'Araç kodu (SAP)', 'Araç', 'Çiftlik', 'Ana hesap', 'Tanım', 'Satıcı adı', 'Belge numarası', 'Referans',
      'İş alanı', 'Matrah', 'KDV dahil tutar', 'Metin', 'Bakım kayıt no']
baslik(S2, b2, (1, 3, 4)); genislik(S2, [90, 100, 120, 200, 100, 95, 230, 210, 110, 150, 65, 100, 110, 260, 95])
bicim(S2, 0, TARIH); bicim(S2, 2, METIN); bicim(S2, 5, METIN); bicim(S2, 8, METIN); bicim(S2, 9, METIN); bicim(S2, 10, METIN)
bicim(S2, 11, TL); bicim(S2, 12, TL); bicim(S2, 14, METIN)
formul(S2, 1, '=IF(A2="";"";PROPER(TEXT(A2;"mmmm yyyy")))', SATIR, bicim=METIN)
formul(S2, 3, "=IF(C2=\"\";\"\";IFERROR(VLOOKUP(C2;'ARAÇLAR'!$A:$B;2;FALSE);\"Listede yok\"))", SATIR)
formul(S2, 4, "=IF(AND(C2=\"\";K2=\"\");\"\";IFERROR(VLOOKUP(K2&\"\";Listeler!$K$2:$L$40;2;FALSE);IFERROR(VLOOKUP(C2;'ARAÇLAR'!$A:$E;5;FALSE);\"\")))", SATIR)
liste(S2, 6, LK['Tanım']); liste(S2, 10, LK['İş alanı'])
filtre(S2, 15)

# ---- BAKIM PLANI
S3 = 303
ekle_sayfa(S3, 'BAKIM PLANI', 5, 400, 10)
b3 = ['Araç kodu (SAP)', 'Araç', 'Bakım türü', 'Periyot (saat / km)', 'Son yapılan (saat / km)', 'Son yapılan tarih',
      'Güncel saat / km', 'Sonraki bakım (saat / km)', 'Kalan (saat / km)', 'Uyarı']
baslik(S3, b3, (1, 6, 7, 8, 9)); genislik(S3, [120, 210, 150, 95, 105, 95, 95, 105, 90, 150])
bicim(S3, 0, METIN, 400); bicim(S3, 3, SAYI, 400); bicim(S3, 4, SAYI, 400); bicim(S3, 5, TARIH, 400)
formul(S3, 1, "=IF(A2=\"\";\"\";IFERROR(VLOOKUP(A2;'ARAÇLAR'!$A:$B;2;FALSE);\"Listede yok\"))", 400)
formul(S3, 6, "=IF(A2=\"\";\"\";IFERROR(VLOOKUP(A2;'ARAÇLAR'!$A:$G;7;FALSE)&\"\";\"\"))", 400, bicim=SAYI)
formul(S3, 7, '=IF(OR(D2="";E2="");"";E2+D2)', 400, bicim=SAYI)
formul(S3, 8, '=IF(OR(H2="";G2="");"";H2-G2)', 400, bicim=SAYI)
formul(S3, 9, '=IF(I2="";"";IF(I2<=0;"Bakım zamanı geçti";IF(I2<=D2*0,1;"Bakım yaklaşıyor";"Normal")))', 400)
liste(S3, 2, LK['Bakım türü'], 400)
filtre(S3, 10, 400)
R.append({'addConditionalFormatRule': {'index': 0, 'rule': {'ranges': [{'sheetId': S3, 'startRowIndex': 1, 'endRowIndex': 400, 'startColumnIndex': 9, 'endColumnIndex': 10}],
          'booleanRule': {'condition': {'type': 'TEXT_EQ', 'values': [{'userEnteredValue': 'Bakım zamanı geçti'}]},
                          'format': {'backgroundColorStyle': {'rgbColor': {'red': 0.96, 'green': 0.8, 'blue': 0.8}}, 'textFormat': {'bold': True}}}}}})
R.append({'addConditionalFormatRule': {'index': 1, 'rule': {'ranges': [{'sheetId': S3, 'startRowIndex': 1, 'endRowIndex': 400, 'startColumnIndex': 9, 'endColumnIndex': 10}],
          'booleanRule': {'condition': {'type': 'TEXT_EQ', 'values': [{'userEnteredValue': 'Bakım yaklaşıyor'}]},
                          'format': {'backgroundColorStyle': {'rgbColor': {'red': 1, 'green': 0.95, 'blue': 0.8}}}}}}})

# ---- ARAÇ ÖZETİ (eski GENEL LİSTE: araç × ay; matrah ve KDV dahil)
S4 = 304
SON4 = 204
ekle_sayfa(S4, 'ARAÇ ÖZETİ', 6, SON4, 3 + 26, donuk_sutun=2)
b4 = ['Araç kodu (SAP)', 'Araç', 'Çiftlik']
for a in AYLAR: b4 += ['%s %d matrah' % (a, YIL), '%s %d KDV dahil' % (a, YIL)]
b4 += ['Toplam matrah', 'Toplam KDV dahil']
baslik(S4, b4); genislik(S4, [120, 220, 100] + [95] * 26)
R.append({'updateCells': {'start': {'sheetId': S4, 'rowIndex': 1, 'columnIndex': 0},
          'rows': [{'values': [v('GENEL TOPLAM')]}, {'values': [v('ARAÇ LİSTESİNDE OLMAYAN')]}], 'fields': 'userEnteredValue'}})
M = "'ARAÇ MASRAFLARI'!"
for i in range(12):
    ay = 'DATE(%d;%d;1)' % (YIL, i + 1)
    kosul = '%s$A:$A;">="&%s;%s$A:$A;"<="&EOMONTH(%s;0)' % (M, ay, M, ay)
    for j, k in enumerate(('L', 'M')):
        c = 3 + 2 * i + j
        L = kol(c)
        R.append({'updateCells': {'start': {'sheetId': S4, 'rowIndex': 1, 'columnIndex': c}, 'rows': [
            {'values': [v('=SUMIFS(%s$%s:$%s;%s)' % (M, k, k, kosul))]},
            {'values': [v('=%s2-SUM(%s4:%s%d)' % (L, L, L, SON4))]}], 'fields': 'userEnteredValue'}})
        formul(S4, c, '=IF($A4="";"";SUMIFS(%s$%s:$%s;%s$C:$C;$A4;%s))' % (M, k, k, M, kosul), SON4, ilk=3, bicim=TL)
for j in range(2):
    c = 27 + j
    toplam = '+'.join('%s{r}' % kol(3 + 2 * i + j) for i in range(12))
    R.append({'updateCells': {'start': {'sheetId': S4, 'rowIndex': 1, 'columnIndex': c}, 'rows': [
        {'values': [v('=' + toplam.format(r=2))]}, {'values': [v('=' + toplam.format(r=3))]}], 'fields': 'userEnteredValue'}})
    formul(S4, c, '=IF($A4="";"";%s)' % toplam.format(r=4), SON4, ilk=3, bicim=TL)
formul(S4, 0, "=IF('ARAÇLAR'!A2=\"\";\"\";'ARAÇLAR'!A2)", SON4, ilk=3)
formul(S4, 1, "=IF('ARAÇLAR'!A2=\"\";\"\";'ARAÇLAR'!B2)", SON4, ilk=3)
formul(S4, 2, "=IF('ARAÇLAR'!A2=\"\";\"\";'ARAÇLAR'!E2)", SON4, ilk=3)
R.append({'repeatCell': {'range': {'sheetId': S4, 'startRowIndex': 1, 'endRowIndex': 3, 'startColumnIndex': 0, 'endColumnIndex': 29},
          'cell': {'userEnteredFormat': {'textFormat': {'bold': True}, 'numberFormat': TL, 'backgroundColorStyle': {'rgbColor': {'red': 0.88, 'green': 0.94, 'blue': 0.9}}}},
          'fields': 'userEnteredFormat.textFormat,userEnteredFormat.numberFormat,userEnteredFormat.backgroundColorStyle'}})
R.append({'updateSheetProperties': {'properties': {'sheetId': S4, 'gridProperties': {'frozenRowCount': 3}}, 'fields': 'gridProperties.frozenRowCount'}})

# ---- Kayıtlar: Makine / ekipman sütununa araç listesinden seçim (başka değer de yazılabilir; sütun değişmez)
R.append({'setDataValidation': {'range': {'sheetId': KAYIT_SID, 'startRowIndex': 1, 'endRowIndex': 1000, 'startColumnIndex': 4, 'endColumnIndex': 5},
          'rule': {'condition': {'type': 'ONE_OF_RANGE', 'values': [{'userEnteredValue': "='ARAÇLAR'!$B$2:$B$200"}]}, 'strict': False, 'showCustomUi': True}}})

s = json.dumps(R, ensure_ascii=False, separators=(',', ':'))
open('/home/claude/kopya/esk/arac_istek.json', 'w').write(s)
print(len(R), 'istek', len(s), 'karakter')
