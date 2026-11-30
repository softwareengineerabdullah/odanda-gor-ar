import SwiftUI
import UIKit

/// Kumaş rengi. Katalogda ve AR içinde "Renk" düğmesinde kullanılır.
struct FabricColor: Identifiable, Hashable {
    let id: String
    let name: String
    let r: Double
    let g: Double
    let b: Double

    var uiColor: UIColor { UIColor(red: r, green: g, blue: b, alpha: 1) }
    var color: Color { Color(uiColor) }

    static let all: [FabricColor] = [
        FabricColor(id: "bej", name: "Bej", r: 0.78, g: 0.72, b: 0.62),
        FabricColor(id: "antrasit", name: "Antrasit", r: 0.24, g: 0.25, b: 0.27),
        FabricColor(id: "zeytin", name: "Zeytin", r: 0.43, g: 0.46, b: 0.33),
        FabricColor(id: "lacivert", name: "Lacivert", r: 0.18, g: 0.23, b: 0.36),
        FabricColor(id: "kiremit", name: "Kiremit", r: 0.64, g: 0.34, b: 0.25),
    ]

    func next() -> FabricColor {
        let list = FabricColor.all
        let i = list.firstIndex(of: self) ?? 0
        return list[(i + 1) % list.count]
    }
}

/// Katalogdaki bir oturma ürünü. Ölçüler METRE cinsinden, gerçek dünya ölçeğidir.
struct Sofa: Identifiable, Hashable {
    enum Kind: Hashable { case straight, corner, armchair, ottoman }

    let id: String
    let name: String
    let kind: Kind
    let seats: Int
    let width: Float   // x (en)
    let depth: Float   // z (derinlik)
    let height: Float  // y (yükseklik)
    let price: Int
    let defaultColor: FabricColor
    /// Bundle'a aynı adla bir .usdz eklenirse prosedürel model yerine o yüklenir.
    var usdzName: String? = nil
    /// Gerçek model ise katalog küçük resmi (bundle'daki PNG adı).
    var thumbnail: String? = nil
    var isRealModel: Bool { usdzName != nil }

    var sizeText: String {
        func cm(_ v: Float) -> Int { Int((v * 100).rounded()) }
        return "\(cm(width)) × \(cm(depth)) × \(cm(height)) cm"
    }

    var priceText: String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.numberStyle = .decimal
        return (f.string(from: NSNumber(value: price)) ?? "\(price)") + " ₺"
    }

    static let catalog: [Sofa] = [
        // Gerçek 3D modeller — Poly Haven, CC0 (telifsiz). Ölçüler modelin kendi ölçüleri.
        real("sofa_02", "Chesterfield Deri Kanepe", .straight, 3, 1.81, 0.82, 0.71, 24_900),
        real("sofa_03", "Barok 3'lü Koltuk", .straight, 3, 2.73, 0.93, 1.12, 38_500),
        real("Sofa_01", "Oymalı Klasik Kanepe", .straight, 2, 1.57, 0.66, 0.80, 21_700),
        real("ArmChair_01", "Klasik Berjer", .armchair, 1, 0.85, 0.77, 1.07, 9_800),
        real("mid_century_lounge_chair", "Deri Dinlenme Koltuğu", .armchair, 1, 1.01, 1.19, 1.17, 16_400),
        real("Ottoman_01", "Deri Puf", .ottoman, 1, 0.89, 0.62, 0.62, 4_600),
        // Prosedürel modeller — renk değiştirilebilir.
        Sofa(id: "lina3", name: "Lina 3'lü Koltuk", kind: .straight, seats: 3,
             width: 2.10, depth: 0.92, height: 0.84, price: 18_900, defaultColor: FabricColor.all[0]),
        Sofa(id: "kuzey", name: "Kuzey L Köşe", kind: .corner, seats: 3,
             width: 2.75, depth: 1.70, height: 0.82, price: 32_400, defaultColor: FabricColor.all[1]),
    ]

    private static func real(_ file: String, _ name: String, _ kind: Kind, _ seats: Int,
                             _ w: Float, _ d: Float, _ h: Float, _ price: Int) -> Sofa {
        Sofa(id: file, name: name, kind: kind, seats: seats, width: w, depth: d, height: h, price: price,
             defaultColor: FabricColor.all[0], usdzName: file, thumbnail: file + "_thumb")
    }
}
