"""Excel BOM dosyasından uygulama başlangıç verisi (seed.json) üretir."""
import json, re, sys
import openpyxl

SRC = sys.argv[1]
OUT = sys.argv[2]

# CN kodları (CN 2026, 8 hane). kapsam: CBAM Ek-I kapsamında mı
CN = {
    "76042100": ("Alüminyum alaşımlı içi boş profiller", 1),
    "76042910": ("Alüminyum alaşımlı çubuk ve miller (lama, mil, altıgen dahil)", 1),
    "76042990": ("Alüminyum alaşımlı dolu profiller", 1),
    "76061292": ("Alüminyum alaşımlı sac, dikdörtgen, < 3 mm", 1),
    "76061293": ("Alüminyum alaşımlı sac, dikdörtgen, 3 mm - < 6 mm", 1),
    "76061299": ("Alüminyum alaşımlı sac, dikdörtgen, >= 6 mm", 1),
    "76082081": ("Alüminyum alaşımlı boru, ekstrüzyondan başka işlem görmemiş", 1),
    "73066110": ("Kaynaklı kare/dikdörtgen kesitli boru, paslanmaz", 1),
    "72193410": ("Paslanmaz yassı, soğuk haddeli, 0,5-1 mm, Ni >= %2,5", 1),
    "72193310": ("Paslanmaz yassı, soğuk haddeli, >1 - <3 mm, Ni >= %2,5", 1),
    "72193210": ("Paslanmaz yassı, soğuk haddeli, 3 - <4,75 mm, Ni >= %2,5", 1),
    "72192210": ("Paslanmaz yassı, sıcak haddeli, rulo değil, 4,75-10 mm, Ni >= %2,5", 1),
    "72192110": ("Paslanmaz yassı, sıcak haddeli, rulo değil, >10 mm, Ni >= %2,5", 1),
    "72222031": ("Paslanmaz çubuk, soğuk çekilmiş, yuvarlak, Ø < 25 mm, Ni >= %2,5", 1),
    "72222021": ("Paslanmaz çubuk, soğuk çekilmiş, yuvarlak, Ø 25 - <80 mm, Ni >= %2,5", 1),
    "73064080": ("Kaynaklı yuvarlak boru, paslanmaz, diğer", 1),
    "73066199": ("Kaynaklı kare/dikdörtgen kesitli boru, çelik, et > 2 mm", 1),
    "72092690": ("Alaşımsız çelik yassı, soğuk haddeli, rulo değil, >1 - <3 mm", 1),
    "72085390": ("Alaşımsız çelik yassı, sıcak haddeli, rulo değil, 3 - <4,75 mm", 1),
    "72085299": ("Alaşımsız çelik yassı, sıcak haddeli, rulo değil, 4,75-10 mm, en < 2050 mm", 1),
    "72085198": ("Alaşımsız çelik yassı, sıcak haddeli, rulo değil, >10 - 15 mm, en < 2050 mm", 1),
    "72085120": ("Alaşımsız çelik yassı, sıcak haddeli, rulo değil, > 15 mm", 1),
    "73063077": ("Kaynaklı yuvarlak boru, alaşımsız çelik, dış çap <= 168,3 mm, kaplamasız", 1),
    "72149939": ("Alaşımsız çelik çubuk, sıcak haddeli, yuvarlak, Ø < 80 mm, C < %0,25", 1),
    "83021000": ("Menteşeler (adi metal)", 0),
}

AL_NOT = "Alaşımlı alüminyum varsayıldı (5xxx/6xxx). Alaşımsız (1xxx) ise 7604 10 / 7606 11 / 7608 10."
# kolon -> (ad, grup, form, ölçü, birim, cn, not)
M = {}
def al(col, ad, form, olcu, cn, note=AL_NOT):
    M[col] = (ad, "Alüminyum", form, olcu, "kg", cn, note)
def ps(col, ad, form, olcu, cn, note):
    M[col] = (ad, "Paslanmaz 304", form, olcu, "kg", cn, note)
def st(col, ad, form, olcu, cn, note):
    M[col] = (ad, "Çelik ST37", form, olcu, "kg", cn, note)

al("E", "AL PROFİL", "Profil", "", "76042990", "Dolu profil varsayıldı; içi boş profilse 76042100. " + AL_NOT)
al("F", "AL LAMA 15x3", "Lama", "15x3", "76042910")
al("G", "AL LAMA 30x20", "Lama", "30x20", "76042910")
for col, t in zip("HIJKLMNOP", [2, 3, 4, 5, 6, 8, 10, 12, 15]):
    cn = "76061292" if t < 3 else ("76061293" if t < 6 else "76061299")
    al(col, f"AL SAC {t}mm", "Sac", f"{t} mm", cn, "Boyasız sac varsayıldı (boyalıysa 76061250). " + AL_NOT)
