"""2027 TAŞAĞIL - ESK BESİ TAKİBİ dosyasının kurulum istekleri (Sheets API, tr_TR: formüllerde ';')."""
import json

YIL = 2027
SATIR = 1000  # veri sayfalarında formüllerin hazır olduğu son satır

# (sayfa, sheetId, [(başlık, tür, formül-satır-2 ya da None, genişlik)])
#   tür: t=tarih, s=sayı, m=metin, k=kimlik(metin biçimi), f=formül
D = '=IF(A{r}="";"";PROPER(TEXT(A{r};"mmmm yyyy")))'
SAYFALAR = [
    ('HAYVAN GELİŞ', 101, [
        ('TARİH', 't', None, 95), ('DÖNEM', 'f', D, 105), ('PARTİ NO', 'm', None, 80), ('BİLET NO', 'k', None, 80),
        ('ÖN PLAKA', 'k', None, 95), ('ARKA PLAKA', 'k', None, 95), ('İLK TARTIM', 's', None, 90), ('SON TARTIM', 's', None, 90),
        ('ÇİFT. KANTAR NET', 'f', '=IF(OR(G{r}="";H{r}="");"";G{r}-H{r})', 95), ('TAŞAĞIL ADET', 's', None, 75),
        ('İŞLETME ORTALAMA KG', 'f', '=IF(OR(I{r}="";N(J{r})=0);"";I{r}/J{r})', 95), ('LİMAN ADET', 's', None, 70),
        ('LİMAN CANLI SEVK AĞIRLIĞI', 's', None, 100), ('LİMAN ORTALAMA KG', 'f', '=IF(OR(M{r}="";N(L{r})=0);"";M{r}/L{r})', 90),
        ('FİRE', 'f', '=IF(OR(I{r}="";M{r}="");"";I{r}-M{r})', 80), ('LİMANDAN EKSİK GELEN', 's', None, 85), ('ÖLÜ / KESİM', 's', None, 70),
        ('TESLİM EDİLEN PADOK NO', 'm', None, 110), ('ŞOFÖR ADI', 'm', None, 130), ('AÇIKLAMA', 'm', None, 220)]),
    ('PARTİ İCMALİ', 102, [
        ('ÇİFTLİĞE GELİŞ TARİHİ', 't', None, 105), ('PARTİ NO', 'm', None, 80), ('İCMAL', 's', None, 80),
        ('TAŞAĞIL ÇİFTLİĞİ', 'f', "=IF(B{r}=\"\";\"\";SUMIF('HAYVAN GELİŞ'!$C:$C;B{r};'HAYVAN GELİŞ'!$J:$J))", 95),
        ('ESK LİMAN SAYISI', 'f', "=IF(B{r}=\"\";\"\";SUMIF('HAYVAN GELİŞ'!$C:$C;B{r};'HAYVAN GELİŞ'!$L:$L))", 95),
        ('FAZLA GELEN HAYVAN SAYISI', 's', None, 100), ('EKSİK HAYVAN SAYISI', 's', None, 90), ('LİMAN NAKLİYEDE ÖLEN', 's', None, 95),
        ('AÇIKLAMA', 'm', None, 260)]),
    ('KESİM', 103, [
        ('TARİH', 't', None, 95), ('DÖNEM', 'f', D, 105), ('KARTELA', 'k', None, 80), ('PLAKA', 'k', None, 95),
        ('KESİLEN HAYVAN SAYISI', 's', None, 90), ('KESİM NEDENİ', 'm', None, 100), ('CANLI AĞIRLIK', 's', None, 90),
        ('ORT. CANLI AĞIRLIK', 'f', '=IF(OR(G{r}="";N(E{r})=0);"";G{r}/E{r})', 90), ('KESİM YERİ', 'm', None, 130),
        ('İRSALİYE NO', 'k', None, 120), ('ŞÖFÖR', 'm', None, 130), ('AÇIKLAMA', 'm', None, 240)]),
    ('ÖLÜM', 104, [
        ('TARİH', 't', None, 95), ('DÖNEM', 'f', D, 105), ('KANTAR FİŞİ', 'k', None, 85), ('KULAK KÜPESİ', 'k', None, 110),
        ('CANLI AĞIRLIK', 's', None, 85), ('ÖLÜM YERİ', 'm', None, 200), ('ÖLÜM NEDENİ / OTOPSİ SONUCU', 'm', None, 260),
        ('MALİYET RAPORUNA EKLENEN', 'm', None, 150), ('AÇIKLAMA', 'm', None, 240)]),
    ('GÜNLÜK BAKIM', 105, None),  # aşağıda özel kurulur
    ('YEM GİRİŞİ', 106, [
        ('TARİH', 't', None, 95), ('DÖNEM', 'f', D, 105), ('TAŞAĞIL KARTELA', 'k', None, 85), ('PLAKA', 'k', None, 95),
        ('ÜRÜN', 'm', None, 220), ('TAŞAĞIL TONAJ', 's', None, 90), ('ÇUMRA ŞEKER TONAJ', 's', None, 90), ('TARIM KREDİ TONAJ', 's', None, 90),
        ('TARIM KREDİ İRSALİYE', 'k', None, 140), ('BİRİNCİ YEM İRSALİYE', 'k', None, 140), ('FİRMA / GELDİĞİ YER', 'm', None, 190),
        ('ŞÖFÖR', 'm', None, 130), ('AÇIKLAMA', 'm', None, 200)]),
    ('KABA YEM GİRİŞİ', 107, [
        ('TARİH', 't', None, 95), ('DÖNEM', 'f', D, 105), ('TAŞAĞIL KARTELA', 'k', None, 85), ('ARAÇ / PLAKA', 'k', None, 95),
        ('ÜRÜN ADI', 'm', None, 180), ('TAŞAĞIL TONAJ / KG', 's', None, 95), ('ÇİFTLİK TONAJ / KG', 's', None, 95),
        ('GELDİĞİ YER', 'm', None, 110), ('BALYA ADET', 's', None, 70), ('ŞÖFÖR', 'm', None, 130), ('AÇIKLAMA', 'm', None, 200)]),
    ('SAP BALYASI TÜKETİMİ', 108, [
        ('TARİH', 't', None, 95), ('DÖNEM', 'f', D, 105), ('TAŞAĞIL KARTELA', 'k', None, 85), ('ARAÇ', 'm', None, 90),
        ('NET TONAJ / KG', 's', None, 95), ('BALYA ADET', 's', None, 70), ('AÇIKLAMA', 'm', None, 240)]),
    ('GÜBRE ÇIKIŞI', 109, [
        ('TARİH', 't', None, 95), ('DÖNEM', 'f', D, 105), ('KARTELA NO', 'k', None, 85), ('PLAKA', 'k', None, 95),
        ('ÜRÜN ADI', 'm', None, 140), ('ÜRÜN TONAJI', 's', None, 90), ('GELDİĞİ YER', 'm', None, 100), ('GİTTİĞİ YER', 'm', None, 130),
        ('AÇIKLAMA', 'm', None, 220)]),
]

