# Cozy GPU Atölyesi

Godot 4.8 veya üstüyle açılır. İnternet gerekmez.

1. Zip'i bir klasöre çıkar.
2. Godot'ta **İçe Aktar** de, klasördeki `project.godot` dosyasını seç.
3. İlk açılışta dosyalar hazırlanır, bir iki dakika sürebilir. Sonra oynat düğmesine bas.

## Değiştirmesi kolay şeyler

Hepsi `scripts/game.gd` dosyasının başında:

- `COLORS`, `FANS`, `CHIPS`, `DECOR`, `ROOMS`: isimler ve fiyatlar
- `CUSTOMERS`, `REASONS`, `THANKS`: müşteriler ve söyledikleri
- `NAMES`: önerilen kart isimleri
- `ROBOT_LINES`: robotun sözleri

## Dosyalar

- `scripts/main.gd`: kamera, dokunma, oyunun akışı
- `scripts/builder.gd`: sürükle, tak, boya
- `scripts/card.gd`: ekran kartının kendisi
- `scripts/ui.gd`: düğmeler ve pencereler
- `tools/`: modelleri üreten Blender kodları (oyun için gerekmez)

Modellerin, seslerin ve yazı tiplerinin kaynağı `KREDILER.md` dosyasında.