al("Q", "AL ÇETA SAC 2/3", "Çeta (desenli) sac", "2/3 mm", "76061292",
   "Taban kalınlığı 2 mm varsayıldı; 3 mm ise 76061293. " + AL_NOT)
for col, ad in [("R", "AL MİL ÇAP10"), ("S", "AL MİL ÇAP28"), ("T", "AL MİL ÇAP40"), ("U", "AL MİL ÇAP60"),
                ("V", "AL MİL ÇAP100"), ("W", "AL MİL ÇAP27 Hexagon"), ("X", "AL MİL ÇAP32 Hexagon")]:
    al(col, ad, "Mil", ad.replace("AL MİL ", ""), "76042910")
for col, ad in [("Y", "AL BORU ÇAP18 t1.5"), ("Z", "AL BORU ÇAP21 t5"), ("AA", "AL BORU ÇAP21 t5.5"),
                ("AB", "AL BORU ÇAP22 t1.5"), ("AC", "AL BORU ÇAP25 t1.5"), ("AD", "AL BORU ÇAP25 t2"),
                ("AE", "AL BORU ÇAP30 t5"), ("AF", "AL BORU ÇAP35 t5"), ("AG", "AL BORU ÇAP60 t10"),
                ("AH", "AL BORU ÇAP115 t3")]:
    al(col, ad, "Boru", ad.replace("AL BORU ", ""), "76082081",
       "Ekstrüzyon boru varsayıldı; kaynaklı ise 76082020, çekilmiş ise 76082089. " + AL_NOT)

PS_SAC = "Levha eni >= 600 mm varsayıldı; dar şerit (< 600 mm) ise 7220 pozisyonu."
ps("AI", "PSL 304 PROFİL", "Profil", "", "73066110", "Kaynaklı kutu profil varsayıldı; köşebent/U ise 7222 40.")
ps("AJ", "PSL 304 SAC 1mm", "Sac", "1 mm", "72193410", "Soğuk haddeli (2B). " + PS_SAC)
for col, t in [("AK", "1.2"), ("AL", "1.5"), ("AM", "2")]:
    ps(col, f"PSL 304 SAC {t}mm", "Sac", f"{t} mm", "72193310", "Soğuk haddeli (2B). " + PS_SAC)
for col, t in [("AN", "3"), ("AO", "4")]:
    ps(col, f"PSL 304 SAC {t}mm", "Sac", f"{t} mm", "72193210",
       "Soğuk haddeli varsayıldı; sıcak haddeli (No.1) ise 72192300. " + PS_SAC)
ps("AP", "PSL 304 SAC 5mm", "Sac", "5 mm", "72192210", "Sıcak haddeli levha varsayıldı; soğuk haddeli ise 72193100. " + PS_SAC)
ps("AQ", "PSL 304 SAC 15mm", "Sac", "15 mm", "72192110", "Sıcak haddeli levha. " + PS_SAC)
for col, ad, d in [("AR", "PSL 304 MİL ÇAP5", 5), ("AS", "PSL 304 MİL ÇAP12", 12), ("AT", "PSL 304 MİL ÇAP30", 30)]:
    ps(col, ad, "Mil", f"Ø{d}", "72222031" if d < 25 else "72222021",
       "Soğuk çekilmiş (parlak) mil varsayıldı; sıcak haddeli ise 72221181." +
       (" Excel başlığında 'ÇA30' yazıyordu, ÇAP30 olarak düzeltildi." if d == 30 else ""))
ps("AU", "PSL 304 BORU ÇAP17 t1.5", "Boru", "Ø17 t1.5", "73064080", "Başlıkta 'BORU' yazmıyor, et kalınlığından boru varsayıldı.")
ps("AV", "PSL 304 BORU ÇAP255 t2", "Boru", "Ø255 t2", "73064080", "Başlıkta 'BORU' yazmıyor; çap 255 mm mi 25,5 mm mi kontrol et.")

st("AW", "ST37 PROFİL", "Profil", "", "73066199",
   "Kaynaklı kutu profil, et > 2 mm varsayıldı; et <= 2 mm ise 73066192; L/U/I profil ise 7216.")
for col, t in [("AX", "1.5"), ("AY", "2")]:
    st(col, f"ST37 SAC {t}mm", "Sac", f"{t} mm", "72092690",
       "Soğuk haddeli (DKP) varsayıldı; sıcak haddeli (HRP) ise 72085400; galvanizli ise 7210.")