# Listeler: başlığı veri sayfalarındaki başlıkla birebir aynı (menü ve açılır liste bu adla eşleşir); değerler ESK dosyalarındaki gerçek kayıtlardan.
LISTELER = [
    ('KESİM NEDENİ', ['BESİ SONU', 'ACİL']),
    ('KESİM YERİ', ['PANAGRO', 'AKŞEKER ET', 'YILET', 'LADİK YILET', 'KONET', 'KAYSERİ BAKANLAR', 'AFYON POSTALCI']),
    ('ÖLÜM YERİ', ['AHIRDA / PADOKTA', 'LİMAN SEVKİYATINDA (NAKLİYEDE)', 'KESİME SEVK SIRASINDA (ARAÇTA)', 'KESİMHANEDE', 'KAZA']),
    ('MALİYET RAPORUNA EKLENEN', ['MALİYETE YANSITILAN', 'MALİYETE YANSITILMAYAN']),
    ('ÜRÜN', ['BESİ YEMİ', 'SIĞIR BESİ YEMİ', 'SIĞIR BESİ YEMİ BİTİRME (DÖKME PELET)', 'BESİ BİTİRME YEMİ PELET', 'ARPA FLAKE',
              'ARPA EZMESİ', 'ARPA TAHIL YEMİ (TOZ)', 'SODA', 'CO3LA - UZUN ETKİLİ KARBONATLAR']),
    ('FİRMA / GELDİĞİ YER', ['ÇUMRA YEM FABRİKASI', 'TARIM KREDİ', 'KÜTAHYA TARIM KREDİ KOP.', 'ÇUMRA ŞEKER', 'ÇUMRA ŞEKER TOPRAK TARIM',
                             'TOPRAK TARIM', 'NORM HAYVAN SAĞ. HİZ. A.Ş.', 'MAKROVİT']),
    ('ÜRÜN ADI', ['MISIR BALYASI', 'BUĞDAY BALYASI', 'SAP BALYASI', 'BOZUK SAP BALYASI', 'ÇÜRÜK SAP BALYASI', 'YONCA BALYASI',
                  'OTLU YONCA', 'FİG', 'KARIŞIK SAP', "4'LÜ KARIŞIM", 'KARIŞIK OT', 'HAYVAN GÜBRESİ', 'CÜRUF']),
    ('GELDİĞİ YER', ['ŞEKER SÜT', 'ASLIM', 'TAŞAĞIL', 'MERA']),
    ('GİTTİĞİ YER', ['ÇİFTLİK İÇİ', 'KONYA BİYOGAZ']),
    ('ARAÇ', ['MANITOU', 'SAL']),
]

