# Değişiklikler

## 0.7.1
- Düzeltme: malzeme satışı alanları yanlışlıkla `Kaplama.fromRow` içine yazılmıştı; `Sevkiyat.fromRow`'a taşındı (models.dart derleme hataları).

## 0.7.0
- **Malzeme satışı:** satış satırı ürün (adet) yerine doğrudan bir malzeme (malzemenin biriminde, genelde kg) olabilir.
  - *Hammadde satışı:* satılan miktar olduğu gibi hesaplanır.
  - *İşleyerek satış:* malzemenin firesi uygulanır (brüt tüketim = miktar × (1 + fire)).
  - Malzemenin CN kodu ve emisyon değeri kullanılır; raporlarda "[Malzeme] …" kalemi olarak, ürün GTİP sütununda malzemenin CN koduyla görünür.
- Satışlar ekranında Tür / Miktar / Birim sütunları; toplamda adet ve kg ayrı. Malzeme adına tıklayınca malzeme kartı açılır.
- Satışı olan malzeme silinirken yerine seçilen malzemeye satışları da taşınır.

## 0.6.0
- **Ürün tipi:** OEM (her firmaya satılır) ya da Müşteriye özel (sahibi bir müşteri grubu).
- **Müşteri grubu ve firma:** firma = fatura kesilen tüzel kişi (EORI alanıyla); grup = ana müşteri. Özel ürün gruba aittir, gruptaki her firmaya satılabilir.
- **Fatura bazında satışlar:** her satır tarih + fatura no + firma + ürün + adet. "Kaydet ve yeni satır" ile aynı faturanın satırları hızlı girilir; özel ürün başka gruptaki firmaya girilirse uyarır (engellemez).
- Raporlar artık satış satırlarından hesaplanır: aynı ürün iki firmaya gittiyse her firma kendi adediyle görünür.
- Ürün sayfasında ürünün satışları listesi ve "Satış ekle"; Satışlar ekranında firma / ürün filtresi, ürün adından ürün sayfasına geçiş.
- Müşteri veri paketine "Faturalar" sayfası eklendi.
- Uyarılar: firması belirtilmemiş satış, özel ürünün başka firmaya satışı, sahibi seçilmemiş özel ürün.
- Takvim ve sistem metinleri Türkçe.
- **Taşıma:** müşterisi olan ürünler o müşterinin grubunun özel ürünü, diğerleri OEM oldu. Her firma kendi adıyla bir gruba bağlandı. Eski yıllık adetler, ürünün müşterisine yılın son gününe tarihli satış satırı olarak aktarıldı (notu: "Yıllık toplamdan aktarıldı").

## 0.5.2
- Malzeme kartı önce **görüntüleme** modunda açılır; değiştirmek için **Düzenle**. Vazgeç, alanları eski haline getirir.
- **Kopyala:** malzemenin tüm bilgileri (CN, fire, emisyon, tedarikçi…) yeni bir malzeme formuna dolar; kaydedilene kadar veritabanına yazılmaz.
- **Sil:** kullanılmayan malzeme doğrudan silinir. Reçetelerde kullanılıyorsa yerine başka malzeme seçtirilir; miktarlar korunur, üründe zaten varsa toplanır, değişiklikler ürün geçmişine yazılır.
- Malzemeler listesinde her satırda kopyala / sil düğmeleri.

## 0.5.1
- Malzeme kartında aramalı CN kodu seçici: kodla (7606, 7208 53) ya da açıklamayla (sac, boru) arama; onay durumu ve emisyon değeri listede görünür; aranan 8 haneli kod yoksa "Yeni CN kodu" o kodla açılır.

## 0.5.0
- **Gömülü emisyon:** CN kodlarına varsayılan, malzemelere tedarikçiye özel emisyon değeri (doğrudan / dolaylı, tCO₂e/t, kaynak). Ürüne tesis emisyonu (tCO₂e/t ürün). Ürün başına öncül + tesis emisyonu, SEE (tCO₂e/t), yıllık toplam; Raporlar'da **Emisyon** sekmesi.
- **Fire:** malzeme ve ürün bazında %. Ürün firesi brüt ve net ağırlıktan tek tıkla hesaplanabilir. Tüketim ve emisyon brüt (fireli) miktar üzerinden.
- **Müşteri veri paketi:** tek müşteri için Excel (Özet, Ürünler, CN tüketimi, Öncül tüketimi). Müşteriler ekranından ve filtreli Raporlar'dan.
- **Değişiklik geçmişi:** reçete, ürün bilgileri ve kaplamalardaki her değişiklik (zaman, Windows kullanıcısı, eski → yeni). Ürün sayfasında ve Excel'de.
- **Özet panosu:** yıllık tonaj, CBAM kapsamı halka grafiği, en büyük 5 CN kodu, müşteriler, emisyon ve emisyon verisi kapsaması.
- **Veritabanı konumu:** sabit klasör (%APPDATA%\CBAM_BOM); eski konumdaki veritabanı ilk açılışta otomatik kopyalanır. Başka veritabanı açma, başka klasöre taşıma, varsayılana dönme.
- Uyarılar'a "Emisyon değeri yok" eklendi.

## 0.4.1
- Raporlarda müşteri (firma) filtresi: tüm sekmeler ve Excel çıktısı filtreye göre; Excel'e 'Bilgi' sayfası, dosya adına müşteri adı.

## 0.4.0
- Koyu tema: petrol mavisi degrade zemin, koyu kartlar, hap biçimli turkuaz düğmeler, sarı vurgu.
- Tema seçimi sol menüden (koyu → açık → Windows ayarı); seçim veritabanında saklanır.
- Durum renkleri (uyarı, başarı, hata) iki temada da okunur tonlara alındı.

## 0.3.0
- Satışlar ↔ Ürünler arası geçiş: satış satırından ürün sayfasına, ürün sayfasından satış satırına (vurgulu, imleç adet kutusunda).
- Satış adetleri yazıldığı anda kaydediliyor (önceden sayfa değişince kayboluyordu).
- Aramalı müşteri seçici (ürün kartı ve ürün listesi filtresi).
- Yüzey işlem / kaplama bölümü (galvaniz, toz boya, eloksal vb.: kg ve m² / ürün), Kaplamalar raporu ve Excel sayfaları.
- Müşteriler ekranından müşterinin ürünlerine geçiş.
- Sade, kompakt arayüz teması.

## 0.2.0
- CN kodu önerileri, CN onay işareti, Excel'e tam aktarım, uyarılar.

## 0.1.0
- İlk sürüm: ürün, malzeme, CN, müşteri, reçete, yıllık satış, raporlar. SQLite veritabanı.
