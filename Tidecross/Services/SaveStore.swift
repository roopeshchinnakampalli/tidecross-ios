import Foundation
import Observation

enum SteeringMode: String, Codable, CaseIterable, Identifiable {
    case thumbDrag
    case tapSides

    var id: String { rawValue }

    var title: String {
        switch self {
        case .thumbDrag: return "Thumb Drag"
        case .tapSides: return "Left / Right Buttons"
        }
    }
}

struct TrackRecord: Codable, Equatable {
    var bestRank: Int
    var bestTime: Float
    var bestPoints: Int
    var medal: Medal
}

struct PlayerProfile: Codable, Equatable {
    var points: Int = 0
    var riderXP: Int = 0
    var totalGems: Int = 0
    var totalKnocks: Int = 0
    var unlockedBikeIDs: [String] = [GameCatalog.bikes[0].id]
    var equippedBikeID: String = GameCatalog.bikes[0].id
    var paintID: String = GameCatalog.paints[0].id
    var selectedTrackID: String = GameCatalog.tracks[0].id
    var bikeUpgrades: [String: BikeUpgrades] = [:]
    var trackRecords: [String: TrackRecord] = [:]
    var musicEnabled: Bool = true
    var sfxEnabled: Bool = true
    var hapticsEnabled: Bool = true
    var steeringMode: SteeringMode = .thumbDrag
    var steeringSensitivity: Double = 1.0
    var updatedAt: TimeInterval = Date().timeIntervalSince1970

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        points = try c.decodeIfPresent(Int.self, forKey: .points) ?? 0
        riderXP = try c.decodeIfPresent(Int.self, forKey: .riderXP) ?? 0
        totalGems = try c.decodeIfPresent(Int.self, forKey: .totalGems) ?? 0
        totalKnocks = try c.decodeIfPresent(Int.self, forKey: .totalKnocks) ?? 0
        unlockedBikeIDs = try c.decodeIfPresent([String].self, forKey: .unlockedBikeIDs) ?? [GameCatalog.bikes[0].id]
        equippedBikeID = try c.decodeIfPresent(String.self, forKey: .equippedBikeID) ?? GameCatalog.bikes[0].id
        paintID = try c.decodeIfPresent(String.self, forKey: .paintID) ?? GameCatalog.paints[0].id
        selectedTrackID = try c.decodeIfPresent(String.self, forKey: .selectedTrackID) ?? GameCatalog.tracks[0].id
        bikeUpgrades = try c.decodeIfPresent([String: BikeUpgrades].self, forKey: .bikeUpgrades) ?? [:]
        trackRecords = try c.decodeIfPresent([String: TrackRecord].self, forKey: .trackRecords) ?? [:]
        musicEnabled = try c.decodeIfPresent(Bool.self, forKey: .musicEnabled) ?? true
        sfxEnabled = try c.decodeIfPresent(Bool.self, forKey: .sfxEnabled) ?? true
        hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        steeringMode = try c.decodeIfPresent(SteeringMode.self, forKey: .steeringMode) ?? .thumbDrag
        steeringSensitivity = try c.decodeIfPresent(Double.self, forKey: .steeringSensitivity) ?? 1.0
        updatedAt = try c.decodeIfPresent(TimeInterval.self, forKey: .updatedAt) ?? Date().timeIntervalSince1970
    }
}

@MainActor
@Observable
final class SaveStore {
    private static let storageKey = "app.tidecross.profile.v1"

    var profile: PlayerProfile

    init() {
        self.profile = Self.loadInitialProfile()
        observeCloudChanges()
    }

    var equippedBike: BikeSpec { GameCatalog.bike(id: profile.equippedBikeID) }
    var activePaint: BikePaint { GameCatalog.paint(id: profile.paintID) }
    var selectedTrack: RaceTrack { GameCatalog.track(id: profile.selectedTrackID) }

    func upgrades(for bikeID: String) -> BikeUpgrades {
        profile.bikeUpgrades[bikeID] ?? BikeUpgrades()
    }

    func isBikeUnlocked(_ bikeID: String) -> Bool {
        profile.unlockedBikeIDs.contains(bikeID)
    }

    func record(for trackID: String) -> TrackRecord? {
        profile.trackRecords[trackID]
    }

    var medalCount: Int {
        profile.trackRecords.values.filter { $0.medal != .none }.count
    }