def kol(i):
    s = ''
    i += 1
    while i:
        i, r = divmod(i - 1, 26)
        s = chr(65 + r) + s
    return s

YESIL = {'red': 0.239, 'green': 0.478, 'blue': 0.333}
GRI = {'red': 0.42, 'green': 0.45, 'blue': 0.44}

def baslik_bicim(sid, n, gri_kol):
    r = [{'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': 0, 'endRowIndex': 1, 'startColumnIndex': 0, 'endColumnIndex': n},
          'cell': {'userEnteredFormat': {'backgroundColorStyle': {'rgbColor': YESIL}, 'wrapStrategy': 'WRAP', 'verticalAlignment': 'MIDDLE',
                   'horizontalAlignment': 'CENTER', 'textFormat': {'bold': True, 'fontSize': 9, 'foregroundColorStyle': {'rgbColor': {'red': 1, 'green': 1, 'blue': 1}}}}},
          'fields': 'userEnteredFormat(backgroundColorStyle,wrapStrategy,verticalAlignment,horizontalAlignment,textFormat)'}}]
    for c in gri_kol:
        r.append({'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': 0, 'endRowIndex': 1, 'startColumnIndex': c, 'endColumnIndex': c + 1},
                  'cell': {'userEnteredFormat': {'backgroundColorStyle': {'rgbColor': GRI}}}, 'fields': 'userEnteredFormat.backgroundColorStyle'}})
    r.append({'updateDimensionProperties': {'range': {'sheetId': sid, 'dimension': 'ROWS', 'startIndex': 0, 'endIndex': 1},
              'properties': {'pixelSize': 42}, 'fields': 'pixelSize'}})
    return r

def bicim(sid, c, tur, son=SATIR):
    rng = {'sheetId': sid, 'startRowIndex': 1, 'endRowIndex': son, 'startColumnIndex': c, 'endColumnIndex': c + 1}
    nf = {'t': {'type': 'DATE', 'pattern': 'dd.mm.yyyy'}, 's': {'type': 'NUMBER', 'pattern': '#,##0.##'}, 'k': {'type': 'TEXT'},
          'm': {'type': 'TEXT'}}.get(tur)
    if not nf: return []
    return [{'repeatCell': {'range': rng, 'cell': {'userEnteredFormat': {'numberFormat': nf}}, 'fields': 'userEnteredFormat.numberFormat'}}]

