import Foundation
import RealityKit
import simd
import UIKit

enum SceneViewMode: Equatable {
    case home
    case garage
    case race
}

/// Manages the native RealityKit 3D scene for Home, 3D Garage turntable, and live Racing.
@MainActor
final class TidecrossSceneController {
    let rootEntity = Entity()
    let cameraEntity = PerspectiveCamera()

    private let sunLight = DirectionalLight()
    private let worldContainer = Entity()
    private let garageContainer = Entity()
    private let raceActorsContainer = Entity()
    private let tideWallEntity = Entity()
    private let sprayContainer = Entity()

    private var currentTrackID: String = ""
    private var heroRig: BikeRig?
    private var heroKey: String = ""
    private var garageTurntable = Entity()
    private var garageOrbitAngle: Float = 0.55

    private var riderRigs: [BikeRig] = []
    private var riderLeans: [Float] = []
    private var itemEntities: [(item: CourseItem, entity: Entity)] = []

    // Lightweight pooled spray droplets
    private struct SprayDot {
        let entity: ModelEntity
        var vel: SIMD3<Float>
        var life: Float
        var maxLife: Float
    }
    private var sprayPool: [SprayDot] = []
    private var sprayCursor = 0

    private var camX: Float = 0
    private var camShake: Float = 0
    private var animTime: Float = 0

    var viewMode: SceneViewMode = .home

    init() {
        cameraEntity.camera.fieldOfViewInDegrees = 56
        cameraEntity.camera.near = 0.1
        cameraEntity.camera.far = 900
        rootEntity.addChild(cameraEntity)

        sunLight.light.intensity = 2200
        sunLight.light.color = UIColor(hex: 0xFFF3D6)
        sunLight.orientation = simd_quatf(angle: -0.75, axis: SIMD3<Float>(1, 0, 0))
        rootEntity.addChild(sunLight)

        rootEntity.addChild(worldContainer)
        rootEntity.addChild(garageContainer)
        rootEntity.addChild(raceActorsContainer)
        rootEntity.addChild(tideWallEntity)
        rootEntity.addChild(sprayContainer)

        setupGarageShowroom()
        setupTideWave()
        setupSprayPool()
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

        // Sun tone per coastal track
        sunLight.light.color = UIColor(hex: track.sunHex)
        sunLight.light.intensity = track.isNight ? 1300 : 2400

        // Vast turquoise ocean surface
        let seaMat = SimpleMaterial(color: UIColor(hex: track.seaHex), roughness: .float(0.18), isMetallic: false)
        let seaPlane = ModelEntity(mesh: MeshResource.generatePlane(width: 900, depth: course.length + 500), materials: [seaMat])
        seaPlane.position = SIMD3<Float>(0, CourseMath.seaLevel, -(course.length * 0.5))
        worldContainer.addChild(seaPlane)

        // Wet outer sandbar edge + dry sunlit center sandbar
        let wetMat = SimpleMaterial(color: UIColor(hex: track.wetSandHex), roughness: .float(0.28), isMetallic: false)
        let wetSand = ModelEntity(mesh: MeshLibrary.buildSandbarMesh(course: course, innerOnly: false), materials: [wetMat])
        worldContainer.addChild(wetSand)

        let dryMat = SimpleMaterial(color: UIColor(hex: track.sandHex), roughness: .float(0.86), isMetallic: false)
        let drySand = ModelEntity(mesh: MeshLibrary.buildSandbarMesh(course: course, innerOnly: true), materials: [dryMat])
        worldContainer.addChild(drySand)

        // Iconic striped Lighthouse at the finish line!
        let lighthouse = MeshLibrary.buildLighthouse(track: track)
        lighthouse.position = course.worldPosition(d: course.length + 18, lateral: 0, elevation: -0.2)
        worldContainer.addChild(lighthouse)

        // Populate Sea Gems, Gold Gems, Ramps, Tide Pools, and Biome Obstacles
        for item in course.items {
            let entity = MeshLibrary.buildObstacle(item: item, theme: track.theme)
            entity.position = course.worldPosition(d: item.d, lateral: item.x, elevation: item.y)
            worldContainer.addChild(entity)
            itemEntities.append((item, entity))
        }
    }

