import RealityKit
import UIKit

/// Koltukları gerçek ölçülerinde (metre) RealityKit varlığı olarak kurar.
/// Kökün orijini: ayakların zemine değdiği düzlemin ortası (y = 0). Ön yüz +z yönüne bakar.
enum SofaBuilder {

    static func make(_ s: Sofa, color: FabricColor) -> ModelEntity {
        let root = ModelEntity()
        root.name = s.id

        if let name = s.usdzName,
           let url = Bundle.main.url(forResource: name, withExtension: "usdz"),
           let model = try? ModelEntity.loadModel(contentsOf: url) {
            // Dosyalar Blender'dan ön yüz -z'ye bakacak şekilde çıkıyor; bizim kuralımız +z.
            model.orientation = simd_quatf(angle: .pi, axis: [0, 1, 0])
            model.components.set(GroundingShadowComponent(castsShadow: true))
            root.addChild(model)
        } else {
            let m = Mats(color)
            let legH: Float = s.kind == .ottoman ? 0.04 : 0.10
            switch s.kind {
            case .straight, .armchair:
                section(root, w: s.width, d: s.depth, h: s.height, seats: s.seats, legH: legH,
                        leftArm: true, rightArm: true, back: true, offset: .zero, m: m)
            case .corner:
                let mainD: Float = 0.92
                let chaiseW: Float = 0.95
                let chaiseL = s.depth - mainD
                section(root, w: s.width, d: mainD, h: s.height, seats: s.seats, legH: legH,
                        leftArm: true, rightArm: true, back: true,
                        offset: [0, 0, -(s.depth - mainD) / 2], m: m)
                section(root, w: chaiseW, d: chaiseL, h: s.height, seats: 1, legH: legH,
                        leftArm: false, rightArm: true, back: false,
                        offset: [s.width / 2 - chaiseW / 2, 0, s.depth / 2 - chaiseL / 2], m: m)
            case .ottoman:
                legs(root, w: s.width, d: s.depth, legH: legH, offset: .zero, m: m)
                root.addChild(box([s.width, s.height - legH, s.depth],
                                  at: [0, legH + (s.height - legH) / 2, 0], m.cushion, r: 0.07))
            }
        }

        // Dokunma ve jestler için tek bir kutu çarpışma şekli.
        let b = root.visualBounds(relativeTo: root)
        root.collision = CollisionComponent(shapes: [
            ShapeResource.generateBox(size: b.extents).offsetBy(translation: b.center)
        ])
        return root
    }

    // MARK: - Parçalar

    private static func section(_ root: Entity, w: Float, d: Float, h: Float, seats: Int, legH: Float,
                                leftArm: Bool, rightArm: Bool, back: Bool,
                                offset o: SIMD3<Float>, m: Mats) {
        let armW: Float = seats == 1 && back ? 0.14 : 0.17
        let armH: Float = min(0.64, h - 0.12)
        let baseH: Float = 0.22
        let seatTop = legH + baseH
        let backD: Float = back ? 0.20 : 0

        legs(root, w: w, d: d, legH: legH, offset: o, m: m)
        root.addChild(box([w, baseH, d], at: o + [0, legH + baseH / 2, 0], m.frame, r: 0.03))

        let lw: Float = leftArm ? armW : 0
        let rw: Float = rightArm ? armW : 0
        if leftArm {
            root.addChild(box([armW, armH - legH, d],
                              at: o + [-w / 2 + armW / 2, legH + (armH - legH) / 2, 0], m.frame, r: 0.06))
        }
        if rightArm {
            root.addChild(box([armW, armH - legH, d],
                              at: o + [w / 2 - armW / 2, legH + (armH - legH) / 2, 0], m.frame, r: 0.06))
        }

        let innerW = w - lw - rw
        let innerX = (lw - rw) / 2
        if back {
            root.addChild(box([innerW, h - legH, backD],
                              at: o + [innerX, legH + (h - legH) / 2, -d / 2 + backD / 2], m.frame, r: 0.05))
        }

        let n = max(1, seats)
        let gap: Float = 0.012
        let cw = innerW / Float(n)
        let seatD = d - backD - 0.02
        let cushionH: Float = 0.13
        for i in 0..<n {
            let x = innerX - innerW / 2 + cw * (Float(i) + 0.5)
            root.addChild(box([cw - gap, cushionH, seatD],
                              at: o + [x, seatTop + cushionH / 2, -d / 2 + backD + seatD / 2 + 0.01],
                              m.cushion, r: 0.05))
            if back {
                let bh = max(0.2, h - seatTop - cushionH - 0.02)
                let bc = box([cw - gap, bh, 0.15],
                             at: o + [x, seatTop + cushionH + bh / 2, -d / 2 + backD + 0.06],
                             m.cushion, r: 0.06)
                bc.orientation = simd_quatf(angle: -0.14, axis: [1, 0, 0]) // üstü arkaya yaslı
                root.addChild(bc)
            }
        }
    }

