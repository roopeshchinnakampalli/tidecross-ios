import Foundation
import ImageIO
import RealityKit
import simd
import UIKit

enum SceneViewMode: Equatable {
    case home
    case garage
    case race
}

/// Manages the native RealityKit 3D scene for Portrait/Landscape Home, Coastal Pier 3D Garage, and Live Racing.
@MainActor
final class TidecrossSceneController {
    let rootEntity = Entity()
    let cameraEntity = PerspectiveCamera()

    private let iblEntity = Entity()
    private let sunLight = DirectionalLight()
    private let rimLight = DirectionalLight()
    private let worldContainer = Entity()
    private let homeHeroContainer = Entity()
    private let garageContainer = Entity()
    private let raceActorsContainer = Entity()
    private let tideWallEntity = Entity()
    private let sprayContainer = Entity()

    private var environmentResource: EnvironmentResource?
    private var currentTrackIsNight: Bool = false
    private var currentTrackID: String = ""
    private var seaPlaneEntity: ModelEntity?
    private var foamEntities: [ModelEntity] = []
    private var heroRig: BikeRig?
    private var heroKey: String = ""
    private var garageTurntable = Entity()
    private var garageOrbitAngle: Float = 0.62

    private var riderRigs: [BikeRig] = []
    private var riderLeans: [Float] = []
    private var itemEntities: [(item: CourseItem, entity: Entity)] = []

    // Pooled soft feathered translucent sand-dust & water-mist spray quads
    private struct SprayPuff {
        let entity: ModelEntity
        var vel: SIMD3<Float>
        var life: Float
        var maxLife: Float
        var baseScale: Float
    }
    private var sandSprayPool: [SprayPuff] = []
    private var waterSprayPool: [SprayPuff] = []
    private var sandSprayCursor = 0
    private var waterSprayCursor = 0

    private var camX: Float = 0
    private var camRoll: Float = 0
    private var airZoom: Float = 0
    private var camShake: Float = 0
    private var animTime: Float = 0
    private var lastPlayerPos = SIMD3<Float>(0, 0.8, 0)

    var viewMode: SceneViewMode = .home
    var isPortrait: Bool = true

    init() {
        cameraEntity.camera.fieldOfViewInDegrees = 58
        cameraEntity.camera.near = 0.1
        cameraEntity.camera.far = 1200
        rootEntity.addChild(cameraEntity)

        // Calibrated Single Sun Key + Cast Shadows + Subtle Coastal Rim (zero over-bright washed-out bleaching!)
        sunLight.light.intensity = 1650
        sunLight.light.color = UIColor(hex: 0xFFE8BE)
        sunLight.shadow = DirectionalLightComponent.Shadow(maximumDistance: 46, depthBias: 1.5)
        sunLight.orientation = simd_quatf(angle: -0.78, axis: SIMD3<Float>(1, 0, 0))
            * simd_quatf(angle: 0.52, axis: SIMD3<Float>(0, 1, 0))
        rootEntity.addChild(sunLight)

        rimLight.light.intensity = 420
        rimLight.light.color = UIColor(hex: 0x99E9FF)
        rimLight.orientation = simd_quatf(angle: -0.34, axis: SIMD3<Float>(1, 0, 0))
            * simd_quatf(angle: 2.75, axis: SIMD3<Float>(0, 1, 0))
        rootEntity.addChild(rimLight)

        rootEntity.addChild(iblEntity)
        rootEntity.addChild(worldContainer)
        rootEntity.addChild(homeHeroContainer)
        rootEntity.addChild(garageContainer)
        rootEntity.addChild(raceActorsContainer)
        rootEntity.addChild(tideWallEntity)
        rootEntity.addChild(sprayContainer)

        setupGarageShowroom()
        setupTideWave()
        setupSprayPools()
        loadCoastalHDRI()
    }

