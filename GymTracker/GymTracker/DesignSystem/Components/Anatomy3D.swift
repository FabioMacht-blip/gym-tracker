import SceneKit
import SwiftUI
import UIKit

// MARK: - SwiftUI-Hülle

/// Realistischer, drehbarer 3D-Körper (BodyParts3D). Trainierte Muskeln leuchten Lime.
/// Ziehen = drehen, Tippen = Muskel wählen, Doppeltippen = zurück nach vorne.
/// Ohne Modell-Datei fällt die Ansicht auf die gezeichnete Figur (`BodyMapPair`) zurück.
struct Body3DView: View {
    var intensity: [Muscle: Double]
    var selected: Muscle?
    var pulsing: Set<Muscle> = []
    var autoRotate = false
    var allowsZoom = false
    var showsControls = true
    /// Körperform (Muskel-/Fettschicht) für den Körper-Verlauf; `nil` = Grundform.
    var shape: BodyShape?
    var onTap: ((Muscle?) -> Void)?

    @State private var facing: BodySide = .front
    @State private var facingRequest = 0
    @Environment(\.colorScheme) private var colorScheme

    init(
        intensity: [Muscle: Double],
        selected: Muscle? = nil,
        pulsing: Set<Muscle> = [],
        autoRotate: Bool = false,
        allowsZoom: Bool = false,
        showsControls: Bool = true,
        shape: BodyShape? = nil,
        onTap: ((Muscle?) -> Void)? = nil
    ) {
        self.intensity = intensity
        self.selected = selected
        self.pulsing = pulsing
        self.autoRotate = autoRotate
        self.allowsZoom = allowsZoom
        self.showsControls = showsControls
        self.shape = shape
        self.onTap = onTap
    }

