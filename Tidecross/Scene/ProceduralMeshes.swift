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

// MARK: - High-Res Procedural CoreGraphics Textures & True Alpha Opacity Masks

@MainActor
enum ProceduralTextures {
    private static var sandCache: [UInt32: TextureResource] = [:]
    private static var seaCache: [UInt32: TextureResource] = [:]

    static let softCircleMask: TextureResource? = makeSoftRadialMask(innerStop: 0.15, outerStop: 1.0)
    static let ringGlowMask: TextureResource? = makeRingGlowMask()
    static let foamOpacityMask: TextureResource? = makeFoamOpacityMask()
    static let tireTreadTexture: TextureResource? = makeTireTreadTexture()
    static let rampTexture: TextureResource? = makeRampTexture()
    static let pierTexture: TextureResource? = makePierTexture()
    static let numberPlateTexture: TextureResource? = makeNumberPlateTexture()
    static let finishBannerTexture: TextureResource? = makeFinishBannerTexture()
    static let chevronSignTexture: TextureResource? = makeChevronSignTexture()

    /// True grayscale opacity mask (white = visible, black = invisible) for feathered shadows & dust puffs.
    private static func makeSoftRadialMask(innerStop: CGFloat, outerStop: CGFloat) -> TextureResource? {
        let size = CGSize(width: 128, height: 128)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            UIColor.black.setFill()
            cg.fill(CGRect(origin: .zero, size: size))
            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
            let grad = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceGray(),
                colors: [UIColor.white.cgColor, UIColor(white: 0.55, alpha: 1).cgColor, UIColor.black.cgColor] as CFArray,
                locations: [innerStop, 0.55, outerStop]
            )!
            cg.drawRadialGradient(
                grad,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: size.width * 0.5,
                options: [.drawsAfterEndLocation]
            )
        }
        guard let cgImg = img.cgImage else { return nil }
        return try? TextureResource(image: cgImg, options: .init(semantic: .raw))
    }

    private static func makeRingGlowMask() -> TextureResource? {
        let size = CGSize(width: 128, height: 128)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            UIColor.black.setFill()
            cg.fill(CGRect(origin: .zero, size: size))
            let center = CGPoint(x: 64, y: 64)
            let grad = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceGray(),
                colors: [
                    UIColor(white: 0.35, alpha: 1).cgColor,
                    UIColor(white: 0.85, alpha: 1).cgColor,
                    UIColor(white: 0.25, alpha: 1).cgColor,
                    UIColor.black.cgColor
                ] as CFArray,
                locations: [0.0, 0.58, 0.78, 1.0]
            )!
            cg.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: 64, options: [])
        }
        guard let cgImg = img.cgImage else { return nil }
        return try? TextureResource(image: cgImg, options: .init(semantic: .raw))
    }

    private static func makeFoamOpacityMask() -> TextureResource? {
        let size = CGSize(width: 256, height: 512)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            UIColor.black.setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            // Feathered horizontal fade so shoreline foam dissolves smoothly into turquoise water
            let grad = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceGray(),
                colors: [
                    UIColor.black.cgColor,
                    UIColor(white: 0.88, alpha: 1).cgColor,
                    UIColor.white.cgColor,
                    UIColor(white: 0.55, alpha: 1).cgColor,
                    UIColor.black.cgColor
                ] as CFArray,
                locations: [0.0, 0.26, 0.52, 0.78, 1.0]
            )!
            cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: size.width, y: 0), options: [])

            // Organic frothy foam scallops seamlessly tiled along V
            for i in 0..<24 {
                let y = CGFloat(i) * (size.height / 24.0)
                let waveX = size.width * (0.48 + sin(CGFloat(i) * 0.78) * 0.14)
                let r = CGFloat(22 + (i % 4) * 6)
                let g = CGGradient(
                    colorsSpace: CGColorSpaceCreateDeviceGray(),
                    colors: [UIColor.white.cgColor, UIColor(white: 0.0, alpha: 0).cgColor] as CFArray,
                    locations: [0.15, 1.0]
                )!
                cg.drawRadialGradient(g, startCenter: CGPoint(x: waveX, y: y), startRadius: 2, endCenter: CGPoint(x: waveX, y: y), endRadius: r, options: [])
            }
        }
        guard let cgImg = img.cgImage else { return nil }
        return try? TextureResource(image: cgImg, options: .init(semantic: .raw))
    }

    /// 1024x1024 organic coastal beach racing sand texture: golden dunes, packed darker center racing trail, natural grain & tire grooves.
    static func sandTexture(baseHex: UInt32, darkHex: UInt32) -> TextureResource? {
        if let cached = sandCache[baseHex] { return cached }
        let w = 1024
        let h = 1024
        let base = rgbComponents(baseHex)
        let dark = rgbComponents(darkHex)

        // Build crisp pixel buffer with smooth multi-octave periodic noise + racing groove wear
        var pixels = [UInt8](repeating: 255, count: w * h * 4)
        let invW = 1.0 / Float(w)
        let invH = 1.0 / Float(h)
        let twoPi = Float.pi * 2.0

        for py in 0..<h {
            let v = Float(py) * invH
            let vy1 = sin(v * twoPi * 4.0)
            let vy2 = cos(v * twoPi * 9.0)
            let vy3 = sin(v * twoPi * 19.0)
            let rowOffset = py * w * 4

            for px in 0..<w {
                let u = Float(px) * invW
                // Smooth lateral road profile: golden packed center racing line, slightly brighter warm shoulders, rich wet outer lip
                let edgeDist = abs(u - 0.5) * 2.0 // 0 at center, 1 at outer sandbar edge
                let wetEdge = max(0, (edgeDist - 0.76) / 0.24)
                let centerTrail = exp(-pow((edgeDist - 0.0) * 2.3, 2.0)) * 0.14

                // Dual subtle packed tire tracks + Subway-Surfers-style crisp 3-lane white dashed lane markers!
                let trackL = exp(-pow((u - 0.33) * 18.0, 2.0))
                let trackR = exp(-pow((u - 0.67) * 18.0, 2.0))
                let trackC = exp(-pow((u - 0.50) * 22.0, 2.0)) * 0.45
                let tireGroove = (trackL + trackR + trackC) * 0.14

                // Dashed lane dividers at u=0.333 and u=0.667 (3 crisp visual lanes!)
                let dashCycle = (v * 4.0).truncatingRemainder(dividingBy: 1.0)
                let inDash = dashCycle > 0.18 && dashCycle < 0.72
                let laneDivL = abs(u - 0.345) < 0.015
                let laneDivR = abs(u - 0.655) < 0.015
                let isLanePaint = inDash && (laneDivL || laneDivR)
                let isOuterStripe = abs(u - 0.10) < 0.010 || abs(u - 0.90) < 0.010

                // Organic wind-sculpted diagonal sand ripples (seamlessly tileable vertically!)
                let ripple = sin(u * twoPi * 5.0 + v * twoPi * 14.0 + vy1 * 1.4) * 0.028
                    + cos(u * twoPi * 11.0 - v * twoPi * 22.0 + vy2 * 0.8) * 0.016
                    + sin(u * twoPi * 23.0 + v * twoPi * 36.0) * 0.008

                // Crisp deterministic sand-grain micro-sparkle
                let hash = ((px &* 374761393) &+ (py &* 668265263)) ^ (px &* 1274126177)
                let grain = (Float((hash >> 13) & 0xFF) / 255.0 - 0.5) * 0.065
                let sparkle: Float = ((hash & 0x1FF) == 0) ? 0.12 : 0.0

                let darken = min(0.86, max(0.0, wetEdge * 0.58 + centerTrail + tireGroove - ripple))
                let lightShift = ripple + grain + sparkle + (vy3 * 0.006)

                var r = min(1.0, max(0.0, base.r * (1.0 - darken) + dark.r * darken + lightShift))
                var g = min(1.0, max(0.0, base.g * (1.0 - darken) + dark.g * darken + lightShift * 0.94))
                var b = min(1.0, max(0.0, base.b * (1.0 - darken) + dark.b * darken + lightShift * 0.80))

                // Blend bright weathered white painted coastal lane stripes softly into the sand
                if isLanePaint {
                    r = r * 0.16 + 0.99 * 0.84
                    g = g * 0.16 + 0.98 * 0.84
                    b = b * 0.16 + 0.94 * 0.84
                } else if isOuterStripe {
                    r = r * 0.45 + 0.98 * 0.55
                    g = g * 0.45 + 0.95 * 0.55
                    b = b * 0.45 + 0.88 * 0.55
                }

                let idx = rowOffset + px * 4
                pixels[idx] = UInt8(r * 255.0)
                pixels[idx + 1] = UInt8(g * 255.0)
                pixels[idx + 2] = UInt8(b * 255.0)
                pixels[idx + 3] = 255
            }
        }

        guard let tex = textureFromRGBA(pixels: pixels, width: w, height: h) else { return nil }
        sandCache[baseHex] = tex
        return tex
    }

    /// Vibrant sparkling tropical turquoise ocean texture with caustic light cells and crisp sunlit wave shimmer.
    static func seaTexture(seaHex: UInt32) -> TextureResource? {
        if let cached = seaCache[seaHex] { return cached }
        let w = 512
        let h = 512
        let base = rgbComponents(seaHex)
        var pixels = [UInt8](repeating: 255, count: w * h * 4)
        let twoPi = Float.pi * 2.0

        for py in 0..<h {
            let v = Float(py) / Float(h)
            let rowOffset = py * w * 4
            for px in 0..<w {
                let u = Float(px) / Float(w)
                let w1 = sin(u * twoPi * 4.0 + v * twoPi * 3.0)
                let w2 = cos(u * twoPi * 7.0 - v * twoPi * 6.0 + w1 * 0.9)
                let w3 = sin(u * twoPi * 13.0 + v * twoPi * 11.0 + w2 * 0.7)
                let caustic = pow(max(0.0, (w1 * 0.4 + w2 * 0.35 + w3 * 0.25) * 0.5 + 0.5), 3.2)
                let crest: Float = caustic > 0.74 ? (caustic - 0.74) * 2.4 : 0.0

                let r = min(1.0, max(0.0, base.r * 0.85 + caustic * 0.16 + crest * 0.72))
                let g = min(1.0, max(0.0, base.g * 0.96 + caustic * 0.24 + crest * 0.78))
                let b = min(1.0, max(0.0, base.b * 1.04 + caustic * 0.22 + crest * 0.76))

                let idx = rowOffset + px * 4
                pixels[idx] = UInt8(r * 255.0)
                pixels[idx + 1] = UInt8(g * 255.0)
                pixels[idx + 2] = UInt8(b * 255.0)
                pixels[idx + 3] = 255
            }
        }
        guard let tex = textureFromRGBA(pixels: pixels, width: w, height: h) else { return nil }
        seaCache[seaHex] = tex
        return tex
    }

    private static func makeTireTreadTexture() -> TextureResource? {
        let size = CGSize(width: 256, height: 256)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            UIColor(hex: 0x1A1E26).setFill()
            cg.fill(CGRect(origin: .zero, size: size))
            for row in 0..<12 {
                let y = CGFloat(row) * (size.height / 12.0)
                UIColor(hex: 0x0B0E14).setFill()
                cg.fill(CGRect(x: 24, y: y + 3, width: 82, height: 10))
                cg.fill(CGRect(x: 150, y: y + 11, width: 82, height: 10))
                UIColor(hex: 0x2A3140).setFill()
                cg.fill(CGRect(x: 112, y: y + 2, width: 32, height: 14))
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

            // Bold Subway-Surfers-pop red & warm-white striped wooden boardwalk launch planks!
            let planks = 10
            let plankH = h / CGFloat(planks)
            for i in 0..<planks {
                let y = CGFloat(i) * plankH
                let isRed = i % 2 == 0
                UIColor(hex: isRed ? 0xE63946 : 0xFFF8EB).setFill()
                cg.fill(CGRect(x: 0, y: y, width: w, height: plankH - 4))
                UIColor(hex: 0x6B3A1E).setFill()
                cg.fill(CGRect(x: 0, y: y + plankH - 4, width: w, height: 4))
            }

            // Wooden side edge rails
            UIColor(hex: 0x8D5524).setFill()
            cg.fill(CGRect(x: 0, y: 0, width: 14, height: h))
            cg.fill(CGRect(x: w - 14, y: 0, width: 14, height: h))

            // Bright sunny yellow launch chevrons
            for idx in 0..<2 {
                let cy = h * (0.30 + CGFloat(idx) * 0.36)
                let chev = UIBezierPath()
                chev.move(to: CGPoint(x: 54, y: cy + 32))
                chev.addLine(to: CGPoint(x: w * 0.5, y: cy - 26))
                chev.addLine(to: CGPoint(x: w - 54, y: cy + 32))
                chev.addLine(to: CGPoint(x: w - 54, y: cy + 56))
                chev.addLine(to: CGPoint(x: w * 0.5, y: cy - 2))
                chev.addLine(to: CGPoint(x: 54, y: cy + 56))
                chev.close()
                UIColor(hex: 0xFFE600).setFill()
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
            let planks = 12
            let plankH = size.height / CGFloat(planks)
            for i in 0..<planks {
                let tone: UInt32 = (i % 3 == 0) ? 0xBA8654 : ((i % 3 == 1) ? 0xCA9664 : 0xAA7748)
                UIColor(hex: tone).setFill()
                cg.fill(CGRect(x: 0, y: CGFloat(i) * plankH, width: size.width, height: plankH - 3))
                UIColor(hex: 0x5B3A1E).setFill()
                cg.fill(CGRect(x: 0, y: CGFloat(i + 1) * plankH - 3, width: size.width, height: 3))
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
                .font: UIFont.systemFont(ofSize: 136, weight: .black),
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

    private static func makeChevronSignTexture() -> TextureResource? {
        let size = CGSize(width: 256, height: 128)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            UIColor(hex: 0xFF4B2B).setFill()
            cg.fill(CGRect(origin: .zero, size: size))
            for i in 0..<3 {
                let bx = CGFloat(i) * 80 + 22
                let p = UIBezierPath()
                p.move(to: CGPoint(x: bx, y: 18))
                p.addLine(to: CGPoint(x: bx + 34, y: 64))
                p.addLine(to: CGPoint(x: bx, y: 110))
                p.addLine(to: CGPoint(x: bx + 26, y: 110))
                p.addLine(to: CGPoint(x: bx + 60, y: 64))
                p.addLine(to: CGPoint(x: bx + 26, y: 18))
                p.close()
                UIColor(hex: 0xFFFDF5).setFill()
                p.fill()
            }
        }
        guard let cgImg = img.cgImage else { return nil }
        return try? TextureResource(image: cgImg, options: .init(semantic: .color))
    }

    private static func rgbComponents(_ hex: UInt32) -> (r: Float, g: Float, b: Float) {
        (
            Float((hex >> 16) & 0xFF) / 255.0,
            Float((hex >> 8) & 0xFF) / 255.0,
            Float(hex & 0xFF) / 255.0
        )
    }

    private static func textureFromRGBA(pixels: [UInt8], width: Int, height: Int) -> TextureResource? {
        let data = Data(pixels)
        guard let provider = CGDataProvider(data: data as CFData),
              let cgImg = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              )
        else { return nil }
        return try? TextureResource(image: cgImg, options: .init(semantic: .color))
    }
}

// MARK: - Sculpted 3D Geometry Builders (Torus Tires, Lofted Fairings, Faceted Cliffs & Boulders)

@MainActor
enum MeshLibrary {
    static let gemMesh: MeshResource = buildFivePointStar(outerRadius: 0.72, innerRadius: 0.34, depth: 0.24)
    static let goldGemMesh: MeshResource = buildFivePointStar(outerRadius: 0.96, innerRadius: 0.45, depth: 0.30)
    static let tireMesh: MeshResource = buildTorusTireMesh(majorRadius: 0.255, minorRadius: 0.115, radialSegs: 24, tubeSegs: 12)
    static let rimRingMesh: MeshResource = buildTorusTireMesh(majorRadius: 0.185, minorRadius: 0.032, radialSegs: 20, tubeSegs: 8)
    static let hubMesh: MeshResource = MeshResource.generateCylinder(height: 0.18, radius: 0.095)
    static let discRotorMesh: MeshResource = MeshResource.generateCylinder(height: 0.025, radius: 0.165)
    static let sprayQuadMesh: MeshResource = MeshResource.generatePlane(width: 0.75, depth: 0.75)
    static let shadowQuadMesh: MeshResource = MeshResource.generatePlane(width: 1.35, depth: 2.25)
    static let gemHaloQuadMesh: MeshResource = MeshResource.generatePlane(width: 1.65, depth: 1.65)

    // Pre-built sculpted motorbike & rider lofted meshes shared across all 8 bikes
    static let sportTankMesh: MeshResource = buildLoftedProfile(
        stations: [
            (z: -0.52, y: 0.80, rx: 0.16, ry: 0.11),
            (z: -0.32, y: 0.88, rx: 0.25, ry: 0.17),
            (z: -0.08, y: 0.86, rx: 0.24, ry: 0.15),
            (z: 0.14,  y: 0.78, rx: 0.17, ry: 0.10)
        ],
        ringSegments: 12,
        name: "SportTank"
    )

    static let sportTailMesh: MeshResource = buildLoftedProfile(
        stations: [
            (z: 0.12, y: 0.78, rx: 0.18, ry: 0.09),
            (z: 0.42, y: 0.86, rx: 0.20, ry: 0.10),
            (z: 0.74, y: 0.96, rx: 0.15, ry: 0.08),
            (z: 0.96, y: 1.01, rx: 0.08, ry: 0.045)
        ],
        ringSegments: 10,
        name: "SportTail"
    )

    static let noseFairingMesh: MeshResource = buildLoftedProfile(
        stations: [
            (z: -0.94, y: 0.76, rx: 0.09, ry: 0.07),
            (z: -0.74, y: 0.84, rx: 0.22, ry: 0.16),
            (z: -0.46, y: 0.88, rx: 0.26, ry: 0.19),
            (z: -0.26, y: 0.84, rx: 0.21, ry: 0.14)
        ],
        ringSegments: 12,
        name: "NoseFairing"
    )

    static let riderTorsoMesh: MeshResource = buildLoftedProfile(
        stations: [
            (z: 0.34, y: 0.94, rx: 0.17, ry: 0.12),
            (z: 0.24, y: 1.12, rx: 0.20, ry: 0.14),
            (z: 0.10, y: 1.32, rx: 0.27, ry: 0.16),
            (z: -0.02, y: 1.44, rx: 0.24, ry: 0.13),
            (z: -0.08, y: 1.50, rx: 0.12, ry: 0.09)
        ],
        ringSegments: 12,
        name: "RiderTorso"
    )

    static let aeroHelmetMesh: MeshResource = buildLoftedProfile(
        stations: [
            (z: -0.25, y: 0.00, rx: 0.08, ry: 0.07),
            (z: -0.14, y: 0.02, rx: 0.18, ry: 0.17),
            (z: 0.02,  y: 0.03, rx: 0.20, ry: 0.20),
            (z: 0.18,  y: 0.05, rx: 0.16, ry: 0.16),
            (z: 0.30,  y: 0.07, rx: 0.06, ry: 0.05)
        ],
        ringSegments: 14,
        name: "AeroHelmet"
    )

    static let boulderMesh: MeshResource = buildFacetedBoulder(radius: 1.0, seed: 42)
    static let boulderAltMesh: MeshResource = buildFacetedBoulder(radius: 1.0, seed: 97)

    /// True soft transparent material backed by our grayscale radial opacity mask (NEVER renders opaque black!).
    static func softTransparentMaterial(color: UIColor, opacityScale: Float, mask: TextureResource?) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: color)
        mat.roughness = .init(floatLiteral: 1.0)
        mat.metallic = .init(floatLiteral: 0.0)
        if let mask {
            mat.blending = .transparent(opacity: .init(scale: opacityScale, texture: .init(mask)))
        } else {
            mat.blending = .transparent(opacity: .init(floatLiteral: opacityScale))
        }
        return mat
    }

    /// Rounded motorcycle tire torus aligned around the X-axis (so rotating around X spins the wheel forward!).
    private static func buildTorusTireMesh(majorRadius R: Float, minorRadius r: Float, radialSegs: Int, tubeSegs: Int) -> MeshResource {
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []

        for i in 0...radialSegs {
            let u = Float(i) / Float(radialSegs)
            let theta = u * Float.pi * 2.0
            let cosT = cos(theta)
            let sinT = sin(theta)

            for j in 0...tubeSegs {
                let v = Float(j) / Float(tubeSegs)
                let phi = v * Float.pi * 2.0
                let cosP = cos(phi)
                let sinP = sin(phi)

                // Tire slightly flattened horizontally (width) for beefy sportbike rear/front tire look
                let ringR = R + r * cosP
                let x = r * 1.18 * sinP
                let y = ringR * sinT
                let z = ringR * cosT

                let nx = sinP
                let ny = cosP * sinT
                let nz = cosP * cosT

                positions.append(SIMD3<Float>(x, y, z))
                normals.append(simd_normalize(SIMD3<Float>(nx, ny, nz)))
                uvs.append(SIMD2<Float>(v, u * 4.0))
            }
        }

        let ringStride = tubeSegs + 1
        for i in 0..<radialSegs {
            for j in 0..<tubeSegs {
                let a = UInt32(i * ringStride + j)
                let b = UInt32((i + 1) * ringStride + j)
                let c = UInt32((i + 1) * ringStride + j + 1)
                let d = UInt32(i * ringStride + j + 1)
                indices.append(contentsOf: [a, d, b, b, d, c])
            }
        }

        var desc = MeshDescriptor(name: "TorusTire")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffer(uvs)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? MeshResource.generateCylinder(height: 0.24, radius: R + r)
    }

    /// Builds a smooth closed lofted organic 3D shell across cross-section stations (fuel tank, tail, nose, torso, aero helmet).
    private static func buildLoftedProfile(
        stations: [(z: Float, y: Float, rx: Float, ry: Float)],
        ringSegments: Int,
        name: String
    ) -> MeshResource {
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        for s in stations {
            for j in 0..<ringSegments {
                let angle = Float(j) / Float(ringSegments) * Float.pi * 2.0
                let cx = cos(angle)
                let cy = sin(angle)
                positions.append(SIMD3<Float>(cx * s.rx, s.y + cy * s.ry, s.z))
                normals.append(simd_normalize(SIMD3<Float>(cx / max(0.05, s.rx), cy / max(0.05, s.ry), 0)))
            }
        }

        for i in 0..<(stations.count - 1) {
            let row0 = i * ringSegments
            let row1 = (i + 1) * ringSegments
            for j in 0..<ringSegments {
                let jNext = (j + 1) % ringSegments
                let a = UInt32(row0 + j)
                let b = UInt32(row0 + jNext)
                let c = UInt32(row1 + jNext)
                let d = UInt32(row1 + j)
                // Outward-facing CCW triangles as z increases: (b-a) x (d-a) points outward
                indices.append(contentsOf: [a, b, d, b, c, d])
            }
        }

        // Front & rear caps so lofted shapes are watertight
        if let first = stations.first {
            let centerIdx = UInt32(positions.count)
            positions.append(SIMD3<Float>(0, first.y, first.z - 0.03))
            normals.append(SIMD3<Float>(0, 0, -1))
            for j in 0..<ringSegments {
                let jNext = (j + 1) % ringSegments
                indices.append(contentsOf: [centerIdx, UInt32(jNext), UInt32(j)])
            }
        }
        if let last = stations.last {
            let base = (stations.count - 1) * ringSegments
            let centerIdx = UInt32(positions.count)
            positions.append(SIMD3<Float>(0, last.y, last.z + 0.03))
            normals.append(SIMD3<Float>(0, 0, 1))
            for j in 0..<ringSegments {
                let jNext = (j + 1) % ringSegments
                indices.append(contentsOf: [centerIdx, UInt32(base + j), UInt32(base + jNext)])
            }
        }

        var desc = MeshDescriptor(name: name)
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? MeshResource.generateBox(size: 0.4)
    }

    /// Chunky beveled 3D 5-point Golden Star mesh (Subway Surfers / Mario Kart collectible silhouette) with verified outward CCW winding.
    private static func buildFivePointStar(outerRadius R: Float, innerRadius r: Float, depth d: Float) -> MeshResource {
        let points = 10
        let frontApex = SIMD3<Float>(0, 0, d)
        let backApex = SIMD3<Float>(0, 0, -d)

        let ring: [SIMD3<Float>] = (0..<points).map { k in
            let angle = Float.pi * 0.5 + Float(k) * (Float.pi * 2.0 / Float(points))
            let rad = (k % 2 == 0) ? R : r
            return SIMD3<Float>(cos(angle) * rad, sin(angle) * rad, 0)
        }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        func addTri(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>) {
            let n = simd_normalize(simd_cross(b - a, c - a))
            let base = UInt32(positions.count)
            positions.append(contentsOf: [a, b, c])
            normals.append(contentsOf: [n, n, n])
            indices.append(contentsOf: [base, base + 1, base + 2])
        }

        for k in 0..<points {
            let next = (k + 1) % points
            // Front (+Z) outward facet
            addTri(frontApex, ring[k], ring[next])
            // Back (-Z) outward facet
            addTri(backApex, ring[next], ring[k])
        }

        var desc = MeshDescriptor(name: "FivePointStar")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? MeshResource.generateBox(size: R)
    }

    /// Faceted jagged low-poly coastal boulder (real rock geometry with flat per-facet normals, never a box!).
    private static func buildFacetedBoulder(radius r: Float, seed: Int) -> MeshResource {
        let rings = 4
        let segs = 7
        var grid: [[SIMD3<Float>]] = []

        for ri in 0...rings {
            let phi = Float(ri) / Float(rings) * Float.pi
            var row: [SIMD3<Float>] = []
            for si in 0..<segs {
                let theta = Float(si) / Float(segs) * Float.pi * 2.0
                let jitter = 0.76 + 0.36 * abs(sin(Float(ri * 13 + si * 7 + seed) * 1.9))
                let rad = r * jitter
                let x = sin(phi) * cos(theta) * rad * 1.15
                let y = max(-r * 0.15, cos(phi) * rad * 0.72 + r * 0.42)
                let z = sin(phi) * sin(theta) * rad
                row.append(SIMD3<Float>(x, y, z))
            }
            grid.append(row)
        }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        func addTri(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>) {
            let cross = simd_cross(b - a, c - a)
            guard simd_length(cross) > 0.0001 else { return }
            let n = simd_normalize(cross)
            let base = UInt32(positions.count)
            positions.append(contentsOf: [a, b, c])
            normals.append(contentsOf: [n, n, n])
            indices.append(contentsOf: [base, base + 1, base + 2])
        }

        for ri in 0..<rings {
            for si in 0..<segs {
                let sn = (si + 1) % segs
                let p00 = grid[ri][si]
                let p01 = grid[ri][sn]
                let p10 = grid[ri + 1][si]
                let p11 = grid[ri + 1][sn]
                addTri(p00, p01, p10)
                addTri(p01, p11, p10)
            }
        }

        var desc = MeshDescriptor(name: "FacetedBoulder")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? MeshResource.generateSphere(radius: r)
    }

    /// Builds a sculpted, gently crowned 5-column sandbar ribbon (sloping smoothly into the water on both sides!).
    static func buildSandbarMesh(course: Course, innerOnly: Bool) -> MeshResource {
        let step: Float = 5.0
        let startD: Float = -60
        let endD: Float = course.length + 180
        let rows = Int((endD - startD) / step) + 1

        // 5-vertex cross-section per row for gentle crowned road center & sloped sandy banks!
        let profile: [(frac: Float, y: Float, u: Float)] = innerOnly
            ? [
                (-1.0,  -0.02, 0.0),
                (-0.55,  0.07, 0.225),
                ( 0.0,   0.10, 0.5),
                ( 0.55,  0.07, 0.775),
                ( 1.0,  -0.02, 1.0)
            ]
            : [
                (-1.0,  -0.28, 0.0),
                (-0.78, -0.06, 0.12),
                ( 0.0,  -0.02, 0.5),
                ( 0.78, -0.06, 0.88),
                ( 1.0,  -0.28, 1.0)
            ]
        let cols = profile.count

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity(rows * cols)
        normals.reserveCapacity(rows * cols)
        uvs.reserveCapacity(rows * cols)

        for i in 0..<rows {
            let d = startD + Float(i) * step
            let cx = course.center(at: d)
            let hw = innerOnly
                ? max(3.2, course.halfWidth(at: d) - CourseMath.edgeWidth * 0.7)
                : course.halfWidth(at: d) + 2.4
            let vCoord = d / 18.0

            for pt in profile {
                positions.append(SIMD3<Float>(cx + pt.frac * hw, pt.y, -d))
                let tiltX: Float = pt.frac * (innerOnly ? 0.06 : 0.16)
                normals.append(simd_normalize(SIMD3<Float>(tiltX, 1.0, 0)))
                uvs.append(SIMD2<Float>(pt.u, vCoord))
            }

            if i > 0 {
                let prevRow = (i - 1) * cols
                let curRow = i * cols
                for c in 0..<(cols - 1) {
                    let p0 = UInt32(prevRow + c)
                    let p1 = UInt32(prevRow + c + 1)
                    let c0 = UInt32(curRow + c)
                    let c1 = UInt32(curRow + c + 1)
                    // CCW upward (+Y) winding
                    indices.append(contentsOf: [p0, p1, c0, p1, c1, c0])
                }
            }
        }

        var desc = MeshDescriptor(name: innerOnly ? "CrownedDrySandbar" : "SlopedWetShore")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffer(uvs)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? MeshResource.generatePlane(width: 18, depth: course.length)
    }

    /// Builds glowing shallow crystal-turquoise lagoon water + feathered seafoam along left (-1) or right (+1) edge.
    static func buildShoreRibbonMesh(course: Course, side: Float, innerOffset: Float, width: Float, y: Float, uvTile: Float) -> MeshResource {
        let step: Float = 5.0
        let startD: Float = -60
        let endD: Float = course.length + 180
        let rows = Int((endD - startD) / step) + 1

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []

        for i in 0..<rows {
            let d = startD + Float(i) * step
            let cx = course.center(at: d)
            let edge = course.halfWidth(at: d) + innerOffset
            let ripple = sin(d * 0.14 + side * 1.3) * 0.65

            let xA = side < 0 ? (cx - edge - width + ripple) : (cx + edge + ripple)
            let xB = side < 0 ? (cx - edge + ripple) : (cx + edge + width + ripple)
            let vCoord = d / uvTile

            positions.append(SIMD3<Float>(xA, y, -d))
            positions.append(SIMD3<Float>(xB, y, -d))
            normals.append(SIMD3<Float>(0, 1, 0))
            normals.append(SIMD3<Float>(0, 1, 0))
            uvs.append(SIMD2<Float>(side < 0 ? 0 : 1, vCoord))
            uvs.append(SIMD2<Float>(side < 0 ? 1 : 0, vCoord))

            if i > 0 {
                let prev = UInt32((i - 1) * 2)
                let cur = UInt32(i * 2)
                indices.append(contentsOf: [prev, prev + 1, cur, prev + 1, cur + 1, cur])
            }
        }

        var desc = MeshDescriptor(name: "ShoreRibbon")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffer(uvs)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? MeshResource.generatePlane(width: width, depth: course.length)
    }

    /// Real sculpted faceted low-poly coastal sea-stack rock cliff with tapered rocky peaks & tropical palm cap (ZERO Minecraft boxes!).
    static func buildCoastalCliff(height: Float, width: Float, seed: Int, withPalm: Bool, isNight: Bool) -> Entity {
        let root = Entity()

        let rockMesh = buildFacetedCliffRockMesh(height: height, radius: width * 0.56, seed: seed)
        let rockMat = SimpleMaterial(
            color: UIColor(hex: isNight ? 0x3E3B6E : 0xD69C64),
            roughness: .float(0.86),
            isMetallic: false
        )
        let rockEntity = ModelEntity(mesh: rockMesh, materials: [rockMat])
        root.addChild(rockEntity)

        // Secondary jutting rock pinnacle for dramatic coastal silhouette
        let subMesh = buildFacetedCliffRockMesh(height: height * 0.62, radius: width * 0.34, seed: seed + 17)
        let subMat = SimpleMaterial(
            color: UIColor(hex: isNight ? 0x2B2852 : 0xB87E4B),
            roughness: .float(0.90),
            isMetallic: false
        )
        let subEntity = ModelEntity(mesh: subMesh, materials: [subMat])
        subEntity.position = SIMD3<Float>(width * 0.38, -0.2, width * 0.14)
        root.addChild(subEntity)

        // Organic faceted tropical turf crown matching the cliff top
        let grassMesh = buildFacetedCliffRockMesh(height: 1.5, radius: width * 0.42, seed: seed + 3)
        let grassMat = SimpleMaterial(
            color: UIColor(hex: isNight ? 0x1D7868 : 0x3CC452),
            roughness: .float(0.72),
            isMetallic: false
        )
        let turf = ModelEntity(mesh: grassMesh, materials: [grassMat])
        turf.position = SIMD3<Float>(0, height * 0.86, 0)
        root.addChild(turf)

        // Soft feathered white surf ring around the cliff base (true transparent mask!)
        let foamMat = softTransparentMaterial(color: .white, opacityScale: 0.65, mask: ProceduralTextures.ringGlowMask)
        let surfRing = ModelEntity(mesh: MeshResource.generatePlane(width: width * 1.65, depth: width * 1.65), materials: [foamMat])
        surfRing.position = SIMD3<Float>(0, 0.14, 0)
        root.addChild(surfRing)

        if withPalm {
            let palm = buildPalmTree(scale: 1.45)
            palm.position = SIMD3<Float>(0, height * 0.96, 0)
            root.addChild(palm)
        }
        return root
    }

    /// Generates an organic tapered multi-tier irregular rock prism with crisp flat-shaded facets.
    private static func buildFacetedCliffRockMesh(height: Float, radius: Float, seed: Int) -> MeshResource {
        let sides = 8
        let tiers: [(y: Float, rScale: Float)] = [
            (-0.5, 1.18),
            (height * 0.32, 1.02),
            (height * 0.68, 0.86),
            (height * 0.94, 0.66)
        ]

        var rings: [[SIMD3<Float>]] = []
        for (ti, tier) in tiers.enumerated() {
            var ring: [SIMD3<Float>] = []
            for s in 0..<sides {
                let angle = Float(s) / Float(sides) * Float.pi * 2.0 + Float(ti) * 0.15
                let noise = 0.74 + 0.44 * abs(sin(Float(seed * 19 + s * 11 + ti * 7) * 1.37))
                let rad = radius * tier.rScale * noise
                let yOff = sin(Float(s * 5 + seed)) * 0.35 * (ti == tiers.count - 1 ? 1.0 : 0.4)
                ring.append(SIMD3<Float>(cos(angle) * rad, tier.y + yOff, sin(angle) * rad))
            }
            rings.append(ring)
        }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []

        func addTri(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>) {
            let cross = simd_cross(b - a, c - a)
            guard simd_length(cross) > 0.0001 else { return }
            let n = simd_normalize(cross)
            let base = UInt32(positions.count)
            positions.append(contentsOf: [a, b, c])
            normals.append(contentsOf: [n, n, n])
            indices.append(contentsOf: [base, base + 1, base + 2])
        }

        for ti in 0..<(rings.count - 1) {
            for s in 0..<sides {
                let sn = (s + 1) % sides
                let b0 = rings[ti][s]
                let b1 = rings[ti][sn]
                let t0 = rings[ti + 1][s]
                let t1 = rings[ti + 1][sn]
                // Outward-facing facets
                addTri(b0, t0, b1)
                addTri(b1, t0, t1)
            }
        }

        // Faceted top cap
        let topCenter = SIMD3<Float>(0, height, 0)
        let topRing = rings[rings.count - 1]
        for s in 0..<sides {
            let sn = (s + 1) % sides
            addTri(topCenter, topRing[sn], topRing[s])
        }

        var desc = MeshDescriptor(name: "FacetedCliff")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? MeshResource.generateCone(height: height, radius: radius)
    }

    static func buildPalmTree(scale: Float = 1.0) -> Entity {
        let root = Entity()
        let trunkMat = SimpleMaterial(color: UIColor(hex: 0x9C6638), roughness: .float(0.84), isMetallic: false)
        let leafMat = SimpleMaterial(color: UIColor(hex: 0x22C55E), roughness: .float(0.50), isMetallic: false)
        let brightLeafMat = SimpleMaterial(color: UIColor(hex: 0x4ADE80), roughness: .float(0.45), isMetallic: false)

        var curPos = SIMD3<Float>(0, 0, 0)
        for seg in 0..<4 {
            let tilt = Float(seg) * 0.13
            let h: Float = 1.55 * scale
            let r: Float = (0.30 - Float(seg) * 0.05) * scale
            let piece = ModelEntity(mesh: MeshResource.generateCylinder(height: h, radius: r), materials: [trunkMat])
            piece.position = curPos + SIMD3<Float>(sin(tilt) * h * 0.5, h * 0.48, 0)
            piece.orientation = simd_quatf(angle: -tilt, axis: SIMD3<Float>(0, 0, 1))
            root.addChild(piece)
            curPos += SIMD3<Float>(sin(tilt) * h * 0.86, h * 0.86, 0)
        }

        // Curved two-segment arching palm fronds
        for idx in 0..<7 {
            let yaw = Float(idx) * (Float.pi * 2.0 / 7.0)
            let holder = Entity()
            holder.position = curPos
            holder.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            let mat = idx % 2 == 0 ? leafMat : brightLeafMat

            let innerLeaf = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.68 * scale, height: 0.10 * scale, depth: 1.9 * scale, cornerRadius: 0.05 * scale),
                materials: [mat]
            )
            innerLeaf.position = SIMD3<Float>(0, 0.25 * scale, -0.95 * scale)
            innerLeaf.orientation = simd_quatf(angle: 0.24, axis: SIMD3<Float>(1, 0, 0))
            holder.addChild(innerLeaf)

            let tipLeaf = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.52 * scale, height: 0.08 * scale, depth: 1.8 * scale, cornerRadius: 0.04 * scale),
                materials: [mat]
            )
            tipLeaf.position = SIMD3<Float>(0, -0.10 * scale, -2.55 * scale)
            tipLeaf.orientation = simd_quatf(angle: -0.45, axis: SIMD3<Float>(1, 0, 0))
            holder.addChild(tipLeaf)

            root.addChild(holder)
        }
        return root
    }

    /// Colorful coastal racing corner flag pennant + chevron board along outer curves (adds huge speed feel!).
    static func buildCoastalRaceMarker(accentHex: UInt32, isChevron: Bool) -> Entity {
        let root = Entity()
        let poleMat = SimpleMaterial(color: UIColor(hex: 0xF8FAFC), roughness: .float(0.35), isMetallic: true)
        let pole = ModelEntity(mesh: MeshResource.generateCylinder(height: 3.8, radius: 0.08), materials: [poleMat])
        pole.position = SIMD3<Float>(0, 1.9, 0)
        root.addChild(pole)

        if isChevron {
            var signMat = PhysicallyBasedMaterial()
            if let tex = ProceduralTextures.chevronSignTexture {
                signMat.baseColor = .init(tint: .white, texture: .init(tex))
            } else {
                signMat.baseColor = .init(tint: UIColor(hex: 0xFF4B2B))
            }
            signMat.roughness = .init(floatLiteral: 0.35)
            let board = ModelEntity(mesh: MeshResource.generateBox(width: 2.2, height: 1.05, depth: 0.14, cornerRadius: 0.06), materials: [signMat])
            board.position = SIMD3<Float>(0, 2.55, 0)
            root.addChild(board)
        } else {
            let flagMat = UnlitMaterial(color: UIColor(hex: accentHex))
            let flag = ModelEntity(mesh: MeshResource.generateBox(width: 1.25, height: 0.72, depth: 0.06, cornerRadius: 0.04), materials: [flagMat])
            flag.position = SIMD3<Float>(0.62, 3.35, 0)
            root.addChild(flag)
        }
        return root
    }

    static func buildSurfboardCluster() -> Entity {
        let root = Entity()
        let colors: [UInt32] = [0xFF5A3C, 0x06D6A0, 0xFFD166]
        let offsets: [(Float, Float, Float)] = [(-0.85, -0.18, 0.14), (0.0, 0.08, -0.06), (0.88, 0.20, 0.16)]
        for i in 0..<3 {
            let mat = SimpleMaterial(color: UIColor(hex: colors[i]), roughness: .float(0.18), isMetallic: false)
            let stripeMat = SimpleMaterial(color: .white, roughness: .float(0.2), isMetallic: false)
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
        let mat = SimpleMaterial(color: UIColor(hex: 0xFFFFFF), roughness: .float(0.95), isMetallic: false)
        let puffs: [(Float, Float, Float, Float)] = [
            (0, 0, 0, 4.2),
            (-3.4, -0.6, 0.4, 3.0),
            (3.6, -0.5, -0.3, 3.2),
            (1.2, 1.2, 0.2, 2.8)
        ]
        for (x, y, z, r) in puffs {
            let s = ModelEntity(mesh: MeshResource.generateSphere(radius: r * scale), materials: [mat])
            s.position = SIMD3<Float>(x * scale, y * scale, z * scale)
            s.scale = SIMD3<Float>(1.25, 0.68, 0.85)
            root.addChild(s)
        }
        return root
    }

    static func buildLighthouse(track: RaceTrack) -> Entity {
        let root = Entity()
        let whiteMat = SimpleMaterial(color: UIColor(hex: 0xFFFDF8), roughness: .float(0.45), isMetallic: false)
        let redMat = SimpleMaterial(color: UIColor(hex: 0xFF4B2B), roughness: .float(0.35), isMetallic: false)
        let darkMat = SimpleMaterial(color: UIColor(hex: 0x1E293B), roughness: .float(0.35), isMetallic: true)
        let glowMat = UnlitMaterial(color: UIColor(hex: 0xFFF5B8))
        let rockMat = SimpleMaterial(color: UIColor(hex: 0xB88B5E), roughness: .float(0.88), isMetallic: false)
        let grassMat = SimpleMaterial(color: UIColor(hex: 0x3CC452), roughness: .float(0.75), isMetallic: false)

        // Sculpted rocky headland foundation
        let base = ModelEntity(mesh: buildFacetedCliffRockMesh(height: 3.8, radius: 9.5, seed: 77), materials: [rockMat])
        root.addChild(base)
        let turf = ModelEntity(mesh: buildFacetedCliffRockMesh(height: 1.0, radius: 7.4, seed: 79), materials: [grassMat])
        turf.position = SIMD3<Float>(0, 3.2, 0)
        root.addChild(turf)

        let segHeights: [(Float, Float, Bool)] = [
            (4.4, 3.2, false), (4.0, 2.85, true), (4.0, 2.52, false),
            (3.8, 2.20, true), (3.6, 1.92, false), (3.2, 1.68, true)
        ]
        var curY: Float = 3.5
        for (h, r, isRed) in segHeights {
            let seg = ModelEntity(mesh: MeshResource.generateCylinder(height: h, radius: r), materials: [isRed ? redMat : whiteMat])
            seg.position = SIMD3<Float>(0, curY + h * 0.5, 0)
            root.addChild(seg)
            curY += h
        }

        let gallery = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.6, radius: 2.35), materials: [darkMat])
        gallery.position = SIMD3<Float>(0, curY + 0.3, 0)
        root.addChild(gallery)

        let lantern = ModelEntity(mesh: MeshResource.generateCylinder(height: 2.6, radius: 1.45), materials: [glowMat])
        lantern.position = SIMD3<Float>(0, curY + 1.85, 0)
        root.addChild(lantern)

        let roof = ModelEntity(mesh: MeshResource.generateCone(height: 2.3, radius: 2.0), materials: [redMat])
        roof.position = SIMD3<Float>(0, curY + 4.1, 0)
        root.addChild(roof)

        // Keeper cottage
        let cottage = ModelEntity(mesh: MeshResource.generateBox(width: 4.5, height: 3.0, depth: 3.8, cornerRadius: 0.12), materials: [whiteMat])
        cottage.position = SIMD3<Float>(4.4, 4.7, 1.2)
        root.addChild(cottage)
        let cottageRoof = ModelEntity(mesh: MeshResource.generateCone(height: 1.9, radius: 3.4), materials: [redMat])
        cottageRoof.position = SIMD3<Float>(4.4, 7.1, 1.2)
        root.addChild(cottageRoof)

        // Checkered Racing Finish Arch spanning the sandbar
        let postMat = SimpleMaterial(color: UIColor(hex: track.accentHex), roughness: .float(0.3), isMetallic: false)
        for side: Float in [-1, 1] {
            let post = ModelEntity(mesh: MeshResource.generateCylinder(height: 7.4, radius: 0.32), materials: [postMat])
            post.position = SIMD3<Float>(side * 8.4, 3.7, 20)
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
        banner.position = SIMD3<Float>(0, 6.9, 20)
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
            rampMat.roughness = .init(floatLiteral: 0.6)
            let frameMat = SimpleMaterial(color: UIColor(hex: 0x6B4226), roughness: .float(0.84), isMetallic: false)

            let deck = ModelEntity(
                mesh: MeshResource.generateBox(width: item.r * 2.2, height: 0.30, depth: 4.5, cornerRadius: 0.06),
                materials: [rampMat]
            )
            deck.position = SIMD3<Float>(0, 0.58, 0)
            deck.orientation = simd_quatf(angle: 0.25, axis: SIMD3<Float>(1, 0, 0))
            root.addChild(deck)

            for side: Float in [-1, 1] {
                let leg = ModelEntity(mesh: MeshResource.generateBox(width: 0.26, height: 1.05, depth: 0.32), materials: [frameMat])
                leg.position = SIMD3<Float>(side * (item.r * 0.94), 0.52, -1.75)
                root.addChild(leg)
            }

        case .pool:
            let poolMat = softTransparentMaterial(color: UIColor(hex: 0x16D8ED), opacityScale: 0.85, mask: ProceduralTextures.softCircleMask)
            let foamMat = softTransparentMaterial(color: .white, opacityScale: 0.65, mask: ProceduralTextures.ringGlowMask)
            let water = ModelEntity(mesh: MeshResource.generatePlane(width: item.r * 2.2, depth: item.r * 2.2), materials: [poolMat])
            water.position = SIMD3<Float>(0, 0.09, 0)
            root.addChild(water)
            let ring = ModelEntity(mesh: MeshResource.generatePlane(width: item.r * 2.5, depth: item.r * 2.5), materials: [foamMat])
            ring.position = SIMD3<Float>(0, 0.08, 0)
            root.addChild(ring)

        case .rock:
            // Real sculpted faceted boulder + soft ground shadow (ZERO beige boxes!)
            let rockColor: UInt32 = theme == .reef ? 0x5B4B9E : (theme == .rust ? 0xA8553A : 0x8F7D68)
            let rockMat = SimpleMaterial(color: UIColor(hex: rockColor), roughness: .float(0.84), isMetallic: false)
            let mesh = (Int(item.d) % 2 == 0) ? boulderMesh : boulderAltMesh
            let body = ModelEntity(mesh: mesh, materials: [rockMat])
            body.scale = SIMD3<Float>(item.r * 0.95, item.r * 0.82, item.r * 0.92)
            body.orientation = simd_quatf(angle: item.d * 0.37, axis: SIMD3<Float>(0, 1, 0))
            root.addChild(body)

            let shMat = softTransparentMaterial(color: UIColor(hex: 0x24190F), opacityScale: 0.35, mask: ProceduralTextures.softCircleMask)
            let sh = ModelEntity(mesh: MeshResource.generatePlane(width: item.r * 2.3, depth: item.r * 2.3), materials: [shMat])
            sh.position = SIMD3<Float>(0, 0.08, 0)
            root.addChild(sh)

        case .tall:
            switch theme {
            case .kelp:
                let kelpMat = SimpleMaterial(color: UIColor(hex: 0x16A34A), roughness: .float(0.55), isMetallic: false)
                let tipMat = UnlitMaterial(color: UIColor(hex: 0x5EEAD4))
                let stalk = ModelEntity(mesh: MeshResource.generateCylinder(height: 4.4, radius: item.r * 0.45), materials: [kelpMat])
                stalk.position = SIMD3<Float>(0, 2.2, 0)
                root.addChild(stalk)
                let bulb = ModelEntity(mesh: MeshResource.generateSphere(radius: item.r * 0.65), materials: [tipMat])
                bulb.position = SIMD3<Float>(0, 4.3, 0)
                root.addChild(bulb)

            case .reef:
                let coralMat = SimpleMaterial(color: UIColor(hex: 0xF472B6), roughness: .float(0.32), isMetallic: false)
                let glowMat = UnlitMaterial(color: UIColor(hex: 0x00F5D4))
                let spire = ModelEntity(mesh: MeshResource.generateCone(height: 3.8, radius: item.r * 0.82), materials: [coralMat])
                spire.position = SIMD3<Float>(0, 1.9, 0)
                root.addChild(spire)
                let ring = ModelEntity(mesh: MeshResource.generateSphere(radius: item.r * 0.38), materials: [glowMat])
                ring.position = SIMD3<Float>(0, 3.6, 0)
                root.addChild(ring)

            case .pier:
                let timberMat = SimpleMaterial(color: UIColor(hex: 0x6D4C3D), roughness: .float(0.82), isMetallic: false)
                let capMat = SimpleMaterial(color: UIColor(hex: 0xFFD166), roughness: .float(0.35), isMetallic: true)
                let piling = ModelEntity(mesh: MeshResource.generateCylinder(height: 4.8, radius: item.r * 0.48), materials: [timberMat])
                piling.position = SIMD3<Float>(0, 2.4, 0)
                root.addChild(piling)
                let cap = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.34, radius: item.r * 0.62), materials: [capMat])
                cap.position = SIMD3<Float>(0, 4.8, 0)
                root.addChild(cap)

            case .rust, .ships:
                // Weathered timber shipwreck ribs instead of generic blocks
                let timberMat = SimpleMaterial(color: UIColor(hex: 0xA85432), roughness: .float(0.75), isMetallic: false)
                let brassMat = SimpleMaterial(color: UIColor(hex: 0xF5C249), roughness: .float(0.32), isMetallic: true)
                let keel = ModelEntity(mesh: boulderMesh, materials: [timberMat])
                keel.scale = SIMD3<Float>(item.r * 0.9, 1.5, item.r * 1.1)
                root.addChild(keel)
                let mast = ModelEntity(mesh: MeshResource.generateCylinder(height: 3.6, radius: 0.16), materials: [timberMat])
                mast.position = SIMD3<Float>(0, 1.9, 0)
                mast.orientation = simd_quatf(angle: 0.22, axis: SIMD3<Float>(0, 0, 1))
                root.addChild(mast)
                let beacon = ModelEntity(mesh: MeshResource.generateSphere(radius: 0.28), materials: [brassMat])
                beacon.position = SIMD3<Float>(-0.36, 3.6, 0)
                root.addChild(beacon)
            }

        case .gem, .goldGem:
            let isSuper = item.kind == .goldGem
            var starMat = PhysicallyBasedMaterial()
            starMat.baseColor = .init(tint: UIColor(hex: isSuper ? 0xFFF3B0 : 0xFFD426))
            starMat.emissiveColor = .init(color: UIColor(hex: isSuper ? 0x22F5FF : 0xFFA200))
            starMat.emissiveIntensity = isSuper ? 2.1 : 1.45
            starMat.roughness = .init(floatLiteral: 0.14)
            starMat.metallic = .init(floatLiteral: 0.65)
            starMat.clearcoat = .init(floatLiteral: 1.0)

            let star = ModelEntity(mesh: isSuper ? goldGemMesh : gemMesh, materials: [starMat])
            root.addChild(star)

            // Soft feathered luminous golden glow on the sandbar below the star
            let haloMat = softTransparentMaterial(
                color: UIColor(hex: isSuper ? 0x38F2E6 : 0xFFE066),
                opacityScale: isSuper ? 0.72 : 0.56,
                mask: ProceduralTextures.ringGlowMask
            )
            let ring = ModelEntity(mesh: gemHaloQuadMesh, materials: [haloMat])
            ring.position = SIMD3<Float>(0, -0.68, 0)
            root.addChild(ring)
        }
        return root
    }

    /// Subway-Surfers-inspired tall wooden boardwalk poles spanning the sandbar with colorful sagging festival pennant flags overhead!
    static func buildPennantArch(halfSpan: Float) -> Entity {
        let root = Entity()
        let poleMat = SimpleMaterial(color: UIColor(hex: 0x8D5524), roughness: .float(0.84), isMetallic: false)
        let capMat = SimpleMaterial(color: UIColor(hex: 0xF5C249), roughness: .float(0.35), isMetallic: true)
        let ropeMat = SimpleMaterial(color: UIColor(hex: 0xFEF3C7), roughness: .float(0.9), isMetallic: false)
        let flagHexes: [UInt32] = [0xFF4B2B, 0xFFE135, 0x06D6A0, 0x38BDF8, 0xFF7B00, 0xF43F5E, 0xA855F7]

        let poleH: Float = 8.4
        for side: Float in [-1, 1] {
            let pole = ModelEntity(mesh: MeshResource.generateCylinder(height: poleH, radius: 0.24), materials: [poleMat])
            pole.position = SIMD3<Float>(side * halfSpan, poleH * 0.5, 0)
            root.addChild(pole)

            let cap = ModelEntity(mesh: MeshResource.generateSphere(radius: 0.32), materials: [capMat])
            cap.position = SIMD3<Float>(side * halfSpan, poleH + 0.12, 0)
            root.addChild(cap)
        }

        // Cross cable & 9 vibrant sagging triangular festival pennants
        let count = 9
        for i in 0..<count {
            let t = Float(i + 1) / Float(count + 1)
            let x = -halfSpan + t * (halfSpan * 2.0)
            let sag = sin(t * Float.pi) * 1.35
            let y = poleH - 0.65 - sag

            let flagMat = UnlitMaterial(color: UIColor(hex: flagHexes[i % flagHexes.count]))
            let pennant = ModelEntity(mesh: MeshResource.generateCone(height: 1.25, radius: 0.58), materials: [flagMat])
            pennant.scale = SIMD3<Float>(1.0, 1.0, 0.18)
            pennant.orientation = simd_quatf(angle: .pi, axis: SIMD3<Float>(0, 0, 1))
            pennant.position = SIMD3<Float>(x, y - 0.58, 0)
            root.addChild(pennant)
        }

        let bar = ModelEntity(mesh: MeshResource.generateCylinder(height: halfSpan * 2.0, radius: 0.06), materials: [ropeMat])
        bar.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
        bar.position = SIMD3<Float>(0, poleH - 0.85, 0)
        root.addChild(bar)

        return root
    }

    /// Colorful Subway-Surfers-style coastal wooden surf shack on pier stilts with striped awning & surfboard!
    static func buildSurfShack(seed: Int, facingSign: Float) -> Entity {
        let root = Entity()
        let wallHexes: [UInt32] = [0x17B8C8, 0xFFD166, 0xFF6B6B, 0x72D687, 0xF59E0B]
        let roofHexes: [UInt32] = [0xA45A2A, 0xE63946, 0x1D4ED8, 0xD97706]

        let woodMat = SimpleMaterial(color: UIColor(hex: 0xB8824E), roughness: .float(0.84), isMetallic: false)
        let darkWoodMat = SimpleMaterial(color: UIColor(hex: 0x6B4226), roughness: .float(0.88), isMetallic: false)
        let wallMat = SimpleMaterial(color: UIColor(hex: wallHexes[abs(seed) % wallHexes.count]), roughness: .float(0.68), isMetallic: false)
        let roofMat = SimpleMaterial(color: UIColor(hex: roofHexes[abs(seed + 1) % roofHexes.count]), roughness: .float(0.72), isMetallic: false)
        let whiteMat = SimpleMaterial(color: UIColor(hex: 0xFFFDF8), roughness: .float(0.55), isMetallic: false)
        let stripeRedMat = SimpleMaterial(color: UIColor(hex: 0xEF4444), roughness: .float(0.5), isMetallic: false)

        // Elevated wooden pier platform & 4 stilts resting in the turquoise lagoon
        let deck = ModelEntity(mesh: MeshResource.generateBox(width: 7.4, height: 0.36, depth: 7.2, cornerRadius: 0.06), materials: [woodMat])
        deck.position = SIMD3<Float>(0, 1.35, 0)
        root.addChild(deck)

        for sx: Float in [-3.1, 3.1] {
            for sz: Float in [-3.0, 3.0] {
                let stilt = ModelEntity(mesh: MeshResource.generateCylinder(height: 2.2, radius: 0.22), materials: [darkWoodMat])
                stilt.position = SIMD3<Float>(sx, 0.35, sz)
                root.addChild(stilt)
            }
        }

        // Brightly painted shack cabin
        let cabin = ModelEntity(mesh: MeshResource.generateBox(width: 4.8, height: 3.6, depth: 4.8, cornerRadius: 0.12), materials: [wallMat])
        cabin.position = SIMD3<Float>(-facingSign * 0.5, 3.3, 0)
        root.addChild(cabin)

        // Sloped overhang roof
        let roof = ModelEntity(mesh: MeshResource.generateBox(width: 6.0, height: 0.45, depth: 5.8, cornerRadius: 0.10), materials: [roofMat])
        roof.position = SIMD3<Float>(-facingSign * 0.5, 5.3, 0)
        roof.orientation = simd_quatf(angle: facingSign * 0.16, axis: SIMD3<Float>(0, 0, 1))
        root.addChild(roof)

        // Doorway facing the sandbar track + red-and-white striped beach awning
        let door = ModelEntity(mesh: MeshResource.generateBox(width: 0.18, height: 2.3, depth: 1.5, cornerRadius: 0.04), materials: [darkWoodMat])
        door.position = SIMD3<Float>(facingSign * 1.92, 2.65, 0)
        root.addChild(door)

        for i in 0..<5 {
            let awMat = (i % 2 == 0) ? stripeRedMat : whiteMat
            let slat = ModelEntity(mesh: MeshResource.generateBox(width: 1.8, height: 0.12, depth: 0.88, cornerRadius: 0.03), materials: [awMat])
            slat.position = SIMD3<Float>(facingSign * 2.55, 4.15, Float(i - 2) * 0.90)
            slat.orientation = simd_quatf(angle: -facingSign * 0.34, axis: SIMD3<Float>(0, 0, 1))
            root.addChild(slat)
        }

        // Bright leaning surfboard on the front pier deck!
        let boardMat = SimpleMaterial(color: UIColor(hex: wallHexes[abs(seed + 2) % wallHexes.count]), roughness: .float(0.22), isMetallic: false)
        let board = ModelEntity(mesh: MeshResource.generateBox(width: 0.14, height: 2.4, depth: 0.62, cornerRadius: 0.24), materials: [boardMat])
        board.position = SIMD3<Float>(facingSign * 2.2, 2.7, 2.2)
        board.orientation = simd_quatf(angle: facingSign * 0.22, axis: SIMD3<Float>(0, 0, 1))
        root.addChild(board)

        return root
    }
}

