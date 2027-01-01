import Foundation

struct RaceControls {
    /// -1 (left) to +1 (right)
    var steer: Float = 0
    /// 0 to 1
    var brake: Float = 0
    var surge: Bool = false
    /// True for the single step when Shove was tapped
    var shove: Bool = false
}

enum RiderState: Equatable {
    case ride
    case down
    case washed
    case done
}

final class Rider: Identifiable {
    let id: Int
    let name: String
    let bike: BikeSpec
    let upgrades: BikeUpgrades
    let isPlayer: Bool

    var d: Float
    var x: Float
    var y: Float = 0
    var vy: Float = 0
    var v: Float = 0
    var vx: Float = 0
    var push: Float = 0
    var steer: Float = 0
    var state: RiderState = .ride
    var stateTime: Float = 0
    var safe: Float = 0
    var surge: Float = 0.45
    var surging: Bool = false
    var reach: Float = 0
    var reachTime: Float = 0
    var windup: Float = 0
    var cooldown: Float = 0
    var shovedByPlayer: Float = 0
    var onEdge: Bool = false
    var wet: Bool = false
    var finishTime: Float = 0
    var lane: Float
    var laneTimer: Float = 1.0

    init(id: Int, name: String, bike: BikeSpec, upgrades: BikeUpgrades, isPlayer: Bool, d: Float, x: Float) {
        self.id = id
        self.name = name
        self.bike = bike
        self.upgrades = upgrades
        self.isPlayer = isPlayer
        self.d = d
        self.x = x
        self.lane = x
    }

    var effectiveSpeed: Float { bike.effectiveSpeed(upgrades: upgrades) }
    var effectiveAgility: Float { bike.effectiveAgility(upgrades: upgrades) }
    var effectiveWeight: Float { bike.effectiveWeight(upgrades: upgrades) }
}

enum RaceEvent {
    case count(Int)
    case go
    case shove(by: Rider, on: Rider)
    case miss
    case knock(on: Rider)
    case crash(on: Rider)
    case splash(on: Rider)
    case gem(isGold: Bool, points: Int, combo: Int)
    case closeCall(points: Int)
    case surge
    case jump
    case land
    case warn(rivalName: String)
    case tideWarning
    case swallowed(rivalName: String)
    case finish
    case washedOut
}

struct RaceSummary {
    let track: RaceTrack
    let rank: Int
    let finishTime: Float
    let distanceCovered: Float
    let washedOut: Bool
    let tideLeadSeconds: Float
    let medal: Medal
    let victoryStars: Int
    let gemsCollected: Int
    let goldGemsCollected: Int
    let knocks: Int
    let closeCalls: Int
    let placementPoints: Int
    let gemPoints: Int
    let bonusPoints: Int
    let totalPointsEarned: Int
    let xpEarned: Int
    let chestBonusPoints: Int
    let isNewBest: Bool
}

/// Pure Swift 120Hz race simulation with no rendering dependencies.
final class RaceSimulation {
    private static let gravity: Float = 24.0
    private static let reachD: Float = 3.6
    private static let reachX: Float = 3.5
    private static let baseAccel: Float = 13.0

    let track: RaceTrack
    let course: Course
    let riders: [Rider]
    let player: Rider

    private(set) var events: [RaceEvent] = []
    /// Negative during 3-2-1 countdown.
    private(set) var time: Float = -3.0
    private(set) var tide: Float = -62.0
    private(set) var tideSpeed: Float = 0
    private(set) var squeeze: Float = 0

    private(set) var shoves: Int = 0
    private(set) var knocks: Int = 0
    private(set) var closeCalls: Int = 0
    private(set) var gems: Int = 0
    private(set) var goldGems: Int = 0
    private(set) var livePoints: Int = 0
    private(set) var gemCombo: Int = 0
    private var comboTimer: Float = 0
    private(set) var over: Bool = false

    private var rng: SeededRNG
    private var attackTimer: Float = 6.0
    private var tideWarned: Bool = false

