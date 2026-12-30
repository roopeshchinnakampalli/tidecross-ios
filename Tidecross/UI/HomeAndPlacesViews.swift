import SwiftUI

struct HomeOverlayView: View {
    @Bindable var vm: GameViewModel

    private var track: RaceTrack { vm.store.selectedTrack }
    private var bestRecord: TrackRecord? { vm.store.record(for: track.id) }

    var body: some View {
        VStack {
            // Top bar: Bold TIDECROSS wordmark left, frosted Liquid Glass pills right
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text("TIDECROSS")
                            .font(.system(size: 36, weight: .black, design: .rounded))
                            .italic()
                            .tracking(1.2)
                            .foregroundStyle(track.lightText ? Color.white : Color(hex: 0x0C4A54))
                            .shadow(color: .black.opacity(track.lightText ? 0.35 : 0.08), radius: 8, y: 2)

                        Image(systemName: "water.waves")
                            .font(.system(size: 24, weight: .bold))
                            .foregroundStyle(track.lightText ? Color(hex: 0x5EEAD4) : Color(hex: 0x0F766E))
                    }

                    Text("SANDBAR MOTO RACING")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .tracking(2.2)
                        .foregroundStyle(track.lightText ? Color.white.opacity(0.82) : Color(hex: 0x0C4A54).opacity(0.75))
                }

                Spacer()

                HStack(spacing: 10) {
                    // Points & Gems balance pill
                    HStack(spacing: 6) {
                        Image(systemName: "diamond.fill")
                            .foregroundStyle(Color(hex: 0x38F2E6))
                        Text("\(vm.store.profile.points.formatted())")
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.35), lineWidth: 1))

                    GlassNavButton(title: "Garage", icon: "wrench.and.screwdriver.fill") {
                        vm.openGarage()
                    }

                    GlassNavButton(title: "Tracks", icon: "map.fill") {
                        vm.openTracks()
                    }

                    GlassIconButton(icon: "trophy.fill", accessibilityLabel: "Game Center Leaderboards") {
                        vm.gameCenter.openDashboard()
                    }

                    GlassIconButton(icon: "gearshape.fill", accessibilityLabel: "Settings") {
                        vm.audio.play(.tap)
                        vm.showSettings = true
                    }
                }
            }

            Spacer()

            // Bottom bar: Vibrant Coral RIDE button + Active Track info pill
            HStack(alignment: .bottom, spacing: 14) {
                Button {
                    vm.startRace()
                } label: {
                    HStack(spacing: 10) {
                        Text("RIDE")
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .tracking(1.2)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 18, weight: .black))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 34)
                    .padding(.vertical, 16)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: 0xFF6B4A), Color(hex: 0xF24429)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: Capsule()
                    )
                    .shadow(color: Color(hex: 0xFF5A3C).opacity(0.45), radius: 14, y: 6)
                }
                .buttonStyle(.plain)

                Button {
                    vm.openTracks()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "mappin.and.ellipse")
                            .foregroundStyle(Color(hex: 0xFF5A3C))
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(track.name)
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                if let rec = bestRecord, rec.medal != .none {
                                    Image(systemName: "medal.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(rec.medal.color)
                                }
                            }
                            if let rec = bestRecord {
                                Text("Best: \(GameViewModel.ordinal(rec.bestRank)) • \(GameViewModel.formatTime(rec.bestTime)) • \(rec.bestPoints) pts")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .opacity(0.85)
                            } else {
                                Text("\(track.subtitle) • Collect gems & beat the tide")
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .opacity(0.85)
                            }
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.32), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Spacer()
            }
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 20)
    }
}

struct TrackPickerView: View {
    @Bindable var vm: GameViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                GlassIconButton(icon: "chevron.left", accessibilityLabel: "Back") {
                    vm.goHome()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("CHOOSE YOUR TRACK")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Text("5 Coastal Sandbars • Collect Sea Gems & Earn Lighthouse Medals")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.78))
                }
                Spacer()
                HStack(spacing: 6) {
                    Image(systemName: "medal.fill")
                        .foregroundStyle(Color(hex: 0xFFC53D))
                    Text("\(vm.store.medalCount)/\(GameCatalog.tracks.count)")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.ultraThinMaterial, in: Capsule())
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    ForEach(GameCatalog.tracks) { track in
                        TrackCard(
                            track: track,
                            record: vm.store.record(for: track.id),
                            isSelected: vm.store.selectedTrack.id == track.id
                        ) {
                            vm.selectTrack(track)
                        } onRideNow: {
                            vm.startRace(on: track)
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            Spacer()
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 20)
        .background(.black.opacity(0.42))
    }
}

private struct TrackCard: View {
    let track: RaceTrack
    let record: TrackRecord?
    let isSelected: Bool
    let onSelect: () -> Void
    let onRideNow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Coastal horizon preview swatch
            ZStack(alignment: .topTrailing) {
                LinearGradient(
                    colors: [Color(hex: track.skyTopHex), Color(hex: track.skyMidHex), Color(hex: track.sandHex)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 112)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(alignment: .bottomLeading) {
                    HStack(spacing: 6) {
                        Image(systemName: "flag.checkered")
                        Text(track.subtitle)
                    }
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.black.opacity(0.35), in: Capsule())
                    .padding(10)
                }

                Text(track.difficultyLabel.uppercased())
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color(hex: track.accentHex), in: Capsule())
                    .padding(10)
            }

            HStack {
                Text(track.name)
                    .font(.system(size: 19, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                if let rec = record, rec.medal != .none {
                    HStack(spacing: 4) {
                        Image(systemName: "medal.fill")
                        Text(rec.medal.label)
                            .font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(rec.medal.color)
                }
            }

            Text(track.blurb)
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.82))
                .lineLimit(2)

            if let rec = record {
                Text("Best: \(GameViewModel.ordinal(rec.bestRank)) • \(GameViewModel.formatTime(rec.bestTime)) • \(rec.bestPoints) pts")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: 0x5EEAD4))
            } else {
                Text("No record yet — finish Top 3 for a Medal")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.6))
            }

            Spacer(minLength: 4)

            HStack(spacing: 8) {
                Button(action: onSelect) {
                    Text(isSelected ? "Selected" : "Select")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(.white.opacity(isSelected ? 0.25 : 0.14), in: Capsule())
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button(action: onRideNow) {
                    Text("Ride")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                        .background(Color(hex: 0xFF5A3C), in: Capsule())
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(width: 268, height: 295)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(isSelected ? Color(hex: 0xFF5A3C) : .white.opacity(0.28), lineWidth: isSelected ? 2.5 : 1)
        )
    }
}

struct GlassNavButton: View {
    let title: String
    let icon: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .bold))
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 15)
            .padding(.vertical, 9)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.32), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct GlassIconButton: View {
    let icon: String
    let accessibilityLabel: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.32), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}
