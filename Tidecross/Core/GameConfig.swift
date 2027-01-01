import simd
import SwiftUI
import UIKit

enum PropTheme: String, Codable, CaseIterable {
    case ships
    case kelp
    case rust
    case pier
    case reef
}

enum BikeFrameStyle: String, Codable, CaseIterable {
    case swoop
    case scrambler
    case long
}

enum BikeExtra: String, Codable, Hashable {
    case screen
    case boxes
    case guardBar
    case pipes
}

enum UpgradeCategory: String, Codable, CaseIterable, Identifiable {
    case engine
    case handling
    case frame

    var id: String { rawValue }

    var title: String {
        switch self {
        case .engine: return "Engine"
        case .handling: return "Handling"
        case .frame: return "Frame"
        }
    }

    var subtitle: String {
        switch self {
        case .engine: return "+Top speed & Surge"
        case .handling: return "+Agility & wet grip"
        case .frame: return "+Shove power & armor"
        }
    }

    var icon: String {
        switch self {
        case .engine: return "bolt.fill"
        case .handling: return "wind"
        case .frame: return "shield.fill"
        }
    }
}

struct BikeUpgrades: Codable, Equatable {
    var engine: Int = 1   // 1...5
    var handling: Int = 1 // 1...5
    var frame: Int = 1    // 1...5

    static let maxLevel = 5

    func level(for category: UpgradeCategory) -> Int {
        switch category {
        case .engine: return engine
        case .handling: return handling
        case .frame: return frame
        }
    }

    mutating func increment(_ category: UpgradeCategory) {
        switch category {
        case .engine: engine = min(Self.maxLevel, engine + 1)
        case .handling: handling = min(Self.maxLevel, handling + 1)
        case .frame: frame = min(Self.maxLevel, frame + 1)
        }
    }

    func nextCost(for category: UpgradeCategory, bikeBasePrice: Int) -> Int? {
        let lvl = level(for: category)
        guard lvl < Self.maxLevel else { return nil }
        let tierScale = max(1.0, 1.0 + Double(bikeBasePrice) / 1400.0)
        let baseCosts = [0, 180, 340, 560, 880]
        return Int((Double(baseCosts[lvl]) * tierScale / 10.0).rounded() * 10.0)
    }
}

struct RaceTrack: Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String
    let blurb: String
    let difficultyLabel: String
    let theme: PropTheme
    let length: Float
    let seed: Int
    let halfWidth: Float
    let bend: Float
    let spacing: Float
    let tideSpeed: Float
    let rivalPaceBonus: Float
    let lightText: Bool

    let skyTopHex: UInt32
    let skyMidHex: UInt32
    let skyHorizonHex: UInt32
    let sandHex: UInt32
    let wetSandHex: UInt32
    let seaHex: UInt32
    let sunHex: UInt32
    let accentHex: UInt32
    let sunDirection: SIMD3<Float>
    let isNight: Bool
}

struct BikeSpec: Identifiable, Hashable {
    let id: String
    let name: String
    let blurb: String
    let frame: BikeFrameStyle
    let tyreRadius: Float
    let extras: [BikeExtra]
    /// Base stats 0...100 before upgrades
    let speed: Float
    let agility: Float
    let weight: Float
    /// Cost in Points to unlock (0 = starter bike)
    let price: Int

    func effectiveSpeed(upgrades: BikeUpgrades) -> Float {
        min(100, speed + Float(upgrades.engine - 1) * 5.5)
    }

    func effectiveAgility(upgrades: BikeUpgrades) -> Float {
        min(100, agility + Float(upgrades.handling - 1) * 5.5)
    }

    func effectiveWeight(upgrades: BikeUpgrades) -> Float {
        min(100, weight + Float(upgrades.frame - 1) * 6.0)
    }
}

struct BikePaint: Identifiable, Hashable {
    let id: String
    let name: String
    let bodyHex: UInt32
    let trimHex: UInt32
    let suitHex: UInt32
    let helmetHex: UInt32
}

struct RivalSpec: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let bodyHex: UInt32
    let trimHex: UInt32
    let suitHex: UInt32
    let helmetHex: UInt32
    let bikeIndex: Int
    let pace: Float
    let temper: Float
}

enum Medal: String, Codable, Comparable {
    case none
    case bronze
    case silver
    case gold

    private var order: Int {
        switch self {
        case .none: return 0
        case .bronze: return 1
        case .silver: return 2
        case .gold: return 3
        }
    }

    static func < (lhs: Medal, rhs: Medal) -> Bool {
        lhs.order < rhs.order
    }

    static func from(rank: Int, washedOut: Bool) -> Medal {
        guard !washedOut else { return .none }
        switch rank {
        case 1: return .gold
        case 2: return .silver
        case 3: return .bronze
        default: return .none
        }
    }

    var label: String {
        switch self {
        case .gold: return "Gold"
        case .silver: return "Silver"
        case .bronze: return "Bronze"
        case .none: return ""
        }
    }

    var color: Color {
        switch self {
        case .gold: return Color(hex: 0xFFC53D)
        case .silver: return Color(hex: 0xDCE5EE)
        case .bronze: return Color(hex: 0xE08B55)
        case .none: return .clear
        }
    }
}