    private func loadCoastalHDRI() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            var loaded: EnvironmentResource? = try? await EnvironmentResource(named: "CoastalSky")
            if loaded == nil,
               let url = Bundle.main.url(forResource: "CoastalSky", withExtension: "hdr", subdirectory: "CoastalSky.skybox")
                ?? Bundle.main.url(forResource: "CoastalSky", withExtension: "hdr"),
               let src = CGImageSourceCreateWithURL(url as CFURL, nil),
               let cgImg = CGImageSourceCreateImageAtIndex(src, 0, nil) {
                loaded = try? await EnvironmentResource(equirectangular: cgImg, withName: "CoastalSky")
            }
            guard let env = loaded else { return }
            self.environmentResource = env
            self.applyIBL(isNight: self.currentTrackIsNight)
        }
    }

    private func applyIBL(isNight: Bool) {
        guard let env = environmentResource else { return }
        let exponent: Float = isNight ? -0.95 : 0.12
        iblEntity.components.set(ImageBasedLightComponent(source: .single(env), intensityExponent: exponent))
        rootEntity.components.set(ImageBasedLightReceiverComponent(imageBasedLight: iblEntity))
    }

    func spinGarage(deltaRadians: Float) {
        garageOrbitAngle += deltaRadians
    }

    func triggerShake(_ amount: Float) {
        camShake = max(camShake, amount)
    }

    func loadTrackEnvironment(_ track: RaceTrack, course: Course) {
        currentTrackID = track.id
        currentTrackIsNight = track.isNight
        worldContainer.children.removeAll()
        itemEntities.removeAll()
        foamEntities.removeAll()

        sunLight.light.color = UIColor(hex: track.sunHex)
        sunLight.light.intensity = track.isNight ? 980 : 1650
        rimLight.light.intensity = track.isNight ? 520 : 420
        applyIBL(isNight: track.isNight)

        // 1. Vast sparkling deep turquoise ocean plane (repeating caustic wave UVs)
        var seaMat = PhysicallyBasedMaterial()
        if let seaTex = ProceduralTextures.seaTexture(seaHex: track.seaHex) {
            seaMat.baseColor = .init(tint: .white, texture: .init(seaTex))
        } else {
            seaMat.baseColor = .init(tint: UIColor(hex: track.seaHex))
        }
        seaMat.roughness = .init(floatLiteral: 0.14)
        seaMat.metallic = .init(floatLiteral: 0.12)
        seaMat.clearcoat = .init(floatLiteral: 0.90)
        seaMat.clearcoatRoughness = .init(floatLiteral: 0.10)

        let oceanMesh = Self.buildTiledOceanMesh(width: 1200, length: course.length + 750, tilesX: 48, tilesZ: 96)
        let seaPlane = ModelEntity(mesh: oceanMesh, materials: [seaMat])
        seaPlane.position = SIMD3<Float>(0, CourseMath.seaLevel, -(course.length * 0.5) - 60)
        worldContainer.addChild(seaPlane)
        seaPlaneEntity = seaPlane

        // 2. Rich tropical turquoise shallow lagoon shelf hugging both sides of the sandbar
        var shallowMat = PhysicallyBasedMaterial()
        shallowMat.baseColor = .init(tint: UIColor(hex: track.isNight ? 0x0E7490 : 0x00C2D1))
        shallowMat.roughness = .init(floatLiteral: 0.14)
        shallowMat.blending = .transparent(opacity: .init(floatLiteral: 0.62))
        for side: Float in [-1, 1] {
            let shallow = ModelEntity(
                mesh: MeshLibrary.buildShoreRibbonMesh(course: course, side: side, innerOffset: 0.2, width: 9.5, y: -0.26, uvTile: 22),
                materials: [shallowMat]
            )
            worldContainer.addChild(shallow)
        }

        // 3. Sloped wet golden-amber shoreline embankment + Real Normal-Mapped Polyhaven Coastal Sand PBR!
        var wetMat = PhysicallyBasedMaterial()
        wetMat.baseColor = .init(tint: UIColor(hex: track.wetSandHex))
        wetMat.roughness = .init(floatLiteral: 0.20)
        wetMat.clearcoat = .init(floatLiteral: 0.55)
        if let sandNormal = ProceduralTextures.bundleSandNormal {
            wetMat.normal = .init(texture: .init(sandNormal))
        }
        let wetSand = ModelEntity(mesh: MeshLibrary.buildSandbarMesh(course: course, innerOnly: false), materials: [wetMat])
        worldContainer.addChild(wetSand)

        var dryMat = PhysicallyBasedMaterial()
        if let sandDiffuse = ProceduralTextures.bundleSandDiffuse {
            dryMat.baseColor = .init(tint: UIColor(hex: track.sandHex), texture: .init(sandDiffuse))
        } else if let sandTex = ProceduralTextures.sandTexture(baseHex: track.sandHex, darkHex: track.wetSandHex) {
            dryMat.baseColor = .init(tint: .white, texture: .init(sandTex))
        } else {
            dryMat.baseColor = .init(tint: UIColor(hex: track.sandHex))
        }
        if let sandNormal = ProceduralTextures.bundleSandNormal {
            dryMat.normal = .init(texture: .init(sandNormal))
        }
        if let sandRough = ProceduralTextures.bundleSandRoughness {
            dryMat.roughness = .init(texture: .init(sandRough))
        } else {
            dryMat.roughness = .init(floatLiteral: 0.86)
        }
        dryMat.metallic = .init(floatLiteral: 0.0)
        let drySand = ModelEntity(mesh: MeshLibrary.buildSandbarMesh(course: course, innerOnly: true), materials: [dryMat])
        worldContainer.addChild(drySand)

        // 4. Feathered frothy translucent white seafoam waves (using true grayscale opacity mask!)
        let foamMat = MeshLibrary.softTransparentMaterial(
            color: UIColor(hex: 0xFFFFFF),
            opacityScale: 0.88,
            mask: ProceduralTextures.foamOpacityMask
        )
        for side: Float in [-1, 1] {
            let strip = ModelEntity(
                mesh: MeshLibrary.buildShoreRibbonMesh(course: course, side: side, innerOffset: 0.6, width: 3.4, y: -0.17, uvTile: 12),
                materials: [foamMat]
            )
            worldContainer.addChild(strip)
            foamEntities.append(strip)
        }

        // 5. Sculpted faceted cliffs, palms, surfboards, coastal racing flags & curve chevrons
        populateCoastalScenery(track: track, course: course)

        // 6. Iconic red-and-white striped Lighthouse & checkered Finish Arch
        let lighthouse = MeshLibrary.buildLighthouse(track: track)
        lighthouse.position = course.worldPosition(d: course.length + 22, lateral: 0, elevation: -0.25)
        worldContainer.addChild(lighthouse)

        // Scenic headland lighthouse visible in the Home screen background
        let scenicLighthouse = MeshLibrary.buildLighthouse(track: track)
        scenicLighthouse.scale = SIMD3<Float>(repeating: 0.58)
        scenicLighthouse.position = SIMD3<Float>(course.center(at: 112) + 24, -0.35, -114)
        worldContainer.addChild(scenicLighthouse)

        // 7. Populate glowing faceted Sea Gems, Gold Gems, Chevron Ramps, Pools & Faceted Boulders
        for item in course.items {
            let entity = MeshLibrary.buildObstacle(item: item, theme: track.theme)
            entity.position = course.worldPosition(d: item.d, lateral: item.x, elevation: item.y)
            worldContainer.addChild(entity)
            itemEntities.append((item, entity))
        }
    }

    private func populateCoastalScenery(track: RaceTrack, course: Course) {
        // Colorful beach surfboards flanking the sunlit Home starting beach
        let homeLeftX = course.center(at: 18) - course.halfWidth(at: 18) + 2.2
        let surfboards = MeshLibrary.buildSurfboardCluster()
        surfboards.position = SIMD3<Float>(homeLeftX - 3.0, 0.04, -18)
        surfboards.orientation = simd_quatf(angle: 0.35, axis: SIMD3<Float>(0, 1, 0))
        worldContainer.addChild(surfboards)

        // Overhead colorful festival pennant banner arches spanning the sandbar (Subway Surfers speed thrill!)
        var archD: Float = 52
        while archD < course.length - 60 {
            let cx = course.center(at: archD)
            let hw = course.halfWidth(at: archD)
            let slope = course.slope(at: archD)
            let arch = MeshLibrary.buildPennantArch(halfSpan: hw + 1.45)
            arch.position = SIMD3<Float>(cx, -0.05, -archD)
            arch.orientation = simd_quatf(angle: atan2(-slope, 1.0), axis: SIMD3<Float>(0, 1, 0))
            worldContainer.addChild(arch)
            archD += 108
        }

        // Colorful painted wooden surf shacks on pier stilts flanking the shallow turquoise lagoon
        var shackD: Float = 24
        var shackIdx = 0
        while shackD < course.length - 50 {
            let cx = course.center(at: shackD)
            let hw = course.halfWidth(at: shackD)
            let side: Float = (shackIdx % 2 == 0) ? -1 : 1
            let shack = MeshLibrary.buildSurfShack(seed: shackIdx * 3 + track.seed, facingSign: -side)
            shack.position = SIMD3<Float>(cx + side * (hw + 6.4), -0.32, -shackD)
            worldContainer.addChild(shack)
            shackD += 78
            shackIdx += 1
        }

        // Roadside racing flags & curve chevron signs every 42m
        var markerD: Float = 38
        var mIdx = 0
        while markerD < course.length - 40 {
            let cx = course.center(at: markerD)
            let hw = course.halfWidth(at: markerD)
            let slope = course.slope(at: markerD)
            let isSharpBend = abs(slope) > 0.12
            let side: Float = isSharpBend ? (slope > 0 ? -1 : 1) : ((mIdx % 2 == 0) ? -1 : 1)
            let accentColors: [UInt32] = [0xFF5A3C, 0xFFE45E, 0x22F5FF, 0x84E12C]
            let marker = MeshLibrary.buildCoastalRaceMarker(
                accentHex: accentColors[mIdx % accentColors.count],
                isChevron: isSharpBend
            )
            marker.position = SIMD3<Float>(cx + side * (hw + 1.15), -0.04, -markerD)
            if isSharpBend {
                marker.orientation = simd_quatf(angle: side > 0 ? -0.35 : 0.35, axis: SIMD3<Float>(0, 1, 0))
            }
            worldContainer.addChild(marker)
            markerD += 42
            mIdx += 1
        }

        // Sculpted faceted coastal cliffs, palm islands & drifting 3D clouds along both sides
        var d: Float = 28
        var idx = 0
        while d < course.length + 140 {
            let cx = course.center(at: d)
            let hw = course.halfWidth(at: d)
            let side: Float = (idx % 2 == 0) ? -1 : 1
            let distOut: Float = 28 + Float((idx * 13) % 26)
            let cliffH: Float = 10 + Float((idx * 7) % 14)
            let cliffW: Float = 12 + Float((idx * 5) % 12)
            let withPalm = !track.isNight && (idx % 2 == 0)

            let cliff = MeshLibrary.buildCoastalCliff(
                height: cliffH,
                width: cliffW,
                seed: idx + 11,
                withPalm: withPalm,
                isNight: track.isNight
            )
            cliff.position = SIMD3<Float>(cx + side * (hw + distOut), -0.35, -d)
            cliff.orientation = simd_quatf(angle: Float(idx) * 0.85, axis: SIMD3<Float>(0, 1, 0))
            worldContainer.addChild(cliff)

            if idx % 3 == 0 && !track.isNight {
                let cloud = MeshLibrary.buildCloudCluster(scale: 1.5 + Float(idx % 3) * 0.35)
                cloud.position = SIMD3<Float>(cx + side * Float(26 + (idx * 17) % 48), 28 + Float((idx * 3) % 10), -d - 32)
                worldContainer.addChild(cloud)
            }

            d += 56
            idx += 1
        }
    }

    func setHeroBike(spec: BikeSpec, paint: BikePaint, forGarage: Bool) {
        let key = "\(spec.id)-\(paint.id)-\(forGarage)"
        if key == heroKey, let existing = heroRig, existing.root.parent != nil {
            return
        }
        heroKey = key
        heroRig?.root.removeFromParent()

        let rig = BikeRig(spec: spec, livery: RiderLivery.from(paint: paint), includeRider: false)
        heroRig = rig
        if forGarage {
            rig.root.position = SIMD3<Float>(0, 0.14, 0)
            garageTurntable.addChild(rig.root)
        } else {
            homeHeroContainer.addChild(rig.root)
        }
    }

    func startRaceScene(race: RaceSimulation, paint: BikePaint) {
        loadTrackEnvironment(race.track, course: race.course)
        raceActorsContainer.children.removeAll()
        riderRigs.removeAll()
        riderLeans = Array(repeating: 0, count: race.riders.count)

        for (i, rider) in race.riders.enumerated() {
            let livery: RiderLivery
            if rider.isPlayer {
                livery = RiderLivery.from(paint: paint)
            } else {
                let rivalIdx = max(0, min(GameCatalog.rivals.count - 1, GameCatalog.rivals.count - 1 - i))
                livery = RiderLivery.from(rival: GameCatalog.rivals[rivalIdx])
            }
            let rig = BikeRig(spec: rider.bike, livery: livery, includeRider: true)
            raceActorsContainer.addChild(rig.root)
            riderRigs.append(rig)
        }

        camX = race.course.center(at: race.player.d)
        camRoll = 0
        airZoom = 0
        camShake = 0
        viewMode = .race
        updateVisibility()
    }

    func enterHome(track: RaceTrack, bike: BikeSpec, paint: BikePaint) {
        viewMode = .home
        let course = Course(track: track)
        if currentTrackID != track.id {
            loadTrackEnvironment(track, course: course)
        }
        raceActorsContainer.children.removeAll()
        riderRigs.removeAll()
        setHeroBike(spec: bike, paint: paint, forGarage: false)

        let heroD: Float = 9.0
        let cx = course.center(at: heroD)
        heroRig?.root.position = SIMD3<Float>(cx, 0.08, -heroD)
        heroRig?.root.orientation = simd_quatf(angle: 0.72, axis: SIMD3<Float>(0, 1, 0))
        updateVisibility()
    }

    func enterGarage(bike: BikeSpec, paint: BikePaint) {
        viewMode = .garage
        setHeroBike(spec: bike, paint: paint, forGarage: true)
        updateVisibility()
    }

    func update(dt: Float, race: RaceSimulation?) {
        animTime += dt
        camShake = max(0, camShake - dt * 2.8)

        if let seaPlane = seaPlaneEntity {
            seaPlane.position.x = sin(animTime * 0.85) * 1.2
        }
        let foamPulse = sin(animTime * 2.4) * 0.28
        for (i, strip) in foamEntities.enumerated() {
            let dir: Float = (i == 0) ? -1 : 1
            strip.position.x = dir * foamPulse
        }

        switch viewMode {
        case .home:
            let heroPos = heroRig?.root.position ?? SIMD3<Float>(0, 0.08, -9)
            let sway = sin(animTime * 0.55) * 0.30
            if isPortrait {
                cameraEntity.camera.fieldOfViewInDegrees = 48
                let eye = SIMD3<Float>(heroPos.x - 0.52 + sway, 1.56, heroPos.z + 4.2)
                let target = SIMD3<Float>(heroPos.x + 0.08, 0.92, heroPos.z - 6.0)
                cameraEntity.look(at: target, from: eye, relativeTo: nil)
            } else {
                cameraEntity.camera.fieldOfViewInDegrees = 46
                let eye = SIMD3<Float>(heroPos.x - 1.05 + sway, 1.52, heroPos.z + 3.8)
                let target = SIMD3<Float>(heroPos.x + 0.30, 0.88, heroPos.z - 5.0)
                cameraEntity.look(at: target, from: eye, relativeTo: nil)
            }
            animateGems(nearD: 30, range: 170)

        case .garage:
            garageOrbitAngle += dt * 0.30
            garageTurntable.orientation = simd_quatf(angle: garageOrbitAngle, axis: SIMD3<Float>(0, 1, 0))
            if isPortrait {
                garageTurntable.position = SIMD3<Float>(0, 0.46, 0)
                cameraEntity.camera.fieldOfViewInDegrees = 44
                let eye = SIMD3<Float>(0.0, 1.38, 4.35)
                let target = SIMD3<Float>(0.0, 0.22, 0.0)
                cameraEntity.look(at: target, from: eye, relativeTo: nil)
            } else {
                garageTurntable.position = SIMD3<Float>(-0.55, 0.0, 0)
                cameraEntity.camera.fieldOfViewInDegrees = 46
                let eye = SIMD3<Float>(-0.85, 1.42, 3.75)
                let target = SIMD3<Float>(0.50, 0.68, 0)
                cameraEntity.look(at: target, from: eye, relativeTo: nil)
            }

        case .race:
            guard let race else { return }
            updateRaceScene(race: race, dt: dt)
        }
    }

    private func updateRaceScene(race: RaceSimulation, dt: Float) {
        let p = race.player
        let course = race.course

        for (i, rider) in race.riders.enumerated() where i < riderRigs.count {
            let rig = riderRigs[i]
            if rider.state == .washed {
                rig.root.isEnabled = false
                continue
            }
            rig.root.isEnabled = true

            // Keep wheels planted cleanly on top of the crowned sandbar (center height ~0.09)
            let roadLift: Float = rider.onEdge ? 0.01 : 0.08
            let pos = course.worldPosition(d: rider.d, lateral: rider.x, elevation: rider.y + roadLift)
            rig.root.position = pos

            let slope = course.slope(at: rider.d)
            let yaw = atan2(-slope, 1.0) - rider.steer * 0.18
            rig.root.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

            let targetLean = CourseMath.clamp(rider.steer * 0.52 + (rider.push * 0.03), -0.62, 0.62)
            riderLeans[i] += (targetLean - riderLeans[i]) * (1 - exp(-10 * dt))
            let pitch = CourseMath.clamp(rider.vy * 0.045, -0.35, 0.42)
            rig.updateVisuals(
                speed: rider.v,
                lean: riderLeans[i],
                pitch: pitch,
                reach: rider.reach,
                crashed: rider.state == .down,
                surging: rider.surging,
                dt: dt
            )

            if rider.isPlayer {
                lastPlayerPos = pos + SIMD3<Float>(0, 0.9, 0)
            }

            // Emit wispy golden sand dust or turquoise water mist behind the rear tire
            if rider.isPlayer && rider.v > 14 && rider.y < 0.18 {
                let spawnPos = pos + SIMD3<Float>(Float.random(in: -0.18...0.18), 0.22, 1.05)
                spawnSpray(at: spawnPos, isWater: rider.wet || rider.onEdge || rider.surging)
            }
        }

        animateGems(nearD: p.d, range: 240, playerPos: lastPlayerPos, dt: dt)

        let tideCenter = course.center(at: max(0, race.tide))
        let waveBob = sin(animTime * 4.5) * 0.28
        tideWallEntity.position = SIMD3<Float>(tideCenter, 0.6 + waveBob, -race.tide)

        // Heroic Dynamic Chase Camera with Smooth Turn Banking Roll & Airtime Ramp Zoom!
        let worldX = course.center(at: p.d) + p.x
        camX += (worldX - camX) * (1 - exp(-8.4 * dt))

        let targetRoll = CourseMath.clamp(-p.steer * 0.115, -0.12, 0.12)
        camRoll += (targetRoll - camRoll) * (1 - exp(-7.5 * dt))

        let targetAir: Float = p.y > 0.30 ? min(1.45, p.y * 0.42) : 0
        airZoom += (targetAir - airZoom) * (1 - exp(-5.5 * dt))

        let surgePull: Float = p.surging ? 0.95 : 0
        let shakeOffset = camShake > 0
            ? SIMD3<Float>(sin(animTime * 68) * camShake * 0.34, cos(animTime * 54) * camShake * 0.24, 0)
            : .zero

        let camHeight: Float = (isPortrait ? 2.88 : 2.60) + airZoom * 0.45
        let camBack: Float = (isPortrait ? 6.25 : 5.75) + surgePull + airZoom * 0.85
        let lookDist: Float = isPortrait ? 26.0 : 22.0

        let eye = SIMD3<Float>(camX, camHeight + p.y * 0.44, -p.d + camBack) + shakeOffset
        let lookAheadD = p.d + lookDist
        let lookX = course.center(at: lookAheadD) * 0.50 + camX * 0.50
        let target = SIMD3<Float>(lookX, (isPortrait ? 1.15 : 1.18) + p.y * 0.35, -lookAheadD)
        cameraEntity.look(at: target, from: eye, relativeTo: nil)
        cameraEntity.orientation = cameraEntity.orientation * simd_quatf(angle: camRoll, axis: SIMD3<Float>(0, 0, 1))

        let baseFov: Float = isPortrait ? 62 : 56
        let speedFov = CourseMath.clamp((p.v - 18) * 0.45, 0, 8)
        let wantFov: Float = baseFov + (p.surging ? 12.0 : speedFov) + airZoom * 4.5
        cameraEntity.camera.fieldOfViewInDegrees += (wantFov - cameraEntity.camera.fieldOfViewInDegrees) * (1 - exp(-6.5 * dt))

        updateSpray(dt: dt, cameraEye: eye)
    }

    func triggerStarBurst(isSuper: Bool) {
        let count = isSuper ? 8 : 5
        for _ in 0..<count {
            let jitter = SIMD3<Float>(Float.random(in: -0.45...0.45), Float.random(in: -0.1...0.55), Float.random(in: -0.4...0.4))
            spawnSpray(at: lastPlayerPos + jitter, isWater: isSuper)
        }
    }

    private func animateGems(nearD: Float, range: Float, playerPos: SIMD3<Float>? = nil, dt: Float = 0.016) {
        let spin = simd_quatf(angle: animTime * 3.2, axis: SIMD3<Float>(0, 1, 0))
        let bob = sin(animTime * 4.5) * 0.16
        for pair in itemEntities {
            let item = pair.item
            let visible = !item.taken && abs(item.d - nearD) < range
            pair.entity.isEnabled = visible
            if visible && (item.kind == .gem || item.kind == .goldGem) {
                pair.entity.orientation = spin
                if let playerPos {
                    let delta = playerPos - pair.entity.position
                    let distSq = simd_length_squared(delta)
                    // Smooth Subway-Surfers-style magnetic zip into the rider as you sweep close!
                    if distSq < 49.0 {
                        let pull = min(1.0, dt * 11.5)
                        pair.entity.position += delta * pull
                        continue
                    }
                }
                pair.entity.position.y = item.y + 0.85 + bob
            }
        }
    }

    private func updateVisibility() {
        let inGarage = viewMode == .garage
        worldContainer.isEnabled = !inGarage
        homeHeroContainer.isEnabled = viewMode == .home
        raceActorsContainer.isEnabled = viewMode == .race
        tideWallEntity.isEnabled = viewMode == .race
        sprayContainer.isEnabled = viewMode == .race
        garageContainer.isEnabled = inGarage
    }

    private func setupGarageShowroom() {
        let brassMat = SimpleMaterial(color: UIColor(hex: 0xF5C249), roughness: .float(0.24), isMetallic: true)
        var pierMat = PhysicallyBasedMaterial()
        if let tex = ProceduralTextures.pierTexture {
            pierMat.baseColor = .init(tint: .white, texture: .init(tex))
        } else {
            pierMat.baseColor = .init(tint: UIColor(hex: 0xC69464))
        }
        pierMat.roughness = .init(floatLiteral: 0.76)

        let rim = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.16, radius: 2.02), materials: [brassMat])
        rim.position = SIMD3<Float>(0, 0.0, 0)
        let woodPad = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.18, radius: 1.88), materials: [pierMat])
        woodPad.position = SIMD3<Float>(0, 0.02, 0)
        garageTurntable.addChild(rim)
        garageTurntable.addChild(woodPad)
        garageContainer.addChild(garageTurntable)

        let deck = ModelEntity(mesh: MeshResource.generateBox(width: 12, height: 0.2, depth: 8), materials: [pierMat])
        deck.position = SIMD3<Float>(0, -0.14, 0)
        garageContainer.addChild(deck)

        let railMat = SimpleMaterial(color: UIColor(hex: 0x8B5E34), roughness: .float(0.84), isMetallic: false)
        for x: Float in [-3.2, -1.6, 0.0, 1.6, 3.2] {
            let post = ModelEntity(mesh: MeshResource.generateBox(width: 0.18, height: 1.15, depth: 0.18), materials: [railMat])
            post.position = SIMD3<Float>(x, 0.45, -3.2)
            garageContainer.addChild(post)
        }
        let topRail = ModelEntity(mesh: MeshResource.generateBox(width: 7.4, height: 0.12, depth: 0.16), materials: [railMat])
        topRail.position = SIMD3<Float>(0, 0.92, -3.2)
        garageContainer.addChild(topRail)
    }

    private func setupTideWave() {
        let waveMat = SimpleMaterial(color: UIColor(hex: 0x06B6D4), roughness: .float(0.14), isMetallic: false)
        let foamMat = SimpleMaterial(color: UIColor(hex: 0xF8FAFC), roughness: .float(0.55), isMetallic: false)

        let wall = ModelEntity(mesh: MeshResource.generateCylinder(height: 84, radius: 3.0), materials: [waveMat])
        wall.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
        wall.position = SIMD3<Float>(0, 1.5, 0)
        tideWallEntity.addChild(wall)

        for i in -10...10 {
            let x = Float(i) * 3.2
            let puff = ModelEntity(mesh: MeshResource.generateSphere(radius: 1.45 + Float(abs(i) % 3) * 0.25), materials: [foamMat])
            puff.position = SIMD3<Float>(x, 3.8 + sin(Float(i)) * 0.35, -1.7)
            tideWallEntity.addChild(puff)
        }
    }

    private func setupSprayPools() {
        // Soft feathered radial sand-dust & water-mist puffs (true alpha mask — subtle wispy look!)
        let sandMat = MeshLibrary.softTransparentMaterial(
            color: UIColor(hex: 0xF6DCA6),
            opacityScale: 0.42,
            mask: ProceduralTextures.softCircleMask
        )
        let waterMat = MeshLibrary.softTransparentMaterial(
            color: UIColor(hex: 0xE0FFFF),
            opacityScale: 0.52,
            mask: ProceduralTextures.softCircleMask
        )
        for _ in 0..<18 {
            let sPuff = ModelEntity(mesh: MeshLibrary.sprayQuadMesh, materials: [sandMat])
            sPuff.isEnabled = false
            sprayContainer.addChild(sPuff)
            sandSprayPool.append(SprayPuff(entity: sPuff, vel: .zero, life: 0, maxLife: 0.32, baseScale: 0.85))

            let wPuff = ModelEntity(mesh: MeshLibrary.sprayQuadMesh, materials: [waterMat])
            wPuff.isEnabled = false
            sprayContainer.addChild(wPuff)
            waterSprayPool.append(SprayPuff(entity: wPuff, vel: .zero, life: 0, maxLife: 0.34, baseScale: 1.05))
        }
    }

    private func spawnSpray(at origin: SIMD3<Float>, isWater: Bool) {
        if isWater {
            guard !waterSprayPool.isEmpty else { return }
            let idx = waterSprayCursor % waterSprayPool.count
            waterSprayCursor += 1
            var puff = waterSprayPool[idx]
            puff.entity.position = origin
            puff.entity.isEnabled = true
            puff.baseScale = Float.random(in: 0.75...1.25)
            puff.vel = SIMD3<Float>(Float.random(in: -1.6...1.6), Float.random(in: 1.4...3.0), Float.random(in: 1.2...3.0))
            puff.life = 0.34
            puff.maxLife = 0.34
            waterSprayPool[idx] = puff
        } else {
            guard !sandSprayPool.isEmpty else { return }
            let idx = sandSprayCursor % sandSprayPool.count
            sandSprayCursor += 1
            var puff = sandSprayPool[idx]
            puff.entity.position = origin
            puff.entity.isEnabled = true
            puff.baseScale = Float.random(in: 0.65...1.10)
            puff.vel = SIMD3<Float>(Float.random(in: -1.2...1.2), Float.random(in: 0.9...2.1), Float.random(in: 0.8...2.2))
            puff.life = 0.30
            puff.maxLife = 0.30
            sandSprayPool[idx] = puff
        }
    }

    private func updateSpray(dt: Float, cameraEye: SIMD3<Float>) {
        // Tilt dust quads slightly toward camera so they read as wispy plumes instead of flat paper
        let billboardRot = simd_quatf(angle: .pi * 0.42, axis: SIMD3<Float>(1, 0, 0))

        for i in 0..<sandSprayPool.count where sandSprayPool[i].life > 0 {
            sandSprayPool[i].life -= dt
            if sandSprayPool[i].life <= 0 {
                sandSprayPool[i].entity.isEnabled = false
            } else {
                sandSprayPool[i].vel.y -= 6.5 * dt
                sandSprayPool[i].entity.position += sandSprayPool[i].vel * dt
                sandSprayPool[i].entity.orientation = billboardRot
                let t = sandSprayPool[i].life / sandSprayPool[i].maxLife
                let s = sandSprayPool[i].baseScale * (0.45 + (1.0 - t) * 0.85) * min(1.0, t * 2.5)
                sandSprayPool[i].entity.scale = SIMD3<Float>(repeating: max(0.05, s))
            }
        }
        for i in 0..<waterSprayPool.count where waterSprayPool[i].life > 0 {
            waterSprayPool[i].life -= dt
            if waterSprayPool[i].life <= 0 {
                waterSprayPool[i].entity.isEnabled = false
            } else {
                waterSprayPool[i].vel.y -= 7.8 * dt
                waterSprayPool[i].entity.position += waterSprayPool[i].vel * dt
                waterSprayPool[i].entity.orientation = billboardRot
                let t = waterSprayPool[i].life / waterSprayPool[i].maxLife
                let s = waterSprayPool[i].baseScale * (0.5 + (1.0 - t) * 0.9) * min(1.0, t * 2.5)
                waterSprayPool[i].entity.scale = SIMD3<Float>(repeating: max(0.05, s))
            }
        }
        _ = cameraEye
    }

    private static func buildTiledOceanMesh(width: Float, length: Float, tilesX: Float, tilesZ: Float) -> MeshResource {
        let hw = width * 0.5
        let hl = length * 0.5
        let positions: [SIMD3<Float>] = [
            SIMD3<Float>(-hw, 0, hl),
            SIMD3<Float>(hw, 0, hl),
            SIMD3<Float>(-hw, 0, -hl),
            SIMD3<Float>(hw, 0, -hl)
        ]
        let normals = Array(repeating: SIMD3<Float>(0, 1, 0), count: 4)
        let uvs: [SIMD2<Float>] = [
            SIMD2<Float>(0, 0),
            SIMD2<Float>(tilesX, 0),
            SIMD2<Float>(0, tilesZ),
            SIMD2<Float>(tilesX, tilesZ)
        ]
        let indices: [UInt32] = [0, 1, 2, 1, 3, 2]
        var desc = MeshDescriptor(name: "TiledOcean")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffer(uvs)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? MeshResource.generatePlane(width: width, depth: length)
    }
}
