import Foundation
import Observation
import RealityKit
import SwiftUI

enum GameScreen: Equatable {
    case home
    case tracks
    case garage
    case race
    case paused
    case finish
}

struct CornerCallout: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let tint: Color
}

struct HUDState {
    var rank: Int = 8
    var totalRiders: Int = GameCatalog.riderCount
    var progress: Double = 0
    var tideProgress: Double = 0
    var tideSeconds: Int = 4
    var tideNear: Bool = false
    var surgeCharge: Double = 0.45
    var surgeReady: Bool = true
    var surging: Bool = false
    var shoveReady: Bool = false
    var shoveSide: Float = 0
    var gems: Int = 0
    var livePoints: Int = 0
    var gemCombo: Int = 0
    var speedKmh: Int = 0
    var countdownText: String? = nil
    var washedOut: Bool = false
    var rivalWarning: String? = nil
    var flashColor: Color = .clear
    var flashOpacity: Double = 0
}

@MainActor
@Observable
final class GameViewModel {
    let store = SaveStore()
    let audio = AudioEngine()
    let gameCenter = GameCenterManager()
    let scene = TidecrossSceneController()

    var screen: GameScreen = .home
    var showSettings = false
    var garageBikeIndex: Int = 0
    var hud = HUDState()
    var callouts: [CornerCallout] = []
    var lastSummary: RaceSummary?
    var leveledUpThisRace: Bool = false
    var levelUpBonusPoints: Int = 0
    var chestOpened: Bool = false

    // Live touch input values written by RaceHUDView and consumed at 120Hz
    var steerInput: Float = 0
    var brakeInput: Float = 0
    var surgeHeld: Bool = false
    private var shoveQueued: Bool = false

    private(set) var activeRace: RaceSimulation?
    private var accumulator: Float = 0
    private var hitFreeze: Float = 0
    private var countdownClearTask: Task<Void, Never>?
    var frameSubscription: EventSubscription?

    init() {
        garageBikeIndex = GameCatalog.bikes.firstIndex(where: { $0.id == store.equippedBike.id }) ?? 0
        syncAudioSettings()
        scene.enterHome(track: store.selectedTrack, bike: store.equippedBike, paint: store.activePaint)
        gameCenter.authenticate()
    }

    var displayedGarageBike: BikeSpec {
        GameCatalog.bikes[max(0, min(GameCatalog.bikes.count - 1, garageBikeIndex))]
    }

    func syncAudioSettings() {
        let p = store.profile
        audio.applySettings(music: p.musicEnabled, sfx: p.sfxEnabled, haptics: p.hapticsEnabled)
    }

    func goHome() {
        audio.play(.tap)
        activeRace = nil
        clearInputs()
        screen = .home
        scene.enterHome(track: store.selectedTrack, bike: store.equippedBike, paint: store.activePaint)
        audio.updateFrame(racing: false, rev: 0, danger: 0)
    }

    func openTracks() {
        audio.play(.tap)
        screen = .tracks
    }

    func selectTrack(_ track: RaceTrack) {
        audio.play(.tap)
        store.selectTrack(track)
        scene.enterHome(track: track, bike: store.equippedBike, paint: store.activePaint)
        screen = .home
    }

    func openGarage() {
        audio.play(.tap)
        garageBikeIndex = GameCatalog.bikes.firstIndex(where: { $0.id == store.equippedBike.id }) ?? 0
        screen = .garage
        scene.enterGarage(bike: displayedGarageBike, paint: store.activePaint)
    }

    func cycleGarageBike(by delta: Int) {
        audio.play(.tap)
        let count = GameCatalog.bikes.count
        garageBikeIndex = (garageBikeIndex + delta + count) % count
        scene.enterGarage(bike: displayedGarageBike, paint: store.activePaint)
    }

    func selectPaint(_ paint: BikePaint) {
        audio.play(.tap)
        audio.haptic(.light)
        store.selectPaint(paint)
        scene.enterGarage(bike: displayedGarageBike, paint: paint)
    }

