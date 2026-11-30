import ARKit
import Combine
import RealityKit
import SwiftUI
import UIKit

/// AR oturumunu, yerleştirilen koltukları ve kullanıcı eylemlerini yöneten sınıf.
/// Kamera görüntüsüne dokunulmaz: ARView yalnızca 3D modelleri onun üstüne çizer.
final class ARController: NSObject, ObservableObject, ARSessionDelegate {

    struct Placed {
        let anchor: AnchorEntity
        var entity: ModelEntity
        var highlight: ModelEntity
        var sofa: Sofa
        var color: FabricColor
    }

    let arView: ARView

    @Published var trackingText = "Kamera başlatılıyor…"
    @Published var trackingOK = false
    @Published var floorFound = false
    @Published private(set) var pending: Sofa?
    @Published private(set) var selectedID: UUID?
    @Published var scalePercent = 100
    @Published var placedCount = 0
    @Published var toast: String?
    @Published var flash = false

    private var pendingColor: FabricColor?
    private var placed: [UUID: Placed] = [:]
    private var planeVisuals: [UUID: (anchor: AnchorEntity, model: ModelEntity)] = [:]
    private let reticleAnchor = AnchorEntity(world: .zero)
    private var reticle: ModelEntity?
    private var updateSub: Cancellable?
    private var started = false

    var selected: Placed? { selectedID.flatMap { placed[$0] } }

    override init() {
        #if targetEnvironment(simulator)
        arView = ARView(frame: .zero)
        #else
        arView = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        #endif
        super.init()
    }

    // MARK: - Oturum

    func start() {
        #if targetEnvironment(simulator)
        trackingText = "AR yalnızca gerçek iPhone'da çalışır"
        return
        #else
        guard !started else { arView.session.run(makeConfig()); return }
        started = true
        guard ARWorldTrackingConfiguration.isSupported else {
            trackingText = "Bu cihaz ARKit desteklemiyor"
            return
        }

        // LiDAR'lı cihazlarda gerçek eşyalar koltuğun önüne geçince koltuğu doğru şekilde örter.
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            arView.environment.sceneUnderstanding.options.insert(.occlusion)
        }
        arView.session.delegate = self
        arView.session.run(makeConfig())

        let coaching = ARCoachingOverlayView()
        coaching.session = arView.session
        coaching.goal = .horizontalPlane
        coaching.activatesAutomatically = true
        coaching.frame = arView.bounds
        coaching.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        arView.addSubview(coaching)

