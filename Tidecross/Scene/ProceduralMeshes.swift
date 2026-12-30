import CoreGraphics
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

/// Generates seamless procedural CoreGraphics textures for RealityKit materials (zero network, instant startup).
@MainActor
enum ProceduralTextures {
    private static var sandCache: [UInt32: TextureResource] = [:]
    private static var seaCache: [UInt32: TextureResource] = [:]

    static let rampTexture: TextureResource? = makeRampTexture()
    static let pierTexture: TextureResource? = makePierTexture()
    static let foamTexture: TextureResource? = makeFoamTexture()
    static let numberPlateTexture: TextureResource? = makeNumberPlateTexture()
    static let finishBannerTexture: TextureResource? = makeFinishBannerTexture()

    static func sandTexture(baseHex: UInt32, darkHex: UInt32) -> TextureResource? {
        if let cached = sandCache[baseHex] { return cached }
        let size = CGSize(width: 512, height: 512)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let w = size.width
            let h = size.height

            // Warm sunlit beach sand gradient across track width (slightly richer near edges)
            let baseColor = UIColor(hex: baseHex)
            let edgeColor = UIColor(hex: darkHex)
            let grad = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [edgeColor.cgColor, baseColor.cgColor, baseColor.cgColor, edgeColor.cgColor] as CFArray,
                locations: [0.0, 0.14, 0.86, 1.0]
            )!
            cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: w, y: 0), options: [])

            // Soft periodic wind-blown sand ripples (seamlessly tileable vertically)
            for row in 0..<24 {
                let yBase = CGFloat(row) * (h / 24.0)
                let path = UIBezierPath()
                path.move(to: CGPoint(x: 0, y: yBase))
                for step in stride(from: CGFloat(0), through: w, by: 16) {
                    let wave = sin(step / w * .pi * 4 + CGFloat(row) * 0.7) * 5.0
                    path.addLine(to: CGPoint(x: step, y: yBase + wave))
                }
                UIColor.white.withAlphaComponent(0.11).setStroke()
                path.lineWidth = 4.0
                path.stroke()

                UIColor(hex: darkHex, alpha: 0.14).setStroke()
                let shadowPath = path.copy() as! UIBezierPath
                shadowPath.apply(CGAffineTransform(translationX: 0, y: 3.5))
                shadowPath.lineWidth = 2.5
                shadowPath.stroke()
            }

            // Subtle racing tire ruts along the golden sandbar lanes
            for laneX in [w * 0.34, w * 0.50, w * 0.66] {
                UIColor(hex: darkHex, alpha: 0.18).setFill()
                cg.fill(CGRect(x: laneX - 7, y: 0, width: 14, height: h))
                UIColor.white.withAlphaComponent(0.08).setFill()
                cg.fill(CGRect(x: laneX + 7, y: 0, width: 4, height: h))
            }

            // Bright sunlit sand grain sparkles
            var seed: UInt64 = UInt64(baseHex) &+ 1337
            for _ in 0..<650 {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let x = CGFloat((seed >> 16) & 0x1FF)
                let y = CGFloat((seed >> 32) & 0x1FF)
                let bright = ((seed >> 8) & 1) == 0
                (bright ? UIColor.white.withAlphaComponent(0.18) : UIColor(hex: darkHex, alpha: 0.18)).setFill()
                cg.fill(CGRect(x: x, y: y, width: 2.5, height: 2.5))
            }
        }
        guard let cgImg = img.cgImage,
              let tex = try? TextureResource(image: cgImg, options: .init(semantic: .color))
        else { return nil }
        sandCache[baseHex] = tex
        return tex
    }

    static func seaTexture(seaHex: UInt32) -> TextureResource? {
        if let cached = seaCache[seaHex] { return cached }
        let size = CGSize(width: 512, height: 512)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let w = size.width
            let h = size.height

            UIColor(hex: seaHex).setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            // Sunlit turquoise caustics & shimmering wave bands (tileable)
            for i in 0..<28 {
                let y = CGFloat(i) * (h / 28.0)
                let path = UIBezierPath()
                path.move(to: CGPoint(x: 0, y: y))
                for x in stride(from: CGFloat(0), through: w, by: 16) {
                    let dy = sin((x / w) * .pi * 6 + CGFloat(i) * 0.9) * 6.0
                    path.addLine(to: CGPoint(x: x, y: y + dy))
                }
                UIColor(hex: 0x7CF7F0, alpha: 0.18).setStroke()
                path.lineWidth = 5.0
                path.stroke()

                UIColor(hex: 0x064E63, alpha: 0.16).setStroke()
                let deep = path.copy() as! UIBezierPath
                deep.apply(CGAffineTransform(translationX: 0, y: 6))
                deep.lineWidth = 4.0
                deep.stroke()
            }

            // Crisp white sparkling wave caps
            var seed: UInt64 = UInt64(seaHex) &+ 9001
            for _ in 0..<90 {
                seed = seed &* 6364136223846793005 &+ 1
                let x = CGFloat((seed >> 16) & 0x1FF)
                let y = CGFloat((seed >> 32) & 0x1FF)
                let len = CGFloat(14 + ((seed >> 8) & 0x1F))
                UIColor.white.withAlphaComponent(0.32).setFill()
                UIBezierPath(roundedRect: CGRect(x: x, y: y, width: len, height: 3.5), cornerRadius: 2).fill()
            }
        }
        guard let cgImg = img.cgImage,
              let tex = try? TextureResource(image: cgImg, options: .init(semantic: .color))
        else { return nil }
        seaCache[seaHex] = tex
        return tex
    }

    private static func makeFoamTexture() -> TextureResource? {
        let size = CGSize(width: 256, height: 256)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            cg.clear(CGRect(origin: .zero, size: size))

            // Bright crisp tropical seafoam lace strip
            let grad = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [
                    UIColor(hex: 0xE6FFFA, alpha: 0.15).cgColor,
                    UIColor(hex: 0xFFFFFF, alpha: 0.96).cgColor,
                    UIColor(hex: 0xFFFFFF, alpha: 0.92).cgColor,
                    UIColor(hex: 0xCCFBF1, alpha: 0.25).cgColor
                ] as CFArray,
                locations: [0.0, 0.28, 0.72, 1.0]
            )!
            cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: size.width, y: 0), options: [])

            for i in 0..<18 {
                let y = CGFloat(i) * (size.height / 18.0)
                let r = CGFloat(16 + (i % 3) * 6)
                UIColor.white.setFill()
                cg.fillEllipse(in: CGRect(x: size.width * 0.22 - r * 0.5, y: y, width: r * 1.4, height: r))
                cg.fillEllipse(in: CGRect(x: size.width * 0.65 - r * 0.5, y: y + 5, width: r * 1.2, height: r))
            }
        }
        guard let cgImg = img.cgImage else { return nil }
        return try? TextureResource(image: cgImg, options: .init(semantic: .color))
    }

    private static func makeRampTexture() -> TextureResource? {
        let size = CGSize(width: 256, height: 512)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let w = size.width
            let h = size.height

            // Warm coastal boardwalk planks
            UIColor(hex: 0xC88A4B).setFill()
            cg.fill(CGRect(origin: .zero, size: size))
            for i in 0..<14 {
                let y = CGFloat(i) * (h / 14.0)
                UIColor(hex: 0x7C4D22, alpha: 0.45).setFill()
                cg.fill(CGRect(x: 0, y: y, width: w, height: 3))
            }

            // Bold red & white arcade side strips
            for i in 0..<10 {
                let y = CGFloat(i) * (h / 10.0)
                (i % 2 == 0 ? UIColor(hex: 0xFF4B2B) : UIColor.white).setFill()
                cg.fill(CGRect(x: 0, y: y, width: 22, height: h / 10.0))
                cg.fill(CGRect(x: w - 22, y: y, width: 22, height: h / 10.0))
            }

            // 3 Bright glowing white & yellow launch chevrons pointing forward
            for idx in 0..<3 {
                let cy = h * (0.24 + CGFloat(idx) * 0.25)
                let chev = UIBezierPath()
                chev.move(to: CGPoint(x: 44, y: cy + 36))
                chev.addLine(to: CGPoint(x: w * 0.5, y: cy - 26))
                chev.addLine(to: CGPoint(x: w - 44, y: cy + 36))
                chev.addLine(to: CGPoint(x: w - 44, y: cy + 68))
                chev.addLine(to: CGPoint(x: w * 0.5, y: cy + 6))
                chev.addLine(to: CGPoint(x: 44, y: cy + 68))
                chev.close()
                UIColor(hex: idx == 0 ? 0xFFE600 : 0xFFFFFF).setFill()
                chev.fill()
            }
        }
        guard let cgImg = img.cgImage else { return nil }
        return try? TextureResource(image: cgImg, options: .init(semantic: .color))
    }

    private static func makePierTexture() -> TextureResource? {
        let size = CGSize(width: 512, height: 512)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let w = size.width
            let h = size.height
            let planks = 12
            let plankH = h / CGFloat(planks)
            for i in 0..<planks {
                let tone: UInt32 = (i % 3 == 0) ? 0xB98758 : ((i % 3 == 1) ? 0xC69464 : 0xAD7B4D)
                UIColor(hex: tone).setFill()
                cg.fill(CGRect(x: 0, y: CGFloat(i) * plankH, width: w, height: plankH - 3))
                UIColor(hex: 0x5B3A1E).setFill()
                cg.fill(CGRect(x: 0, y: CGFloat(i + 1) * plankH - 3, width: w, height: 3))
            }
        }
        guard let cgImg = img.cgImage else { return nil }
        return try? TextureResource(image: cgImg, options: .init(semantic: .color))
    }

    private static func makeNumberPlateTexture() -> TextureResource? {
        let size = CGSize(width: 256, height: 256)
        let img = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor(hex: 0xFFFDF5).setFill()
            UIBezierPath(roundedRect: CGRect(x: 8, y: 8, width: 240, height: 240), cornerRadius: 36).fill()
            UIColor(hex: 0x1E293B).setStroke()
            let border = UIBezierPath(roundedRect: CGRect(x: 18, y: 18, width: 220, height: 220), cornerRadius: 28)
            border.lineWidth = 12
            border.stroke()

            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 138, weight: .black),
                .foregroundColor: UIColor(hex: 0x111827)
            ]
            let text = NSString(string: "07")
            let sz = text.size(withAttributes: attrs)
            text.draw(at: CGPoint(x: (256 - sz.width) * 0.5, y: (256 - sz.height) * 0.5), withAttributes: attrs)
        }
        guard let cgImg = img.cgImage else { return nil }
        return try? TextureResource(image: cgImg, options: .init(semantic: .color))
    }

    private static func makeFinishBannerTexture() -> TextureResource? {
        let size = CGSize(width: 512, height: 128)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let cols = 16
            let rows = 4
            let cw = size.width / CGFloat(cols)
            let ch = size.height / CGFloat(rows)
            for r in 0..<rows {
                for c in 0..<cols {
                    ((r + c) % 2 == 0 ? UIColor.white : UIColor(hex: 0x111827)).setFill()
                    cg.fill(CGRect(x: CGFloat(c) * cw, y: CGFloat(r) * ch, width: cw, height: ch))
                }
            }
        }
        guard let cgImg = img.cgImage else { return nil }
        return try? TextureResource(image: cgImg, options: .init(semantic: .color))
    }
}

