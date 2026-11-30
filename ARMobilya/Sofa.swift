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
        Sofa(id: "lina3", name: "Lina 3'lü Koltuk", kind: .straight, seats: 3,
             width: 2.10, depth: 0.92, height: 0.84, price: 18_900, defaultColor: FabricColor.all[0]),
        Sofa(id: "lina2", name: "Lina 2'li Koltuk", kind: .straight, seats: 2,
             width: 1.60, depth: 0.92, height: 0.84, price: 14_500, defaultColor: FabricColor.all[0]),
        Sofa(id: "kuzey", name: "Kuzey L Köşe", kind: .corner, seats: 3,
             width: 2.75, depth: 1.70, height: 0.82, price: 32_400, defaultColor: FabricColor.all[1]),
        Sofa(id: "ova", name: "Ova Berjer", kind: .armchair, seats: 1,
             width: 0.86, depth: 0.88, height: 0.92, price: 7_900, defaultColor: FabricColor.all[2]),
        Sofa(id: "tas", name: "Taş Puf", kind: .ottoman, seats: 1,
             width: 0.80, depth: 0.60, height: 0.42, price: 3_200, defaultColor: FabricColor.all[4]),
    ]
}