        arView.scene.addAnchor(reticleAnchor)
        updateSub = arView.scene.subscribe(to: SceneEvents.Update.self) { [weak self] _ in self?.tick() }
        arView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap(_:))))
        #endif
    }

    private func makeConfig() -> ARWorldTrackingConfiguration {
        let c = ARWorldTrackingConfiguration()
        c.planeDetection = [.horizontal]
        c.environmentTexturing = .automatic      // gerçek ortamdan yansıma/ışık haritası
        c.isLightEstimationEnabled = true        // ortam ışık şiddeti ve rengi
        if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh) {
            c.sceneReconstruction = .mesh
        }
        return c
    }

    func pause() {
        #if !targetEnvironment(simulator)
        arView.session.pause()
        #endif
    }

    // MARK: - Yerleştirme modu

    func beginPlacing(_ sofa: Sofa, color: FabricColor? = nil) {
        pending = sofa
        pendingColor = color ?? sofa.defaultColor
        reticle?.removeFromParent()
        let r = SofaBuilder.footprint(width: sofa.width, depth: sofa.depth, color: .white, opacity: 0.35)
        r.isEnabled = false
        reticleAnchor.addChild(r)
        reticle = r
        setPlanesVisible(true)
        select(nil)
    }

    func cancelPlacing() {
        pending = nil
        reticle?.removeFromParent()
        reticle = nil
        setPlanesVisible(false)
    }

    private func tick() {
        // 1) Önizleme: ekran ortasındaki zemin noktasında koltuğun gerçek ayak izi.
        if let r = reticle, pending != nil {
            if let hit = raycast(arView.center) {
                reticleAnchor.position = hit
                reticleAnchor.orientation = faceCamera(from: hit)
                r.isEnabled = true
            } else {
                r.isEnabled = false
            }
        }
        // 2) Ölçek jesti sınırı: %50–%150 arası, eşit ölçek.
        for (id, p) in placed {
            let s = p.entity.scale.x
            let c = min(1.5, max(0.5, s))
            if c != s || p.entity.scale.y != c || p.entity.scale.z != c {
                p.entity.scale = [c, c, c]
            }
            if id == selectedID {
                let pct = Int((c * 100).rounded())
                if pct != scalePercent { scalePercent = pct }
            }
        }
    }

    private func raycast(_ point: CGPoint) -> SIMD3<Float>? {
        let r = arView.raycast(from: point, allowing: .existingPlaneGeometry, alignment: .horizontal).first
            ?? arView.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal).first
        guard let t = r?.worldTransform else { return nil }
        return [t.columns.3.x, t.columns.3.y, t.columns.3.z]
    }

    /// Koltuğun ön yüzünü (+z) kameraya döndüren yalnızca-y dönüşü.
    private func faceCamera(from p: SIMD3<Float>) -> simd_quatf {
        let cam = arView.cameraTransform.translation
        let yaw = atan2(cam.x - p.x, cam.z - p.z)
        return simd_quatf(angle: yaw, axis: [0, 1, 0])
    }

    @objc private func handleTap(_ g: UITapGestureRecognizer) {
        let pt = g.location(in: arView)
        if pending == nil, let hit = arView.entity(at: pt), let id = placedID(for: hit) {
            select(id)
            return
        }
        guard let sofa = pending else { select(nil); return }
        guard let pos = raycast(pt) ?? (reticle?.isEnabled == true ? reticleAnchor.position : nil) else {
            showToast("Zemin henüz algılanmadı, telefonu biraz daha gezdir")
            return
        }
        place(sofa, color: pendingColor ?? sofa.defaultColor, at: pos)
    }

    private func place(_ sofa: Sofa, color: FabricColor, at pos: SIMD3<Float>) {
        let anchor = AnchorEntity(world: pos)
        let entity = SofaBuilder.make(sofa, color: color)
        entity.orientation = faceCamera(from: pos)
        let hl = SofaBuilder.footprint(width: sofa.width + 0.08, depth: sofa.depth + 0.08,
                                       color: UIColor(red: 0.18, green: 0.83, blue: 0.75, alpha: 1), opacity: 0.3)
        entity.addChild(hl)
        anchor.addChild(entity)
        arView.scene.addAnchor(anchor)
        installGestures(on: entity)

        let id = UUID()
        placed[id] = Placed(anchor: anchor, entity: entity, highlight: hl, sofa: sofa, color: color)
        placedCount = placed.count
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        // Hafif "yere iniş" animasyonu.
        let final = entity.transform
        var start = final
        start.translation.y += 0.08
        entity.transform = start
        entity.move(to: final, relativeTo: anchor, duration: 0.25, timingFunction: .easeOut)

        cancelPlacing()
        select(id)
    }

    private func installGestures(on entity: ModelEntity) {
        for g in arView.installGestures([.translation, .rotation, .scale], for: entity) {
            g.addTarget(self, action: #selector(entityGesture(_:)))
        }
    }

    @objc private func entityGesture(_ g: UIGestureRecognizer) {
        guard g.state == .began, let eg = g as? EntityGestureRecognizer,
              let e = eg.entity, let id = placedID(for: e), id != selectedID else { return }
        select(id)
    }

    private func placedID(for entity: Entity) -> UUID? {
        var e: Entity? = entity
        while let cur = e {
            if let id = placed.first(where: { $0.value.entity === cur })?.key { return id }
            e = cur.parent
        }
        return nil
    }

    // MARK: - Seçili koltuk üzerindeki eylemler

    func select(_ id: UUID?) {
        selectedID = id
        for (pid, p) in placed { p.highlight.isEnabled = (pid == id) }
        if let p = selected { scalePercent = Int((p.entity.scale.x * 100).rounded()) }
    }

    func rotateSelected() {
        guard let p = selected else { return }
        var t = p.entity.transform
        t.rotation = simd_quatf(angle: .pi / 4, axis: [0, 1, 0]) * t.rotation
        p.entity.move(to: t, relativeTo: p.anchor, duration: 0.2, timingFunction: .easeInOut)
    }

    func resetScale() {
        guard let p = selected else { return }
        var t = p.entity.transform
        t.scale = .one
        p.entity.move(to: t, relativeTo: p.anchor, duration: 0.2, timingFunction: .easeInOut)
    }

    func deleteSelected() {
        guard let id = selectedID, let p = placed[id] else { return }
        p.anchor.removeFromParent()
        placed[id] = nil
        placedCount = placed.count
        select(nil)
    }

    func cycleColor() {
        guard let id = selectedID, let p = placed[id] else { return }
        rebuild(id, sofa: p.sofa, color: p.color.next(), keepScale: true)
        showToast("Renk: \(placed[id]?.color.name ?? "")")
    }

    func replaceSelected(with sofa: Sofa) {
        guard let id = selectedID, let p = placed[id] else { return }
        rebuild(id, sofa: sofa, color: p.color, keepScale: false)
    }

    private func rebuild(_ id: UUID, sofa: Sofa, color: FabricColor, keepScale: Bool) {
        guard var p = placed[id] else { return }
        let old = p.entity
        let new = SofaBuilder.make(sofa, color: color)
        new.transform = old.transform
        if !keepScale { new.scale = .one }
        let hl = SofaBuilder.footprint(width: sofa.width + 0.08, depth: sofa.depth + 0.08,
                                       color: UIColor(red: 0.18, green: 0.83, blue: 0.75, alpha: 1), opacity: 0.3)
        new.addChild(hl)
        p.anchor.addChild(new)
        old.removeFromParent()
        installGestures(on: new)
        p.entity = new
        p.highlight = hl
        p.sofa = sofa
        p.color = color
        placed[id] = p
        select(id)
    }

    // MARK: - Yüzey görselleri (yalnızca yerleştirme sırasında)

    private func setPlanesVisible(_ v: Bool) {
        for (_, pv) in planeVisuals { pv.model.isEnabled = v }
    }

    func session(_ session: ARSession, didAdd anchors: [ARAnchor]) {
        for case let a as ARPlaneAnchor in anchors where a.alignment == .horizontal {
            let anchor = AnchorEntity(anchor: a)
            var mat = UnlitMaterial(color: .white)
            mat.blending = .transparent(opacity: .init(floatLiteral: 0.12))
            let model = ModelEntity(mesh: planeMesh(a), materials: [mat])
            place(model, on: a)
            model.isEnabled = pending != nil
            anchor.addChild(model)
            arView.scene.addAnchor(anchor)
            planeVisuals[a.identifier] = (anchor, model)
            if !floorFound { floorFound = true }
        }
    }

    func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) {
        for case let a as ARPlaneAnchor in anchors {
            guard let pv = planeVisuals[a.identifier] else { continue }
            pv.model.model?.mesh = planeMesh(a)
            place(pv.model, on: a)
        }
    }

    func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        for a in anchors {
            planeVisuals[a.identifier]?.anchor.removeFromParent()
            planeVisuals[a.identifier] = nil
        }
    }

    private func planeMesh(_ a: ARPlaneAnchor) -> MeshResource {
        .generatePlane(width: a.planeExtent.width, depth: a.planeExtent.height, cornerRadius: 0.02)
    }

    private func place(_ model: ModelEntity, on a: ARPlaneAnchor) {
        model.position = [a.center.x, 0.001, a.center.z]
        model.orientation = simd_quatf(angle: a.planeExtent.rotationOnYAxis, axis: [0, 1, 0])
    }

    func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        switch camera.trackingState {
        case .normal:
            trackingOK = true
            trackingText = ""
        case .notAvailable:
            trackingOK = false
            trackingText = "Kamera kullanılamıyor"
        case .limited(let reason):
            trackingOK = false
            switch reason {
            case .excessiveMotion: trackingText = "Telefonu daha yavaş hareket ettir"
            case .insufficientFeatures: trackingText = "Daha aydınlık ya da desenli bir zemine bak"
            case .initializing, .relocalizing: trackingText = "Kamera başlatılıyor…"
            @unknown default: trackingText = "Takip sınırlı"
            }
        }
    }

    // MARK: - Ekran görüntüsü

    func takeSnapshot() {
        // Yardımcı görselleri gizle; fotoğrafta yalnızca gerçek oda + koltuk kalsın.
        let hadSelection = selectedID
        for (_, p) in placed { p.highlight.isEnabled = false }
        reticle?.isEnabled = false
        setPlanesVisible(false)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self else { return }
            self.arView.snapshot(saveToHDR: false) { image in
                DispatchQueue.main.async {
                    self.select(hadSelection)
                    if self.pending != nil { self.setPlanesVisible(true) }
                    guard let image else { self.showToast("Ekran görüntüsü alınamadı"); return }
                    UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                    self.flash = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { self.flash = false }
                    self.showToast("Fotoğraflar'a kaydedildi")
                }
            }
        }
    }

    func showToast(_ text: String) {
        toast = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            if self?.toast == text { self?.toast = nil }
        }
    }
}