/// Shared procedural RealityKit meshes and materials so we build vibrant coastal scenes at 60-120 FPS.
@MainActor
enum MeshLibrary {
    static let gemMesh: MeshResource = buildOctahedron(radius: 0.55, height: 0.88)
    static let goldGemMesh: MeshResource = buildOctahedron(radius: 0.72, height: 1.12)
    static let wheelMesh: MeshResource = MeshResource.generateCylinder(height: 0.25, radius: 0.36)
    static let rimMesh: MeshResource = MeshResource.generateCylinder(height: 0.26, radius: 0.23)
    static let hubMesh: MeshResource = MeshResource.generateCylinder(height: 0.28, radius: 0.14)
    static let sprayMesh: MeshResource = MeshResource.generateSphere(radius: 0.18)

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

    /// Builds the curving golden dry sandbar or darker wet shoreline with verified upward (+Y) CCW winding and tiling UVs.
    static func buildSandbarMesh(course: Course, innerOnly: Bool) -> MeshResource {
        let step: Float = 6.0
        let startD: Float = -60
        let endD: Float = course.length + 180
        let rows = Int((endD - startD) / step) + 1

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity(rows * 2)
        normals.reserveCapacity(rows * 2)
        uvs.reserveCapacity(rows * 2)
        indices.reserveCapacity(rows * 6)

        for i in 0..<rows {
            let d = startD + Float(i) * step
            let cx = course.center(at: d)
            let hw = innerOnly
                ? max(2.8, course.halfWidth(at: d) - CourseMath.edgeWidth * 0.85)
                : course.halfWidth(at: d) + 1.4
            let y: Float = innerOnly ? 0.04 : -0.05
            let vCoord = d / 16.0

            positions.append(SIMD3<Float>(cx - hw, y, -d))
            positions.append(SIMD3<Float>(cx + hw, y, -d))
            normals.append(SIMD3<Float>(0, 1, 0))
            normals.append(SIMD3<Float>(0, 1, 0))
            uvs.append(SIMD2<Float>(0, vCoord))
            uvs.append(SIMD2<Float>(1, vCoord))

            if i > 0 {
                let prev = UInt32((i - 1) * 2)
                let cur = UInt32(i * 2)
                // CCW winding facing +Y: (prev, prev+1, cur) and (prev+1, cur+1, cur)
                indices.append(contentsOf: [prev, prev + 1, cur, prev + 1, cur + 1, cur])
            }
        }

        var desc = MeshDescriptor(name: innerOnly ? "DrySandbar" : "WetSandbar")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffer(uvs)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? MeshResource.generatePlane(width: 18, depth: course.length)
    }