    var body: some View {
        if AnatomyModel.shared != nil {
            ZStack(alignment: .bottomTrailing) {
                AnatomySceneView(
                    intensity: intensity,
                    selected: selected,
                    pulsing: pulsing,
                    autoRotate: autoRotate && !UIAccessibility.isReduceMotionEnabled,
                    allowsZoom: allowsZoom,
                    facing: facing,
                    facingRequest: facingRequest,
                    isDark: colorScheme == .dark,
                    shape: shape,
                    onTap: onTap,
                    onFacingChange: { facing = $0 }
                )
                if showsControls {
                    Button {
                        Haptics.selection()
                        facing = facing == .front ? .back : .front
                        facingRequest += 1
                    } label: {
                        Label(facing == .front ? "Hinten" : "Vorne", systemImage: "arrow.triangle.2.circlepath")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, Spacing.m)
                            .padding(.vertical, Spacing.s)
                            .background(.ultraThinMaterial, in: Capsule())
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(facing == .front ? "Rückseite zeigen" : "Vorderseite zeigen")
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("3D-Körper")
        } else {
            BodyMapPair(intensity: intensity, pulsing: pulsing, showsLabels: true) { onTap?($0) }
        }
    }
}

// MARK: - SceneKit

struct AnatomySceneView: UIViewRepresentable {
    var intensity: [Muscle: Double]
    var selected: Muscle?
    var pulsing: Set<Muscle>
    var autoRotate: Bool
    var allowsZoom: Bool
    var facing: BodySide
    var facingRequest: Int
    var isDark: Bool
    var shape: BodyShape?
    var onTap: ((Muscle?) -> Void)?
    var onFacingChange: ((BodySide) -> Void)?

    func makeCoordinator() -> AnatomySceneCoordinator { AnatomySceneCoordinator() }

    func makeUIView(context: Context) -> SCNView {
        let coordinator = context.coordinator
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.scene = coordinator.scene
        view.pointOfView = coordinator.cameraNode
        view.autoenablesDefaultLighting = false
        coordinator.attach(to: view)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        let coordinator = context.coordinator
        coordinator.onTap = onTap
        coordinator.onFacingChange = onFacingChange
        coordinator.allowsZoom = allowsZoom
        coordinator.applyShape(shape)
        coordinator.apply(intensity: intensity, selected: selected, pulsing: pulsing, isDark: isDark)
        coordinator.setAutoRotate(autoRotate)
        if facingRequest != coordinator.handledFacingRequest {
            coordinator.handledFacingRequest = facingRequest
            coordinator.turn(to: facing)
        }
    }
}

@MainActor
final class AnatomySceneCoordinator: NSObject, UIGestureRecognizerDelegate {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    private let bodyNode = SCNNode()
    private var regionNodes: [Muscle: SCNNode] = [:]
    private var neutralMuscle: SCNNode?
    private var boneNode: SCNNode?
    private var skinNode: SCNNode?
    private weak var view: SCNView?

    var onTap: ((Muscle?) -> Void)?
    var onFacingChange: ((BodySide) -> Void)?
    var allowsZoom = false
    var handledFacingRequest = 0

    private var userInteracted = false
    private var lastState: String?
    private var lastReportedSide: BodySide = .front
    private var shape: BodyShape?
    private var shapeKey: String?

    private static let defaultDistance: Float = 3.9
    /// Markenfarbe Mint (#5FE0C0, etwas kräftiger als `Theme.mint`, damit trainierte Muskeln im 3D-Licht klar erkennbar sind).
    private static let lime = UIColor(red: 0.373, green: 0.878, blue: 0.753, alpha: 1)

    override init() {
        super.init()
        buildScene()
    }

    // MARK: Aufbau

    private func buildScene() {
        let camera = SCNCamera()
        camera.fieldOfView = 28
        camera.zNear = 0.1
        camera.zFar = 20
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0, Self.defaultDistance)
        scene.rootNode.addChildNode(cameraNode)

        // Licht hängt an der Kamera: Der Körper ist von jeder Seite gut ausgeleuchtet.
        let key = SCNLight()
        key.type = .directional
        key.intensity = 950
        let keyNode = SCNNode()
        keyNode.light = key
        keyNode.eulerAngles = SCNVector3(-0.45, 0.5, 0)
        cameraNode.addChildNode(keyNode)

        let fill = SCNLight()
        fill.type = .directional
        fill.intensity = 380
        let fillNode = SCNNode()
        fillNode.light = fill
        fillNode.eulerAngles = SCNVector3(-0.1, -0.7, 0)
        cameraNode.addChildNode(fillNode)

        let rim = SCNLight()
        rim.type = .directional
        rim.intensity = 380
        rim.color = UIColor(white: 1, alpha: 1)
        let rimNode = SCNNode()
        rimNode.light = rim
        rimNode.eulerAngles = SCNVector3(-0.3, .pi, 0)
        cameraNode.addChildNode(rimNode)

        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 260
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        scene.rootNode.addChildNode(bodyNode)
        guard let model = AnatomyModel.shared else { return }
        for group in model.groups {
            let node = SCNNode(geometry: group.makeGeometry())
            node.name = group.name
            node.categoryBitMask = 1 | 2
            if let muscle = group.muscle {
                regionNodes[muscle] = node
            } else if group.name == "skin" {
                node.categoryBitMask = 4
                node.renderingOrder = 10
                skinNode = node
            } else if group.name == "bone" {
                boneNode = node
            } else {
                neutralMuscle = node
            }
            bodyNode.addChildNode(node)
        }
        apply(intensity: [:], selected: nil, pulsing: [], isDark: true)
    }

    func attach(to view: SCNView) {
        self.view = view
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.delegate = self
        view.addGestureRecognizer(pan)

        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        pinch.delegate = self
        view.addGestureRecognizer(pinch)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        view.addGestureRecognizer(doubleTap)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.require(toFail: doubleTap)
        view.addGestureRecognizer(tap)
    }

    // MARK: Materialien

    func apply(intensity: [Muscle: Double], selected: Muscle?, pulsing: Set<Muscle>, isDark: Bool) {
        var parts: [String] = Muscle.allCases.map { muscle in
            let level: Double = intensity[muscle] ?? 0
            return muscle.rawValue + ":" + String(level)
        }
        parts.append("sel:" + (selected?.rawValue ?? "-"))
        parts.append("pulse:" + pulsing.map(\.rawValue).sorted().joined(separator: ","))
        parts.append(isDark ? "dark" : "light")
        parts.append(shape?.showsFatLayer == true ? "fat" : "-")
        let key = parts.joined(separator: "|")
        guard key != lastState else { return }
        let animated = lastState != nil
        lastState = key

        SCNTransaction.begin()
        SCNTransaction.animationDuration = animated ? 0.35 : 0
        let muscleBase = isDark
            ? UIColor(red: 0.50, green: 0.19, blue: 0.18, alpha: 1)
            : UIColor(red: 0.70, green: 0.33, blue: 0.31, alpha: 1)
        neutralMuscle?.geometry?.firstMaterial = Self.material(diffuse: muscleBase, emission: .black, shininess: 0.3)
        boneNode?.geometry?.firstMaterial = Self.material(
            diffuse: UIColor(red: 0.86, green: 0.82, blue: 0.72, alpha: 1), emission: .black, shininess: 0.2
        )
        skinNode?.geometry?.firstMaterial = Self.skinMaterial(isDark: isDark, fatLayer: shape?.showsFatLayer == true)

        for (muscle, node) in regionNodes {
            let level = min(max(intensity[muscle] ?? 0, 0), 1)
            let isSelected = muscle == selected
            // Wenig trainiert = nur leicht getönt, viel trainiert = volles Lime.
            let mix = level > 0 ? 0.12 + 0.88 * level : 0
            let diffuse = Self.blend(muscleBase, Self.lime, mix)
            // Kein Leuchten mehr: nur die ausgewählte Region hebt sich leicht ab.
            let emission = isSelected ? Self.lime.withAlphaComponent(1).scaled(0.25) : UIColor.black
            let material = node.geometry?.firstMaterial ?? SCNMaterial()
            Self.configure(material, diffuse: isSelected ? Self.lime : diffuse, emission: emission, shininess: 0.3)
            node.geometry?.firstMaterial = material

            node.removeAnimation(forKey: "pulse")
            if pulsing.contains(muscle) && !UIAccessibility.isReduceMotionEnabled {
                let pulse = CABasicAnimation(keyPath: "opacity")
                pulse.fromValue = 1
                pulse.toValue = 0.45
                pulse.duration = 0.9
                pulse.autoreverses = true
                pulse.repeatCount = .infinity
                node.addAnimation(pulse, forKey: "pulse")
            }
        }
        SCNTransaction.commit()
        // Neue Materialien (Haut, übrige Muskeln) brauchen wieder die Form.
        if let shape {
            for target in inflationTargets(from: shape, to: shape) {
                target.material.setValue(NSNumber(value: target.to), forKey: "inflate")
            }
        }
    }

    // MARK: Körperform

    /// Verschiebt jeden Punkt entlang seiner Normalen: Muskeln/Haut werden dicker, ohne sich zu lösen.
    private static let inflateShader = """
    #pragma arguments
    float inflate;
    #pragma body
    _geometry.position.xyz += _geometry.normal * inflate;
    """

    func applyShape(_ newShape: BodyShape?) {
        guard let newShape else { return }
        let key = newShape.key
        guard key != shapeKey else { return }
        let previous = shape
        shapeKey = key
        shape = newShape
        let targets = inflationTargets(from: previous ?? newShape, to: newShape)
        bodyNode.removeAction(forKey: "morph")
        guard previous != nil, !UIAccessibility.isReduceMotionEnabled else {
            for target in targets { target.material.setValue(NSNumber(value: target.to), forKey: "inflate") }
            return
        }
        let duration: CGFloat = 0.55
        let morph = SCNAction.customAction(duration: duration) { _, elapsed in
            let t = Float(min(1, elapsed / duration))
            let eased = t * t * (3 - 2 * t)
            for target in targets {
                target.material.setValue(NSNumber(value: target.from + (target.to - target.from) * eased), forKey: "inflate")
            }
        }
        bodyNode.runAction(morph, forKey: "morph")
    }

    private struct InflationTarget {
        let material: SCNMaterial
        let from: Float
        let to: Float
    }

    /// Materialien mit Form-Shader und ihre Start-/Zielwerte. Die Haut wächst mit den Muskeln mit.
    private func inflationTargets(from: BodyShape, to: BodyShape) -> [InflationTarget] {
        var result: [InflationTarget] = []
        func add(_ node: SCNNode?, _ a: Double, _ b: Double) {
            guard let material = node?.geometry?.firstMaterial else { return }
            if material.shaderModifiers?[.geometry] == nil {
                var modifiers = material.shaderModifiers ?? [:]
                modifiers[.geometry] = Self.inflateShader
                material.shaderModifiers = modifiers
            }
            result.append(InflationTarget(material: material, from: Float(a), to: Float(b)))
        }
        for (muscle, node) in regionNodes {
            add(node, from.muscleInflate[muscle] ?? 0, to.muscleInflate[muscle] ?? 0)
        }
        add(neutralMuscle, from.otherMuscleInflate, to.otherMuscleInflate)
        add(skinNode, from.fatInflate + from.otherMuscleInflate, to.fatInflate + to.otherMuscleInflate)
        return result
    }

    private static func material(diffuse: UIColor, emission: UIColor, shininess: CGFloat) -> SCNMaterial {
        let material = SCNMaterial()
        configure(material, diffuse: diffuse, emission: emission, shininess: shininess)
        return material
    }

    private static func configure(_ material: SCNMaterial, diffuse: UIColor, emission: UIColor, shininess: CGFloat) {
        material.lightingModel = .blinn
        material.diffuse.contents = diffuse
        material.emission.contents = emission
        material.specular.contents = UIColor(white: 0.35, alpha: 1)
        material.shininess = shininess
        material.isDoubleSided = false
    }

    /// Haut als feine, neutrale Kontur (Fresnel): sichtbar nur am Rand der Silhouette.
    private static func skinMaterial(isDark: Bool, fatLayer: Bool = false) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = UIColor.black
        material.blendMode = .add
        material.writesToDepthBuffer = false
        material.isDoubleSided = false
        // Im Körper-Verlauf ist die Haut als Fettschicht deutlicher sichtbar (leichte Füllung + Kontur).
        let strength = fatLayer ? (isDark ? "0.55" : "0.30") : (isDark ? "0.22" : "0.10")
        let fill = fatLayer ? (isDark ? "0.05" : "0.03") : "0.0"
        material.shaderModifiers = [
            .fragment: """
            float rim = 1.0 - saturate(dot(normalize(_surface.normal), normalize(_surface.view)));
            float glow = pow(rim, 3.0) * \(strength) + \(fill);
            _output.color = float4(float3(1.0, 1.0, 1.0) * glow, glow);
            """
        ]
        return material
    }