    func setHeroBike(spec: BikeSpec, paint: BikePaint, forGarage: Bool) {
        let key = "\(spec.id)-\(paint.id)-\(forGarage)"
        guard key != heroKey else { return }
        heroKey = key
        heroRig?.root.removeFromParent()

        let rig = BikeRig(spec: spec, livery: RiderLivery.from(paint: paint), includeRider: !forGarage)
        heroRig = rig
        if forGarage {
            rig.root.position = SIMD3<Float>(0, 0.08, 0)
            garageTurntable.addChild(rig.root)
        } else {
            worldContainer.addChild(rig.root)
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
        if currentTrackID != track.id {
            loadTrackEnvironment(track, course: Course(track: track))
        }
        raceActorsContainer.children.removeAll()
        riderRigs.removeAll()
        setHeroBike(spec: bike, paint: paint, forGarage: false)
        heroRig?.root.position = SIMD3<Float>(2.2, 0.02, -6.0)
        heroRig?.root.orientation = simd_quatf(angle: -0.52, axis: SIMD3<Float>(0, 1, 0))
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

        switch viewMode {
        case .home:
            let sway = sin(animTime * 0.45) * 0.7
            let eye = SIMD3<Float>(-2.8 + sway, 2.35, 1.4)
            let target = SIMD3<Float>(1.2, 1.05, -14.0)
            cameraEntity.look(at: target, from: eye, relativeTo: nil)
            animateGems(nearD: 30, range: 160)

        case .garage:
            garageOrbitAngle += dt * 0.25
            garageTurntable.orientation = simd_quatf(angle: garageOrbitAngle, axis: SIMD3<Float>(0, 1, 0))
            let eye = SIMD3<Float>(-0.9, 1.65, 4.0)
            let target = SIMD3<Float>(0.55, 0.72, 0)
            cameraEntity.look(at: target, from: eye, relativeTo: nil)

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

            let pos = course.worldPosition(d: rider.d, lateral: rider.x, elevation: rider.y + 0.02)
            rig.root.position = pos

            let slope = course.slope(at: rider.d)
            let yaw = atan2(-slope, 1.0) - rider.steer * 0.16
            rig.root.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

            let targetLean = CourseMath.clamp(rider.steer * 0.46 + (rider.push * 0.03), -0.58, 0.58)
            riderLeans[i] += (targetLean - riderLeans[i]) * (1 - exp(-10 * dt))
            let pitch = CourseMath.clamp(rider.vy * 0.045, -0.35, 0.42)
            rig.updateVisuals(
                speed: rider.v,
                lean: riderLeans[i],
                pitch: pitch,
                reach: rider.reach,
                crashed: rider.state == .down,
                dt: dt
            )

            // Emit sand / water spray behind fast bikes
            if rider.isPlayer && rider.v > 14 && rider.y < 0.15 {
                spawnSpray(at: pos + SIMD3<Float>(0, 0.25, 0.9), isWater: rider.wet || rider.onEdge)
            }
        }

        // Update spinning glowing Sea Gems & hide taken gems immediately
        animateGems(nearD: p.d, range: 210)

        // Position the dramatic chasing Tidal Wave Wall right at `race.tide`!
        let tideCenter = course.center(at: max(0, race.tide))
        let waveBob = sin(animTime * 4.5) * 0.28
        tideWallEntity.position = SIMD3<Float>(tideCenter, 0.6 + waveBob, -race.tide)

        // Dynamic Chase Camera with Surge FOV kick & impact shake
        let worldX = course.center(at: p.d) + p.x
        camX += (worldX - camX) * (1 - exp(-7.5 * dt))
        let surgePull: Float = p.surging ? 0.85 : 0
        let shakeOffset = camShake > 0
            ? SIMD3<Float>(sin(animTime * 68) * camShake * 0.35, cos(animTime * 54) * camShake * 0.25, 0)
            : .zero

        let eye = SIMD3<Float>(camX, 3.25 + p.y * 0.45, -p.d + 7.2 + surgePull) + shakeOffset
        let lookAheadD = p.d + 22
        let lookX = course.center(at: lookAheadD) * 0.55 + camX * 0.45
        let target = SIMD3<Float>(lookX, 1.2 + p.y * 0.35, -lookAheadD)
        cameraEntity.look(at: target, from: eye, relativeTo: nil)

        let wantFov: Float = p.surging ? 68 : (56 + CourseMath.clamp((p.v - 20) * 0.45, 0, 7))
        cameraEntity.camera.fieldOfViewInDegrees += (wantFov - cameraEntity.camera.fieldOfViewInDegrees) * (1 - exp(-6 * dt))

        updateSpray(dt: dt)
    }

    private func animateGems(nearD: Float, range: Float) {
        let spin = simd_quatf(angle: animTime * 2.8, axis: SIMD3<Float>(0, 1, 0))
        let bob = sin(animTime * 4.2) * 0.14
        for pair in itemEntities {
            let item = pair.item
            let visible = !item.taken && abs(item.d - nearD) < range
            pair.entity.isEnabled = visible
            if visible && (item.kind == .gem || item.kind == .goldGem) {
                pair.entity.orientation = spin
                pair.entity.position.y = item.y + 0.55 + bob
            }
        }
    }

    private func updateVisibility() {
        let inGarage = viewMode == .garage
        worldContainer.isEnabled = !inGarage
        raceActorsContainer.isEnabled = viewMode == .race
        tideWallEntity.isEnabled = viewMode == .race
        sprayContainer.isEnabled = viewMode == .race
        garageContainer.isEnabled = inGarage
    }

    private func setupGarageShowroom() {
        // Circular sunlit sand turntable matching our approved 3D Garage design
        let rimMat = SimpleMaterial(color: UIColor(hex: 0xE2E8F0), roughness: .float(0.35), isMetallic: false)
        let sandMat = SimpleMaterial(color: UIColor(hex: 0xEED0A2), roughness: .float(0.82), isMetallic: false)

        let rim = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.12, radius: 1.95), materials: [rimMat])
        rim.position = SIMD3<Float>(0, -0.02, 0)
        let sandPad = ModelEntity(mesh: MeshResource.generateCylinder(height: 0.14, radius: 1.82), materials: [sandMat])
        sandPad.position = SIMD3<Float>(0, -0.01, 0)