for col, t in [("AZ", 3), ("BA", 4), ("BB", 5), ("BC", 6), ("BD", 8), ("BE", 15), ("BF", 20)]:
    cn = "72085390" if t < 4.75 else ("72085299" if t <= 10 else ("72085198" if t <= 15 else "72085120"))
    st(col, f"ST37 SAC {t}mm", "Sac", f"{t} mm", cn, "Sıcak haddeli levha, rulo değil, en < 2050 mm varsayıldı.")
for col, ad in [("BG", "ST37 BORU ÇAP38 t4"), ("BH", "ST37 BORU ÇAP48 t3"), ("BI", "ST37 BORU ÇAP60 t5")]:
    st(col, ad, "Boru", ad.replace("ST37 BORU ", ""), "73063077",
       "Boru (Excel başlığındaki 'Dolu Mil' ifadesi hatalıydı). Kaynaklı boru varsayıldı; dikişsiz ise 7304 39.")
for col, d in [("BJ", 5), ("BK", 12), ("BL", 14), ("BM", 16), ("BN", 18), ("BO", 32), ("BP", 40)]:
    st(col, f"ST37 MİL ÇAP{d}", "Mil", f"Ø{d}", "72149939",
       "Sıcak haddeli yuvarlak çubuk varsayıldı; soğuk çekilmiş ise 7215 50." +
       (" Ø5 tel/filmaşin olabilir (7213/7217)." if d == 5 else ""))
M["BU"] = ("Menteşe Erkek", "Aksesuar", "Menteşe", "", "adet", "83021000", "Satın alınan hazır parça, CBAM kapsamı dışında.")
M["BV"] = ("Menteşe Dişi", "Aksesuar", "Menteşe", "", "adet", "83021000", "Satın alınan hazır parça, CBAM kapsamı dışında.")
M["BW"] = ("Kilit", "Aksesuar", "Kilit", "", "adet", None, "Satın alınan hazır parça (8301), CBAM kapsamı dışında; CN girilmedi.")

STOK = re.compile(r"^\s*\d{3}(?:\.\d+)+\s*-\s*")

def clean_name(s):
    s = s.replace("\xad", "-").replace("\n", " ")
    s = STOK.sub("", s)
    s = re.sub(r"\s+", " ", s).strip()
    s = re.sub(r"\s*-\s*$", "", s).strip()
    s = re.sub(r"\s*-\s*-\s*", " - ", s)
    return s

wb = openpyxl.load_workbook(SRC, data_only=True)
ws = wb["BOM"]
from openpyxl.utils import column_index_from_string as ci

musteriler = {}
urunler = []
names = {}
for r in range(2, ws.max_row + 1):
    raw = ws.cell(r, 2).value
    if not raw:
        continue
    ad = clean_name(str(raw))
    firma = ws.cell(r, 1).value
    mus = None
    if firma:
        parts = str(firma).rsplit(" - ", 1)
        mus = parts[0].strip()
        ulke = parts[1].strip().capitalize() if len(parts) > 1 else ""
        ulke = {"Avusturya": "Avusturya", "Almanya": "Almanya"}.get(ulke, ulke)
        musteriler[mus] = ulke
    brut = ws.cell(r, 4).value
    recete = []
    for col, m in M.items():
        v = ws.cell(r, ci(col)).value
        if isinstance(v, (int, float)) and v != 0:
            recete.append({"malzeme": m[0], "miktar": round(float(v), 4)})
    key = ad
    if key in names:
        names[key] += 1
        ad = f"{ad} ({names[key]})"
    else:
        names[key] = 1
    urunler.append({"ad": ad, "musteri": mus, "brut": brut if isinstance(brut, (int, float)) else None,
                    "excel_satir": r, "recete": recete})

# kolonlarda kullanılmayan başlık kalmasın diye kontrol
for c in range(5, ws.max_column + 1):
    h = ws.cell(1, c).value
    from openpyxl.utils import get_column_letter as gl
    if h and gl(c) not in M:
        print("ESLESMEYEN KOLON", gl(c), h)

seed = {
    "cn": [{"kod": k, "aciklama": v[0], "kapsam": v[1]} for k, v in CN.items()],
    "musteriler": [{"ad": k, "ulke": v} for k, v in musteriler.items()],
    "malzemeler": [{"ad": m[0], "grup": m[1], "form": m[2], "olcu": m[3], "birim": m[4], "cn": m[5], "not": m[6]}
                   for m in M.values()],
    "urunler": urunler,
}
with open(OUT, "w", encoding="utf-8") as f:
    json.dump(seed, f, ensure_ascii=False, indent=1)

print(len(seed["cn"]), "CN,", len(seed["malzemeler"]), "malzeme,", len(urunler), "ürün,",
      sum(len(u["recete"]) for u in urunler), "reçete satırı")
for u in urunler:
    print(u["excel_satir"], "|", u["ad"])
