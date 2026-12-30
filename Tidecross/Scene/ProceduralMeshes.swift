import Foundation
import RealityKit
import simd
import UIKit

struct RiderLivery {
    let bodyHex: UInt32
    let trimHex: UInt32
    let suitHex: UInt32
    let helmetHex: UInt32

    static func from(paint: BikePaint) -> RiderLivery {
        RiderLivery(bodyHex: paint.bodyHex, trimHex: paint.trimHex, suitHex: paint.suitHex, helmetHex: paint.helmetHex)
    }

    static func from(rival: RivalSpec) -> RiderLivery {
        RiderLivery(bodyHex: rival.bodyHex, trimHex: rival.trimHex, suitHex: rival.suitHex, helmetHex: rival.helmetHex)
    }
}

/// Shared procedural RealityKit meshes and materials so we build scenes fast with low memory.
@MainActor
enum MeshLibrary {
    static let gemMesh: MeshResource = {
        buildOctahedron(radius: 0.42, height: 0.68)
    }()

    static let goldGemMesh: MeshResource = {
        buildOctahedron(radius: 0.54, height: 0.86)
    }()

    static let wheelMesh: MeshResource = {
        MeshResource.generateCylinder(height: 0.22, radius: 0.35)
    }()

    static let hubMesh: MeshResource = {
        MeshResource.generateCylinder(height: 0.24, radius: 0.19)
    }()

    static let sprayMesh: MeshResource = {
        MeshResource.generateSphere(radius: 0.14)
    }()

    private static func buildOctahedron(radius r: Float, height h: Float) -> MeshResource {
        let top = SIMD3<Float>(0, h, 0)
        let bot = SIMD3<Float>(0, -h, 0)
        let p0 = SIMD3<Float>(r, 0, 0)
        let p1 = SIMD3<Float>(0, 0, r)
        let p2 = SIMD3<Float>(-r, 0, 0)
        let p3 = SIMD3<Float>(0, 0, -r)

        let faces: [(SIMD3<Float>, SIMD3<Float>, SIMD3<Float>)] = [
            (top, p1, p0), (top, p2, p1), (top, p3, p2), (top, p0, p3),
            (bot, p0, p1), (bot, p1, p2), (bot, p2, p3), (bot, p3, p0)
        ]

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        for (a, b, c) in faces {
            let n = simd_normalize(simd_cross(b - a, c - a))
            let base = UInt32(positions.count)
            positions.append(contentsOf: [a, b, c])
            normals.append(contentsOf: [n, n, n])
            indices.append(contentsOf: [base, base + 1, base + 2])
        }

        var desc = MeshDescriptor(name: "SeaGem")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? MeshResource.generateBox(size: r * 1.4)
    }

    static func buildSandbarMesh(course: Course, innerOnly: Bool) -> MeshResource {
        let step: Float = 8.0
        let startD: Float = -50
        let endD: Float = course.length + 140
        let rows = Int((endD - startD) / step) + 1

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity(rows * 2)
        normals.reserveCapacity(rows * 2)
        indices.reserveCapacity(rows * 6)

        for i in 0..<rows {
            let d = startD + Float(i) * step
            let cx = course.center(at: d)
            let hw = innerOnly
                ? max(2.2, course.halfWidth(at: d) - CourseMath.edgeWidth)
                : course.halfWidth(at: d) + 1.1
            let y: Float = innerOnly ? 0.02 : -0.06
            positions.append(SIMD3<Float>(cx - hw, y, -d))
            positions.append(SIMD3<Float>(cx + hw, y, -d))
            normals.append(SIMD3<Float>(0, 1, 0))
            normals.append(SIMD3<Float>(0, 1, 0))

            if i > 0 {
                let prev = UInt32((i - 1) * 2)
                let cur = UInt32(i * 2)
                indices.append(contentsOf: [prev, cur, prev + 1, prev + 1, cur, cur + 1])
            }
        }

        var desc = MeshDescriptor(name: innerOnly ? "DrySandbar" : "WetSandbar")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? MeshResource.generatePlane(width: 18, depth: course.length)
    }