    /// Builds bright white curling seafoam shoreline ribbons hugging the left (-1) or right (+1) sandbar edge.
    static func buildFoamStripMesh(course: Course, side: Float) -> MeshResource {
        let step: Float = 6.0
        let startD: Float = -60
        let endD: Float = course.length + 180
        let rows = Int((endD - startD) / step) + 1

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity(rows * 2)
        normals.reserveCapacity(rows * 2)
        uvs.reserveCapacity(rows * 2)
        indices.reserveCapacity(rows * 6)

        for i in 0..<rows {
            let d = startD + Float(i) * step
            let cx = course.center(at: d)
            let edge = course.halfWidth(at: d) + 1.15
            let ripple = sin(d * 0.17 + side * 1.4) * 0.55
            let foamWidth: Float = 2.4 + sin(d * 0.09) * 0.45

            let xA = side < 0 ? (cx - edge - foamWidth + ripple) : (cx + edge - 0.35 + ripple)
            let xB = side < 0 ? (cx - edge + 0.35 + ripple) : (cx + edge + foamWidth + ripple)
            let y: Float = -0.14
            let vCoord = d / 10.0

            positions.append(SIMD3<Float>(xA, y, -d))
            positions.append(SIMD3<Float>(xB, y, -d))
            normals.append(SIMD3<Float>(0, 1, 0))
            normals.append(SIMD3<Float>(0, 1, 0))
            uvs.append(SIMD2<Float>(0, vCoord))
            uvs.append(SIMD2<Float>(1, vCoord))

            if i > 0 {
                let prev = UInt32((i - 1) * 2)
                let cur = UInt32(i * 2)
                indices.append(contentsOf: [prev, prev + 1, cur, prev + 1, cur + 1, cur])
            }
        }

        var desc = MeshDescriptor(name: side < 0 ? "LeftFoam" : "RightFoam")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffer(uvs)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? MeshResource.generatePlane(width: 2, depth: course.length)
    }

    /// Stylized tropical coastal sea-stack cliff with lush green top and optional swaying palm trees.
    static func buildCoastalCliff(height: Float, width: Float, withPalm: Bool, isNight: Bool) -> Entity {
        let root = Entity()
        let cliffMat = SimpleMaterial(
            color: UIColor(hex: isNight ? 0x3A355E : 0xD2A06B),
            roughness: .float(0.88),
            isMetallic: false
        )
        let darkRockMat = SimpleMaterial(
            color: UIColor(hex: isNight ? 0x242042 : 0x9C7046),
            roughness: .float(0.92),
            isMetallic: false
        )
        let grassMat = SimpleMaterial(
            color: UIColor(hex: isNight ? 0x1E6B5C : 0x45B649),
            roughness: .float(0.75),
            isMetallic: false
        )

        // Main terraced sandstone block
        let mainCliff = ModelEntity(
            mesh: MeshResource.generateBox(width: width, height: height, depth: width * 0.85, cornerRadius: width * 0.14),
            materials: [cliffMat]
        )
        mainCliff.position = SIMD3<Float>(0, height * 0.42, 0)
        root.addChild(mainCliff)

        // Secondary shoulder outcrop for organic silhouette
        let shoulder = ModelEntity(
            mesh: MeshResource.generateBox(width: width * 0.62, height: height * 0.62, depth: width * 0.72, cornerRadius: width * 0.12),
            materials: [darkRockMat]
        )
        shoulder.position = SIMD3<Float>(width * 0.36, height * 0.24, width * 0.18)
        root.addChild(shoulder)

        // Lush tropical green grass cap
        let cap = ModelEntity(
            mesh: MeshResource.generateBox(width: width * 0.96, height: 1.4, depth: width * 0.82, cornerRadius: 0.6),
            materials: [grassMat]
        )
        cap.position = SIMD3<Float>(0, height * 0.88, 0)
        root.addChild(cap)

        // White surf ring around the cliff base
        let ringMat = UnlitMaterial(color: UIColor(hex: 0xFFFFFF, alpha: 0.65))
        let baseFoam = ModelEntity(
            mesh: MeshResource.generateCylinder(height: 0.12, radius: width * 0.74),
            materials: [ringMat]
        )
        baseFoam.position = SIMD3<Float>(0, -0.22, 0)
        root.addChild(baseFoam)

        if withPalm {
            let palm = buildPalmTree(scale: 1.35)
            palm.position = SIMD3<Float>(0, height * 0.92, 0)
            root.addChild(palm)
        }
        return root
    }