def uret():
    yapi, degerler = [], []
    yapi.append({'updateSpreadsheetProperties': {'properties': {'timeZone': 'Europe/Istanbul'}, 'fields': 'timeZone'}})
    yapi.append({'updateSheetProperties': {'properties': {'sheetId': 0, 'title': 'Açıklama', 'gridProperties': {'hideGridlines': True}},
                 'fields': 'title,gridProperties.hideGridlines'}})
    for i, (ad, sid, kolon) in enumerate(SAYFALAR):
        kolon_say = len(kolon) if kolon else 11
        yapi.append({'addSheet': {'properties': {'sheetId': sid, 'title': ad, 'index': i + 1,
                     'gridProperties': {'rowCount': SATIR if ad != 'GÜNLÜK BAKIM' else 380, 'columnCount': kolon_say, 'frozenRowCount': 1, 'frozenColumnCount': 1}}}})
    lsid = 120
    yapi.append({'addSheet': {'properties': {'sheetId': lsid, 'title': 'Listeler', 'index': len(SAYFALAR) + 1,
                 'gridProperties': {'rowCount': 40, 'columnCount': len(LISTELER), 'frozenRowCount': 1}}}})
    # veri sayfaları
    liste_kol = {ad: i for i, (ad, _) in enumerate(LISTELER)}
    for ad, sid, kolon in SAYFALAR:
        if not kolon: continue
        n = len(kolon)
        bas = [k[0] for k in kolon]
        r2 = [(k[2].format(r=2) if k[2] else None) for k in kolon]
        degerler.append(("'%s'!A1:%s1" % (ad, kol(n - 1)), [bas]))
        gri = [i for i, k in enumerate(kolon) if k[1] == 'f']
        yapi += baslik_bicim(sid, n, gri)
        for c, k in enumerate(kolon):
            yapi += bicim(sid, c, k[1])
            yapi.append({'updateDimensionProperties': {'range': {'sheetId': sid, 'dimension': 'COLUMNS', 'startIndex': c, 'endIndex': c + 1},
                         'properties': {'pixelSize': k[3]}, 'fields': 'pixelSize'}})
            if k[2]:
                degerler.append(("'%s'!%s2" % (ad, kol(c)), [[r2[c]]]))
                yapi.append({'copyPaste': {'source': {'sheetId': sid, 'startRowIndex': 1, 'endRowIndex': 2, 'startColumnIndex': c, 'endColumnIndex': c + 1},
                             'destination': {'sheetId': sid, 'startRowIndex': 2, 'endRowIndex': SATIR, 'startColumnIndex': c, 'endColumnIndex': c + 1},
                             'pasteType': 'PASTE_FORMULA'}})
                yapi.append({'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': 1, 'endRowIndex': SATIR, 'startColumnIndex': c, 'endColumnIndex': c + 1},
                             'cell': {'userEnteredFormat': {'backgroundColorStyle': {'rgbColor': {'red': 0.95, 'green': 0.95, 'blue': 0.95}},
                                      'numberFormat': {'type': 'NUMBER', 'pattern': '#,##0.##'} if bas[c] != 'DÖNEM' else {'type': 'TEXT'}}},
                             'fields': 'userEnteredFormat(backgroundColorStyle,numberFormat)'}})
            if k[0] in liste_kol and k[1] == 'm':
                L = liste_kol[k[0]]
                yapi.append({'setDataValidation': {'range': {'sheetId': sid, 'startRowIndex': 1, 'endRowIndex': SATIR, 'startColumnIndex': c, 'endColumnIndex': c + 1},
                             'rule': {'condition': {'type': 'ONE_OF_RANGE', 'values': [{'userEnteredValue': "=Listeler!$%s$2:$%s$40" % (kol(L), kol(L))}]},
                                      'strict': False, 'showCustomUi': True}}})
        yapi.append({'setBasicFilter': {'filter': {'range': {'sheetId': sid, 'startRowIndex': 0, 'endRowIndex': SATIR, 'startColumnIndex': 0, 'endColumnIndex': n}}}})
    # GÜNLÜK BAKIM (maliyet tablosu; yıl boyu tek sayfa, gün gün)
    sid = 105
    gb = [('TARİH', 95), ('DÖNEM', 105), ('GELEN HAYVAN SAYISI (BAŞ)', 90), ('KESİLEN HAYVAN SAYISI PANAGRO (BAŞ)', 105),
          ('KESİME SEVK EDİLİP YOLDA ÖLEN', 95), ('KESİLEN HAYVAN SAYISI DİĞER KESİMHANE (BAŞ)', 115), ('PADOKTA ÖLEN HAYVAN SAYISI (BAŞ)', 100),
          ('AHIRDA KALAN (BAKILAN) HAYVAN SAYISI', 110), ('BAKIM BİRİM FİYATI (₺ / BAŞ / GÜN)', 105), ('UYGULANAN BİRİM FİYAT', 95),
          ('GÜNLÜK TOPLAM BAKIM GİDERİ', 125)]
    degerler.append(("'GÜNLÜK BAKIM'!A1:K1", [[b for b, _ in gb]]))
    yapi += baslik_bicim(sid, 11, [1, 2, 3, 4, 5, 6, 7, 9, 10])
    for c, (_, w) in enumerate(gb):
        yapi.append({'updateDimensionProperties': {'range': {'sheetId': sid, 'dimension': 'COLUMNS', 'startIndex': c, 'endIndex': c + 1},
                     'properties': {'pixelSize': w}, 'fields': 'pixelSize'}})
    son = 2 + 365  # satır 2 açılış (devir), 3..367 = 01.01–31.12
    degerler.append(("'GÜNLÜK BAKIM'!A2:K2", [['=DATE(%d;1;1)-1' % YIL, 'AÇILIŞ (DEVİR)', '', '', '', '', '', '', '', '=IF(I2="";"";I2)', '']]))
    f3 = ['=A2+1', D.format(r=3),
          "=SUMIF('HAYVAN GELİŞ'!$A:$A;A3;'HAYVAN GELİŞ'!$J:$J)",
          '=SUMIFS(KESİM!$E:$E;KESİM!$A:$A;A3;KESİM!$I:$I;"PANAGRO*")',
          '=COUNTIFS(ÖLÜM!$A:$A;A3;ÖLÜM!$F:$F;"KESİME SEVK*")',
          '=SUMIF(KESİM!$A:$A;A3;KESİM!$E:$E)-D3',
          '=COUNTIFS(ÖLÜM!$A:$A;A3;ÖLÜM!$F:$F;"AHIRDA*")',
          '=IF(H2="";"";H2+C3-D3-E3-F3-G3)', None,
          '=IF(I3<>"";I3;J2)', '=IF(OR(H3="";J3="");"";H3*J3)']
    for c, f in enumerate(f3):
        if f is None: continue
        degerler.append(("'GÜNLÜK BAKIM'!%s3" % kol(c), [[f]]))
        yapi.append({'copyPaste': {'source': {'sheetId': sid, 'startRowIndex': 2, 'endRowIndex': 3, 'startColumnIndex': c, 'endColumnIndex': c + 1},
                     'destination': {'sheetId': sid, 'startRowIndex': 3, 'endRowIndex': son, 'startColumnIndex': c, 'endColumnIndex': c + 1},
                     'pasteType': 'PASTE_FORMULA'}})
    for c, nf in [(0, {'type': 'DATE', 'pattern': 'dd.mm.yyyy'}), (1, {'type': 'TEXT'})] + [(c, {'type': 'NUMBER', 'pattern': '#,##0'}) for c in range(2, 8)] + \
                 [(8, {'type': 'CURRENCY', 'pattern': '#,##0.00 ₺'}), (9, {'type': 'CURRENCY', 'pattern': '#,##0.00 ₺'}), (10, {'type': 'CURRENCY', 'pattern': '#,##0.00 ₺'})]:
        yapi.append({'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': 1, 'endRowIndex': son, 'startColumnIndex': c, 'endColumnIndex': c + 1},
                     'cell': {'userEnteredFormat': {'numberFormat': nf, 'backgroundColorStyle': {'rgbColor': {'red': 0.95, 'green': 0.95, 'blue': 0.95}
                              if c not in (8,) else {'red': 1, 'green': 1, 'blue': 1}}}},
                     'fields': 'userEnteredFormat(numberFormat,backgroundColorStyle)'}})
    # açılış satırı: devir sayısı (H2) ve birim fiyat (I2) elle girilir
    yapi.append({'repeatCell': {'range': {'sheetId': sid, 'startRowIndex': 1, 'endRowIndex': 2, 'startColumnIndex': 0, 'endColumnIndex': 11},
                 'cell': {'userEnteredFormat': {'backgroundColorStyle': {'rgbColor': {'red': 1, 'green': 0.95, 'blue': 0.8}}, 'textFormat': {'bold': True}}},
                 'fields': 'userEnteredFormat(backgroundColorStyle,textFormat)'}})
    yapi.append({'setBasicFilter': {'filter': {'range': {'sheetId': sid, 'startRowIndex': 0, 'endRowIndex': son, 'startColumnIndex': 0, 'endColumnIndex': 11}}}})
    # ÖZET (aylık)
    ozs = 110
    yapi.append({'addSheet': {'properties': {'sheetId': ozs, 'title': 'ÖZET', 'index': 1, 'gridProperties': {'rowCount': 20, 'columnCount': 14, 'frozenRowCount': 1, 'frozenColumnCount': 1}}}})
    oz = [('AY', 105), ('GELEN HAYVAN (BAŞ)', 90), ('KESİLEN – BESİ SONU (BAŞ)', 95), ('KESİLEN – ACİL (BAŞ)', 90), ('KESİM SEFER SAYISI', 80),
          ('ÖLEN HAYVAN (BAŞ)', 80), ('AY SONU AHIRDA KALAN (BAŞ)', 100), ('GELEN YEM (KG)', 100), ('GELEN KABA YEM (KG)', 100),
          ('SAP BALYASI TÜKETİMİ (KG)', 105), ('GÜBRE ÇIKIŞI (KG)', 100), ('BAKILAN HAYVAN-GÜN', 105), ('BAKIM GİDERİ (₺)', 125)]
    degerler.append(("'ÖZET'!A1:M1", [[b for b, _ in oz]]))
    yapi += baslik_bicim(ozs, 13, [])
    for c, (_, w) in enumerate(oz):
        yapi.append({'updateDimensionProperties': {'range': {'sheetId': ozs, 'dimension': 'COLUMNS', 'startIndex': c, 'endIndex': c + 1},
                     'properties': {'pixelSize': w}, 'fields': 'pixelSize'}})
    def ay(r):
        a = '$A%d' % r
        e = 'EOMONTH(%s;0)' % a
        def s(say, tar, deg, ek=''):
            return "SUMIFS(%s;%s;\">=\"&%s;%s;\"<=\"&%s%s)" % (deg, tar, a, tar, e, ek)
        return ['=DATE(%d;%d;1)' % (YIL, r - 1),
                '=' + s('', "'HAYVAN GELİŞ'!$A:$A", "'HAYVAN GELİŞ'!$J:$J"),
                '=' + s('', 'KESİM!$A:$A', 'KESİM!$E:$E', ';KESİM!$F:$F;"BESİ SONU"'),
                '=' + s('', 'KESİM!$A:$A', 'KESİM!$E:$E', ';KESİM!$F:$F;"ACİL*"'),
                '=COUNTIFS(KESİM!$A:$A;">="&%s;KESİM!$A:$A;"<="&%s)' % (a, e),
                '=COUNTIFS(ÖLÜM!$A:$A;">="&%s;ÖLÜM!$A:$A;"<="&%s)' % (a, e),
                "=IFERROR(VLOOKUP(%s;'GÜNLÜK BAKIM'!$A$3:$H$367;8;FALSE);\"\")" % e,
                '=' + s('', "'YEM GİRİŞİ'!$A:$A", "'YEM GİRİŞİ'!$F:$F"),
                '=' + s('', "'KABA YEM GİRİŞİ'!$A:$A", "'KABA YEM GİRİŞİ'!$F:$F"),
                '=' + s('', "'SAP BALYASI TÜKETİMİ'!$A:$A", "'SAP BALYASI TÜKETİMİ'!$E:$E"),
                '=' + s('', "'GÜBRE ÇIKIŞI'!$A:$A", "'GÜBRE ÇIKIŞI'!$F:$F"),
                '=' + s('', "'GÜNLÜK BAKIM'!$A$3:$A$367", "'GÜNLÜK BAKIM'!$H$3:$H$367"),
                '=' + s('', "'GÜNLÜK BAKIM'!$A$3:$A$367", "'GÜNLÜK BAKIM'!$K$3:$K$367")]
    rows = [ay(r) for r in range(2, 14)]
    rows.append(['YIL TOPLAMI'] + ['=SUM(%s2:%s13)' % (kol(c), kol(c)) for c in range(1, 6)] + ['=G13'] +
                ['=SUM(%s2:%s13)' % (kol(c), kol(c)) for c in range(7, 13)])
    degerler.append(("'ÖZET'!A2:M14", rows))
    yapi.append({'repeatCell': {'range': {'sheetId': ozs, 'startRowIndex': 1, 'endRowIndex': 13, 'startColumnIndex': 0, 'endColumnIndex': 1},
                 'cell': {'userEnteredFormat': {'numberFormat': {'type': 'DATE', 'pattern': 'mmmm yyyy'}, 'textFormat': {'bold': True}}},
                 'fields': 'userEnteredFormat(numberFormat,textFormat)'}})
    yapi.append({'repeatCell': {'range': {'sheetId': ozs, 'startRowIndex': 1, 'endRowIndex': 14, 'startColumnIndex': 1, 'endColumnIndex': 12},
                 'cell': {'userEnteredFormat': {'numberFormat': {'type': 'NUMBER', 'pattern': '#,##0'}}}, 'fields': 'userEnteredFormat.numberFormat'}})
    yapi.append({'repeatCell': {'range': {'sheetId': ozs, 'startRowIndex': 1, 'endRowIndex': 14, 'startColumnIndex': 12, 'endColumnIndex': 13},
                 'cell': {'userEnteredFormat': {'numberFormat': {'type': 'CURRENCY', 'pattern': '#,##0.00 ₺'}}}, 'fields': 'userEnteredFormat.numberFormat'}})
    yapi.append({'repeatCell': {'range': {'sheetId': ozs, 'startRowIndex': 13, 'endRowIndex': 14, 'startColumnIndex': 0, 'endColumnIndex': 13},
                 'cell': {'userEnteredFormat': {'textFormat': {'bold': True}, 'backgroundColorStyle': {'rgbColor': {'red': 0.88, 'green': 0.94, 'blue': 0.9}}}},
                 'fields': 'userEnteredFormat(textFormat,backgroundColorStyle)'}})
    # Listeler
    uz = max(len(v) for _, v in LISTELER)
    tablo = [[ad for ad, _ in LISTELER]] + [[(v[i] if i < len(v) else '') for _, v in LISTELER] for i in range(uz)]
    degerler.append(("'Listeler'!A1:%s%d" % (kol(len(LISTELER) - 1), uz + 1), tablo))
    yapi += baslik_bicim(lsid, len(LISTELER), [])
    yapi.append({'updateDimensionProperties': {'range': {'sheetId': lsid, 'dimension': 'COLUMNS', 'startIndex': 0, 'endIndex': len(LISTELER)},
                 'properties': {'pixelSize': 190}, 'fields': 'pixelSize'}})
    return yapi, degerler