enum GameCatalog {
    static let tracks: [RaceTrack] = [
        RaceTrack(
            id: "flats",
            name: "Shipwreck Flats",
            subtitle: "2.1 km • Golden Sandbar",
            blurb: "Wide sunlit sandbar, turquoise surf, and stranded wooden hulls.",
            difficultyLabel: "Easy",
            theme: .ships,
            length: 2100,
            seed: 11,
            halfWidth: 9.2,
            bend: 26,
            spacing: 45,
            tideSpeed: 22.4,
            rivalPaceBonus: 0.8,
            lightText: false,
            skyTopHex: 0x0B64A0,
            skyMidHex: 0x26A8CF,
            skyHorizonHex: 0xFBD28B,
            sandHex: 0xFFFFFF,
            wetSandHex: 0x8F5B28,
            seaHex: 0x006F8C,
            sunHex: 0xFFE5B4,
            accentHex: 0xFF5A3C,
            sunDirection: SIMD3<Float>(-0.5, 0.7, -0.5),
            isNight: false
        ),
        RaceTrack(
            id: "kelp",
            name: "Kelp Woods",
            subtitle: "2.2 km • Emerald Lagoon",
            blurb: "Weave past towering sea-kelp pillars along a winding green strait.",
            difficultyLabel: "Medium",
            theme: .kelp,
            length: 2200,
            seed: 23,
            halfWidth: 8.6,
            bend: 34,
            spacing: 40,
            tideSpeed: 23.4,
            rivalPaceBonus: 1.5,
            lightText: true,
            skyTopHex: 0x073E44,
            skyMidHex: 0x1D8A7B,
            skyHorizonHex: 0xB8E4A8,
            sandHex: 0xD8D298,
            wetSandHex: 0x676B38,
            seaHex: 0x0B5D5A,
            sunHex: 0xFFF0B8,
            accentHex: 0x2AD4B2,
            sunDirection: SIMD3<Float>(0.45, 0.75, -0.45),
            isNight: false
        ),
        RaceTrack(
            id: "rust",
            name: "Rust Harbor",
            subtitle: "2.3 km • Sunset Wreckage",
            blurb: "Carve through old steel hulls and buoys under a blazing coral sunset.",
            difficultyLabel: "Medium",
            theme: .rust,
            length: 2300,
            seed: 37,
            halfWidth: 8.3,
            bend: 36,
            spacing: 37,
            tideSpeed: 24.0,
            rivalPaceBonus: 2.1,
            lightText: true,
            skyTopHex: 0x4A1E4E,
            skyMidHex: 0xD96552,
            skyHorizonHex: 0xFFB86B,
            sandHex: 0xE6A078,
            wetSandHex: 0x824328,
            seaHex: 0x3D2E5E,
            sunHex: 0xFFB469,
            accentHex: 0xFF9F43,
            sunDirection: SIMD3<Float>(0.55, 0.35, -0.7),
            isNight: false
        ),
        RaceTrack(
            id: "storm",
            name: "Storm Pier",
            subtitle: "2.3 km • High-Speed Squall",
            blurb: "Blast past creaking timber pilings with a fast storm surge at your heels.",
            difficultyLabel: "Hard",
            theme: .pier,
            length: 2350,
            seed: 51,
            halfWidth: 7.8,
            bend: 26,
            spacing: 34,
            tideSpeed: 24.7,
            rivalPaceBonus: 2.6,
            lightText: true,
            skyTopHex: 0x0F1C36,
            skyMidHex: 0x365273,
            skyHorizonHex: 0x99B2C2,
            sandHex: 0xAEB9C4,
            wetSandHex: 0x4D5B69,
            seaHex: 0x163A54,
            sunHex: 0xD8E8FF,
            accentHex: 0x38BDF8,
            sunDirection: SIMD3<Float>(-0.4, 0.8, -0.35),
            isNight: false
        ),
        RaceTrack(
            id: "reef",
            name: "Glow Reef",
            subtitle: "2.5 km • Twilight Biolume",
            blurb: "Night dash past glowing coral reefs with bioluminescent seafoam.",
            difficultyLabel: "Expert",
            theme: .reef,
            length: 2500,
            seed: 68,
            halfWidth: 7.7,
            bend: 40,
            spacing: 32,
            tideSpeed: 25.0,
            rivalPaceBonus: 2.8,
            lightText: true,
            skyTopHex: 0x070B28,
            skyMidHex: 0x26286E,
            skyHorizonHex: 0xD96B98,
            sandHex: 0x8C7EC2,
            wetSandHex: 0x39315C,
            seaHex: 0x111E5C,
            sunHex: 0xFFB0D0,
            accentHex: 0x00F5D4,
            sunDirection: SIMD3<Float>(-0.5, 0.45, -0.65),
            isNight: true
        )
    ]

