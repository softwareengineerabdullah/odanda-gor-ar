import RealityKit
import SwiftUI

@main
struct ARMobilyaApp: App {
    var body: some SwiftUI.Scene {
        WindowGroup { CatalogView().preferredColorScheme(.dark) }
    }
}

let accent = Color(red: 0.18, green: 0.83, blue: 0.75)

// MARK: - Katalog

struct CatalogView: View {
    @State private var chosen: Sofa?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Koltuğu seç, odanda gerçek boyutuyla gör.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        step("1", "Seç"); step("2", "Zemini tara"); step("3", "Dokun, yerleştir")
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)],
                              spacing: 14) {
                        ForEach(Sofa.catalog) { sofa in
                            Button { chosen = sofa } label: { SofaCard(sofa: sofa) }
                                .buttonStyle(.plain)
                        }
                    }
                }
                .padding(18)
            }
            .navigationTitle("Odanda Gör")
        }
        .fullScreenCover(item: $chosen) { sofa in ARScreen(initial: sofa) }
    }

    private func step(_ n: String, _ t: String) -> some View {
        HStack(spacing: 6) {
            Text(n).font(.caption.bold()).frame(width: 20, height: 20)
                .background(accent.opacity(0.2), in: Circle()).foregroundStyle(accent)
            Text(t).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct SofaCard: View {
    let sofa: Sofa
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SofaThumbnail(sofa: sofa, color: sofa.defaultColor.color)
                .frame(height: 96)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
            Text(sofa.name).font(.subheadline.weight(.semibold)).lineLimit(1)
            Text(sofa.sizeText).font(.caption2).foregroundStyle(.secondary)
            HStack {
                Text(sofa.priceText).font(.footnote.weight(.semibold))
                Spacer()
                Image(systemName: "arkit").foregroundStyle(accent)
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.08)))
    }
}

/// Katalog için ön görünüş çizimi (gerçek oranlarla).
struct SofaThumbnail: View {
    let sofa: Sofa
    let color: Color

    var body: some View {
        if let name = sofa.thumbnail, let img = UIImage(named: name) {
            Image(uiImage: img).resizable().scaledToFit()
        } else {
            drawing
        }
    }

    private var drawing: some View {
        Canvas { ctx, size in
            // Tüm kartlarda aynı ölçek: 2.8 m genişlik kutuya sığar, böylece boyut farkı görünür.
            let scale = min(size.width / 2.8, size.height / 1.0)
            let w = CGFloat(sofa.width) * scale
            let h = CGFloat(sofa.height) * scale
            let x0 = (size.width - w) / 2
            let floor = size.height - 4
            let legH = CGFloat(sofa.kind == .ottoman ? 0.04 : 0.10) * scale
            let dark = color.opacity(0.75)

            func rect(_ x: CGFloat, _ y: CGFloat, _ rw: CGFloat, _ rh: CGFloat, _ c: Color, _ r: CGFloat = 6) {
                ctx.fill(Path(roundedRect: CGRect(x: x, y: y, width: rw, height: rh), cornerRadius: r), with: .color(c))
            }
            let legW: CGFloat = 4
            rect(x0 + 6, floor - legH, legW, legH, .brown, 1)
            rect(x0 + w - 6 - legW, floor - legH, legW, legH, .brown, 1)

            if sofa.kind == .ottoman {
                rect(x0, floor - h, w, h - legH, color, 10)
                return
            }
            let armW = 0.16 * scale
            let armH = CGFloat(min(0.64, sofa.height - 0.12)) * scale
            rect(x0 + armW * 0.5, floor - h, w - armW, h - legH, dark)               // sırt
            let n = max(1, sofa.seats)
            let iw = w - 2 * armW
            for i in 0..<n {
                let cw = iw / CGFloat(n)
                rect(x0 + armW + cw * CGFloat(i) + 1.5, floor - h + 4, cw - 3, h * 0.45, color)   // sırt minderi
                rect(x0 + armW + cw * CGFloat(i) + 1.5, floor - legH - 0.35 * scale, cw - 3, 0.14 * scale, color, 4)
            }
            rect(x0, floor - armH, armW, armH - legH, dark)                          // sol kol
            rect(x0 + w - armW, floor - armH, armW, armH - legH, dark)               // sağ kol
            rect(x0 + armW, floor - legH - 0.22 * scale, iw, 0.22 * scale, dark, 3) // oturak gövdesi
        }
    }
}

// MARK: - AR ekranı

struct ARViewContainer: UIViewRepresentable {
    let controller: ARController
    func makeUIView(context: Context) -> ARView { controller.arView }
    func updateUIView(_ uiView: ARView, context: Context) {}
}

struct ARScreen: View {
    let initial: Sofa
    @StateObject private var ar = ARController()
    @Environment(\.dismiss) private var dismiss
    @State private var picker: PickerMode?