    func buyOrEquipDisplayedBike() {
        let bike = displayedGarageBike
        let wasUnlocked = store.isBikeUnlocked(bike.id)
        if store.buyOrEquipBike(bike) {
            audio.play(wasUnlocked ? .tap : .upgrade)
            audio.haptic(wasUnlocked ? .light : .success)
            if wasUnlocked && store.profile.equippedBikeID == bike.id {
                scene.enterGarage(bike: bike, paint: store.activePaint)
            }
        } else {
            audio.play(.miss)
            audio.haptic(.warning)
        }
    }

    func upgradeDisplayedBike(_ category: UpgradeCategory) {
        let bike = displayedGarageBike
        if store.purchaseUpgrade(bike: bike, category: category) {
            audio.play(.upgrade)
            audio.haptic(.success)
        } else {
            audio.play(.miss)
            audio.haptic(.warning)
        }
    }

    func startRace(on track: RaceTrack? = nil) {
        if let track { store.selectTrack(track) }
        audio.startIfNeeded()
        audio.play(.tap)

        let bike = store.equippedBike
        let upgrades = store.upgrades(for: bike.id)
        let sim = RaceSimulation(track: store.selectedTrack, bike: bike, upgrades: upgrades)
        activeRace = sim
        lastSummary = nil
        accumulator = 0
        hitFreeze = 0
        callouts.removeAll()
        clearInputs()

        hud = HUDState()
        scene.startRaceScene(race: sim, paint: store.activePaint)
        screen = .race
    }

    func startNextTrack() {
        let tracks = GameCatalog.tracks
        let curIdx = tracks.firstIndex(where: { $0.id == store.selectedTrack.id }) ?? 0
        let next = tracks[(curIdx + 1) % tracks.count]
        startRace(on: next)
    }

    func togglePause() {
        if screen == .race {
            screen = .paused
            clearInputs()
            audio.setPaused(true)
        } else if screen == .paused {
            screen = .race
            audio.setPaused(false)
        }
    }

    func handleAppBackgrounded() {
        if screen == .race {
            screen = .paused
            clearInputs()
        }
        audio.setPaused(true)
    }

    func handleAppForegrounded() {
        if screen != .paused {
            audio.setPaused(false)
        }
    }

    func triggerShove() {
        shoveQueued = true
    }

    func clearInputs() {
        steerInput = 0
        brakeInput = 0
        surgeHeld = false
        shoveQueued = false
    }

    /// Called every render frame from RealityView's SceneEvents.Update.
    func tick(deltaTime rawDT: Double) {
        let dt = CourseMath.clamp(Float(rawDT), 0, 0.05)

        if screen == .race || screen == .finish, let race = activeRace {
            let stepSize: Float = 1.0 / 120.0
            let effectiveDT = hitFreeze > 0 ? dt * 0.12 : dt
            hitFreeze = max(0, hitFreeze - dt)

            let sens = Float(store.profile.steeringSensitivity)
            let curvedSteer = (steerInput >= 0 ? 1 : -1) * powf(abs(steerInput), 1.2)
            var controls = RaceControls(
                steer: screen == .race ? CourseMath.clamp(curvedSteer * sens, -1, 1) : 0,
                brake: screen == .race ? brakeInput : 0,
                surge: screen == .race ? surgeHeld : false,
                shove: false
            )
            if race.player.state == .done {
                controls.steer = CourseMath.clamp(-race.player.x * 0.3, -1, 1)
            }

            accumulator += effectiveDT
            while accumulator >= stepSize {
                var stepControls = controls
                stepControls.shove = shoveQueued
                shoveQueued = false
                race.step(dt: stepSize, input: stepControls)
                accumulator -= stepSize
            }

            if screen == .race {
                if hud.flashOpacity > 0 {
                    hud.flashOpacity = max(0, hud.flashOpacity - Double(dt) * 2.2)
                }
                processEvents(race.drainEvents())
                updateHUD(race: race)
                if race.over {
                    concludeRace(race)
                }
            } else {
                _ = race.drainEvents()
            }

            scene.update(dt: effectiveDT, race: race)

            let p = race.player
            let rev: Float = race.time < 0 ? 0.18 : (p.v / 32.0 + (p.surging ? 0.28 : 0))
            let danger: Float = race.time < 0 ? 0.3 : CourseMath.clamp(1 - (p.d - race.tide - 8) / 45, 0, 1)
            audio.updateFrame(racing: screen == .race && p.state != .washed, rev: rev, danger: danger)
        } else {
            scene.update(dt: dt, race: nil)
            audio.updateFrame(racing: false, rev: 0, danger: 0)
        }
    }

