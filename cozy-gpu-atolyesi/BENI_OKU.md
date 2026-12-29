# Cozy GPU Atölyesi

Godot 4.8 veya üstüyle açılır. İnternet gerekmez.

1. Zip'i bir klasöre çıkar.
2. Godot'ta **İçe Aktar** de, klasördeki `project.godot` dosyasını seç.
3. İlk açılışta dosyalar hazırlanır, bir iki dakika sürebilir. Sonra oynat düğmesine bas.

Eski sürüm varsa aynı klasörün üstüne yazma, yeni klasöre çıkar. Rahat moddaki kaydın yine durur.

## Modlar

- **Rahat**: ilk sürümün aynısı. Malzeme ve kira yok.
- **Normal**: malzeme al, ısıyı ve sesi dengele, bozuk parçayı bul, depoyu düzenle, günü kapat.
- **AI**: yapılıyor.

Her modun kaydı ayrıdır. Mod değiştirmek için Ayarlar'a gir.

## Değiştirmesi kolay şeyler

Hepsi `scripts/game.gd` dosyasının başında:

- `COLORS`, `FANS`, `CHIPS`, `DECOR`, `ROOMS`: isimler ve fiyatlar
- `CUSTOMERS`, `REASONS`, `THANKS`: müşteriler ve söyledikleri
- `NAMES`: önerilen kart isimleri
- `ROBOT_LINES`: robotun sözleri

Normal modun zorluğu `scripts/sim.gd` dosyasının başında:

- `PARTS`: parçaların fiyatı, hızı, ısısı, sesi, elektriği
- `STATIONS`: depo eşyaları
- `STAR_STEPS`: yıldızlar için gereken puanlar

## Dosyalar

- `scripts/main.gd`: kamera, dokunma, oyunun akışı
- `scripts/builder.gd`: sürükle, tak, boya
- `scripts/card.gd`: ekran kartının kendisi
- `scripts/ui_base.gd`, `scripts/ui_normal.gd`: düğmeler ve pencereler
- `scripts/sim.gd`, `scripts/normal.gd`: Normal modun kuralları ve akışı
- `scripts/depot.gd`: depo odası
- `tools/`: modelleri üreten Blender kodları (oyun için gerekmez)

Modellerin, seslerin ve yazı tiplerinin kaynağı `KREDILER.md` dosyasında.