    var goldCount: Int {
        profile.trackRecords.values.filter { $0.medal == .gold }.count
    }

    /// Computes Rider Level, current XP within this level, and XP required to level up.
    static func levelProgress(for totalXP: Int) -> (level: Int, current: Int, needed: Int) {
        var rem = max(0, totalXP)
        var lvl = 1
        while true {
            let need = 350 + (lvl - 1) * 150
            if rem < need {
                return (lvl, rem, need)
            }
            rem -= need
            lvl += 1
        }
    }

    var riderLevel: Int { Self.levelProgress(for: profile.riderXP).level }
    var riderXPInLevel: Int { Self.levelProgress(for: profile.riderXP).current }
    var riderXPNeeded: Int { Self.levelProgress(for: profile.riderXP).needed }

    /// True whenever the player has enough points to unlock a new bike OR buy an upgrade on their equipped bike.
    var hasAffordableUpgradeOrBike: Bool {
        let pts = profile.points
        if GameCatalog.bikes.contains(where: { !isBikeUnlocked($0.id) && pts >= $0.price }) {
            return true
        }
        let eq = equippedBike
        let up = upgrades(for: eq.id)
        return UpgradeCategory.allCases.contains { cat in
            if let cost = up.nextCost(for: cat, bikeBasePrice: eq.price) {
                return pts >= cost
            }
            return false
        }
    }

    @discardableResult
    func recordRaceResult(_ summary: RaceSummary) -> (isNewBest: Bool, leveledUp: Bool, levelBonus: Int) {
        let oldLevel = riderLevel
        profile.points += summary.totalPointsEarned
        profile.riderXP += summary.xpEarned
        profile.totalGems += summary.gemsCollected
        profile.totalKnocks += summary.knocks

        let newLevel = riderLevel
        let levelsGained = max(0, newLevel - oldLevel)
        let levelBonus = levelsGained * 250
        if levelBonus > 0 {
            profile.points += levelBonus
        }

        var improved = false
        if !summary.washedOut {
            let existing = profile.trackRecords[summary.track.id]
            let betterRank = existing == nil || summary.rank < existing!.bestRank
            let sameRankFaster = existing != nil && summary.rank == existing!.bestRank && summary.finishTime < existing!.bestTime
            let betterPoints = existing == nil || summary.totalPointsEarned > existing!.bestPoints

            if betterRank || sameRankFaster || betterPoints {
                improved = betterRank || sameRankFaster
                let merged = TrackRecord(
                    bestRank: min(existing?.bestRank ?? summary.rank, summary.rank),
                    bestTime: min(existing?.bestTime ?? summary.finishTime, summary.finishTime),
                    bestPoints: max(existing?.bestPoints ?? 0, summary.totalPointsEarned),
                    medal: max(existing?.medal ?? .none, summary.medal)
                )
                profile.trackRecords[summary.track.id] = merged
            }
        }
        persist()
        return (improved, levelsGained > 0, levelBonus)
    }

    func claimBonusChest(points: Int) {
        guard points > 0 else { return }
        profile.points += points
        persist()
    }

    @discardableResult
    func buyOrEquipBike(_ bike: BikeSpec) -> Bool {
        if isBikeUnlocked(bike.id) {
            profile.equippedBikeID = bike.id
            persist()
            return true
        }
        guard profile.points >= bike.price else { return false }
        profile.points -= bike.price
        profile.unlockedBikeIDs.append(bike.id)
        profile.equippedBikeID = bike.id
        persist()
        return true
    }

    @discardableResult
    func purchaseUpgrade(bike: BikeSpec, category: UpgradeCategory) -> Bool {
        guard isBikeUnlocked(bike.id) else { return false }
        var current = upgrades(for: bike.id)
        guard let cost = current.nextCost(for: category, bikeBasePrice: bike.price), profile.points >= cost else {
            return false
        }
        profile.points -= cost
        current.increment(category)
        profile.bikeUpgrades[bike.id] = current
        persist()
        return true
    }

    func selectPaint(_ paint: BikePaint) {
        profile.paintID = paint.id
        persist()
    }

    func selectTrack(_ track: RaceTrack) {
        profile.selectedTrackID = track.id
        persist()
    }