    private func triggerScreenFlash(_ color: Color, opacity: Double) {
        hud.flashColor = color
        hud.flashOpacity = opacity
    }

    private func processEvents(_ events: [RaceEvent]) {
        for event in events {
            switch event {
            case .count(let n):
                showCountdown("\(n)")
                audio.play(.count)

            case .go:
                showCountdown("RIDE!")
                audio.play(.go)
                audio.haptic(.medium)

            case .gem(let isGold, let pts, let combo):
                audio.play(isGold ? .goldGem : .gem)
                audio.haptic(.light)
                scene.triggerStarBurst(isSuper: isGold)
                if isGold {
                    triggerScreenFlash(Color(hex: 0xFFE45E), opacity: 0.36)
                    pushCallout("SUPER STAR +\(pts)!", tint: Color(hex: 0xFFE45E))
                } else if combo >= 3 {
                    triggerScreenFlash(Color(hex: 0xFACC15), opacity: 0.16)
                    pushCallout("STAR x\(combo)  +\(pts)", tint: Color(hex: 0xFFD93D))
                }

            case .shove(let by, let on):
                audio.play(.shove)
                if by.isPlayer {
                    audio.haptic(.medium)
                    hitFreeze = max(hitFreeze, 0.045)
                    scene.triggerShake(0.35)
                } else if on.isPlayer {
                    audio.haptic(.heavy)
                    scene.triggerShake(0.55)
                    triggerScreenFlash(Color(hex: 0xFF5A3C), opacity: 0.28)
                    pushCallout("\(by.name.uppercased()) SHOVED YOU", tint: Color(hex: 0xFF6B6B))
                }

            case .miss:
                audio.play(.miss)

            case .knock(let on):
                audio.play(.knock)
                audio.haptic(.heavy)
                hitFreeze = max(hitFreeze, 0.09)
                scene.triggerShake(0.65)
                triggerScreenFlash(Color(hex: 0xFF7B00), opacity: 0.38)
                pushCallout("\(on.name.uppercased()) DOWN! +30", tint: Color(hex: 0x4ADE80))

            case .crash:
                audio.play(.crash)
                audio.haptic(.heavy)
                hitFreeze = max(hitFreeze, 0.07)
                scene.triggerShake(0.85)
                triggerScreenFlash(Color(hex: 0xEF4444), opacity: 0.42)
                pushCallout("WIPEOUT!", tint: Color(hex: 0xFF5A3C))

            case .splash(let on):
                if on.isPlayer {
                    audio.play(.splash)
                    audio.haptic(.light)
                }

            case .closeCall(let pts):
                audio.play(.closeCall)
                audio.haptic(.light)
                pushCallout("CLOSE CALL +\(pts)", tint: Color(hex: 0x7DD3FC))

            case .surge:
                audio.play(.surge)
                audio.haptic(.medium)
                triggerScreenFlash(Color(hex: 0x22F5FF), opacity: 0.34)
                pushCallout("SURGE!", tint: Color(hex: 0x2DD4BF))

            case .jump:
                audio.play(.jump)
                pushCallout("BIG AIR +30", tint: Color(hex: 0xFDE047))

            case .land:
                audio.play(.land)
                audio.haptic(.light)

            case .warn(let rivalName):
                audio.play(.warn)
                hud.rivalWarning = "\(rivalName) winding up!"
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(750))
                    if self.hud.rivalWarning?.hasPrefix(rivalName) == true {
                        self.hud.rivalWarning = nil
                    }
                }

            case .tideWarning:
                audio.haptic(.warning)
                pushCallout("TIDE CLOSING IN!", tint: Color(hex: 0x38BDF8))

            case .swallowed(let rivalName):
                pushCallout("TIDE GOT \(rivalName.uppercased())", tint: Color(hex: 0x94A3B8))

            case .finish:
                audio.play(.win)
                audio.haptic(.success)
                pushCallout("SAFE AT THE LIGHTHOUSE!", tint: Color(hex: 0xFFC53D))

            case .washedOut:
                audio.play(.washed)
                audio.haptic(.heavy)
                hud.washedOut = true
                pushCallout("WASHED OUT!", tint: Color(hex: 0xFF5A3C))
            }
        }
    }

    private func updateHUD(race: RaceSimulation) {
        let p = race.player
        let target = p.state == .ride ? race.targetFor(p) : nil
        let seconds = Int(race.tideSeconds.rounded())

        hud.rank = race.rank
        hud.progress = Double(CourseMath.clamp(p.d / race.course.length, 0, 1))
        hud.tideProgress = Double(CourseMath.clamp(race.tide / race.course.length, 0, 1))
        hud.tideSeconds = seconds
        hud.tideNear = seconds <= 2 && race.time > 3
        hud.surgeCharge = Double(p.surge)
        hud.surgeReady = p.surge > 0.12 || p.surging
        hud.surging = p.surging
        hud.shoveReady = target != nil
        hud.shoveSide = target.map { $0.x >= p.x ? 1 : -1 } ?? 0
        hud.gems = race.gems
        hud.livePoints = race.livePoints
        hud.gemCombo = race.gemCombo
        hud.speedKmh = Int((p.v * 3.8).rounded())
    }

    private func concludeRace(_ race: RaceSimulation) {
        let provisional = race.buildSummary(isNewBest: false)
        let outcome = store.recordRaceResult(provisional)
        let finalSummary = race.buildSummary(isNewBest: outcome.isNewBest)
        lastSummary = finalSummary
        leveledUpThisRace = outcome.leveledUp
        levelUpBonusPoints = outcome.levelBonus
        chestOpened = false
        gameCenter.submitRaceScores(summary: finalSummary, totalPoints: store.profile.points)
        clearInputs()
        screen = .finish
    }

    func openBonusChest() {
        guard !chestOpened, let summary = lastSummary else { return }
        chestOpened = true
        store.claimBonusChest(points: summary.chestBonusPoints)
        audio.play(.upgrade)
        audio.haptic(.success)
    }

    private func showCountdown(_ text: String) {
        hud.countdownText = text
        countdownClearTask?.cancel()
        countdownClearTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(850))
            if !Task.isCancelled {
                self.hud.countdownText = nil
            }
        }
    }

    private func pushCallout(_ text: String, tint: Color) {
        let item = CornerCallout(text: text, tint: tint)
        callouts.append(item)
        if callouts.count > 3 {
            callouts.removeFirst(callouts.count - 3)
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1250))
            self.callouts.removeAll { $0.id == item.id }
        }
    }

    static func formatTime(_ sec: Float) -> String {
        let mins = Int(sec) / 60
        let rem = sec - Float(mins * 60)
        return String(format: "%d:%04.1f", mins, rem)
    }

    static func ordinal(_ n: Int) -> String {
        switch n {
        case 1: return "1st"
        case 2: return "2nd"
        case 3: return "3rd"
        default: return "\(n)th"
        }
    }
}