    init(track: RaceTrack, bike: BikeSpec, upgrades: BikeUpgrades, seed: Int = Int.random(in: 1...9999)) {
        self.track = track
        self.course = Course(track: track)
        self.rng = SeededRNG(seed: seed * 48271 + 17)

        var roster: [Rider] = []
        let grid = Array(GameCatalog.rivals.reversed())
        for (i, rival) in grid.enumerated() {
            let rivalBike = GameCatalog.bikes[min(rival.bikeIndex, GameCatalog.bikes.count - 1)]
            let startD = 30.0 - Float(i) * 3.6
            let startX: Float = (i % 2 == 1) ? 2.4 : -2.4
            roster.append(
                Rider(id: i, name: rival.name, bike: rivalBike, upgrades: BikeUpgrades(), isPlayer: false, d: startD, x: startX)
            )
        }
        let me = Rider(id: grid.count, name: "You", bike: bike, upgrades: upgrades, isPlayer: true, d: 2.0, x: 0)
        roster.append(me)
        self.riders = roster
        self.player = me
    }

    var rank: Int {
        1 + riders.filter { !$0.isPlayer && isAhead($0, player) }.count
    }

    var tideSeconds: Float {
        max(0, player.d - tide) / max(tideSpeed, 20)
    }

    var seaLevel: Float {
        CourseMath.shoreHeight(-squeeze)
    }

    func halfWidth(at d: Float) -> Float {
        course.halfWidth(at: d) - squeeze
    }

    func drainEvents() -> [RaceEvent] {
        let out = events
        events.removeAll(keepingCapacity: true)
        return out
    }

    func step(dt: Float, input: RaceControls) {
        let before = time
        time += dt

        if comboTimer > 0 {
            comboTimer = max(0, comboTimer - dt)
            if comboTimer == 0 { gemCombo = 0 }
        }

        if time < 0 {
            let n = Int(ceil(-time))
            if before == -3.0 || Int(ceil(-before)) != n {
                events.append(.count(n))
            }
            return
        }
        if before < 0 {
            events.append(.go)
        }

        drive(player, input: input, dt: dt)
        for rider in riders where !rider.isPlayer {
            drive(rider, input: thinkAI(rider, dt: dt), dt: dt)
        }
        resolveSideBumps()
        advanceTide(dt: dt)
    }

    func targetFor(_ r: Rider) -> Rider? {
        var best: Rider?
        var bestScore = Float.infinity
        for other in riders {
            if other === r || other.state != .ride { continue }
            let dd = abs(other.d - r.d)
            let dx = abs(other.x - r.x)
            let score = dd + dx
            if dd < Self.reachD && dx < Self.reachX && score < bestScore {
                best = other
                bestScore = score
            }
        }
        return best
    }

    func buildSummary(isNewBest: Bool) -> RaceSummary {
        let washed = player.state == .washed
        let finalRank = rank
        let placementTable = [350, 240, 175, 130, 100, 80, 65, 50]
        let placementPts = washed ? 0 : (placementTable[min(max(0, finalRank - 1), placementTable.count - 1)])
        let gemPts = livePoints
        let bonusPts = knocks * 35 + closeCalls * 15
        let total = placementPts + gemPts + bonusPts

        // Rewarding 1-3 Victory Stars rating based on placement + star haul
        let vStars: Int
        if washed {
            vStars = (player.d > course.length * 0.45 || gems >= 12) ? 1 : 0
        } else if finalRank == 1 || (finalRank <= 2 && gems >= 20) {
            vStars = 3
        } else if finalRank <= 4 || gems >= 14 {
            vStars = 2
        } else {
            vStars = 1
        }

        let xp = max(45, (washed ? 45 : (190 - (finalRank - 1) * 16)) + gems * 4 + knocks * 25 + (isNewBest ? 60 : 0))
        let chestBase = vStars == 3 ? 260 : (vStars == 2 ? 190 : 130)
        let chestBonus = chestBase + rng.nextInt(9) * 25

        return RaceSummary(
            track: track,
            rank: finalRank,
            finishTime: player.finishTime,
            distanceCovered: player.d,
            washedOut: washed,
            tideLeadSeconds: max(0, tideSeconds),
            medal: Medal.from(rank: finalRank, washedOut: washed),
            victoryStars: vStars,
            gemsCollected: gems,
            goldGemsCollected: goldGems,
            knocks: knocks,
            closeCalls: closeCalls,
            placementPoints: placementPts,
            gemPoints: gemPts,
            bonusPoints: bonusPts,
            totalPointsEarned: total,
            xpEarned: xp,
            chestBonusPoints: chestBonus,
            isNewBest: isNewBest
        )
    }

