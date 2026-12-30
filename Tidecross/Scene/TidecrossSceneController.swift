import Foundation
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

    private let sunLight = DirectionalLight()
    private let fillLight = DirectionalLight()
    private let worldContainer = Entity()
    private let homeHeroContainer = Entity()
    private let garageContainer = Entity()
    private let raceActorsContainer = Entity()
    private let tideWallEntity = Entity()
    private let sprayContainer = Entity()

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

    // Pooled golden sand & turquoise splash particles
    private struct SprayDot {
        let entity: ModelEntity
        var vel: SIMD3<Float>
        var life: Float
        var maxLife: Float
    }
    private var sandSprayPool: [SprayDot] = []
    private var waterSprayPool: [SprayDot] = []
    private var sandSprayCursor = 0
    private var waterSprayCursor = 0

    private var camX: Float = 0
    private var camShake: Float = 0
    private var animTime: Float = 0

    var viewMode: SceneViewMode = .home
    var isPortrait: Bool = true

    init() {
        cameraEntity.camera.fieldOfViewInDegrees = 56
        cameraEntity.camera.near = 0.1
        cameraEntity.camera.far = 1100
        rootEntity.addChild(cameraEntity)

        // Warm golden coastal key light
        sunLight.light.intensity = 2800
        sunLight.light.color = UIColor(hex: 0xFFF4D4)
        sunLight.orientation = simd_quatf(angle: -0.78, axis: SIMD3<Float>(1, 0, 0))
            * simd_quatf(angle: 0.42, axis: SIMD3<Float>(0, 1, 0))
        rootEntity.addChild(sunLight)

        // Soft sky-turquoise fill light so shaded sides stay vivid and colorful
        fillLight.light.intensity = 1150
        fillLight.light.color = UIColor(hex: 0xB8F3FF)
        fillLight.orientation = simd_quatf(angle: -0.45, axis: SIMD3<Float>(1, 0, 0))
            * simd_quatf(angle: -2.4, axis: SIMD3<Float>(0, 1, 0))
        rootEntity.addChild(fillLight)

        rootEntity.addChild(worldContainer)
        rootEntity.addChild(homeHeroContainer)
        rootEntity.addChild(garageContainer)
        rootEntity.addChild(raceActorsContainer)
        rootEntity.addChild(tideWallEntity)
        rootEntity.addChild(sprayContainer)

        setupGarageShowroom()
        setupTideWave()
        setupSprayPools()
    }

    func spinGarage(deltaRadians: Float) {
        garageOrbitAngle += deltaRadians
    }

    func triggerShake(_ amount: Float) {
        camShake = max(camShake, amount)
    }

    func loadTrackEnvironment(_ track: RaceTrack, course: Course) {
        currentTrackID = track.id
        worldContainer.children.removeAll()
        itemEntities.removeAll()
        foamEntities.removeAll()

        // Track-tuned coastal sunlight
        sunLight.light.color = UIColor(hex: track.sunHex)
        sunLight.light.intensity = track.isNight ? 1550 : 2900
        fillLight.light.intensity = track.isNight ? 850 : 1200

        // 1. Vast tiled shimmering turquoise ocean plane (explicit +Y CCW winding & repeating UVs)
        var seaMat = PhysicallyBasedMaterial()
        if let seaTex = ProceduralTextures.seaTexture(seaHex: track.seaHex) {
            seaMat.baseColor = .init(tint: .white, texture: .init(seaTex))
        } else {
            seaMat.baseColor = .init(tint: UIColor(hex: track.seaHex))
        }
        seaMat.roughness = .init(floatLiteral: 0.22)
        seaMat.metallic = .init(floatLiteral: 0.05)

        let oceanMesh = Self.buildTiledOceanMesh(width: 1100, length: course.length + 700, tilesX: 44, tilesZ: 92)
        let seaPlane = ModelEntity(mesh: oceanMesh, materials: [seaMat])
        seaPlane.position = SIMD3<Float>(0, CourseMath.seaLevel, -(course.length * 0.5) - 60)
        worldContainer.addChild(seaPlane)
        seaPlaneEntity = seaPlane

        // 2. Wet golden-amber outer sandbar edge + textured dry golden inner sandbar (verified +Y winding!)
        var wetMat = PhysicallyBasedMaterial()
        wetMat.baseColor = .init(tint: UIColor(hex: track.wetSandHex))
        wetMat.roughness = .init(floatLiteral: 0.26)
        let wetSand = ModelEntity(mesh: MeshLibrary.buildSandbarMesh(course: course, innerOnly: false), materials: [wetMat])
        worldContainer.addChild(wetSand)

        var dryMat = PhysicallyBasedMaterial()
        if let sandTex = ProceduralTextures.sandTexture(baseHex: track.sandHex, darkHex: track.wetSandHex) {
            dryMat.baseColor = .init(tint: .white, texture: .init(sandTex))
        } else {
            dryMat.baseColor = .init(tint: UIColor(hex: track.sandHex))
        }
        dryMat.roughness = .init(floatLiteral: 0.82)
        let drySand = ModelEntity(mesh: MeshLibrary.buildSandbarMesh(course: course, innerOnly: true), materials: [dryMat])
        worldContainer.addChild(drySand)

        // 3. Crisp bright white seafoam ribbons lapping both edges of the curving sandbar
        var foamMat = PhysicallyBasedMaterial()
        if let foamTex = ProceduralTextures.foamTexture {
            foamMat.baseColor = .init(tint: .white, texture: .init(foamTex))
            foamMat.blending = .transparent(opacity: .init(floatLiteral: 0.92))
        } else {
            foamMat.baseColor = .init(tint: .white)
        }
        foamMat.roughness = .init(floatLiteral: 0.4)
        for side: Float in [-1, 1] {
            let strip = ModelEntity(mesh: MeshLibrary.buildFoamStripMesh(course: course, side: side), materials: [foamMat])
            worldContainer.addChild(strip)
            foamEntities.append(strip)
        }

        // 4. Stylized coastal cliffs, palm trees, beach surfboards & clouds for rich depth and speed parallax
        populateCoastalScenery(track: track, course: course)

        // 5. Iconic tall red-and-white striped Lighthouse & checkered Finish Arch
        let lighthouse = MeshLibrary.buildLighthouse(track: track)
        lighthouse.position = course.worldPosition(d: course.length + 22, lateral: 0, elevation: -0.25)
        worldContainer.addChild(lighthouse)

        // Also place a closer scenic coastal headland lighthouse silhouette on Home screen horizon (visible right behind hero bike)
        let scenicLighthouse = MeshLibrary.buildLighthouse(track: track)
        scenicLighthouse.scale = SIMD3<Float>(repeating: 0.62)
        scenicLighthouse.position = SIMD3<Float>(course.center(at: 115) + 22, -0.35, -118)
        worldContainer.addChild(scenicLighthouse)

        // 6. Populate bright Sea Gems, Gold Gems, Chevron Ramps, Tide Pools, and Biome Props
        for item in course.items {
            let entity = MeshLibrary.buildObstacle(item: item, theme: track.theme)
            entity.position = course.worldPosition(d: item.d, lateral: item.x, elevation: item.y)
            worldContainer.addChild(entity)
            itemEntities.append((item, entity))
        }
    }

    private func populateCoastalScenery(track: RaceTrack, course: Course) {
        // Colorful surfboards & palm near the sunlit Home beach foreground (left beach shoulder)
        let homeLeftX = course.center(at: 18) - course.halfWidth(at: 18) + 2.4
        let surfboards = MeshLibrary.buildSurfboardCluster()
        surfboards.position = SIMD3<Float>(homeLeftX - 3.0, 0.0, -18)
        surfboards.orientation = simd_quatf(angle: 0.35, axis: SIMD3<Float>(0, 1, 0))
        worldContainer.addChild(surfboards)

        // Framing coastal cliffs & palm-topped islands along left & right sides of the entire track
        var d: Float = 26
        var idx = 0
        while d < course.length + 120 {
            let cx = course.center(at: d)
            let hw = course.halfWidth(at: d)
            let side: Float = (idx % 2 == 0) ? -1 : 1
            let distOut: Float = 26 + Float((idx * 13) % 24)
            let cliffH: Float = 9 + Float((idx * 7) % 12)
            let cliffW: Float = 11 + Float((idx * 5) % 11)
            let withPalm = !track.isNight && (idx % 2 == 0)

            let cliff = MeshLibrary.buildCoastalCliff(height: cliffH, width: cliffW, withPalm: withPalm, isNight: track.isNight)
            cliff.position = SIMD3<Float>(cx + side * (hw + distOut), -0.35, -d)
            cliff.orientation = simd_quatf(angle: Float(idx) * 0.7, axis: SIMD3<Float>(0, 1, 0))
            worldContainer.addChild(cliff)

            // Fluffy 3D clouds drifting high above the coast
            if idx % 3 == 0 && !track.isNight {
                let cloud = MeshLibrary.buildCloudCluster(scale: 1.4 + Float(idx % 3) * 0.35)
                cloud.position = SIMD3<Float>(cx + side * Float(28 + (idx * 17) % 45), 26 + Float((idx * 3) % 10), -d - 30)
                worldContainer.addChild(cloud)
            }

            d += 58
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
        heroRig?.root.position = SIMD3<Float>(cx, 0.05, -heroD)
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

        // Subtle living wave shimmer on ocean & shoreline foam
        if let seaPlane = seaPlaneEntity {
            seaPlane.position.x = sin(animTime * 0.9) * 1.1
        }
        let foamPulse = sin(animTime * 2.6) * 0.22
        for (i, strip) in foamEntities.enumerated() {
            let dir: Float = (i == 0) ? -1 : 1
            strip.position.x = dir * foamPulse
        }

        switch viewMode {
        case .home:
            let heroPos = heroRig?.root.position ?? SIMD3<Float>(0, 0.05, -9)
            let sway = sin(animTime * 0.55) * 0.35
            if isPortrait {
                cameraEntity.camera.fieldOfViewInDegrees = 52
                let eye = SIMD3<Float>(heroPos.x - 0.55 + sway, 1.85, heroPos.z + 5.1)
                let target = SIMD3<Float>(heroPos.x + 0.15, 1.02, heroPos.z - 6.0)
                cameraEntity.look(at: target, from: eye, relativeTo: nil)
            } else {
                cameraEntity.camera.fieldOfViewInDegrees = 50
                let eye = SIMD3<Float>(heroPos.x - 1.2 + sway, 1.75, heroPos.z + 4.4)
                let target = SIMD3<Float>(heroPos.x + 0.4, 0.95, heroPos.z - 5.0)
                cameraEntity.look(at: target, from: eye, relativeTo: nil)
            }
            animateGems(nearD: 30, range: 170)

        case .garage:
            garageOrbitAngle += dt * 0.28
            garageTurntable.orientation = simd_quatf(angle: garageOrbitAngle, axis: SIMD3<Float>(0, 1, 0))
            if isPortrait {
                // Place turntable cleanly in the upper 45% of the portrait screen above the Arcade upgrade card!
                garageTurntable.position = SIMD3<Float>(0, 0.45, 0)
                cameraEntity.camera.fieldOfViewInDegrees = 48
                let eye = SIMD3<Float>(0.0, 1.48, 4.95)
                let target = SIMD3<Float>(0.0, 0.18, 0.0)
                cameraEntity.look(at: target, from: eye, relativeTo: nil)
            } else {
                garageTurntable.position = SIMD3<Float>(-0.55, 0.0, 0)
                cameraEntity.camera.fieldOfViewInDegrees = 50
                let eye = SIMD3<Float>(-0.9, 1.55, 4.1)
                let target = SIMD3<Float>(0.55, 0.72, 0)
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

        // Update all 8 bikes
        for (i, rider) in race.riders.enumerated() where i < riderRigs.count {
            let rig = riderRigs[i]
            if rider.state == .washed {
                rig.root.isEnabled = false
                continue
            }
            rig.root.isEnabled = true

            let pos = course.worldPosition(d: rider.d, lateral: rider.x, elevation: rider.y + 0.04)
            rig.root.position = pos

            let slope = course.slope(at: rider.d)
            let yaw = atan2(-slope, 1.0) - rider.steer * 0.16
            rig.root.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

            let targetLean = CourseMath.clamp(rider.steer * 0.48 + (rider.push * 0.03), -0.60, 0.60)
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

            // Emit rich golden sand roost or turquoise splash behind fast bikes
            if rider.isPlayer && rider.v > 12 && rider.y < 0.18 {
                let spawnPos = pos + SIMD3<Float>(Float.random(in: -0.22...0.22), 0.24, 0.95)
                spawnSpray(at: spawnPos, isWater: rider.wet || rider.onEdge || rider.surging)
            }
        }

        animateGems(nearD: p.d, range: 230)

        // Position the curling Tidal Wave Wall right at `race.tide`
        let tideCenter = course.center(at: max(0, race.tide))
        let waveBob = sin(animTime * 4.5) * 0.28
        tideWallEntity.position = SIMD3<Float>(tideCenter, 0.6 + waveBob, -race.tide)

        // Portrait-first (and Landscape-adaptive) Dynamic Chase Camera
        let worldX = course.center(at: p.d) + p.x
        camX += (worldX - camX) * (1 - exp(-7.8 * dt))
        let surgePull: Float = p.surging ? 0.95 : 0
        let shakeOffset = camShake > 0
            ? SIMD3<Float>(sin(animTime * 68) * camShake * 0.35, cos(animTime * 54) * camShake * 0.25, 0)
            : .zero

        let camHeight: Float = isPortrait ? 3.85 : 3.25
        let camBack: Float = isPortrait ? 7.8 : 7.0
        let lookDist: Float = isPortrait ? 28.0 : 22.0

        let eye = SIMD3<Float>(camX, camHeight + p.y * 0.45, -p.d + camBack + surgePull) + shakeOffset
        let lookAheadD = p.d + lookDist
        let lookX = course.center(at: lookAheadD) * 0.52 + camX * 0.48
        let target = SIMD3<Float>(lookX, (isPortrait ? 1.05 : 1.2) + p.y * 0.35, -lookAheadD)
        cameraEntity.look(at: target, from: eye, relativeTo: nil)

        let baseFov: Float = isPortrait ? 63 : 56
        let wantFov: Float = p.surging ? (baseFov + 11) : (baseFov + CourseMath.clamp((p.v - 20) * 0.42, 0, 7))
        cameraEntity.camera.fieldOfViewInDegrees += (wantFov - cameraEntity.camera.fieldOfViewInDegrees) * (1 - exp(-6 * dt))

        updateSpray(dt: dt)
    }

    private func animateGems(nearD: Float, range: Float) {
        let spin = simd_quatf(angle: animTime * 3.0, axis: SIMD3<Float>(0, 1, 0))
        let bob = sin(animTime * 4.4) * 0.16
        for pair in itemEntities {
            let item = pair.item
            let visible = !item.taken && abs(item.d - nearD) < range
            pair.entity.isEnabled = visible
            if visible && (item.kind == .gem || item.kind == .goldGem) {
                pair.entity.orientation = spin
                pair.entity.position.y = item.y + 0.72 + bob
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
        // Sunlit coastal timber pier turntable with gold rim & wooden harbor posts
        let brassMat = SimpleMaterial(color: UIColor(hex: 0xF5C249), roughness: .float(0.28), isMetallic: true)
        var pierMat = PhysicallyBasedMaterial()
        if let tex = ProceduralTextures.pierTexture {
            pierMat.baseColor = .init(tint: .white, texture: .init(tex))
        } else {
            pierMat.baseColor = .init(tint: UIColor(hex: 0xC69464))
        }
        pierMat.roughness = .init(floatLiteral: 0.78)

        let rim = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.16, radius: 1.98), materials: [brassMat])
        rim.position = SIMD3<Float>(0, 0.0, 0)
        let woodPad = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.18, radius: 1.84), materials: [pierMat])
        woodPad.position = SIMD3<Float>(0, 0.02, 0)
        garageTurntable.addChild(rim)
        garageTurntable.addChild(woodPad)
        garageContainer.addChild(garageTurntable)

        // Surrounding coastal boardwalk deck & turquoise water backdrop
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
        let waveMat = SimpleMaterial(color: UIColor(hex: 0x06B6D4, alpha: 0.92), roughness: .float(0.14), isMetallic: false)
        let foamMat = UnlitMaterial(color: UIColor(hex: 0xFFFFFF))

        let wall = ModelEntity(mesh: MeshResource.generateCylinder(height: 82, radius: 3.0), materials: [waveMat])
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
        let sandMat = UnlitMaterial(color: UIColor(hex: 0xF5D08A, alpha: 0.88))
        let waterMat = UnlitMaterial(color: UIColor(hex: 0xE0FFFF, alpha: 0.90))
        for _ in 0..<20 {
            let sDot = ModelEntity(mesh: MeshLibrary.sprayMesh, materials: [sandMat])
            sDot.isEnabled = false
            sprayContainer.addChild(sDot)
            sandSprayPool.append(SprayDot(entity: sDot, vel: .zero, life: 0, maxLife: 0.38))

            let wDot = ModelEntity(mesh: MeshLibrary.sprayMesh, materials: [waterMat])
            wDot.isEnabled = false
            sprayContainer.addChild(wDot)
            waterSprayPool.append(SprayDot(entity: wDot, vel: .zero, life: 0, maxLife: 0.38))
        }
    }

    private func spawnSpray(at origin: SIMD3<Float>, isWater: Bool) {
        if isWater {
            guard !waterSprayPool.isEmpty else { return }
            let idx = waterSprayCursor % waterSprayPool.count
            waterSprayCursor += 1
            var dot = waterSprayPool[idx]
            dot.entity.position = origin
            dot.entity.isEnabled = true
            dot.entity.scale = SIMD3<Float>(repeating: 1.45)
            dot.vel = SIMD3<Float>(Float.random(in: -2.2...2.2), Float.random(in: 2.2...4.4), Float.random(in: 1.8...4.5))
            dot.life = 0.38
            dot.maxLife = 0.38
            waterSprayPool[idx] = dot
        } else {
            guard !sandSprayPool.isEmpty else { return }
            let idx = sandSprayCursor % sandSprayPool.count
            sandSprayCursor += 1
            var dot = sandSprayPool[idx]
            dot.entity.position = origin
            dot.entity.isEnabled = true
            dot.entity.scale = SIMD3<Float>(repeating: 1.15)
            dot.vel = SIMD3<Float>(Float.random(in: -1.6...1.6), Float.random(in: 1.4...3.2), Float.random(in: 1.5...3.8))
            dot.life = 0.34
            dot.maxLife = 0.34
            sandSprayPool[idx] = dot
        }
    }

    private func updateSpray(dt: Float) {
        for i in 0..<sandSprayPool.count where sandSprayPool[i].life > 0 {
            sandSprayPool[i].life -= dt
            if sandSprayPool[i].life <= 0 {
                sandSprayPool[i].entity.isEnabled = false
            } else {
                sandSprayPool[i].vel.y -= 10.5 * dt
                sandSprayPool[i].entity.position += sandSprayPool[i].vel * dt
                let s = max(0.08, (sandSprayPool[i].life / sandSprayPool[i].maxLife) * 1.15)
                sandSprayPool[i].entity.scale = SIMD3<Float>(repeating: s)
            }
        }
        for i in 0..<waterSprayPool.count where waterSprayPool[i].life > 0 {
            waterSprayPool[i].life -= dt
            if waterSprayPool[i].life <= 0 {
                waterSprayPool[i].entity.isEnabled = false
            } else {
                waterSprayPool[i].vel.y -= 11.5 * dt
                waterSprayPool[i].entity.position += waterSprayPool[i].vel * dt
                let s = max(0.08, (waterSprayPool[i].life / waterSprayPool[i].maxLife) * 1.45)
                waterSprayPool[i].entity.scale = SIMD3<Float>(repeating: s)
            }
        }
    }

    /// Builds a vast upward-facing (+Y) ocean quad with explicit repeating UV coordinates so waves tile crisply.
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