        garageTurntable.addChild(rim)
        garageTurntable.addChild(sandPad)
        garageTurntable.position = SIMD3<Float>(-0.35, 0, 0)
        garageContainer.addChild(garageTurntable)
    }

    private func setupTideWave() {
        let waveMat = SimpleMaterial(color: UIColor(hex: 0x0EA5A8, alpha: 0.92), roughness: .float(0.14), isMetallic: false)
        let foamMat = UnlitMaterial(color: UIColor(hex: 0xF0FDFA))

        let wall = ModelEntity(mesh: MeshResource.generateCylinder(height: 76, radius: 2.8), materials: [waveMat])
        wall.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
        wall.position = SIMD3<Float>(0, 1.4, 0)
        tideWallEntity.addChild(wall)

        // Fluffy curling seafoam crest spheres across the wave lip
        for i in -9...9 {
            let x = Float(i) * 3.2
            let puff = ModelEntity(mesh: MeshResource.generateSphere(radius: 1.35 + Float(abs(i) % 3) * 0.25), materials: [foamMat])
            puff.position = SIMD3<Float>(x, 3.6 + sin(Float(i)) * 0.35, -1.6)
            tideWallEntity.addChild(puff)
        }
    }

    private func setupSprayPool() {
        let mat = UnlitMaterial(color: UIColor(hex: 0xF8FAFC, alpha: 0.8))
        for _ in 0..<24 {
            let dot = ModelEntity(mesh: MeshLibrary.sprayMesh, materials: [mat])
            dot.isEnabled = false
            sprayContainer.addChild(dot)
            sprayPool.append(SprayDot(entity: dot, vel: .zero, life: 0, maxLife: 0.35))
        }
    }

    private func spawnSpray(at origin: SIMD3<Float>, isWater: Bool) {
        guard !sprayPool.isEmpty else { return }
        let idx = sprayCursor % sprayPool.count
        sprayCursor += 1

        var dot = sprayPool[idx]
        dot.entity.position = origin
        dot.entity.isEnabled = true
        dot.entity.scale = SIMD3<Float>(repeating: isWater ? 1.35 : 0.9)
        dot.vel = SIMD3<Float>(Float.random(in: -1.8...1.8), Float.random(in: 1.8...3.8), Float.random(in: 1.5...4.0))
        dot.life = 0.35
        dot.maxLife = 0.35
        sprayPool[idx] = dot
    }

    private func updateSpray(dt: Float) {
        for i in 0..<sprayPool.count {
            guard sprayPool[i].life > 0 else { continue }
            sprayPool[i].life -= dt
            if sprayPool[i].life <= 0 {
                sprayPool[i].entity.isEnabled = false
            } else {
                sprayPool[i].vel.y -= 11.0 * dt
                sprayPool[i].entity.position += sprayPool[i].vel * dt
                let s = max(0.05, sprayPool[i].life / sprayPool[i].maxLife)
                sprayPool[i].entity.scale = SIMD3<Float>(repeating: s)
            }
        }
    }
}