if __name__ == '__main__':
    y, d = uret()
    json.dump(y, open('yapi.json', 'w'), ensure_ascii=False)
    json.dump(d, open('degerler.json', 'w'), ensure_ascii=False)
    print(len(y), 'istek;', len(d), 'değer aralığı;', len(json.dumps(y, ensure_ascii=False)), 'karakter')

def hucre_deger(v):
    if isinstance(v, str) and v.startswith('='): return {'userEnteredValue': {'formulaValue': v}}
    if v == '' or v is None: return {}
    return {'userEnteredValue': {'stringValue': v}}

def a1(r):
    import re
    sayfa, ar = r.rsplit('!', 1); sayfa = sayfa.strip("'")
    m = re.match(r'([A-Z]+)(\d+)', ar.split(':')[0])
    c = 0
    for ch in m.group(1): c = c * 26 + ord(ch) - 64
    return sayfa, int(m.group(2)) - 1, c - 1

def toplu():
    y, d = uret()
    ids = {'Açıklama': 0, 'Listeler': 120, 'ÖZET': 110}
    ids.update({ad: sid for ad, sid, _ in SAYFALAR})
    once = [q for q in y if not any(k in q for k in ('copyPaste', 'setDataValidation', 'setBasicFilter'))]
    sonra = [q for q in y if any(k in q for k in ('copyPaste', 'setDataValidation', 'setBasicFilter'))]
    deg = []
    for r, rows in d:
        s, rr, cc = a1(r)
        deg.append({'updateCells': {'start': {'sheetId': ids[s], 'rowIndex': rr, 'columnIndex': cc},
                    'rows': [{'values': [hucre_deger(v) for v in row]} for row in rows], 'fields': 'userEnteredValue'}})
    hepsi = once + deg + sonra
    s = json.dumps(hepsi, ensure_ascii=False, separators=(',', ':'))
    import re
    s = re.sub(r'"userEnteredFormat\(([^)]*)\)"', lambda m: '"' + ','.join('userEnteredFormat.' + x for x in m.group(1).split(',')) + '"', s)
    return json.loads(s)

if __name__ == '__main__':
    h = toplu()
    s = json.dumps(h, ensure_ascii=False, separators=(',', ':'))
    print('toplam istek', len(h), 'karakter', len(s))
    open('toplu.json', 'w').write(s)