    static func buildLighthouse(track: RaceTrack) -> Entity {
        let root = Entity()
        let whiteMat = SimpleMaterial(color: UIColor(hex: 0xF8FAFC), roughness: .float(0.55), isMetallic: false)
        let redMat = SimpleMaterial(color: UIColor(hex: 0xFF5A3C), roughness: .float(0.45), isMetallic: false)
        let darkMat = SimpleMaterial(color: UIColor(hex: 0x1E293B), roughness: .float(0.4), isMetallic: true)
        let glowMat = UnlitMaterial(color: UIColor(hex: 0xFFF3B0))
        let rockMat = SimpleMaterial(color: UIColor(hex: 0x64748B), roughness: .float(0.9), isMetallic: false)

        // Coastal rock foundation
        let base = ModelEntity(mesh: MeshResource.generateCylinder(height: 2.2, radius: 6.2), materials: [rockMat])
        base.position = SIMD3<Float>(0, 0.8, 0)
        root.addChild(base)

        // Striped lighthouse tower segments
        let segHeights: [(Float, Float, Bool)] = [
            (3.4, 2.55, false),
            (3.2, 2.25, true),
            (3.2, 1.98, false),
            (3.0, 1.72, true),
            (2.8, 1.50, false)
        ]
        var curY: Float = 1.8
        for (h, r, isRed) in segHeights {
            let seg = ModelEntity(mesh: MeshResource.generateCylinder(height: h, radius: r), materials: [isRed ? redMat : whiteMat])
            seg.position = SIMD3<Float>(0, curY + h * 0.5, 0)
            root.addChild(seg)
            curY += h
        }

        // Gallery deck + glowing lantern room + roof cone
        let gallery = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.45, radius: 1.95), materials: [darkMat])
        gallery.position = SIMD3<Float>(0, curY + 0.2, 0)
        root.addChild(gallery)

        let lantern = ModelEntity(mesh: MeshResource.generateCylinder(height: 1.9, radius: 1.15), materials: [glowMat])
        lantern.position = SIMD3<Float>(0, curY + 1.35, 0)
        root.addChild(lantern)

        let roof = ModelEntity(mesh: MeshResource.generateCone(height: 1.7, radius: 1.6), materials: [redMat])
        roof.position = SIMD3<Float>(0, curY + 3.1, 0)
        root.addChild(roof)

        // Finish arch banners flanking the sandbar entry
        let postMat = SimpleMaterial(color: UIColor(hex: track.accentHex), roughness: .float(0.35), isMetallic: false)
        for side: Float in [-1, 1] {
            let post = ModelEntity(mesh: MeshResource.generateCylinder(height: 5.5, radius: 0.22), materials: [postMat])
            post.position = SIMD3<Float>(side * 7.5, 2.75, 16)
            root.addChild(post)
        }
        let banner = ModelEntity(mesh: MeshResource.generateBox(width: 15.4, height: 0.9, depth: 0.24, cornerRadius: 0.12), materials: [whiteMat])
        banner.position = SIMD3<Float>(0, 5.2, 16)
        root.addChild(banner)

        return root
    }

    static func buildObstacle(item: CourseItem, theme: PropTheme) -> Entity {
        let root = Entity()
        switch item.kind {
        case .ramp:
            let woodMat = SimpleMaterial(color: UIColor(hex: 0xC9975B), roughness: .float(0.75), isMetallic: false)
            let stripeMat = UnlitMaterial(color: UIColor(hex: 0xFF5A3C))
            let deck = ModelEntity(mesh: MeshResource.generateBox(width: item.r * 1.9, height: 0.28, depth: 3.6, cornerRadius: 0.06), materials: [woodMat])
            deck.position = SIMD3<Float>(0, 0.42, 0)
            deck.orientation = simd_quatf(angle: 0.24, axis: SIMD3<Float>(1, 0, 0))
            root.addChild(deck)
            let chevron = ModelEntity(mesh: MeshResource.generateBox(width: item.r * 1.4, height: 0.06, depth: 0.55, cornerRadius: 0.02), materials: [stripeMat])
            chevron.position = SIMD3<Float>(0, 0.62, -0.4)
            chevron.orientation = simd_quatf(angle: 0.24, axis: SIMD3<Float>(1, 0, 0))
            root.addChild(chevron)

        case .pool:
            let poolMat = SimpleMaterial(color: UIColor(hex: 0x22B8CF, alpha: 0.85), roughness: .float(0.08), isMetallic: false)
            let disc = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.06, radius: item.r), materials: [poolMat])
            disc.position = SIMD3<Float>(0, 0.04, 0)
            root.addChild(disc)

        case .rock:
            let rockColor: UInt32 = theme == .reef ? 0x3F3A6B : (theme == .rust ? 0x8F4D3A : 0x7A7368)
            let rockMat = SimpleMaterial(color: UIColor(hex: rockColor), roughness: .float(0.85), isMetallic: false)
            let body = ModelEntity(mesh: MeshResource.generateBox(width: item.r * 1.65, height: item.r * 0.95, depth: item.r * 1.4, cornerRadius: item.r * 0.35), materials: [rockMat])
            body.position = SIMD3<Float>(0, item.r * 0.42, 0)
            root.addChild(body)

        case .tall:
            switch theme {
            case .kelp:
                let kelpMat = SimpleMaterial(color: UIColor(hex: 0x2B8A6E), roughness: .float(0.6), isMetallic: false)
                let tipMat = SimpleMaterial(color: UIColor(hex: 0x5EEAD4), roughness: .float(0.4), isMetallic: false)
                let stalk = ModelEntity(mesh: MeshResource.generateCylinder(height: 4.2, radius: item.r * 0.55), materials: [kelpMat])
                stalk.position = SIMD3<Float>(0, 2.1, 0)
                root.addChild(stalk)
                let bulb = ModelEntity(mesh: MeshResource.generateSphere(radius: item.r * 0.65), materials: [tipMat])
                bulb.position = SIMD3<Float>(0, 4.1, 0)
                root.addChild(bulb)

            case .reef:
                let coralMat = SimpleMaterial(color: UIColor(hex: 0xF472B6), roughness: .float(0.35), isMetallic: false)
                let glowMat = UnlitMaterial(color: UIColor(hex: 0x00F5D4))
                let spire = ModelEntity(mesh: MeshResource.generateCone(height: 3.4, radius: item.r * 0.85), materials: [coralMat])
                spire.position = SIMD3<Float>(0, 1.7, 0)
                root.addChild(spire)
                let ring = ModelEntity(mesh: MeshResource.generateSphere(radius: item.r * 0.36), materials: [glowMat])
                ring.position = SIMD3<Float>(0, 3.2, 0)
                root.addChild(ring)

            case .pier:
                let timberMat = SimpleMaterial(color: UIColor(hex: 0x5C4B3B), roughness: .float(0.85), isMetallic: false)
                let capMat = SimpleMaterial(color: UIColor(hex: 0x94A3B8), roughness: .float(0.45), isMetallic: true)
                let piling = ModelEntity(mesh: MeshResource.generateCylinder(height: 4.5, radius: item.r * 0.52), materials: [timberMat])
                piling.position = SIMD3<Float>(0, 2.25, 0)
                root.addChild(piling)
                let cap = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.28, radius: item.r * 0.62), materials: [capMat])
                cap.position = SIMD3<Float>(0, 4.45, 0)
                root.addChild(cap)

            case .rust, .ships:
                let rustMat = SimpleMaterial(color: UIColor(hex: 0xB4533C), roughness: .float(0.65), isMetallic: true)
                let stripeMat = SimpleMaterial(color: UIColor(hex: 0xFDE68A), roughness: .float(0.5), isMetallic: false)
                let hull = ModelEntity(mesh: MeshResource.generateBox(width: item.r * 1.4, height: 2.6, depth: item.r * 1.6, cornerRadius: 0.25), materials: [rustMat])
                hull.position = SIMD3<Float>(0, 1.2, 0)
                hull.orientation = simd_quatf(angle: 0.16, axis: SIMD3<Float>(0, 0, 1))
                root.addChild(hull)
                let band = ModelEntity(mesh: MeshResource.generateBox(width: item.r * 1.45, height: 0.35, depth: item.r * 1.65, cornerRadius: 0.05), materials: [stripeMat])
                band.position = SIMD3<Float>(0, 1.85, 0)
                root.addChild(band)
            }

        case .gem, .goldGem:
            let isGold = item.kind == .goldGem
            let mat = SimpleMaterial(
                color: UIColor(hex: isGold ? 0xFFD166 : 0x00F0FF),
                roughness: .float(0.12),
                isMetallic: true
            )
            let gem = ModelEntity(mesh: isGold ? goldGemMesh : gemMesh, materials: [mat])
            root.addChild(gem)

            let haloMat = UnlitMaterial(color: UIColor(hex: isGold ? 0xFFF3B0 : 0x99F6E4, alpha: 0.55))
            let ring = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.05, radius: isGold ? 0.62 : 0.48), materials: [haloMat])
            ring.position = SIMD3<Float>(0, -0.45, 0)
            root.addChild(ring)
        }
        return root
    }
}