    static let bikes: [BikeSpec] = [
        BikeSpec(
            id: "skiff",
            name: "Skiff",
            blurb: "Light and nimble starter bike. Easy to dodge, quick off the line.",
            frame: .swoop,
            tyreRadius: 0.34,
            extras: [],
            speed: 52,
            agility: 76,
            weight: 38,
            price: 0
        ),
        BikeSpec(
            id: "crab",
            name: "Crab",
            blurb: "Darts across wet sand faster than anything else. Built for tight weaves.",
            frame: .scrambler,
            tyreRadius: 0.36,
            extras: [.guardBar],
            speed: 48,
            agility: 92,
            weight: 48,
            price: 600
        ),
        BikeSpec(
            id: "barge",
            name: "Barge",
            blurb: "Heavy coastal bruiser. Sends rivals flying and shrugs off shoves.",
            frame: .scrambler,
            tyreRadius: 0.40,
            extras: [.boxes, .guardBar],
            speed: 58,
            agility: 54,
            weight: 90,
            price: 1100
        ),
        BikeSpec(
            id: "heron",
            name: "Heron",
            blurb: "Tall windscreen, twin pipes, balanced speed and control everywhere.",
            frame: .swoop,
            tyreRadius: 0.35,
            extras: [.screen, .pipes],
            speed: 70,
            agility: 72,
            weight: 60,
            price: 1750
        ),
        BikeSpec(
            id: "pike",
            name: "Pike",
            blurb: "Long, low coastal dragster with blistering straight-line pace.",
            frame: .long,
            tyreRadius: 0.35,
            extras: [.pipes],
            speed: 86,
            agility: 58,
            weight: 64,
            price: 2600
        ),
        BikeSpec(
            id: "gale",
            name: "Gale",
            blurb: "Apex sandbar prototype. Dominates both curves and tide sprints.",
            frame: .long,
            tyreRadius: 0.37,
            extras: [.screen, .pipes],
            speed: 94,
            agility: 82,
            weight: 74,
            price: 3800
        )
    ]

    static let paints: [BikePaint] = [
        BikePaint(id: "coral", name: "Coral", bodyHex: 0xFF5A3C, trimHex: 0xFFF3E2, suitHex: 0x16323A, helmetHex: 0xFFF3E2),
        BikePaint(id: "violet", name: "Violet", bodyHex: 0x7A5CFF, trimHex: 0xF0EAFF, suitHex: 0x1B1D36, helmetHex: 0xFFF3E2),
        BikePaint(id: "sun", name: "Sun Yellow", bodyHex: 0xFFC53D, trimHex: 0xFFF7E5, suitHex: 0x1F2937, helmetHex: 0xFFFFFF),
        BikePaint(id: "shell", name: "Shell White", bodyHex: 0xF8FAFC, trimHex: 0xFF5A3C, suitHex: 0x16323A, helmetHex: 0xFF5A3C),
        BikePaint(id: "deep", name: "Deep Water", bodyHex: 0x0F5E66, trimHex: 0xFFC53D, suitHex: 0x11202A, helmetHex: 0xFFC53D)
    ]

    static let rivals: [RivalSpec] = [
        RivalSpec(name: "Pip", bodyHex: 0xFFFFFF, trimHex: 0xFF5A3C, suitHex: 0x3A4760, helmetHex: 0xFF5A3C, bikeIndex: 0, pace: 26.8, temper: 0.20),
        RivalSpec(name: "Otto", bodyHex: 0x9AD06B, trimHex: 0xFFF3E2, suitHex: 0x3B3553, helmetHex: 0xFFF3E2, bikeIndex: 2, pace: 27.5, temper: 0.78),
        RivalSpec(name: "Wren", bodyHex: 0xFF9CC0, trimHex: 0xFFF3E2, suitHex: 0x274C6B, helmetHex: 0x274C6B, bikeIndex: 1, pace: 28.2, temper: 0.35),
        RivalSpec(name: "Bas", bodyHex: 0xFFC53D, trimHex: 0xFFF3E2, suitHex: 0x274C43, helmetHex: 0x1B2B34, bikeIndex: 2, pace: 28.8, temper: 0.92),
        RivalSpec(name: "Mika", bodyHex: 0x18B6A4, trimHex: 0xFFF3E2, suitHex: 0x442C3A, helmetHex: 0xFF8F70, bikeIndex: 3, pace: 29.3, temper: 0.50),
        RivalSpec(name: "Juno", bodyHex: 0x7A5CFF, trimHex: 0xF0EAFF, suitHex: 0x2A2348, helmetHex: 0xFFD166, bikeIndex: 0, pace: 29.8, temper: 0.88),
        RivalSpec(name: "Sol", bodyHex: 0x2C6FD6, trimHex: 0xFFD166, suitHex: 0x2B2F38, helmetHex: 0xFFFFFF, bikeIndex: 4, pace: 30.2, temper: 0.62)
    ]

    static let riderCount = rivals.count + 1

    static func track(id: String) -> RaceTrack {
        tracks.first(where: { $0.id == id }) ?? tracks[0]
    }

    static func bike(id: String) -> BikeSpec {
        bikes.first(where: { $0.id == id }) ?? bikes[0]
    }

    static func paint(id: String) -> BikePaint {
        paints.first(where: { $0.id == id }) ?? paints[0]
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