    private static func legs(_ root: Entity, w: Float, d: Float, legH: Float, offset o: SIMD3<Float>, m: Mats) {
        let inset: Float = 0.06
        for sx: Float in [-1, 1] {
            for sz: Float in [-1, 1] {
                let leg = ModelEntity(mesh: .generateCylinder(height: legH, radius: 0.018), materials: [m.leg])
                leg.position = o + [sx * (w / 2 - inset), legH / 2, sz * (d / 2 - inset)]
                root.addChild(leg)
            }
        }
    }

    private static func box(_ size: SIMD3<Float>, at p: SIMD3<Float>, _ mat: RealityKit.Material, r: Float) -> ModelEntity {
        let rr = max(0, min(r, size.min() / 2 - 0.002))
        let e = ModelEntity(mesh: .generateBox(size: size, cornerRadius: rr), materials: [mat])
        e.position = p
        // Zemine temas hissi: RealityKit'in yere düşen yumuşak gölgesi.
        e.components.set(GroundingShadowComponent(castsShadow: true))
        return e
    }

    // MARK: - Malzemeler

    struct Mats {
        let frame: PhysicallyBasedMaterial
        let cushion: PhysicallyBasedMaterial
        let leg: PhysicallyBasedMaterial
        init(_ c: FabricColor) {
            frame = SofaBuilder.fabric(c, lift: -0.04)
            cushion = SofaBuilder.fabric(c, lift: 0.02)
            leg = SofaBuilder.wood()
        }
    }

    /// Kumaş dokusu: ince örgü + gürültü (gri, renk "tint" ile verilir).
    private static let weave: TextureResource? = {
        let size = 256
        var px = [UInt8](repeating: 255, count: size * size * 4)
        for y in 0..<size {
            for x in 0..<size {
                let warp: Double = (x / 2) % 2 == 0 ? 1 : 0
                let weft: Double = (y / 2) % 2 == 0 ? 1 : 0
                let v = 0.84 + 0.07 * warp * weft + 0.09 * Double.random(in: 0...1)
                let b = UInt8(min(255, v * 255))
                let i = (y * size + x) * 4
                px[i] = b; px[i + 1] = b; px[i + 2] = b
            }
        }
        guard let provider = CGDataProvider(data: Data(px) as CFData),
              let cg = CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32,
                               bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(),
                               bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                               provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        return try? TextureResource.generate(from: cg, options: .init(semantic: .color))
    }()

    static func fabric(_ c: FabricColor, lift: Double) -> PhysicallyBasedMaterial {
        func cl(_ v: Double) -> CGFloat { CGFloat(min(1, max(0, v + lift))) }
        let tint = UIColor(red: cl(c.r), green: cl(c.g), blue: cl(c.b), alpha: 1)
        var m = PhysicallyBasedMaterial()
        if let t = weave {
            m.baseColor = .init(tint: tint, texture: .init(t))
        } else {
            m.baseColor = .init(tint: tint)
        }
        m.roughness = .init(floatLiteral: 0.92)
        m.metallic = .init(floatLiteral: 0)
        return m
    }

    static func wood() -> PhysicallyBasedMaterial {
        var m = PhysicallyBasedMaterial()
        m.baseColor = .init(tint: UIColor(red: 0.24, green: 0.16, blue: 0.10, alpha: 1))
        m.roughness = .init(floatLiteral: 0.5)
        m.metallic = .init(floatLiteral: 0)
        return m
    }

    /// Yerleştirme önizlemesi ve seçim vurgusu için zemine yatık yarı saydam dikdörtgen.
    static func footprint(width: Float, depth: Float, color: UIColor, opacity: Float) -> ModelEntity {
        var mat = UnlitMaterial(color: color)
        mat.blending = .transparent(opacity: .init(floatLiteral: opacity))
        let e = ModelEntity(mesh: .generatePlane(width: width, depth: depth, cornerRadius: 0.05), materials: [mat])
        e.position.y = 0.003
        return e
    }
}