    static func buildPalmTree(scale: Float = 1.0) -> Entity {
        let root = Entity()
        let trunkMat = SimpleMaterial(color: UIColor(hex: 0x9E6B40), roughness: .float(0.85), isMetallic: false)
        let leafMat = SimpleMaterial(color: UIColor(hex: 0x22C55E), roughness: .float(0.55), isMetallic: false)
        let brightLeafMat = SimpleMaterial(color: UIColor(hex: 0x4ADE80), roughness: .float(0.5), isMetallic: false)

        // Gently curved 3-segment trunk
        var curPos = SIMD3<Float>(0, 0, 0)
        for seg in 0..<3 {
            let tilt = Float(seg) * 0.14
            let h: Float = 2.0 * scale
            let r: Float = (0.32 - Float(seg) * 0.06) * scale
            let piece = ModelEntity(mesh: MeshResource.generateCylinder(height: h, radius: r), materials: [trunkMat])
            piece.position = curPos + SIMD3<Float>(sin(tilt) * h * 0.5, h * 0.48, 0)
            piece.orientation = simd_quatf(angle: -tilt, axis: SIMD3<Float>(0, 0, 1))
            root.addChild(piece)
            curPos += SIMD3<Float>(sin(tilt) * h * 0.85, h * 0.86, 0)
        }

        // 6 bold arched palm fronds radiating from crown
        for idx in 0..<6 {
            let yaw = Float(idx) * (.pi / 3.0)
            let frond = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.72 * scale, height: 0.14 * scale, depth: 3.1 * scale, cornerRadius: 0.06 * scale),
                materials: [idx % 2 == 0 ? leafMat : brightLeafMat]
            )
            let holder = Entity()
            holder.position = curPos
            holder.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            frond.position = SIMD3<Float>(0, 0.12 * scale, -1.45 * scale)
            frond.orientation = simd_quatf(angle: -0.32, axis: SIMD3<Float>(1, 0, 0))
            holder.addChild(frond)
            root.addChild(holder)
        }
        return root
    }

    static func buildSurfboardCluster() -> Entity {
        let root = Entity()
        let colors: [UInt32] = [0xFF5A3C, 0x06D6A0, 0xFFD166]
        let offsets: [(Float, Float, Float)] = [(-0.85, -0.18, 0.14), (0.0, 0.08, -0.06), (0.88, 0.20, 0.16)]
        for i in 0..<3 {
            let mat = SimpleMaterial(color: UIColor(hex: colors[i]), roughness: .float(0.22), isMetallic: false)
            let stripeMat = SimpleMaterial(color: .white, roughness: .float(0.25), isMetallic: false)
            let board = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.56, height: 2.35, depth: 0.10, cornerRadius: 0.26),
                materials: [mat]
            )
            let stripe = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.14, height: 1.9, depth: 0.12, cornerRadius: 0.05),
                materials: [stripeMat]
            )
            board.addChild(stripe)
            board.position = SIMD3<Float>(offsets[i].0, 1.05, offsets[i].2)
            board.orientation = simd_quatf(angle: offsets[i].1, axis: SIMD3<Float>(0, 0, 1))
            root.addChild(board)
        }
        return root
    }

    static func buildCloudCluster(scale: Float) -> Entity {
        let root = Entity()
        let mat = UnlitMaterial(color: UIColor(hex: 0xFFFFFF, alpha: 0.88))
        let puffs: [(Float, Float, Float, Float)] = [
            (0, 0, 0, 4.2),
            (-3.4, -0.6, 0.4, 3.0),
            (3.6, -0.5, -0.3, 3.2),
            (1.2, 1.2, 0.2, 2.8)
        ]
        for (x, y, z, r) in puffs {
            let s = ModelEntity(mesh: MeshResource.generateSphere(radius: r * scale), materials: [mat])
            s.position = SIMD3<Float>(x * scale, y * scale, z * scale)
            s.scale = SIMD3<Float>(1.25, 0.72, 0.85)
            root.addChild(s)
        }
        return root
    }

    static func buildLighthouse(track: RaceTrack) -> Entity {
        let root = Entity()
        let whiteMat = SimpleMaterial(color: UIColor(hex: 0xFFFDF8), roughness: .float(0.45), isMetallic: false)
        let redMat = SimpleMaterial(color: UIColor(hex: 0xFF4B2B), roughness: .float(0.38), isMetallic: false)
        let darkMat = SimpleMaterial(color: UIColor(hex: 0x1E293B), roughness: .float(0.4), isMetallic: true)
        let glowMat = UnlitMaterial(color: UIColor(hex: 0xFFF3B0))
        let rockMat = SimpleMaterial(color: UIColor(hex: 0xA88B68), roughness: .float(0.9), isMetallic: false)
        let grassMat = SimpleMaterial(color: UIColor(hex: 0x45B649), roughness: .float(0.8), isMetallic: false)

        // Coastal rocky headland base
        let base = ModelEntity(mesh: MeshResource.generateCylinder(height: 3.4, radius: 9.2), materials: [rockMat])
        base.position = SIMD3<Float>(0, 1.2, 0)
        root.addChild(base)

        let turf = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.6, radius: 8.4), materials: [grassMat])
        turf.position = SIMD3<Float>(0, 2.95, 0)
        root.addChild(turf)

        // Iconic tall red-and-white striped lighthouse tower
        let segHeights: [(Float, Float, Bool)] = [
            (4.4, 3.2, false),
            (4.0, 2.85, true),
            (4.0, 2.52, false),
            (3.8, 2.20, true),
            (3.6, 1.92, false),
            (3.2, 1.68, true)
        ]
        var curY: Float = 3.0
        for (h, r, isRed) in segHeights {
            let seg = ModelEntity(mesh: MeshResource.generateCylinder(height: h, radius: r), materials: [isRed ? redMat : whiteMat])
            seg.position = SIMD3<Float>(0, curY + h * 0.5, 0)
            root.addChild(seg)
            curY += h
        }

        // Gallery deck + glowing golden lantern + roof dome
        let gallery = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.6, radius: 2.35), materials: [darkMat])
        gallery.position = SIMD3<Float>(0, curY + 0.3, 0)
        root.addChild(gallery)

        let lantern = ModelEntity(mesh: MeshResource.generateCylinder(height: 2.6, radius: 1.45), materials: [glowMat])
        lantern.position = SIMD3<Float>(0, curY + 1.85, 0)
        root.addChild(lantern)

        let roof = ModelEntity(mesh: MeshResource.generateCone(height: 2.3, radius: 2.0), materials: [redMat])
        roof.position = SIMD3<Float>(0, curY + 4.1, 0)
        root.addChild(roof)

        // Keeper cottage next to tower
        let cottage = ModelEntity(mesh: MeshResource.generateBox(width: 4.5, height: 3.0, depth: 3.8, cornerRadius: 0.12), materials: [whiteMat])
        cottage.position = SIMD3<Float>(4.4, 4.3, 1.2)
        root.addChild(cottage)
        let cottageRoof = ModelEntity(mesh: MeshResource.generateCone(height: 1.9, radius: 3.4), materials: [redMat])
        cottageRoof.position = SIMD3<Float>(4.4, 6.7, 1.2)
        root.addChild(cottageRoof)

        // Vibrant checkered Finish Arch spanning the sandbar entry
        let postMat = SimpleMaterial(color: UIColor(hex: track.accentHex), roughness: .float(0.3), isMetallic: false)
        for side: Float in [-1, 1] {
            let post = ModelEntity(mesh: MeshResource.generateCylinder(height: 7.2, radius: 0.32), materials: [postMat])
            post.position = SIMD3<Float>(side * 8.4, 3.6, 20)
            root.addChild(post)
        }

        var bannerMat = PhysicallyBasedMaterial()
        if let tex = ProceduralTextures.finishBannerTexture {
            bannerMat.baseColor = .init(tint: .white, texture: .init(tex))
        } else {
            bannerMat.baseColor = .init(tint: .white)
        }
        bannerMat.roughness = .init(floatLiteral: 0.35)
        let banner = ModelEntity(mesh: MeshResource.generateBox(width: 17.4, height: 1.5, depth: 0.32, cornerRadius: 0.14), materials: [bannerMat])
        banner.position = SIMD3<Float>(0, 6.8, 20)
        root.addChild(banner)

        return root
    }

    static func buildObstacle(item: CourseItem, theme: PropTheme) -> Entity {
        let root = Entity()
        switch item.kind {
        case .ramp:
            var rampMat = PhysicallyBasedMaterial()
            if let tex = ProceduralTextures.rampTexture {
                rampMat.baseColor = .init(tint: .white, texture: .init(tex))
            } else {
                rampMat.baseColor = .init(tint: UIColor(hex: 0xD99A52))
            }
            rampMat.roughness = .init(floatLiteral: 0.65)
            let frameMat = SimpleMaterial(color: UIColor(hex: 0x6B4226), roughness: .float(0.85), isMetallic: false)

            let deck = ModelEntity(
                mesh: MeshResource.generateBox(width: item.r * 2.15, height: 0.30, depth: 4.4, cornerRadius: 0.06),
                materials: [rampMat]
            )
            deck.position = SIMD3<Float>(0, 0.56, 0)
            deck.orientation = simd_quatf(angle: 0.25, axis: SIMD3<Float>(1, 0, 0))
            root.addChild(deck)

            // Timber side supports under the ramp
            for side: Float in [-1, 1] {
                let leg = ModelEntity(mesh: MeshResource.generateBox(width: 0.26, height: 1.0, depth: 0.32), materials: [frameMat])
                leg.position = SIMD3<Float>(side * (item.r * 0.92), 0.5, -1.7)
                root.addChild(leg)
            }

        case .pool:
            let poolMat = SimpleMaterial(color: UIColor(hex: 0x17D4E8, alpha: 0.92), roughness: .float(0.06), isMetallic: false)
            let rimMat = UnlitMaterial(color: UIColor(hex: 0xFFFFFF, alpha: 0.72))
            let outer = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.05, radius: item.r * 1.12), materials: [rimMat])
            outer.position = SIMD3<Float>(0, 0.05, 0)
            root.addChild(outer)
            let disc = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.08, radius: item.r), materials: [poolMat])
            disc.position = SIMD3<Float>(0, 0.06, 0)
            root.addChild(disc)

        case .rock:
            let rockColor: UInt32 = theme == .reef ? 0x5B4B9E : (theme == .rust ? 0xA8553A : 0x8F7F6E)
            let rockMat = SimpleMaterial(color: UIColor(hex: rockColor), roughness: .float(0.84), isMetallic: false)
            let body = ModelEntity(
                mesh: MeshResource.generateBox(width: item.r * 1.75, height: item.r * 1.05, depth: item.r * 1.5, cornerRadius: item.r * 0.38),
                materials: [rockMat]
            )
            body.position = SIMD3<Float>(0, item.r * 0.48, 0)
            root.addChild(body)

        case .tall:
            switch theme {
            case .kelp:
                let kelpMat = SimpleMaterial(color: UIColor(hex: 0x16A34A), roughness: .float(0.55), isMetallic: false)
                let tipMat = UnlitMaterial(color: UIColor(hex: 0x5EEAD4))
                let stalk = ModelEntity(mesh: MeshResource.generateCylinder(height: 4.4, radius: item.r * 0.56), materials: [kelpMat])
                stalk.position = SIMD3<Float>(0, 2.2, 0)
                root.addChild(stalk)
                let bulb = ModelEntity(mesh: MeshResource.generateSphere(radius: item.r * 0.7), materials: [tipMat])
                bulb.position = SIMD3<Float>(0, 4.3, 0)
                root.addChild(bulb)

            case .reef:
                let coralMat = SimpleMaterial(color: UIColor(hex: 0xF472B6), roughness: .float(0.32), isMetallic: false)
                let glowMat = UnlitMaterial(color: UIColor(hex: 0x00F5D4))
                let spire = ModelEntity(mesh: MeshResource.generateCone(height: 3.8, radius: item.r * 0.88), materials: [coralMat])
                spire.position = SIMD3<Float>(0, 1.9, 0)
                root.addChild(spire)
                let ring = ModelEntity(mesh: MeshResource.generateSphere(radius: item.r * 0.42), materials: [glowMat])
                ring.position = SIMD3<Float>(0, 3.6, 0)
                root.addChild(ring)

            case .pier:
                let timberMat = SimpleMaterial(color: UIColor(hex: 0x6D4C3D), roughness: .float(0.82), isMetallic: false)
                let capMat = SimpleMaterial(color: UIColor(hex: 0xFFD166), roughness: .float(0.35), isMetallic: true)
                let piling = ModelEntity(mesh: MeshResource.generateCylinder(height: 4.8, radius: item.r * 0.54), materials: [timberMat])
                piling.position = SIMD3<Float>(0, 2.4, 0)
                root.addChild(piling)
                let cap = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.34, radius: item.r * 0.68), materials: [capMat])
                cap.position = SIMD3<Float>(0, 4.8, 0)
                root.addChild(cap)

            case .rust, .ships:
                let rustMat = SimpleMaterial(color: UIColor(hex: 0xD95338), roughness: .float(0.55), isMetallic: true)
                let stripeMat = SimpleMaterial(color: UIColor(hex: 0xFFE66D), roughness: .float(0.4), isMetallic: false)
                let hull = ModelEntity(
                    mesh: MeshResource.generateBox(width: item.r * 1.45, height: 2.8, depth: item.r * 1.65, cornerRadius: 0.25),
                    materials: [rustMat]
                )
                hull.position = SIMD3<Float>(0, 1.3, 0)
                hull.orientation = simd_quatf(angle: 0.16, axis: SIMD3<Float>(0, 0, 1))
                root.addChild(hull)
                let band = ModelEntity(
                    mesh: MeshResource.generateBox(width: item.r * 1.52, height: 0.42, depth: item.r * 1.72, cornerRadius: 0.06),
                    materials: [stripeMat]
                )
                band.position = SIMD3<Float>(0, 1.95, 0)
                root.addChild(band)
            }

        case .gem, .goldGem:
            let isGold = item.kind == .goldGem
            // Vivid self-illuminated crystal appearance so gems pop dramatically from far down the sandbar!
            let gemMat = UnlitMaterial(color: UIColor(hex: isGold ? 0xFFD93D : 0x19F0FF))
            let coreMat = UnlitMaterial(color: UIColor(hex: isGold ? 0xFFFBEB : 0xE0FFFF))

            let gem = ModelEntity(mesh: isGold ? goldGemMesh : gemMesh, materials: [gemMat])
            root.addChild(gem)

            let inner = ModelEntity(mesh: isGold ? gemMesh : gemMesh, materials: [coreMat])
            inner.scale = SIMD3<Float>(repeating: isGold ? 0.62 : 0.48)
            root.addChild(inner)

            // Crisp glowing halo disc on the sandbar below the gem
            let haloMat = UnlitMaterial(color: UIColor(hex: isGold ? 0xFFE066 : 0x5EEAD4, alpha: 0.65))
            let ring = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.05, radius: isGold ? 0.82 : 0.64), materials: [haloMat])
            ring.position = SIMD3<Float>(0, -0.58, 0)
            root.addChild(ring)
        }
        return root
    }
}