    private static func blend(_ a: UIColor, _ b: UIColor, _ t: Double) -> UIColor {
        var (ar, ag, ab, aa): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        var (br, bg, bb, ba): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        a.getRed(&ar, green: &ag, blue: &ab, alpha: &aa)
        b.getRed(&br, green: &bg, blue: &bb, alpha: &ba)
        let t = CGFloat(t)
        return UIColor(red: ar + (br - ar) * t, green: ag + (bg - ag) * t, blue: ab + (bb - ab) * t, alpha: 1)
    }

    // MARK: Bewegung

    func setAutoRotate(_ enabled: Bool) {
        let running = bodyNode.action(forKey: "spin") != nil
        if enabled && !userInteracted && !running {
            let spin = SCNAction.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 26))
            bodyNode.runAction(spin, forKey: "spin")
        } else if (!enabled || userInteracted) && running {
            bodyNode.removeAction(forKey: "spin")
        }
    }

    func turn(to side: BodySide) {
        stopSpinning()
        let current = bodyNode.eulerAngles.y
        let base: Float = side == .front ? 0 : .pi
        // Nächstliegenden gleichwertigen Winkel wählen, damit nicht mehrfach gedreht wird.
        let turns = ((current - base) / (2 * .pi)).rounded()
        let target = base + turns * 2 * .pi
        bodyNode.removeAction(forKey: "turn")
        let action = SCNAction.rotateTo(x: 0, y: CGFloat(target), z: 0, duration: 0.5, usesShortestUnitArc: false)
        action.timingMode = .easeInEaseOut
        bodyNode.runAction(action, forKey: "turn")
        lastReportedSide = side
    }

    private func stopSpinning() {
        userInteracted = true
        bodyNode.removeAction(forKey: "spin")
        bodyNode.removeAction(forKey: "inertia")
    }

    private func reportSide() {
        var angle = bodyNode.eulerAngles.y.truncatingRemainder(dividingBy: 2 * .pi)
        if angle < 0 { angle += 2 * .pi }
        let side: BodySide = (angle > .pi / 2 && angle < .pi * 1.5) ? .back : .front
        if side != lastReportedSide {
            lastReportedSide = side
            onFacingChange?(side)
        }
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let view else { return }
        switch gesture.state {
        case .began:
            stopSpinning()
            bodyNode.removeAction(forKey: "turn")
        case .changed:
            let dx = Float(gesture.translation(in: view).x)
            gesture.setTranslation(.zero, in: view)
            bodyNode.eulerAngles.y += dx * 0.012
            reportSide()
        case .ended, .cancelled:
            let velocity = Float(gesture.velocity(in: view).x)
            guard abs(velocity) > 80, !UIAccessibility.isReduceMotionEnabled else { reportSide(); return }
            let spin = SCNAction.rotateBy(x: 0, y: CGFloat(velocity * 0.0022), z: 0, duration: 0.8)
            spin.timingMode = .easeOut
            bodyNode.runAction(.sequence([spin, .run { [weak self] _ in
                Task { @MainActor in self?.reportSide() }
            }]), forKey: "inertia")
        default:
            break
        }
    }

    @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        guard allowsZoom else { return }
        if gesture.state == .changed {
            let distance = cameraNode.position.z / Float(gesture.scale)
            cameraNode.position.z = min(max(distance, 1.3), 5.5)
            gesture.scale = 1
        }
    }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        Haptics.selection()
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.4
        cameraNode.position = SCNVector3(0, 0, Self.defaultDistance)
        SCNTransaction.commit()
        turn(to: .front)
        onFacingChange?(.front)
    }

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        guard let view, let onTap else { return }
        let point = gesture.location(in: view)
        let hits = view.hitTest(point, options: [
            .categoryBitMask: 2,
            .searchMode: SCNHitTestSearchMode.closest.rawValue,
        ])
        let muscle = hits.first.flatMap { Muscle(rawValue: $0.node.name ?? "") }
        Haptics.selection()
        onTap(muscle)
    }

    // MARK: UIGestureRecognizerDelegate

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer, let view else {
            return gestureRecognizer is UIPinchGestureRecognizer ? allowsZoom : true
        }
        // Nur waagerechtes Ziehen dreht – senkrecht bleibt für das Scrollen.
        let velocity = pan.velocity(in: view)
        return abs(velocity.x) > abs(velocity.y)
    }
}

private extension UIColor {
    func scaled(_ factor: Double) -> UIColor {
        var (r, g, b, a): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
        getRed(&r, green: &g, blue: &b, alpha: &a)
        let f = CGFloat(factor)
        return UIColor(red: r * f, green: g * f, blue: b * f, alpha: 1)
    }
}

#Preview {
    Body3DView(intensity: [.chest: 1, .frontDelts: 0.6, .triceps: 0.5, .lats: 0.8, .quads: 0.3], selected: nil)
        .frame(height: 420)
        .padding()
        .background(Theme.background)
}