    private func isAhead(_ a: Rider, _ b: Rider) -> Bool {
        if a.state == .washed { return false }
        if a.finishTime > 0 && b.finishTime > 0 { return a.finishTime < b.finishTime }
        if a.finishTime > 0 || b.finishTime > 0 { return a.finishTime > 0 }
        return a.d > b.d
    }

    private func topSpeed(for r: Rider) -> Float {
        if r.isPlayer {
            return 28.6 + r.effectiveSpeed * 0.032
        }
        let rivalIndex = max(0, min(GameCatalog.rivals.count - 1, GameCatalog.rivals.count - 1 - r.id))
        let base = GameCatalog.rivals[rivalIndex].pace + track.rivalPaceBonus
        let lead = r.d - player.d
        return base * (1 - CourseMath.clamp(lead * 0.0016, -0.17, 0.07))
    }

    private func drive(_ r: Rider, input: RaceControls, dt: Float) {
        r.stateTime += dt
        r.safe = max(0, r.safe - dt)
        r.cooldown = max(0, r.cooldown - dt)
        r.shovedByPlayer = max(0, r.shovedByPlayer - dt)
        r.reachTime = max(0, r.reachTime - dt)
        if r.reachTime == 0 && r.windup == 0 { r.reach = 0 }
        if r.state == .washed { return }

        if r.state == .down {
            r.v = max(0, r.v - 30 * dt)
            r.d += r.v * dt
            r.y = 0
            let recoverTime: Float = r.isPlayer ? max(0.85, 1.25 - Float(r.upgrades.frame - 1) * 0.08) : 1.6
            if r.stateTime > recoverTime {
                r.state = .ride
                r.stateTime = 0
                r.v = 17.5
                r.vx = 0
                r.push = 0
                r.x = clearLane(at: r.d, preferred: CourseMath.clamp(r.x, -3, 3))
                r.lane = r.x
                r.safe = 2.0
            }
            return
        }

        let w = halfWidth(at: r.d)
        let past = abs(r.x) - w
        let inAir = r.y > 0.05 || r.vy > 0
        let wet = !inAir && past > 0.15
        if wet && !r.wet { events.append(.splash(on: r)) }
        r.wet = wet
        r.onEdge = !inAir && past > -CourseMath.edgeWidth && !wet

        var top = topSpeed(for: r)
        if r.onEdge {
            top *= 1.06
            r.surge = min(1, r.surge + 0.14 * dt)
        }

        let wasSurging = r.surging
        r.surging = input.surge && r.surge > 0 && (wasSurging || r.surge > 0.12) && !wet && r.state == .ride
        if r.surging {
            let surgeBoost: Float = r.isPlayer ? (1.32 + Float(r.upgrades.engine - 1) * 0.025) : 1.30
            top *= surgeBoost
            r.surge = max(0, r.surge - 0.35 * dt)
            if !wasSurging && r.isPlayer { events.append(.surge) }
        }

        if wet {
            let wetPenalty: Float = r.isPlayer ? (0.64 + Float(r.upgrades.handling - 1) * 0.02) : 0.62
            top *= wetPenalty
        }
        if r.state == .done { top *= 0.72 }
        top *= 1 - 0.65 * input.brake

        let accelRate: Float
        if r.v < top {
            accelRate = Self.baseAccel * (r.surging ? 2.2 : 1.0) * (1 - 0.45 * CourseMath.clamp(r.v / max(top, 1), 0, 1))
        } else {
            accelRate = (wet || input.brake > 0.1) ? 24 : 9
        }
        r.v += CourseMath.clamp(top - r.v, -accelRate * dt, accelRate * dt)

        let grip = (inAir ? 0.35 : 1.0) * CourseMath.clamp(r.v / 16.0, 0, 1)
        let sideways = (6.4 + r.effectiveAgility * 0.046) * grip
        r.steer += (input.steer - r.steer) * (1 - exp(-14 * dt))
        r.vx += (r.steer * sideways - r.vx) * (1 - exp(-(5 + r.effectiveAgility * 0.036) * dt))
        r.push *= exp(-2.4 * dt)

        let slope = course.slope(at: r.d)
        let drift: Float = inAir ? 0 : -course.curve(at: r.d) * r.v * r.v * 0.40
        r.x += (r.vx + r.push + drift) * dt
        r.x = CourseMath.clamp(r.x, -w - 5, w + 5)

        let fromD = r.d
        r.d += (r.v / sqrt(1 + slope * slope)) * dt

        if inAir {
            r.vy -= Self.gravity * dt
            r.y += r.vy * dt
            if r.y <= 0 {
                r.y = 0
                r.vy = 0
                if r.isPlayer { events.append(.land) }
            }
        }

        if !r.isPlayer && abs(r.push) > 1.5 && abs(r.x) - halfWidth(at: r.d) > 1.1 {
            knockDown(r)
        }

        checkItems(for: r, fromD: fromD)
        if r.state == .ride && input.shove {
            performShove(by: r)
        }

        if r.d >= course.length && r.finishTime == 0 {
            r.finishTime = time
            r.state = .done
            r.stateTime = 0
            if r.isPlayer { events.append(.finish) }
        }
        if r.isPlayer && r.state == .done && r.stateTime > 2.2 {
            over = true
        }
    }