/// High-detail sculpted Arcade Pop 3D Motorbike + Articulated Rider with nitro flames and ground contact shadow.
@MainActor
final class BikeRig {
    let root = Entity()
    private let leanPivot = Entity()
    private let frontWheel = Entity()
    private let rearWheel = Entity()
    private let leftArmPivot = Entity()
    private let rightArmPivot = Entity()
    private let nitroContainer = Entity()
    private var wheelAngle: Float = 0

    init(spec: BikeSpec, livery: RiderLivery, includeRider: Bool) {
        // Ground contact shadow directly underneath the bike so it feels planted on golden sand
        let shadowMat = UnlitMaterial(color: UIColor(hex: 0x1B140C, alpha: 0.42))
        let shadow = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.02, radius: 0.95), materials: [shadowMat])
        shadow.scale = SIMD3<Float>(0.78, 1.0, 1.38)
        shadow.position = SIMD3<Float>(0, 0.03, 0.02)
        root.addChild(shadow)

        root.addChild(leanPivot)

        let bodyMat = SimpleMaterial(color: UIColor(hex: livery.bodyHex), roughness: .float(0.18), isMetallic: false)
        let trimMat = SimpleMaterial(color: UIColor(hex: livery.trimHex), roughness: .float(0.24), isMetallic: false)
        let darkMetal = SimpleMaterial(color: UIColor(hex: 0x1F2937), roughness: .float(0.32), isMetallic: true)
        let gunmetal = SimpleMaterial(color: UIColor(hex: 0x475569), roughness: .float(0.34), isMetallic: true)
        let chromeMat = SimpleMaterial(color: UIColor(hex: 0xF1F5F9), roughness: .float(0.12), isMetallic: true)
        let goldMat = SimpleMaterial(color: UIColor(hex: 0xFACC15), roughness: .float(0.22), isMetallic: true)
        let tyreMat = SimpleMaterial(color: UIColor(hex: 0x151922), roughness: .float(0.84), isMetallic: false)
        let seatMat = SimpleMaterial(color: UIColor(hex: 0x292524), roughness: .float(0.75), isMetallic: false)
        let headlightMat = UnlitMaterial(color: UIColor(hex: 0xFFFBEB))
        let tailMat = UnlitMaterial(color: UIColor(hex: 0xFF2D20))

        let wheelbase: Float = spec.frame == .long ? 1.62 : (spec.frame == .scrambler ? 1.44 : 1.50)
        let wheelScale = spec.tyreRadius / 0.36

        // Front & Rear Chunky Sport/Dirt Wheels with colored rims & chrome brake hubs
        let wheelRot = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
        for (holder, zPos) in [(frontWheel, -wheelbase * 0.5), (rearWheel, wheelbase * 0.5)] {
            holder.position = SIMD3<Float>(0, spec.tyreRadius, zPos)
            let tyre = ModelEntity(mesh: MeshLibrary.wheelMesh, materials: [tyreMat])
            tyre.scale = SIMD3<Float>(wheelScale, 1.0, wheelScale)
            tyre.orientation = wheelRot

            let rim = ModelEntity(mesh: MeshLibrary.rimMesh, materials: [trimMat])
            rim.scale = SIMD3<Float>(wheelScale, 1.0, wheelScale)
            rim.orientation = wheelRot

            let hub = ModelEntity(mesh: MeshLibrary.hubMesh, materials: [chromeMat])
            hub.scale = SIMD3<Float>(wheelScale, 1.0, wheelScale)
            hub.orientation = wheelRot

            holder.addChild(tyre)
            holder.addChild(rim)
            holder.addChild(hub)
            leanPivot.addChild(holder)
        }

        // Exposed engine block, cylinder heads, skid plate & rear swingarm
        let engine = ModelEntity(mesh: MeshResource.generateBox(width: 0.38, height: 0.38, depth: 0.58, cornerRadius: 0.08), materials: [gunmetal])
        engine.position = SIMD3<Float>(0, 0.48, 0.05)
        leanPivot.addChild(engine)

        let skidPlate = ModelEntity(mesh: MeshResource.generateBox(width: 0.34, height: 0.07, depth: 0.54, cornerRadius: 0.03), materials: [goldMat])
        skidPlate.position = SIMD3<Float>(0, 0.28, -0.02)
        skidPlate.orientation = simd_quatf(angle: -0.20, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(skidPlate)

        let swingarm = ModelEntity(mesh: MeshResource.generateBox(width: 0.32, height: 0.10, depth: 0.62, cornerRadius: 0.04), materials: [darkMetal])
        swingarm.position = SIMD3<Float>(0, 0.38, wheelbase * 0.28)
        leanPivot.addChild(swingarm)

        // Bright teal/gold rear coil shock
        let shock = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.42, radius: 0.055), materials: [SimpleMaterial(color: UIColor(hex: 0x14B8A6), roughness: .float(0.25), isMetallic: true)])
        shock.position = SIMD3<Float>(0, 0.62, 0.32)
        shock.orientation = simd_quatf(angle: -0.35, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(shock)

        // Sculpted angled dirtbike/sport fuel tank + side cowls
        let tank = ModelEntity(mesh: MeshResource.generateBox(width: 0.46, height: 0.34, depth: 0.72, cornerRadius: 0.14), materials: [bodyMat])
        tank.position = SIMD3<Float>(0, 0.82, -0.14)
        tank.orientation = simd_quatf(angle: -0.18, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(tank)

        // Side graphics flares (bold Arcade Pop racing contrast)
        for side: Float in [-1, 1] {
            let flare = ModelEntity(mesh: MeshResource.generateBox(width: 0.08, height: 0.24, depth: 0.56, cornerRadius: 0.04), materials: [trimMat])
            flare.position = SIMD3<Float>(side * 0.24, 0.78, -0.18)
            flare.orientation = simd_quatf(angle: -0.22, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(flare)
        }

        // Sleek rear tail cowl & high front dirt fender
        let tailCowl = ModelEntity(mesh: MeshResource.generateBox(width: 0.34, height: 0.16, depth: 0.62, cornerRadius: 0.07), materials: [bodyMat])
        tailCowl.position = SIMD3<Float>(0, 0.88, wheelbase * 0.36)
        tailCowl.orientation = simd_quatf(angle: 0.22, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(tailCowl)

        let frontFender = ModelEntity(mesh: MeshResource.generateBox(width: 0.28, height: 0.07, depth: 0.56, cornerRadius: 0.03), materials: [bodyMat])
        frontFender.position = SIMD3<Float>(0, 0.82, -wheelbase * 0.54)
        frontFender.orientation = simd_quatf(angle: -0.18, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(frontFender)

        // Twin telescopic chrome front forks + wide motocross handlebars + grips
        for side: Float in [-1, 1] {
            let fork = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.76, radius: 0.042), materials: [chromeMat])
            fork.position = SIMD3<Float>(side * 0.15, 0.68, -wheelbase * 0.44)
            fork.orientation = simd_quatf(angle: 0.36, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(fork)
        }
        let bars = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.82, radius: 0.030), materials: [darkMetal])
        bars.position = SIMD3<Float>(0, 1.06, -wheelbase * 0.28)
        bars.orientation = wheelRot
        leanPivot.addChild(bars)

        // Front racing number plate ("07") & glowing LED headlight
        var plateMat = PhysicallyBasedMaterial()
        if let tex = ProceduralTextures.numberPlateTexture {
            plateMat.baseColor = .init(tint: .white, texture: .init(tex))
        } else {
            plateMat.baseColor = .init(tint: .white)
        }
        plateMat.roughness = .init(floatLiteral: 0.3)
        let plate = ModelEntity(mesh: MeshResource.generateBox(width: 0.34, height: 0.32, depth: 0.06, cornerRadius: 0.04), materials: [plateMat])
        plate.position = SIMD3<Float>(0, 0.98, -wheelbase * 0.46)
        plate.orientation = simd_quatf(angle: -0.26, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(plate)

        let headlight = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.08, radius: 0.10), materials: [headlightMat])
        headlight.position = SIMD3<Float>(0, 0.80, -wheelbase * 0.50)
        headlight.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(headlight)

        // Bright red LED taillight
        let taillight = ModelEntity(mesh: MeshResource.generateBox(width: 0.26, height: 0.09, depth: 0.07, cornerRadius: 0.03), materials: [tailMat])
        taillight.position = SIMD3<Float>(0, 0.90, wheelbase * 0.62)
        leanPivot.addChild(taillight)

        // Contoured motocross seat
        let seat = ModelEntity(mesh: MeshResource.generateBox(width: 0.32, height: 0.12, depth: 0.64, cornerRadius: 0.06), materials: [seatMat])
        seat.position = SIMD3<Float>(0, 0.94, 0.22)
        leanPivot.addChild(seat)

        // Always give bikes sleek chrome exhaust(s), doubled on heavy/pipes models + glowing nitro flames!
        let pipeSides: [Float] = spec.extras.contains(.pipes) ? [-1, 1] : [1]
        for side in pipeSides {
            let pipe = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.78, radius: 0.062), materials: [chromeMat])
            pipe.position = SIMD3<Float>(side * 0.24, 0.56, 0.42)
            pipe.orientation = simd_quatf(angle: .pi * 0.42, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(pipe)

            // Cyan-blue nitro exhaust flame cone (shown during Surge!)
            let flameMat = UnlitMaterial(color: UIColor(hex: 0x22F5FF))
            let flameCore = UnlitMaterial(color: UIColor(hex: 0xFFFFFF))
            let outerCone = ModelEntity(mesh: MeshResource.generateCone(height: 0.85, radius: 0.11), materials: [flameMat])
            outerCone.position = SIMD3<Float>(side * 0.24, 0.62, 1.06)
            outerCone.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
            let innerCone = ModelEntity(mesh: MeshResource.generateCone(height: 0.50, radius: 0.06), materials: [flameCore])
            innerCone.position = SIMD3<Float>(side * 0.24, 0.62, 0.94)
            innerCone.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
            nitroContainer.addChild(outerCone)
            nitroContainer.addChild(innerCone)
        }
        nitroContainer.isEnabled = false
        leanPivot.addChild(nitroContainer)

        // Bike-specific extras
        if spec.extras.contains(.screen) {
            let glassMat = SimpleMaterial(color: UIColor(hex: 0x7DD3FC, alpha: 0.78), roughness: .float(0.08), isMetallic: false)
            let screen = ModelEntity(mesh: MeshResource.generateBox(width: 0.36, height: 0.38, depth: 0.04, cornerRadius: 0.02), materials: [glassMat])
            screen.position = SIMD3<Float>(0, 1.18, -wheelbase * 0.38)
            screen.orientation = simd_quatf(angle: -0.45, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(screen)
        }
        if spec.extras.contains(.guardBar) {
            let bar = ModelEntity(mesh: MeshResource.generateBox(width: 0.62, height: 0.09, depth: 0.18, cornerRadius: 0.04), materials: [chromeMat])
            bar.position = SIMD3<Float>(0, 0.54, -0.34)
            leanPivot.addChild(bar)
        }
        if spec.extras.contains(.boxes) {
            for side: Float in [-1, 1] {
                let box = ModelEntity(mesh: MeshResource.generateBox(width: 0.20, height: 0.32, depth: 0.44, cornerRadius: 0.06), materials: [trimMat])
                box.position = SIMD3<Float>(side * 0.32, 0.72, 0.42)
                leanPivot.addChild(box)
            }
        }

        // Stylized Articulated Racer with Jacket Stripes, Legs/Boots, Helmet & Visor
        if includeRider {
            let suitMat = SimpleMaterial(color: UIColor(hex: livery.suitHex), roughness: .float(0.45), isMetallic: false)
            let pantsMat = SimpleMaterial(color: UIColor(hex: 0x1E293B), roughness: .float(0.65), isMetallic: false)
            let bootMat = SimpleMaterial(color: UIColor(hex: 0x0F172A), roughness: .float(0.4), isMetallic: false)
            let helmetMat = SimpleMaterial(color: UIColor(hex: livery.helmetHex), roughness: .float(0.14), isMetallic: false)
            let visorMat = SimpleMaterial(color: UIColor(hex: 0x0B1120), roughness: .float(0.05), isMetallic: true)

            // Athletic leaning jacket torso + racing back stripe
            let torso = ModelEntity(mesh: MeshResource.generateBox(width: 0.44, height: 0.56, depth: 0.28, cornerRadius: 0.12), materials: [suitMat])
            torso.position = SIMD3<Float>(0, 1.28, 0.16)
            torso.orientation = simd_quatf(angle: -0.38, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(torso)

            let jacketStripe = ModelEntity(mesh: MeshResource.generateBox(width: 0.16, height: 0.44, depth: 0.30, cornerRadius: 0.04), materials: [bodyMat])
            jacketStripe.position = SIMD3<Float>(0, 1.29, 0.16)
            jacketStripe.orientation = simd_quatf(angle: -0.38, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(jacketStripe)

            // Bent legs & racing boots planted on footpegs
            for side: Float in [-1, 1] {
                let thigh = ModelEntity(mesh: MeshResource.generateBox(width: 0.15, height: 0.16, depth: 0.42, cornerRadius: 0.06), materials: [pantsMat])
                thigh.position = SIMD3<Float>(side * 0.24, 0.90, 0.14)
                thigh.orientation = simd_quatf(angle: 0.45, axis: SIMD3<Float>(1, 0, 0))
                leanPivot.addChild(thigh)

                let boot = ModelEntity(mesh: MeshResource.generateBox(width: 0.14, height: 0.34, depth: 0.18, cornerRadius: 0.05), materials: [bootMat])
                boot.position = SIMD3<Float>(side * 0.25, 0.62, 0.08)
                leanPivot.addChild(boot)
            }

            // Glossy motocross helmet + crest stripe + reflective visor
            let helmet = ModelEntity(mesh: MeshResource.generateSphere(radius: 0.22), materials: [helmetMat])
            helmet.position = SIMD3<Float>(0, 1.66, 0.00)
            leanPivot.addChild(helmet)

            let crest = ModelEntity(mesh: MeshResource.generateBox(width: 0.09, height: 0.18, depth: 0.44, cornerRadius: 0.04), materials: [bodyMat])
            crest.position = SIMD3<Float>(0, 1.76, 0.02)
            leanPivot.addChild(crest)

            let visor = ModelEntity(mesh: MeshResource.generateBox(width: 0.36, height: 0.13, depth: 0.16, cornerRadius: 0.05), materials: [visorMat])
            visor.position = SIMD3<Float>(0, 1.66, -0.15)
            leanPivot.addChild(visor)

            // Articulated Arms (reach outward dramatically when Shoving rivals!)
            for (pivot, side) in [(leftArmPivot, Float(-1)), (rightArmPivot, Float(1))] {
                pivot.position = SIMD3<Float>(side * 0.25, 1.42, 0.06)
                let arm = ModelEntity(mesh: MeshResource.generateBox(width: 0.13, height: 0.13, depth: 0.54, cornerRadius: 0.06), materials: [suitMat])
                arm.position = SIMD3<Float>(side * 0.05, -0.14, -0.24)
                arm.orientation = simd_quatf(angle: 0.44, axis: SIMD3<Float>(1, 0, 0))
                pivot.addChild(arm)
                leanPivot.addChild(pivot)
            }
        }
    }

    func updateVisuals(speed: Float, lean: Float, pitch: Float, reach: Float, crashed: Bool, surging: Bool = false, dt: Float) {
        wheelAngle -= speed * dt * 2.6
        let spin = simd_quatf(angle: wheelAngle, axis: SIMD3<Float>(1, 0, 0))
        frontWheel.orientation = spin
        rearWheel.orientation = spin

        nitroContainer.isEnabled = surging && !crashed
        if surging && !crashed {
            let flicker = 0.85 + Float.random(in: 0...0.45)
            nitroContainer.scale = SIMD3<Float>(1.0, 1.0, flicker)
        }

        if crashed {
            leanPivot.orientation = simd_quatf(angle: 1.25, axis: SIMD3<Float>(0, 0, 1))
            leanPivot.position = SIMD3<Float>(0, -0.12, 0)
        } else {
            let qLean = simd_quatf(angle: -lean, axis: SIMD3<Float>(0, 0, 1))
            let qPitch = simd_quatf(angle: pitch, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.orientation = qLean * qPitch
            leanPivot.position = .zero
        }

        leftArmPivot.orientation = reach < -0.1 ? simd_quatf(angle: -1.15, axis: SIMD3<Float>(0, 1, 0)) : simd_quatf()
        rightArmPivot.orientation = reach > 0.1 ? simd_quatf(angle: 1.15, axis: SIMD3<Float>(0, 1, 0)) : simd_quatf()
    }
}
