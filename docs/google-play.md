# GridPop'u Google Play'de yayınlama

Kod tarafı hazır. Aşağıdaki adımlar bir Google Play geliştirici hesabı ister.

## 1. Yükleme anahtarı

Anahtarı depo klasörünün **dışında** oluştur ve parolasıyla birlikte yedekle. Depo herkese açık, anahtar buraya konmaz.

```powershell
keytool -genkeypair -v -keystore "$env:USERPROFILE\gridpop-upload.jks" -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Sonra `android/key.properties` dosyasını oluştur (git bu dosyayı yok sayar):

```properties
storeFile=C:/Users/KULLANICI/gridpop-upload.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

## 2. Paket

```powershell
flutter build appbundle --release
```

Çıktı: `build/app/outputs/bundle/release/app-release.aab`. `key.properties` yoksa paket deneme anahtarıyla imzalanır ve Play kabul etmez.
Her yeni yüklemede `pubspec.yaml` içindeki `version: 1.0.0+1` satırının `+` sonrasını artır.

Google Play, 31 Ağustos 2026'dan beri Android 16 (API 36) hedefini zorunlu tutuyor. Güncel Flutter bunu kendiliğinden sağlar.

## 3. Play Console

1. Uygulama oluştur: ad `GridPop`, tür Oyun, Ücretsiz.
2. Paket adı `com.gridpop.gridpop` ilk yüklemeden sonra değiştirilemez.
3. Play Uygulama İmzalama'yı aç ve `.aab` dosyasını yükle.
4. Kişisel hesap 13 Kasım 2023'ten sonra açıldıysa üretime çıkmadan önce kapalı test gerekir: en az 12 kişi, kesintisiz 14 gün.

## 4. Mağaza bilgileri

| Alan | Değer |
|---|---|
| Kategori | Oyun, Bulmaca |
| Gizlilik politikası | `https://gridpop.gncinc.online/gizlilik` |
| Simge | `docs/store/icon-512.png` |
| Öne çıkan görsel | `docs/store/feature-graphic.png` |
| Telefon görüntüleri | `docs/store/telefon-*.png` |

**Kısa açıklama**

> Blokları yerleştir, satırları patlat, komboyu büyüt. İnternetsiz oynanır.

**Uzun açıklama**

> GridPop özgün bir blok yerleştirme bulmacası. Renkli parçaları tahtaya sürükle, satır ve sütunları doldurup patlat, art arda patlatarak kombo çarpanını büyüt.
>
> • Klasik, zamana karşı, zen ve günlük görev modları
> • Herkes için aynı parçalarla gelen günlük görev ve yedi günlük ödül serisi
> • Güçlendiriciler, blok ve tahta görünümleri
> • 22 başarım
> • Türkçe ve İngilizce
> • Hesap ve internet gerekmez, ilerlemen cihazında kalır

**Uygulama içeriği formları**

- Veri güvenliği: veri toplanmıyor, paylaşılmıyor.
- Reklam: yok. Deneme reklamı mağaza sürümünde gizlidir; gerçek reklam eklenirse bu yanıt, veri güvenliği formu ve gizlilik sayfası değişmelidir.
- Uygulama erişimi: giriş gerekmez.
- İçerik derecelendirme: şiddet, kumar, kullanıcı içeriği ve satın alma yok.