/// Sculpted 3D Motorbike + Rider entity rig for both racing and the 3D Garage turntable.
@MainActor
final class BikeRig {
    let root = Entity()
    private let leanPivot = Entity()
    private let frontWheel = Entity()
    private let rearWheel = Entity()
    private let leftArmPivot = Entity()
    private let rightArmPivot = Entity()
    private var wheelAngle: Float = 0

    init(spec: BikeSpec, livery: RiderLivery, includeRider: Bool) {
        root.addChild(leanPivot)

        let bodyMat = SimpleMaterial(color: UIColor(hex: livery.bodyHex), roughness: .float(0.24), isMetallic: false)
        let trimMat = SimpleMaterial(color: UIColor(hex: livery.trimHex), roughness: .float(0.32), isMetallic: false)
        let darkMetal = SimpleMaterial(color: UIColor(hex: 0x1E293B), roughness: .float(0.35), isMetallic: true)
        let chromeMat = SimpleMaterial(color: UIColor(hex: 0xE2E8F0), roughness: .float(0.16), isMetallic: true)
        let tyreMat = SimpleMaterial(color: UIColor(hex: 0x141820), roughness: .float(0.82), isMetallic: false)
        let headlightMat = UnlitMaterial(color: UIColor(hex: 0xFFFBEB))
        let tailMat = UnlitMaterial(color: UIColor(hex: 0xFF3B30))

        let wheelbase: Float = spec.frame == .long ? 1.56 : (spec.frame == .scrambler ? 1.38 : 1.44)
        let wheelScale = spec.tyreRadius / 0.35

        // Front & Rear Wheels
        let wheelRot = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
        for (holder, zPos) in [(frontWheel, -wheelbase * 0.5), (rearWheel, wheelbase * 0.5)] {
            holder.position = SIMD3<Float>(0, spec.tyreRadius, zPos)
            let tyre = ModelEntity(mesh: MeshLibrary.wheelMesh, materials: [tyreMat])
            tyre.scale = SIMD3<Float>(wheelScale, 1.0, wheelScale)
            tyre.orientation = wheelRot
            let hub = ModelEntity(mesh: MeshLibrary.hubMesh, materials: [trimMat])
            hub.scale = SIMD3<Float>(wheelScale, 1.0, wheelScale)
            hub.orientation = wheelRot
            holder.addChild(tyre)
            holder.addChild(hub)
            leanPivot.addChild(holder)
        }

        // Engine block & swingarm
        let engine = ModelEntity(mesh: MeshResource.generateBox(width: 0.34, height: 0.36, depth: 0.62, cornerRadius: 0.08), materials: [darkMetal])
        engine.position = SIMD3<Float>(0, 0.44, 0.04)
        leanPivot.addChild(engine)

        // Sculpted fuel tank & main fairing
        let fairingLen: Float = spec.frame == .long ? 1.48 : 1.24
        let fairingHeight: Float = spec.frame == .scrambler ? 0.30 : 0.36
        let body = ModelEntity(mesh: MeshResource.generateBox(width: 0.44, height: fairingHeight, depth: fairingLen, cornerRadius: 0.14), materials: [bodyMat])
        body.position = SIMD3<Float>(0, 0.72, -0.06)
        leanPivot.addChild(body)

        // Nose cowling & trim stripe
        let nose = ModelEntity(mesh: MeshResource.generateBox(width: 0.38, height: 0.32, depth: 0.46, cornerRadius: 0.12), materials: [bodyMat])
        nose.position = SIMD3<Float>(0, 0.80, -wheelbase * 0.42)
        nose.orientation = simd_quatf(angle: -0.28, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(nose)

        let stripe = ModelEntity(mesh: MeshResource.generateBox(width: 0.46, height: 0.10, depth: fairingLen * 0.75, cornerRadius: 0.04), materials: [trimMat])
        stripe.position = SIMD3<Float>(0, 0.72, -0.04)
        leanPivot.addChild(stripe)

        // Front forks + handlebars
        for side: Float in [-1, 1] {
            let fork = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.66, radius: 0.036), materials: [chromeMat])
            fork.position = SIMD3<Float>(side * 0.14, 0.64, -wheelbase * 0.44)
            fork.orientation = simd_quatf(angle: 0.34, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(fork)
        }
        let bars = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.72, radius: 0.026), materials: [darkMetal])
        bars.position = SIMD3<Float>(0, 0.98, -wheelbase * 0.30)
        bars.orientation = wheelRot
        leanPivot.addChild(bars)

        // Headlight & tail light
        let headlight = ModelEntity(mesh: MeshResource.generateBox(width: 0.22, height: 0.11, depth: 0.06, cornerRadius: 0.03), materials: [headlightMat])
        headlight.position = SIMD3<Float>(0, 0.84, -wheelbase * 0.56)
        leanPivot.addChild(headlight)

        let taillight = ModelEntity(mesh: MeshResource.generateBox(width: 0.24, height: 0.09, depth: 0.06, cornerRadius: 0.03), materials: [tailMat])
        taillight.position = SIMD3<Float>(0, 0.78, wheelbase * 0.42)
        leanPivot.addChild(taillight)

        // Seat
        let seat = ModelEntity(mesh: MeshResource.generateBox(width: 0.32, height: 0.12, depth: 0.58, cornerRadius: 0.05), materials: [darkMetal])
        seat.position = SIMD3<Float>(0, 0.90, 0.24)
        leanPivot.addChild(seat)

        // Bike-specific extras
        if spec.extras.contains(.screen) {
            let glassMat = SimpleMaterial(color: UIColor(hex: 0xBAE6FD, alpha: 0.72), roughness: .float(0.08), isMetallic: false)
            let screen = ModelEntity(mesh: MeshResource.generateBox(width: 0.34, height: 0.38, depth: 0.04, cornerRadius: 0.02), materials: [glassMat])
            screen.position = SIMD3<Float>(0, 1.06, -wheelbase * 0.40)
            screen.orientation = simd_quatf(angle: -0.45, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(screen)
        }
        if spec.extras.contains(.pipes) {
            for side: Float in [-1, 1] {
                let pipe = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.78, radius: 0.055), materials: [chromeMat])
                pipe.position = SIMD3<Float>(side * 0.26, 0.46, 0.36)
                pipe.orientation = simd_quatf(angle: .pi * 0.46, axis: SIMD3<Float>(1, 0, 0))
                leanPivot.addChild(pipe)
            }
        }
        if spec.extras.contains(.guardBar) {
            let bar = ModelEntity(mesh: MeshResource.generateBox(width: 0.56, height: 0.08, depth: 0.18, cornerRadius: 0.04), materials: [chromeMat])
            bar.position = SIMD3<Float>(0, 0.52, -0.32)
            leanPivot.addChild(bar)
        }
        if spec.extras.contains(.boxes) {
            for side: Float in [-1, 1] {
                let box = ModelEntity(mesh: MeshResource.generateBox(width: 0.18, height: 0.30, depth: 0.42, cornerRadius: 0.05), materials: [trimMat])
                box.position = SIMD3<Float>(side * 0.30, 0.68, 0.38)
                leanPivot.addChild(box)
            }
        }

        // Stylized Articulated Rider
        if includeRider {
            let suitMat = SimpleMaterial(color: UIColor(hex: livery.suitHex), roughness: .float(0.55), isMetallic: false)
            let helmetMat = SimpleMaterial(color: UIColor(hex: livery.helmetHex), roughness: .float(0.20), isMetallic: false)
            let visorMat = SimpleMaterial(color: UIColor(hex: 0x0F172A), roughness: .float(0.08), isMetallic: true)

            let torso = ModelEntity(mesh: MeshResource.generateBox(width: 0.40, height: 0.54, depth: 0.26, cornerRadius: 0.12), materials: [suitMat])
            torso.position = SIMD3<Float>(0, 1.24, 0.14)
            torso.orientation = simd_quatf(angle: -0.34, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(torso)

            let helmet = ModelEntity(mesh: MeshResource.generateSphere(radius: 0.20), materials: [helmetMat])
            helmet.position = SIMD3<Float>(0, 1.62, 0.02)
            leanPivot.addChild(helmet)

            let visor = ModelEntity(mesh: MeshResource.generateBox(width: 0.34, height: 0.11, depth: 0.14, cornerRadius: 0.04), materials: [visorMat])
            visor.position = SIMD3<Float>(0, 1.63, -0.14)
            leanPivot.addChild(visor)

            // Arms (animated outward when Shoving!)
            for (pivot, side) in [(leftArmPivot, Float(-1)), (rightArmPivot, Float(1))] {
                pivot.position = SIMD3<Float>(side * 0.23, 1.38, 0.06)
                let arm = ModelEntity(mesh: MeshResource.generateBox(width: 0.12, height: 0.12, depth: 0.50, cornerRadius: 0.05), materials: [suitMat])
                arm.position = SIMD3<Float>(side * 0.04, -0.12, -0.22)
                arm.orientation = simd_quatf(angle: 0.42, axis: SIMD3<Float>(1, 0, 0))
                pivot.addChild(arm)
                leanPivot.addChild(pivot)
            }
        }
    }

    func updateVisuals(speed: Float, lean: Float, pitch: Float, reach: Float, crashed: Bool, dt: Float) {
        wheelAngle -= speed * dt * 2.5
        let spin = simd_quatf(angle: wheelAngle, axis: SIMD3<Float>(1, 0, 0))
        frontWheel.orientation = spin
        rearWheel.orientation = spin

        if crashed {
            leanPivot.orientation = simd_quatf(angle: 1.25, axis: SIMD3<Float>(0, 0, 1))
            leanPivot.position = SIMD3<Float>(0, -0.12, 0)
        } else {
            let qLean = simd_quatf(angle: -lean, axis: SIMD3<Float>(0, 0, 1))
            let qPitch = simd_quatf(angle: pitch, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.orientation = qLean * qPitch
            leanPivot.position = .zero
        }

        // Extend reaching arm cleanly when shoving left or right
        leftArmPivot.orientation = reach < -0.1 ? simd_quatf(angle: -1.1, axis: SIMD3<Float>(0, 1, 0)) : simd_quatf()
        rightArmPivot.orientation = reach > 0.1 ? simd_quatf(angle: 1.1, axis: SIMD3<Float>(0, 1, 0)) : simd_quatf()
    }
}
