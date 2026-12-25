# CBAM BOM

**Ürün reçetelerinden CN kodu bazında malzeme tüketimi: CBAM raporlamasına hazır veri.**

![sürüm](https://img.shields.io/badge/sürüm-0.7.0-34557A)
![platform](https://img.shields.io/badge/platform-Windows-0078D6)
![flutter](https://img.shields.io/badge/Flutter-3.22%2B-02569B?logo=flutter)
![veritabanı](https://img.shields.io/badge/veritabanı-SQLite-003B57?logo=sqlite)

Ürünlerinin malzeme reçetesini (BOM) tutarsın. Her malzemenin altında bir **CN kodu** tanımlıdır.
Yıllık satış adetlerini girdiğinde uygulama şunları hesaplar:

> **Hangi üründe, hangi CN kodundan, kaç kg tüketildi?**

AB Sınırda Karbon Düzenleme Mekanizması (**CBAM**) kapsamındaki demir-çelik ve alüminyum
girdilerinin (öncül mallar) müşteri ve ürün bazında dökümünü verir. Sonucu tek tıkla Excel'e aktarır.

---

## Özellikler

| | |
|---|---|
| 🧾 **Ürün reçetesi** | Malzemeyi aramalı listeden seç, 1 ürün için miktarı gir. Net ağırlık ile brüt ağırlığı otomatik karşılaştırır. |
| 🏷️ **Malzeme → CN kodu** | Her malzemeye 8 haneli CN kodu bağlanır. Kodlar ayrı listede tutulur, kontrol edilenler "onaylı" işaretlenir. |
| 🎨 **Yüzey işlem / kaplama** | Galvaniz, toz boya, eloksal vb. Ürün başına kg ve m², renk/RAL, kalınlık, uygulayan (kendi tesis ya da fason). |
| 🏢 **Müşteri grubu ve firma** | Firma = fatura kesilen tüzel kişi (EORI), grup = ana müşteri. Ürün OEM ya da bir grubun özel ürünü. |
| 🧾 **Fatura bazında satışlar** | Tarih, fatura no, firma, ürün (adet) ya da malzeme (kg; hammadde ya da işlenmiş). Aynı ürün farklı firmalara gidince raporlar firma bazında doğru bölünür. Özel ürün yanlış firmaya girilirse uyarır. |
| 🌍 **Gömülü emisyon** | CN koduna varsayılan, malzemeye tedarikçiye özel emisyon değeri (doğrudan / dolaylı). Ürün başına öncül + tesis emisyonu ve SEE (tCO₂e/t). |
| ✂️ **Fire** | Malzeme ya da ürün bazında %. Tüketim ve emisyon brüt (fireli) miktar üzerinden. |
| 📦 **Müşteri veri paketi** | Tek müşteri için ithalatçıya gönderilecek sade Excel: ürün, GTİP, adet, CN bazında tüketim ve emisyon. |
| 🕓 **Değişiklik geçmişi** | Reçete ve ürün değişiklikleri: zaman, kullanıcı, eski → yeni. |
| 📈 **Özet panosu** | Yıllık tonaj, CBAM kapsamı, en büyük CN kodları, müşteriler, emisyon. |
| 📊 **Raporlar** | Ürün × CN, CN özeti, Müşteri × CN, Emisyon, Kaplamalar, Uyarılar. Müşteri filtresi. |
| 📤 **Excel'e aktarım** | Tüm raporlar ve tüm ana veriler tek `.xlsx` dosyasında. |
| ⚠️ **Uyarılar** | Net > brüt, boş reçete, eksik satış adedi, CN atanmamış malzeme, onaylanmamış CN kodu, olası tekrar ürünler. |
| 🌙 **Koyu / açık tema** | Sol menüdeki düğmeyle koyu, açık ya da Windows ayarına göre. Seçim hatırlanır. |
| 💾 **Yerel veritabanı** | Tek dosyalık SQLite. Sunucu ya da kurulum gerekmez. Tek tıkla yedek alınır. |

## Nasıl hesaplar?

```
Brüt tüketim (1 ürün)      =  net reçete miktarı × (1 + fire / 100)
Yıllık tüketim (CN kodu)   =  Σ  brüt tüketim × o yılın satış satırlarındaki adet
Öncül emisyon (kgCO₂e)     =  Σ  brüt tüketim (kg) × emisyon değeri (tCO₂e/t)
Tesis emisyonu (kgCO₂e)    =  ürün net kg × tesis emisyonu (tCO₂e/t ürün)
SEE (tCO₂e/t ürün)         =  (öncül + tesis) / ürün net kg
```
- **Fire önceliği:** üründe girilen fire > malzeme kartındaki fire > 0.
- **Emisyon değeri önceliği:** malzeme kartındaki değer > CN kodundaki varsayılan değer. Boş alan CN'den gelir.
- Emisyon değerleri uygulamaya **kullanıcı tarafından girilir**; uygulama hazır değer içermez.

- **Net ağırlık:** reçetedeki **kg** birimli malzemelerin toplamı. Menteşe ve kilit gibi **adet** birimliler dahil değildir.
- **Kaplama malzemeleri** (çinko, toz boya) net ağırlığa eklenmez, ayrı raporlanır.
- **Hazır kaplamalı malzeme:** Hazır galvanizli ya da boyalı alınan sac bir **malzemedir** (ayrı CN, ör. 7210). Kaplama olarak değil, malzeme olarak tanımlanmalıdır.

## Kurulum (Windows)

**Gereksinimler**
1. [Flutter SDK](https://docs.flutter.dev/get-started/install/windows/desktop)
2. **Visual Studio 2022**, *"Desktop development with C++"* iş yüküyle (VS Code değil)
3. `flutter doctor` çıktısında *Windows Version* ve *Visual Studio* satırları yeşil olmalı

**Çalıştırma**
```bash
git clone https://github.com/Neoakay005/My_BOM_app.git
cd My_BOM_app
flutter create --platforms=windows --project-name cbam_bom .
flutter pub get
flutter run -d windows
```
`flutter create` yalnızca eksik `windows/` klasörünü ekler, mevcut koda dokunmaz.

**Dağıtılabilir sürüm**
```bash
flutter build windows --release
```
`build\windows\x64\runner\Release\` klasörünün **tamamını** kopyala ve `cbam_bom.exe` ile aç.

## Veriler nerede?

| | Konum |
|---|---|
| Veritabanı | `%APPDATA%\CBAM_BOM\cbam_bom.db` (sabit; sol menüdeki 📁 ile başka dosya açılabilir ya da taşınabilir) |
| Excel çıktıları ve yedekler | `Belgeler\CBAM_BOM\` |
| Başlangıç verisi | `assets/seed.json`. Yalnızca veritabanı boşken ilk açılışta yüklenir. |

**Yedekten dönmek için** sol menüdeki 📁 → *Başka veritabanı aç…* ile yedek `.db` dosyasını seç.

0.4 ve öncesinden geçerken eski konumdaki veritabanı ilk açılışta otomatik olarak sabit konuma kopyalanır (eski dosya silinmez).

## Proje yapısı

```
lib/
├── main.dart            # Uygulama kabuğu, sol menü
├── veri_konumu.dart     # Veritabanı konumu: aç / taşı / varsayılana dön
├── theme.dart           # Sade, kompakt tema
├── db.dart              # SQLite şema, göç (migration), sorgular, raporlar
├── models.dart          # Ürün, Malzeme, Cn, Müşteri, Reçete, Kaplama
├── dialogs.dart         # Malzeme / CN / müşteri / kaplama kartları, seçiciler
├── widgets.dart         # Ortak bileşenler, sayfalar arası geçiş
├── export.dart          # Excel'e aktarım
├── util.dart            # Türkçe sayı biçimi (1.234,56), CN biçimi
└── screens/             # Özet, Ürünler, Malzemeler, CN kodları, Müşteriler, Satışlar, Raporlar
assets/seed.json         # Başlangıç verisi (Excel'den üretildi)
tools/gen_seed.py        # Excel BOM dosyasından seed.json üretir
```

**Veri modeli**

```
cn_kodlari ◄── malzemeler ◄── recete ──► urunler ──(özel ise sahip)──► gruplar
(emisyon)      (fire, emisyon)             ▲  (tip, fire, tesis emisyonu)       ▲
                         kaplamalar ──────────┤                                  │
                         degisiklikler ───────┤                                  │
     sevkiyatlar (tarih, fatura, adet) ───────┴──────► musteriler (firma, EORI) ─┘
```

## CN kodları hakkında

Başlangıçtaki CN kodları malzeme adından (alaşım, form, kalınlık) çıkarılmış **önerilerdir**.
Her önerinin dayandığı varsayım malzeme kartının *Not* alanında yazar. Örnekler: "alaşımlı alüminyum varsayıldı",
"sıcak haddeli levha varsayıldı". Kodları gümrük müşaviri ya da tedarikçi belgeleriyle kontrol ettikçe
**CN kodları** ekranında *Onaylı* olarak işaretle. Onaylanmamış kodlar Uyarılar'da listelenir.

## Sürümler

Ayrıntılar için [CHANGELOG.md](CHANGELOG.md).

| Sürüm | Öne çıkanlar |
|---|---|
| **0.7.0** | Malzeme (kg) satışı: hammadde ya da işlenmiş |
| 0.6.0 | OEM / müşteriye özel ürün, müşteri grubu ve firma, fatura bazında satışlar |
| 0.5.0 | Gömülü emisyon, fire, müşteri veri paketi, değişiklik geçmişi, özet panosu, sabit veritabanı konumu |
| 0.4.1 | Raporlarda müşteri filtresi |
| 0.4.0 | Koyu tema, tema seçici |
| 0.3.0 | Satışlar ↔ Ürünler geçişi, anlık satış kaydı, aramalı müşteri seçici, kaplama modülü, yeni arayüz |
| 0.2.0 | CN önerileri ve onayı, Excel'e tam aktarım, uyarılar |
| 0.1.0 | İlk sürüm |