    enum PickerMode: String, Identifiable { case add, replace; var id: String { rawValue } }

    var body: some View {
        ZStack {
            ARViewContainer(controller: ar).ignoresSafeArea()

            if ar.flash { Color.white.ignoresSafeArea().transition(.opacity) }

            VStack(spacing: 10) {
                topBar
                if let t = ar.toast { pill(t).transition(.move(edge: .top).combined(with: .opacity)) }
                Spacer()
                bottomPanel
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
        .animation(.easeOut(duration: 0.2), value: ar.toast)
        .animation(.easeOut(duration: 0.2), value: ar.selectedID)
        .animation(.easeOut(duration: 0.2), value: ar.pending)
        .onAppear {
            ar.start()
            ar.beginPlacing(initial)
        }
        .onDisappear { ar.pause() }
        .sheet(item: $picker) { mode in
            PickerSheet(title: mode == .add ? "Koltuk ekle" : "Bununla değiştir") { sofa in
                picker = nil
                if mode == .add { ar.beginPlacing(sofa) } else { ar.replaceSelected(with: sofa) }
            }
            .presentationDetents([.medium])
        }
        .statusBarHidden()
    }

    private var topBar: some View {
        HStack {
            circleButton("xmark") { dismiss() }
            Spacer()
            if !ar.trackingText.isEmpty { pill(ar.trackingText) }
            Spacer()
            circleButton("camera.fill") { ar.takeSnapshot() }
                .disabled(ar.placedCount == 0)
                .opacity(ar.placedCount == 0 ? 0.4 : 1)
        }
        .padding(.top, 8)
    }

    @ViewBuilder private var bottomPanel: some View {
        if let sofa = ar.pending {
            VStack(spacing: 10) {
                Text(ar.floorFound ? "Zeminde istediğin noktaya dokun" : "Telefonu yavaşça zemine doğru gezdir")
                    .font(.headline)
                Text("\(sofa.name) · \(sofa.sizeText)").font(.footnote).foregroundStyle(.secondary)
                if ar.placedCount > 0 {
                    Button("Vazgeç") { ar.cancelPlacing() }.font(.footnote.weight(.semibold))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        } else if let p = ar.selected {
            VStack(spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.sofa.name).font(.headline)
                        Text(p.sofa.isRealModel ? p.sofa.sizeText : "\(p.sofa.sizeText) · \(p.color.name)").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(ar.scalePercent == 100 ? "Gerçek ölçü" : "%\(ar.scalePercent)")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background((ar.scalePercent == 100 ? accent : .orange).opacity(0.25), in: Capsule())
                }
                HStack(spacing: 0) {
                    tool("rotate.right", "Döndür") { ar.rotateSelected() }
                    if !p.sofa.isRealModel {
                        tool("paintpalette", "Renk") { ar.cycleColor() }
                    }
                    tool("arrow.triangle.2.circlepath", "Değiştir") { picker = .replace }
                    tool("ruler", "%100") { ar.resetScale() }
                    tool("trash", "Sil", role: .destructive) { ar.deleteSelected() }
                }
                Text("Sürükle: taşı · İki parmakla çevir: döndür · Kıstır: boyut")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .padding(16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
            addButton
        } else {
            VStack(spacing: 10) {
                if ar.placedCount > 0 {
                    pill("Düzenlemek için bir koltuğa dokun")
                }
                addButton
            }
        }
    }

    private var addButton: some View {
        Button { picker = .add } label: {
            Label("Koltuk ekle", systemImage: "plus")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 18).padding(.vertical, 12)
                .background(accent, in: Capsule())
                .foregroundStyle(.black)
        }
    }

    private func tool(_ icon: String, _ title: String, role: ButtonRole? = nil, action: @escaping () -> Void) -> some View {
        Button(role: role, action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 18))
                Text(title).font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .foregroundStyle(role == .destructive ? Color.red : Color.primary)
        }
    }

    private func circleButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 16, weight: .semibold))
                .frame(width: 44, height: 44)
                .background(.ultraThinMaterial, in: Circle())
        }
        .foregroundStyle(.primary)
    }

    private func pill(_ t: String) -> some View {
        Text(t).font(.footnote.weight(.medium))
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
    }
}

struct PickerSheet: View {
    let title: String
    let onPick: (Sofa) -> Void

    var body: some View {
        NavigationStack {
            List(Sofa.catalog) { sofa in
                Button { onPick(sofa) } label: {
                    HStack(spacing: 14) {
                        SofaThumbnail(sofa: sofa, color: sofa.defaultColor.color).frame(width: 90, height: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(sofa.name).font(.subheadline.weight(.semibold))
                            Text(sofa.sizeText).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(sofa.priceText).font(.footnote)
                    }
                }
                .foregroundStyle(.primary)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
