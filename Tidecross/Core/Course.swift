import Foundation
import simd

enum CourseItemKind: Equatable {
    case rock
    case tall
    case pool
    case ramp
    case gem      // Shimmering cyan Sea Gem (+25 pts + Surge)
    case goldGem  // Rare golden Tide Gem (+75 pts + big Surge)
}

final class CourseItem: Identifiable {
    let id: Int
    let kind: CourseItemKind
    /// Distance along the sandbar in metres (world -Z).
    let d: Float
    /// Lateral offset from sandbar centerline in metres.
    let x: Float
    /// Collision / visual radius in metres.
    let r: Float
    /// Optional elevation (e.g., arc of gems above a jump ramp).
    let y: Float
    var taken: Bool = false

    init(id: Int, kind: CourseItemKind, d: Float, x: Float, r: Float, y: Float = 0) {
        self.id = id
        self.kind = kind
        self.d = d
        self.x = x
        self.r = r
        self.y = y
    }
}

struct SeededRNG {
    private var state: UInt64

    init(seed: Int) {
        self.state = UInt64(max(1, abs(seed) % 2_147_483_647))
    }

    mutating func nextFloat() -> Float {
        state = (state * 16807) % 2_147_483_647
        return Float(state) / 2_147_483_647.0
    }

    mutating func nextInt(_ upperBound: Int) -> Int {
        Int(nextFloat() * Float(upperBound)) % max(1, upperBound)
    }
}

enum CourseMath {
    static let edgeWidth: Float = 2.4
    static let seaLevel: Float = -0.30

    static func clamp(_ v: Float, _ lo: Float, _ hi: Float) -> Float {
        min(hi, max(lo, v))
    }

    static func smooth(_ a: Float, _ b: Float, _ v: Float) -> Float {
        let t = clamp((v - a) / (b - a), 0, 1)
        return t * t * (3 - 2 * t)
    }

    /// Sand height at `u` metres past the waterline (negative is dry sandbar).
    static func shoreHeight(_ u: Float) -> Float {
        if u < -edgeWidth { return 0 }
        if u < 0 { return seaLevel * pow((u + edgeWidth) / edgeWidth, 1.4) }
        return seaLevel - min(u * 0.13, 2.5)
    }
}

/// Winding coastal sandbar running along world -Z with lateral offset X.
final class Course {
    let track: RaceTrack
    let length: Float
    private let phase: Float
    private(set) var items: [CourseItem] = []

    init(track: RaceTrack) {
        self.track = track
        self.length = track.length
        self.phase = Float(track.seed) * 0.7
        layItems()
    }

    func center(at d: Float) -> Float {
        let ease = CourseMath.smooth(40, 260, d) * (1 - CourseMath.smooth(length - 330, length - 40, d))
        return track.bend * ease * (sin(d / 96 + phase) + 0.42 * sin(d / 47 + phase * 2))
    }

    func slope(at d: Float) -> Float {
        (center(at: d + 1) - center(at: d - 1)) * 0.5
    }

    func curve(at d: Float) -> Float {
        (center(at: d + 4) - 2 * center(at: d) + center(at: d - 4)) / 16.0
    }

    func halfWidth(at d: Float) -> Float {
        track.halfWidth + 1.3 * sin(d * 0.045 + phase) + 0.6 * sin(d * 0.11)
    }

    func worldPosition(d: Float, lateral: Float, elevation: Float = 0) -> SIMD3<Float> {
        SIMD3<Float>(center(at: d) + lateral, elevation, -d)
    }