    func resetAllProgress() {
        var fresh = PlayerProfile()
        fresh.musicEnabled = profile.musicEnabled
        fresh.sfxEnabled = profile.sfxEnabled
        fresh.hapticsEnabled = profile.hapticsEnabled
        fresh.steeringMode = profile.steeringMode
        fresh.steeringSensitivity = profile.steeringSensitivity
        profile = fresh
        persist()
    }

    func persist() {
        profile.updatedAt = Date().timeIntervalSince1970
        guard let data = try? JSONEncoder().encode(profile) else { return }
        UserDefaults.standard.set(data, forKey: Self.storageKey)
        let cloud = NSUbiquitousKeyValueStore.default
        cloud.set(data, forKey: Self.storageKey)
        cloud.synchronize()
    }

    private static func loadInitialProfile() -> PlayerProfile {
        let decoder = JSONDecoder()
        let localData = UserDefaults.standard.data(forKey: storageKey)
        let cloudData = NSUbiquitousKeyValueStore.default.data(forKey: storageKey)

        let local = localData.flatMap { try? decoder.decode(PlayerProfile.self, from: $0) }
        let cloud = cloudData.flatMap { try? decoder.decode(PlayerProfile.self, from: $0) }

        var chosen: PlayerProfile
        if let local, let cloud {
            chosen = merge(local: local, cloud: cloud)
        } else {
            chosen = cloud ?? local ?? PlayerProfile()
        }
        return sanitize(chosen)
    }

    private static func merge(local: PlayerProfile, cloud: PlayerProfile) -> PlayerProfile {
        var merged = local.updatedAt >= cloud.updatedAt ? local : cloud
        merged.points = max(local.points, cloud.points)
        merged.riderXP = max(local.riderXP, cloud.riderXP)
        merged.totalGems = max(local.totalGems, cloud.totalGems)
        merged.totalKnocks = max(local.totalKnocks, cloud.totalKnocks)
        merged.unlockedBikeIDs = Array(Set(local.unlockedBikeIDs).union(cloud.unlockedBikeIDs))

        for (bikeID, otherUp) in cloud.bikeUpgrades {
            let base = merged.bikeUpgrades[bikeID] ?? BikeUpgrades()
            merged.bikeUpgrades[bikeID] = BikeUpgrades(
                engine: max(base.engine, otherUp.engine),
                handling: max(base.handling, otherUp.handling),
                frame: max(base.frame, otherUp.frame)
            )
        }
        for (trackID, otherRec) in cloud.trackRecords {
            if let cur = merged.trackRecords[trackID] {
                merged.trackRecords[trackID] = TrackRecord(
                    bestRank: min(cur.bestRank, otherRec.bestRank),
                    bestTime: min(cur.bestTime, otherRec.bestTime),
                    bestPoints: max(cur.bestPoints, otherRec.bestPoints),
                    medal: max(cur.medal, otherRec.medal)
                )
            } else {
                merged.trackRecords[trackID] = otherRec
            }
        }
        return sanitize(merged)
    }

    private static func sanitize(_ input: PlayerProfile) -> PlayerProfile {
        var p = input
        if !p.unlockedBikeIDs.contains(GameCatalog.bikes[0].id) {
            p.unlockedBikeIDs.insert(GameCatalog.bikes[0].id, at: 0)
        }
        if !GameCatalog.bikes.contains(where: { $0.id == p.equippedBikeID }) {
            p.equippedBikeID = GameCatalog.bikes[0].id
        }
        if !GameCatalog.paints.contains(where: { $0.id == p.paintID }) {
            p.paintID = GameCatalog.paints[0].id
        }
        if !GameCatalog.tracks.contains(where: { $0.id == p.selectedTrackID }) {
            p.selectedTrackID = GameCatalog.tracks[0].id
        }
        p.points = max(0, p.points)
        p.steeringSensitivity = min(1.6, max(0.6, p.steeringSensitivity))
        return p
    }

    private func observeCloudChanges() {
        NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: NSUbiquitousKeyValueStore.default,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self,
                      let data = NSUbiquitousKeyValueStore.default.data(forKey: Self.storageKey),
                      let cloud = try? JSONDecoder().decode(PlayerProfile.self, from: data)
                else { return }
                self.profile = Self.merge(local: self.profile, cloud: cloud)
                if let encoded = try? JSONEncoder().encode(self.profile) {
                    UserDefaults.standard.set(encoded, forKey: Self.storageKey)
                }
            }
        }
    }
}
