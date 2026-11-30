# Odanda Gör — AR Koltuk Yerleştirme (iOS)

SwiftUI + RealityKit + ARKit. Kamera görüntüsü olduğu gibi kalır. Üstüne yalnızca gerçek ölçülü 3D koltuk çizilir.

## Çalıştırma
1. iPhone'u kabloyla bağla (iPhone XS ve sonrası, iOS 18 ve üzeri; LiDAR'lı modelde gerçek eşyalar koltuğun önünü de kapatır).
2. `open ARMobilya.xcodeproj`, hedef olarak iPhone'u seç, ▶︎ ile çalıştır.
   - Proje dosyası `project.yml`'den üretilir: `xcodegen generate`.
   - Komut satırından derlerken derivedData Masaüstü dışında olmalı. Masaüstü iCloud'a eşitlendiği için dosyalara öznitelik ekleniyor ve imzayı bozuyor ("resource fork… not allowed").

## Mimari
| Dosya | Görev |
|---|---|
| `Sofa.swift` | Katalog (ölçüler metre cinsinden, gerçek dünya ölçeği), kumaş renkleri |
| `SofaBuilder.swift` | Koltukları RealityKit ile prosedürel kurar: kol, sırt, minder, ayak, PBR kumaş dokusu, zemin gölgesi. Bundle'a `.usdz` eklenirse onu yükler |
| `ARController.swift` | ARKit oturumu: yatay yüzey algılama, ortam ışığı/yansıma, LiDAR örtme, dokununca yerleştirme, taşıma/döndürme/ölçek jestleri, renk/değiştir/sil, ekran görüntüsü |
| `Views.swift` | Katalog, AR ekranı, model seçici |

## Gerçekçilik
- `environmentTexturing = .automatic` ve ışık tahmini: koltuk odanın gerçek ışığını ve yansımasını alır.
- `GroundingShadowComponent`: zemine temas gölgesi.
- LiDAR varsa `sceneReconstruction = .mesh` ve occlusion açılır: önündeki gerçek eşyalar koltuğu kapatır.
- Yüzey görselleri ve seçim vurgusu yalnızca yerleştirme ve düzenleme sırasında görünür. Ekran görüntüsünden önce gizlenir.

## Gerçek modeller
`ARMobilya/Models/`: Poly Haven CC0 modelleri (sofa_02, sofa_03, Sofa_01, ArmChair_01, mid_century_lounge_chair, Ottoman_01). glTF → USDZ dönüşümü Blender 5.1 ile yapıldı; taban merkezi orijinde, ölçü metre. Telefona yüklemek için: `./yukle.sh`
