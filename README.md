# Cheetares

Cheetares, HTML/CSS ile hazırlanan başlangıç sayfasını kullanan hafif bir masaüstü tarayıcısıdır.

## SwiftUI sürümü

Yerel macOS uygulaması SwiftUI ve WebKit ile `Sources/Cheetares` altında bulunur. Sekmeler, adres ve arama çubuğu, geri/ileri gezinme, ana sayfa, indirme için dosya konumu seçimi ve kalıcı geçmiş desteklenir. Geçmiş verisi macOS Uygulama Desteği klasöründe `Cheetares/history.json` olarak tutulur.

```bash
swift run
```

Xcode ile açmak için proje kökündeki `Package.swift` dosyasını açın. SwiftUI hedefi macOS 14 ve üstüdür.

Python 3.9+ ve Qt WebEngine ile çalışır:

```bash
python3 -m pip install -r requirements.txt
python3 cheetares.py
```

Uygulamada sekmeler, geri/ileri gezinme, yenileme, ana sayfa, adres çubuğu, arama, indirme ve kalıcı ziyaret geçmişi vardır. Geçmiş uygulama verisi klasöründeki `history.sqlite3` dosyasına kaydedilir; araç çubuğundaki "Geçmiş" düğmesinden açılabilir veya silinebilir.

Başlangıç sayfası [index.html](index.html), görünüm kuralları [style.css](style.css) dosyasındadır. Dosyaları düzenledikten sonra uygulamayı yeniden başlatın.

<img width="1202" height="830" alt="Cheetares ekran görünümü" src="https://github.com/user-attachments/assets/1eeaa373-0631-4945-842c-4402bd3bff21" />