    private func layItems() {
        var rng = SeededRNG(seed: track.seed * 7919)
        let mainObstacle: CourseItemKind = track.theme == .ships ? .rock : .tall
        var lastPick = -1
        var nextId = 0

        func add(_ kind: CourseItemKind, d: Float, x: Float, r: Float, y: Float = 0) {
            items.append(CourseItem(id: nextId, kind: kind, d: d, x: x, r: r, y: y))
            nextId += 1
        }

        // Welcome Subway-Surfers-style sweeping 5-Star trail right off the starting line!
        for i in 0..<5 {
            add(.gem, d: 52 + Float(i) * 4.6, x: Float(i - 2) * 0.75, r: 1.05, y: 0.65)
        }

        var d: Float = 115
        while d < length - 90 {
            let w = max(2.8, halfWidth(at: d) - CourseMath.edgeWidth)
            let laneOffset = w * 0.54
            var pick = rng.nextInt(6)
            if pick == lastPick { pick = (pick + 1) % 6 }
            lastPick = pick
            let side: Float = rng.nextFloat() < 0.5 ? -1 : 1

            switch pick {
            case 0:
                // Single obstacle + juicy 5-Star trail in the open lane
                let obsX = side * laneOffset
                add(mainObstacle, d: d, x: obsX, r: 0.9 + rng.nextFloat() * 0.4)
                let starX = -side * laneOffset
                for i in 0..<5 {
                    add(.gem, d: d - 8 + Float(i) * 4.2, x: starX, r: 1.05, y: 0.65)
                }

            case 1:
                // Twin side obstacles with a gleaming center 4-Star runway + Super Star finale!
                add(mainObstacle, d: d, x: -w * 0.65, r: 0.95)
                add(mainObstacle, d: d + 3, x: w * 0.65, r: 1.05)
                for i in 0..<4 {
                    add(.gem, d: d - 6 + Float(i) * 3.8, x: 0, r: 1.05, y: 0.65)
                }
                add(.goldGem, d: d + 10.0, x: 0, r: 1.25, y: 0.85)

            case 2:
                // Shallow tide pool + opposite obstacle + 5-Star lane ribbon skirting the pool
                add(.pool, d: d, x: side * laneOffset * 0.8, r: 2.3)
                add(mainObstacle, d: d + 16, x: -side * laneOffset, r: 0.9)
                for i in 0..<5 {
                    add(.gem, d: d - 6 + Float(i) * 3.9, x: -side * laneOffset * 0.95, r: 1.05, y: 0.65)
                }

            case 3:
                // Red-and-white jump ramp with a glorious 5-Star airborne rainbow arc + Super Star peak!
                let x = side * laneOffset * 0.72
                add(.ramp, d: d, x: x, r: 1.9)
                for i in 0..<5 {
                    let frac = Float(i) / 4.0
                    let arcY = 0.85 + sin(frac * .pi) * 2.25
                    let kind: CourseItemKind = (i == 2) ? .goldGem : .gem
                    add(kind, d: d + 5.8 + Float(i) * 3.4, x: x, r: 1.3, y: arcY)
                }
                add(.rock, d: d + 15.0, x: x, r: 0.9)
                add(.rock, d: d + 15.6, x: x - side * 3.3, r: 0.8)
                d += 14

            case 4:
                // Sweeping S-curve 6-Star trail hugging the wet sand edge for Surge + Star Streak!
                for i in 0..<6 {
                    let at = d + Float(i) * 4.0
                    let edgeX = side * (halfWidth(at: at) - CourseMath.edgeWidth * 0.52)
                    let kind: CourseItemKind = (i == 5) ? .goldGem : .gem
                    add(kind, d: at, x: edgeX, r: 1.1, y: 0.65)
                }
                add(mainObstacle, d: d + 10, x: -side * laneOffset * 0.35, r: 1.0)

            default:
                // Slalom chicane weaving between Star lines
                for i in 0..<3 {
                    let s: Float = (i % 2 == 1 ? -1 : 1) * side
                    add(mainObstacle, d: d + Float(i) * 12, x: s * laneOffset, r: 0.85)
                    add(.gem, d: d + Float(i) * 12 + 4.0, x: -s * laneOffset * 0.85, r: 1.05, y: 0.65)
                    add(.gem, d: d + Float(i) * 12 + 8.0, x: -s * laneOffset * 0.85, r: 1.05, y: 0.65)
                }
                d += 18
            }

            d += track.spacing * (0.76 + rng.nextFloat() * 0.44)
        }

        items.sort { $0.d < $1.d }
    }
}