    private func checkItems(for r: Rider, fromD: Float) {
        for item in course.items {
            if item.d < fromD - 4 { continue }
            if item.d > r.d + 4 { break }
            let dx = abs(r.x - item.x)
            let crossed = fromD < item.d && r.d >= item.d

            switch item.kind {
            case .gem, .goldGem:
                if r.isPlayer && !item.taken && abs(r.d - item.d) < 2.25 && dx < 2.05 && abs(r.y - item.y) < 2.85 {
                    item.taken = true
                    gems += 1
                    let isGold = item.kind == .goldGem
                    if isGold { goldGems += 1 }
                    gemCombo = min(15, gemCombo + 1)
                    comboTimer = 3.5
                    let basePts = isGold ? 75 : 25
                    let pts = basePts + (gemCombo >= 3 ? gemCombo * 5 : 0)
                    livePoints += pts
                    r.surge = min(1, r.surge + (isGold ? 0.15 : 0.05))
                    events.append(.gem(isGold: isGold, points: pts, combo: gemCombo))
                }

            case .pool:
                if r.y < 0.1 && hypot(r.d - item.d, r.x - item.x) < item.r {
                    if crossed { events.append(.splash(on: r)) }
                    if !r.surging {
                        let slice = max(0, (r.d - fromD) / max(r.v, 1))
                        r.v = max(13, r.v - 26 * slice)
                    }
                }

            case .ramp:
                if crossed && dx < item.r && r.y < 0.3 {
                    r.vy = 9.5
                    r.y = 0.75
                    if r.isPlayer {
                        r.surge = min(1, r.surge + 0.10)
                        livePoints += 30
                        events.append(.jump)
                    }
                }

            case .rock, .tall:
                if crossed && r.state == .ride {
                    let cleared = item.kind == .rock && r.y > item.r * 0.75
                    if !cleared && dx < item.r + 0.32 {
                        if r.safe == 0 { knockDown(r) }
                    } else if r.isPlayer && !cleared && dx < item.r + 1.3 && r.safe == 0 {
                        closeCalls += 1
                        r.surge = min(1, r.surge + 0.10)
                        events.append(.closeCall(points: 15))
                    }
                }
            }
        }
    }

    private func knockDown(_ r: Rider) {
        guard r.state == .ride else { return }
        r.state = .down
        r.stateTime = 0
        r.v *= 0.60
        r.y = 0
        r.vy = 0
        r.windup = 0
        r.surging = false

        if r.isPlayer {
            gemCombo = 0
            comboTimer = 0
            events.append(.crash(on: r))
        } else if r.shovedByPlayer > 0 {
            knocks += 1
            player.surge = min(1, player.surge + 0.25)
            events.append(.knock(on: r))
        }
    }

    private func performShove(by r: Rider) {
        guard r.cooldown == 0 else { return }
        r.cooldown = 0.55
        r.reachTime = 0.32
        let target = targetFor(r)
        if let target {
            r.reach = target.x >= r.x ? 1 : -1
        } else {
            r.reach = r.steer >= 0 ? 1 : -1
        }
        guard let target, target.safe == 0 else {
            if r.isPlayer { events.append(.miss) }
            return
        }
        let strength = 14.5 * (0.75 + r.effectiveWeight * 0.0055) * (1.25 - target.effectiveWeight * 0.0045)
        target.push = r.reach * strength * (target.isPlayer ? 0.58 : 1.0)
        target.v *= 0.88
        target.windup = 0
        r.push -= r.reach * 1.5
        if r.isPlayer {
            shoves += 1
            target.shovedByPlayer = 2.5
            r.surge = min(1, r.surge + 0.14)
        }
        events.append(.shove(by: r, on: target))
    }