// MARK: - High-Detail Sculpted Arcade Motorbike & Athletic Rider Rig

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
        // 1. Subtle, feathered ground contact shadow (using true alpha mask — NEVER a giant black pancake!)
        let shadowMat = MeshLibrary.softTransparentMaterial(
            color: UIColor(hex: 0x1E140B),
            opacityScale: 0.42,
            mask: ProceduralTextures.softCircleMask
        )
        let shadow = ModelEntity(mesh: MeshLibrary.shadowQuadMesh, materials: [shadowMat])
        shadow.position = SIMD3<Float>(0, 0.05, 0.04)
        root.addChild(shadow)

        root.addChild(leanPivot)

        // Glossy PBR Clearcoat materials so sunlight & rim light gleam on the bike!
        var bodyMat = PhysicallyBasedMaterial()
        bodyMat.baseColor = .init(tint: UIColor(hex: livery.bodyHex))
        bodyMat.roughness = .init(floatLiteral: 0.22)
        bodyMat.metallic = .init(floatLiteral: 0.12)
        bodyMat.clearcoat = .init(floatLiteral: 1.0)
        bodyMat.clearcoatRoughness = .init(floatLiteral: 0.08)

        var trimMat = PhysicallyBasedMaterial()
        trimMat.baseColor = .init(tint: UIColor(hex: livery.trimHex))
        trimMat.roughness = .init(floatLiteral: 0.24)
        trimMat.clearcoat = .init(floatLiteral: 0.85)

        var darkMetal = PhysicallyBasedMaterial()
        darkMetal.baseColor = .init(tint: UIColor(hex: 0x263244))
        darkMetal.roughness = .init(floatLiteral: 0.34)
        darkMetal.metallic = .init(floatLiteral: 0.72)

        var chromeMat = PhysicallyBasedMaterial()
        chromeMat.baseColor = .init(tint: UIColor(hex: 0xE2E8F0))
        chromeMat.roughness = .init(floatLiteral: 0.14)
        chromeMat.metallic = .init(floatLiteral: 0.92)

        var goldMat = PhysicallyBasedMaterial()
        goldMat.baseColor = .init(tint: UIColor(hex: 0xFACC15))
        goldMat.roughness = .init(floatLiteral: 0.24)
        goldMat.metallic = .init(floatLiteral: 0.80)

        var tyreMat = PhysicallyBasedMaterial()
        if let treadTex = ProceduralTextures.tireTreadTexture {
            tyreMat.baseColor = .init(tint: .white, texture: .init(treadTex))
        } else {
            tyreMat.baseColor = .init(tint: UIColor(hex: 0x181C24))
        }
        tyreMat.roughness = .init(floatLiteral: 0.82)

        let seatMat = SimpleMaterial(color: UIColor(hex: 0x1F1B18), roughness: .float(0.75), isMetallic: false)
        let headlightMat = UnlitMaterial(color: UIColor(hex: 0xFFFBEB))
        let tailMat = UnlitMaterial(color: UIColor(hex: 0xFF2820))
        let wheelRotZ = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))

        let wheelbase: Float = spec.frame == .long ? 1.66 : (spec.frame == .scrambler ? 1.48 : 1.54)
        let wheelScale = spec.tyreRadius / 0.37

        // 2. Sculpted Rounded Torus Tires + Painted Rim Rings + Spoked Hubs + Brake Discs
        for (holder, zPos, isRear) in [(frontWheel, -wheelbase * 0.5, false), (rearWheel, wheelbase * 0.5, true)] {
            holder.position = SIMD3<Float>(0, spec.tyreRadius, zPos)
            let widthMul: Float = isRear ? 1.24 : 0.96

            let tire = ModelEntity(mesh: MeshLibrary.tireMesh, materials: [tyreMat])
            tire.scale = SIMD3<Float>(wheelScale * widthMul, wheelScale, wheelScale)
            holder.addChild(tire)

            let rim = ModelEntity(mesh: MeshLibrary.rimRingMesh, materials: [trimMat])
            rim.scale = SIMD3<Float>(wheelScale * widthMul, wheelScale, wheelScale)
            holder.addChild(rim)

            let hub = ModelEntity(mesh: MeshLibrary.hubMesh, materials: [chromeMat])
            hub.orientation = wheelRotZ
            hub.scale = SIMD3<Float>(wheelScale, widthMul, wheelScale)
            holder.addChild(hub)

            let rotor = ModelEntity(mesh: MeshLibrary.discRotorMesh, materials: [chromeMat])
            rotor.orientation = wheelRotZ
            rotor.position = SIMD3<Float>(0.10, 0, 0)
            rotor.scale = SIMD3<Float>(wheelScale, 1.0, wheelScale)
            holder.addChild(rotor)

            // 5 radial metallic wheel spokes so spinning wheels look crisp & real!
            for s in 0..<5 {
                let spoke = ModelEntity(mesh: MeshResource.generateBox(width: 0.04, height: 0.34, depth: 0.032), materials: [darkMetal])
                spoke.orientation = simd_quatf(angle: Float(s) * (.pi / 5.0), axis: SIMD3<Float>(1, 0, 0))
                spoke.scale = SIMD3<Float>(1, wheelScale, 1)
                holder.addChild(spoke)
            }
            leanPivot.addChild(holder)
        }

        // 3. Exposed Mechanical Chassis: Engine Block, Twin Cylinders, Skid Plate, Swingarm & Gold Suspension
        let engine = ModelEntity(mesh: MeshResource.generateBox(width: 0.36, height: 0.38, depth: 0.56, cornerRadius: 0.08), materials: [darkMetal])
        engine.position = SIMD3<Float>(0, 0.50, 0.04)
        leanPivot.addChild(engine)

        for side: Float in [-1, 1] {
            let clutch = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.08, radius: 0.14), materials: [chromeMat])
            clutch.position = SIMD3<Float>(side * 0.21, 0.44, 0.06)
            clutch.orientation = wheelRotZ
            leanPivot.addChild(clutch)

            let arm = ModelEntity(mesh: MeshResource.generateBox(width: 0.07, height: 0.11, depth: 0.72, cornerRadius: 0.03), materials: [chromeMat])
            arm.position = SIMD3<Float>(side * 0.19, 0.38, wheelbase * 0.26)
            leanPivot.addChild(arm)
        }

        let skidPlate = ModelEntity(mesh: MeshResource.generateBox(width: 0.32, height: 0.06, depth: 0.52, cornerRadius: 0.03), materials: [goldMat])
        skidPlate.position = SIMD3<Float>(0, 0.28, -0.02)
        skidPlate.orientation = simd_quatf(angle: -0.20, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(skidPlate)

        let shock = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.42, radius: 0.055), materials: [goldMat])
        shock.position = SIMD3<Float>(0, 0.64, 0.30)
        shock.orientation = simd_quatf(angle: -0.38, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(shock)

        // 4. Sculpted Lofted Sport/Scrambler Bodywork (Fuel Tank, Upswept Tail Fairing, Aero Nose & Side Cowls)
        let tank = ModelEntity(mesh: MeshLibrary.sportTankMesh, materials: [bodyMat])
        leanPivot.addChild(tank)

        let tail = ModelEntity(mesh: MeshLibrary.sportTailMesh, materials: [bodyMat])
        leanPivot.addChild(tail)

        let nose = ModelEntity(mesh: MeshLibrary.noseFairingMesh, materials: [bodyMat])
        leanPivot.addChild(nose)

        // Bold side graphic winglets
        for side: Float in [-1, 1] {
            let wing = ModelEntity(mesh: MeshResource.generateBox(width: 0.06, height: 0.22, depth: 0.58, cornerRadius: 0.03), materials: [trimMat])
            wing.position = SIMD3<Float>(side * 0.25, 0.78, -0.24)
            wing.orientation = simd_quatf(angle: -0.24, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(wing)
        }

        // Contoured dark racing saddle
        let seat = ModelEntity(mesh: MeshResource.generateBox(width: 0.30, height: 0.10, depth: 0.54, cornerRadius: 0.05), materials: [seatMat])
        seat.position = SIMD3<Float>(0, 0.88, 0.28)
        seat.orientation = simd_quatf(angle: 0.10, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(seat)

        // High front fender, inverted gold/chrome twin front forks & wide motocross/sport handlebars with grips
        let frontFender = ModelEntity(mesh: MeshResource.generateBox(width: 0.24, height: 0.06, depth: 0.52, cornerRadius: 0.03), materials: [bodyMat])
        frontFender.position = SIMD3<Float>(0, 0.78, -wheelbase * 0.52)
        frontFender.orientation = simd_quatf(angle: -0.20, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(frontFender)

        for side: Float in [-1, 1] {
            let upperFork = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.44, radius: 0.048), materials: [goldMat])
            upperFork.position = SIMD3<Float>(side * 0.15, 0.82, -wheelbase * 0.38)
            upperFork.orientation = simd_quatf(angle: 0.36, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(upperFork)

            let lowerFork = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.44, radius: 0.036), materials: [chromeMat])
            lowerFork.position = SIMD3<Float>(side * 0.15, 0.54, -wheelbase * 0.48)
            lowerFork.orientation = simd_quatf(angle: 0.36, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(lowerFork)
        }

        let bars = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.86, radius: 0.028), materials: [darkMetal])
        bars.position = SIMD3<Float>(0, 1.08, -0.44)
        bars.orientation = wheelRotZ
        leanPivot.addChild(bars)

        for side: Float in [-1, 1] {
            let grip = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.16, radius: 0.038), materials: [seatMat])
            grip.position = SIMD3<Float>(side * 0.38, 1.08, -0.44)
            grip.orientation = wheelRotZ
            leanPivot.addChild(grip)
        }

        // Front racing number plate ("07"), glowing LED headlight & tinted sport windscreen
        var plateMat = PhysicallyBasedMaterial()
        if let tex = ProceduralTextures.numberPlateTexture {
            plateMat.baseColor = .init(tint: .white, texture: .init(tex))
        } else {
            plateMat.baseColor = .init(tint: .white)
        }
        plateMat.roughness = .init(floatLiteral: 0.25)
        let plate = ModelEntity(mesh: MeshResource.generateBox(width: 0.32, height: 0.30, depth: 0.05, cornerRadius: 0.04), materials: [plateMat])
        plate.position = SIMD3<Float>(0, 1.00, -0.76)
        plate.orientation = simd_quatf(angle: -0.32, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(plate)

        let headlight = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.07, radius: 0.095), materials: [headlightMat])
        headlight.position = SIMD3<Float>(0, 0.82, -0.84)
        headlight.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(headlight)

        var glassMat = PhysicallyBasedMaterial()
        glassMat.baseColor = .init(tint: UIColor(hex: 0x0EA5E9))
        glassMat.roughness = .init(floatLiteral: 0.06)
        glassMat.blending = .transparent(opacity: .init(floatLiteral: 0.45))
        let screen = ModelEntity(mesh: MeshResource.generateBox(width: 0.36, height: 0.32, depth: 0.03, cornerRadius: 0.02), materials: [glassMat])
        screen.position = SIMD3<Float>(0, 1.16, -0.60)
        screen.orientation = simd_quatf(angle: -0.58, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(screen)

        // 5. Sleek V-Shaped Glowing Red LED Taillights + Rear Mudguard Bracket
        for side: Float in [-1, 1] {
            let tailBar = ModelEntity(mesh: MeshResource.generateBox(width: 0.16, height: 0.055, depth: 0.06, cornerRadius: 0.02), materials: [tailMat])
            tailBar.position = SIMD3<Float>(side * 0.085, 0.99, 0.94)
            tailBar.orientation = simd_quatf(angle: side * 0.28, axis: SIMD3<Float>(0, 0, 1))
            leanPivot.addChild(tailBar)
        }
        let mudFlap = ModelEntity(mesh: MeshResource.generateBox(width: 0.18, height: 0.16, depth: 0.03, cornerRadius: 0.02), materials: [darkMetal])
        mudFlap.position = SIMD3<Float>(0, 0.84, 0.96)
        mudFlap.orientation = simd_quatf(angle: -0.35, axis: SIMD3<Float>(1, 0, 0))
        leanPivot.addChild(mudFlap)

        // 6. Dual Upswept Chrome Akrapovic-Style Exhaust Cans + Glowing Cyan Nitro Flames!
        let pipeSides: [Float] = spec.extras.contains(.pipes) ? [-1, 1] : [1]
        for side in pipeSides {
            let muffler = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.68, radius: 0.072), materials: [chromeMat])
            muffler.position = SIMD3<Float>(side * 0.26, 0.62, 0.56)
            muffler.orientation = simd_quatf(angle: .pi * 0.39, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(muffler)

            let bore = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.05, radius: 0.052), materials: [seatMat])
            bore.position = SIMD3<Float>(side * 0.26, 0.72, 0.88)
            bore.orientation = simd_quatf(angle: .pi * 0.39, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(bore)

            let flameOuter = ModelEntity(mesh: MeshResource.generateCone(height: 0.95, radius: 0.12), materials: [UnlitMaterial(color: UIColor(hex: 0x22F5FF))])
            flameOuter.position = SIMD3<Float>(side * 0.26, 0.84, 1.32)
            flameOuter.orientation = simd_quatf(angle: .pi * 0.39, axis: SIMD3<Float>(1, 0, 0))
            let flameCore = ModelEntity(mesh: MeshResource.generateCone(height: 0.55, radius: 0.065), materials: [UnlitMaterial(color: .white)])
            flameCore.position = SIMD3<Float>(side * 0.26, 0.79, 1.15)
            flameCore.orientation = simd_quatf(angle: .pi * 0.39, axis: SIMD3<Float>(1, 0, 0))
            nitroContainer.addChild(flameOuter)
            nitroContainer.addChild(flameCore)
        }
        nitroContainer.isEnabled = false
        leanPivot.addChild(nitroContainer)

        // Bike-specific extras
        if spec.extras.contains(.guardBar) {
            let bar = ModelEntity(mesh: MeshResource.generateBox(width: 0.64, height: 0.08, depth: 0.16, cornerRadius: 0.04), materials: [chromeMat])
            bar.position = SIMD3<Float>(0, 0.54, -0.34)
            leanPivot.addChild(bar)
        }
        if spec.extras.contains(.boxes) {
            for side: Float in [-1, 1] {
                let box = ModelEntity(mesh: MeshResource.generateBox(width: 0.18, height: 0.28, depth: 0.42, cornerRadius: 0.05), materials: [trimMat])
                box.position = SIMD3<Float>(side * 0.32, 0.76, 0.46)
                leanPivot.addChild(box)
            }
        }

        // 7. Athletic Forward-Tucked Sculpted Rider (Lofted Torso, 2-Segment Bent Arms, Knees/Boots, Aero Helmet!)
        if includeRider {
            var suitMat = PhysicallyBasedMaterial()
            suitMat.baseColor = .init(tint: UIColor(hex: livery.suitHex))
            suitMat.roughness = .init(floatLiteral: 0.52)

            let pantsMat = SimpleMaterial(color: UIColor(hex: 0x1E293B), roughness: .float(0.68), isMetallic: false)
            let bootMat = SimpleMaterial(color: UIColor(hex: 0x0F172A), roughness: .float(0.35), isMetallic: false)

            var helmetMat = PhysicallyBasedMaterial()
            helmetMat.baseColor = .init(tint: UIColor(hex: livery.helmetHex))
            helmetMat.roughness = .init(floatLiteral: 0.14)
            helmetMat.clearcoat = .init(floatLiteral: 1.0)
            helmetMat.clearcoatRoughness = .init(floatLiteral: 0.05)

            var visorMat = PhysicallyBasedMaterial()
            visorMat.baseColor = .init(tint: UIColor(hex: 0x0B1120))
            visorMat.roughness = .init(floatLiteral: 0.06)
            visorMat.metallic = .init(floatLiteral: 0.85)

            // Lofted athletic forward-leaning jacket torso + shoulder pads + back racing hump
            let torso = ModelEntity(mesh: MeshLibrary.riderTorsoMesh, materials: [suitMat])
            leanPivot.addChild(torso)

            let aeroHump = ModelEntity(mesh: MeshResource.generateBox(width: 0.20, height: 0.28, depth: 0.16, cornerRadius: 0.07), materials: [bodyMat])
            aeroHump.position = SIMD3<Float>(0, 1.32, 0.22)
            aeroHump.orientation = simd_quatf(angle: -0.62, axis: SIMD3<Float>(1, 0, 0))
            leanPivot.addChild(aeroHump)

            for side: Float in [-1, 1] {
                let shoulder = ModelEntity(mesh: MeshResource.generateSphere(radius: 0.115), materials: [bodyMat])
                shoulder.position = SIMD3<Float>(side * 0.24, 1.34, 0.07)
                leanPivot.addChild(shoulder)

                // Athletic legs gripping tank + knee pads + racing boots on footpegs
                let thigh = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.44, radius: 0.095), materials: [pantsMat])
                thigh.position = SIMD3<Float>(side * 0.22, 0.88, 0.14)
                thigh.orientation = simd_quatf(angle: 0.92, axis: SIMD3<Float>(1, 0, 0))
                leanPivot.addChild(thigh)

                let knee = ModelEntity(mesh: MeshResource.generateSphere(radius: 0.088), materials: [trimMat])
                knee.position = SIMD3<Float>(side * 0.27, 0.78, -0.02)
                leanPivot.addChild(knee)

                let calf = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.36, radius: 0.078), materials: [bootMat])
                calf.position = SIMD3<Float>(side * 0.25, 0.62, 0.06)
                calf.orientation = simd_quatf(angle: -0.35, axis: SIMD3<Float>(1, 0, 0))
                leanPivot.addChild(calf)
            }

            // Sculpted Aerodynamic Teardrop Racing Helmet + Stripe + Curved Reflective Visor
            let helmetHolder = Entity()
            helmetHolder.position = SIMD3<Float>(0, 1.56, -0.10)
            helmetHolder.orientation = simd_quatf(angle: -0.18, axis: SIMD3<Float>(1, 0, 0))

            let shell = ModelEntity(mesh: MeshLibrary.aeroHelmetMesh, materials: [helmetMat])
            helmetHolder.addChild(shell)

            let stripe = ModelEntity(mesh: MeshResource.generateBox(width: 0.075, height: 0.14, depth: 0.42, cornerRadius: 0.03), materials: [bodyMat])
            stripe.position = SIMD3<Float>(0, 0.14, 0.04)
            helmetHolder.addChild(stripe)

            let visor = ModelEntity(mesh: MeshResource.generateBox(width: 0.34, height: 0.12, depth: 0.14, cornerRadius: 0.05), materials: [visorMat])
            visor.position = SIMD3<Float>(0, 0.03, -0.14)
            helmetHolder.addChild(visor)
            leanPivot.addChild(helmetHolder)

            // 2-Segment Articulated Arms (Upper Arm -> Bent Elbow -> Forearm -> Glove on Grip!)
            for (pivot, side) in [(leftArmPivot, Float(-1)), (rightArmPivot, Float(1))] {
                pivot.position = SIMD3<Float>(side * 0.25, 1.34, 0.07)

                let upperArm = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.32, radius: 0.068), materials: [suitMat])
                upperArm.position = SIMD3<Float>(side * 0.09, -0.10, -0.12)
                upperArm.orientation = simd_quatf(angle: 0.72, axis: SIMD3<Float>(1, 0, 0))
                    * simd_quatf(angle: -side * 0.42, axis: SIMD3<Float>(0, 0, 1))
                pivot.addChild(upperArm)

                let elbow = ModelEntity(mesh: MeshResource.generateSphere(radius: 0.068), materials: [bodyMat])
                elbow.position = SIMD3<Float>(side * 0.16, -0.18, -0.24)
                pivot.addChild(elbow)

                let forearm = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.32, radius: 0.058), materials: [suitMat])
                forearm.position = SIMD3<Float>(side * 0.14, -0.22, -0.38)
                forearm.orientation = simd_quatf(angle: 1.28, axis: SIMD3<Float>(1, 0, 0))
                pivot.addChild(forearm)

                let glove = ModelEntity(mesh: MeshResource.generateSphere(radius: 0.065), materials: [bootMat])
                glove.position = SIMD3<Float>(side * 0.13, -0.26, -0.51)
                pivot.addChild(glove)

                leanPivot.addChild(pivot)
            }
        }
    }

    func updateVisuals(speed: Float, lean: Float, pitch: Float, reach: Float, crashed: Bool, surging: Bool = false, dt: Float) {
        wheelAngle -= speed * dt * 2.7
        let spin = simd_quatf(angle: wheelAngle, axis: SIMD3<Float>(1, 0, 0))
        frontWheel.orientation = spin
        rearWheel.orientation = spin

        nitroContainer.isEnabled = surging && !crashed
        if surging && !crashed {
            let flicker = 0.82 + Float.random(in: 0...0.52)
            nitroContainer.scale = SIMD3<Float>(1.0, 1.0, flicker)
        }

        if crashed {
            leanPivot.orientation = simd_quatf(angle: 1.22, axis: SIMD3<Float>(0, 0, 1))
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