    private func resolveSideBumps() {
        for i in 0..<riders.count {
            for j in (i + 1)..<riders.count {
                let a = riders[i]
                let b = riders[j]
                if a.state != .ride || b.state != .ride || a.safe > 0 || b.safe > 0 { continue }
                let dx = b.x - a.x
                if abs(b.d - a.d) > 1.9 || abs(dx) > 0.95 { continue }
                let dir: Float = dx >= 0 ? 1 : -1
                let overlap = (0.95 - abs(dx)) * dir * 0.5
                a.x -= overlap
                b.x += overlap
            }
        }
    }

    private func clearLane(at d: Float, preferred want: Float) -> Float {
        let limit = max(1.0, halfWidth(at: d) - 1.6)
        func blocked(_ x: Float) -> Bool {
            course.items.contains {
                ($0.kind == .rock || $0.kind == .tall)
                    && $0.d > d - 2
                    && $0.d < d + 34
                    && abs($0.x - x) < $0.r + 1.15
            }
        }
        var offset: Float = 0
        while offset < limit * 2 {
            for s: Float in [1, -1] {
                let x = want + offset * s
                if abs(x) <= limit && !blocked(x) { return x }
            }
            offset += 0.7
        }
        return want
    }

    private func thinkAI(_ r: Rider, dt: Float) -> RaceControls {
        var out = RaceControls()
        guard r.state == .ride else { return out }
        let rivalIdx = max(0, min(GameCatalog.rivals.count - 1, GameCatalog.rivals.count - 1 - r.id))
        let rival = GameCatalog.rivals[rivalIdx]

        r.laneTimer -= dt
        if r.laneTimer <= 0 {
            r.laneTimer = 0.8 + rng.nextFloat() * 1.8
            r.lane = (rng.nextFloat() * 2 - 1) * max(1.0, halfWidth(at: r.d + 30) - 2.2)
        }
        let goal = clearLane(at: r.d, preferred: r.lane)
        out.steer = CourseMath.clamp((goal - r.x) * 0.45 - r.push * 0.05, -1, 1)
        if r.laneTimer > 2.5 { out.steer *= 0.5 }
        out.surge = r.surge > 0.72 || (r.surging && r.surge > 0.16)

        let close = player.state == .ride
            && abs(player.d - r.d) < Self.reachD
            && abs(player.x - r.x) < Self.reachX

        if r.windup > 0 {
            r.windup = max(0, r.windup - dt)
            if r.windup == 0 {
                out.shove = close && player.safe == 0
                if !out.shove { r.reach = 0 }
            }
        } else if close && player.safe == 0 && r.cooldown == 0 && attackTimer <= 0 && abs(r.push) < 1 {
            attackTimer = 5.5 - rival.temper * 2.5
            r.windup = 0.7
            r.reach = player.x >= r.x ? 1 : -1
            events.append(.warn(rivalName: r.name))
        }
        return out
    }

    private func advanceTide(dt: Float) {
        attackTimer -= dt
        let progress = CourseMath.clamp(player.d / course.length, 0, 1)
        let gap = player.d - tide
        var speed = track.tideSpeed + 1.7 * progress
        if gap > 95 { speed += (gap - 95) * 0.08 }
        if gap < 26 { speed -= (26 - gap) * 0.24 }
        if player.state == .done { speed = 12 }

        if player.state != .washed {
            tideSpeed += (speed - tideSpeed) * (1 - exp(-1.5 * dt))
        } else {
            tideSpeed *= exp(-0.9 * dt)
        }
        tide += tideSpeed * dt

        let near = CourseMath.clamp(1 - (gap - 8) / 42, 0, 1)
        squeeze += (near * 1.5 - squeeze) * (1 - exp(-1.2 * dt))

        if gap < 32 && !tideWarned {
            tideWarned = true
            events.append(.tideWarning)
        }
        if gap > 55 { tideWarned = false }

        for rider in riders {
            if rider.state == .washed || rider.state == .done || rider.d > tide + 1 { continue }
            rider.state = .washed
            rider.stateTime = 0
            if rider.isPlayer {
                events.append(.washedOut)
            } else {
                events.append(.swallowed(rivalName: rider.name))
            }
        }

        if player.state == .washed && player.stateTime > 2.2 {
            over = true
        }
    }
}
