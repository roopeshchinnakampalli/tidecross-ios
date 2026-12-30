import SwiftUI

// MARK: - Option A "Arcade Pop" Reusable UI Kit

/// Glossy 3D beveled arcade button style with crisp dark-navy outline, top sheen, and chunky tactile lip.
struct ArcadeBevelButtonStyle: ButtonStyle {
    var topColor: Color
    var bottomColor: Color
    var lipColor: Color
    var borderColor: Color = Color(hex: 0x10213A)
    var cornerRadius: CGFloat = 18
    var lipHeight: CGFloat = 5

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .background(
                ZStack {
                    // Chunky 3D bottom lip
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(lipColor)
                        .offset(y: pressed ? 1 : lipHeight)

                    // Main vibrant gradient face
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [topColor, bottomColor],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    // Crisp glossy upper specular shine
                    RoundedRectangle(cornerRadius: cornerRadius - 3, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.42), .white.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .padding(3)

                    // Crisp dark-navy arcade border
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(borderColor, lineWidth: 2.5)
                }
            )
            .offset(y: pressed ? lipHeight - 1 : 0)
            .scaleEffect(pressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.18, dampingFraction: 0.65), value: pressed)
    }
}

/// Compact glossy arcade top-bar pill (zero text wrapping, high-contrast gold rim).
struct ArcadeStatPill<Content: View>: View {
    var borderColor: Color = Color(hex: 0xF5C249)
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(spacing: 6) {
            content()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x163256).opacity(0.92), Color(hex: 0x0C1C33).opacity(0.95)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .overlay(Capsule().stroke(borderColor, lineWidth: 2))
        .shadow(color: .black.opacity(0.28), radius: 5, y: 3)
    }
}

/// Circular glossy arcade icon button (Settings, Back, Pause).
struct ArcadeCircleButton: View {
    let icon: String
    let accessibilityLabel: String
    var topColor: Color = Color(hex: 0x3B82F6)
    var bottomColor: Color = Color(hex: 0x1D4ED8)
    var lipColor: Color = Color(hex: 0x102A6B)
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.42, weight: .black))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.35), radius: 1, y: 1.5)
                .frame(width: size, height: size)
        }
        .buttonStyle(
            ArcadeBevelButtonStyle(
                topColor: topColor,
                bottomColor: bottomColor,
                lipColor: lipColor,
                cornerRadius: size * 0.5,
                lipHeight: 4
            )
        )
        .accessibilityLabel(accessibilityLabel)
    }
}

/// Crisp Arcade Pop outlined title text with warm drop shadow.
struct OutlinedArcadeText: View {
    let text: String
    let fontSize: CGFloat
    var fillTop: Color = Color(hex: 0xFFF4A3)
    var fillBottom: Color = Color(hex: 0xFFB703)
    var outlineColor: Color = Color(hex: 0x122645)

    var body: some View {
        ZStack {
            // Crisp dark outer stroke approximation using offset layers
            ForEach(0..<8, id: \.self) { idx in
                let angle = Double(idx) * (.pi / 4.0)
                Text(text)
                    .font(.system(size: fontSize, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(outlineColor)
                    .offset(x: cos(angle) * 2.4, y: sin(angle) * 2.4)
            }
            // Chunky drop depth
            Text(text)
                .font(.system(size: fontSize, weight: .black, design: .rounded))
                .italic()
                .foregroundStyle(outlineColor)
                .offset(y: 4)

            // Glossy gradient fill
            Text(text)
                .font(.system(size: fontSize, weight: .black, design: .rounded))
                .italic()
                .foregroundStyle(
                    LinearGradient(
                        colors: [fillTop, fillBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}

// MARK: - Option A Portrait-First Home Screen

struct HomeOverlayView: View {
    @Bindable var vm: GameViewModel
    let isPortrait: Bool

    private var track: RaceTrack { vm.store.selectedTrack }
    private var bestRecord: TrackRecord? { vm.store.record(for: track.id) }

    var body: some View {
        VStack(spacing: 0) {
            // TOP ARCADE STATUS BAR (compact, single-line, zero squishing!)
            HStack(spacing: 10) {
                ArcadeStatPill(borderColor: Color(hex: 0x38F2E6)) {
                    Image(systemName: "diamond.fill")
                        .font(.system(size: 14, weight: .black))
                        .foregroundStyle(Color(hex: 0x38F2E6))
                    Text("\(vm.store.profile.points.formatted())")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                ArcadeStatPill(borderColor: Color(hex: 0xFFC53D)) {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 13, weight: .black))
                        .foregroundStyle(Color(hex: 0xFFC53D))
                    Text("\(vm.store.medalCount)/\(GameCatalog.tracks.count)")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                Spacer()

                ArcadeCircleButton(
                    icon: "gearshape.fill",
                    accessibilityLabel: "Settings",
                    topColor: Color(hex: 0x64748B),
                    bottomColor: Color(hex: 0x334155),
                    lipColor: Color(hex: 0x1E293B),
                    size: 42
                ) {
                    vm.audio.play(.tap)
                    vm.showSettings = true
                }
            }
            .padding(.top, isPortrait ? 8 : 4)

            // BOLD ARCADE POP TIDECROSS EMBLEM + ACTIVE TRACK RIBBON
            VStack(spacing: 6) {
                ZStack {
                    // Turquoise splash crest behind wordmark
                    HStack(spacing: 4) {
                        Image(systemName: "water.waves")
                            .font(.system(size: isPortrait ? 24 : 20, weight: .black))
                            .foregroundStyle(Color(hex: 0x22F5FF))
                            .shadow(color: Color(hex: 0x0C4A6E), radius: 2, y: 2)
                        Spacer()
                        Image(systemName: "sparkles")
                            .font(.system(size: isPortrait ? 22 : 18, weight: .black))
                            .foregroundStyle(Color(hex: 0xFFF3B0))
                            .shadow(color: Color(hex: 0x0C4A6E), radius: 2, y: 2)
                    }
                    .frame(maxWidth: isPortrait ? 290 : 260)
                    .offset(y: -16)

                    OutlinedArcadeText(
                        text: "TIDECROSS",
                        fontSize: isPortrait ? 46 : 38,
                        fillTop: Color(hex: 0xFFF7AE),
                        fillBottom: Color(hex: 0xFFA41B)
                    )
                }

                // Tappable sunny coastal track ribbon
                Button {
                    vm.openTracks()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 13, weight: .black))
                            .foregroundStyle(Color(hex: 0xFFD93D))
                        Text("\(track.name.uppercased()) • \(track.subtitle.uppercased())")
                            .font(.system(size: 12, weight: .black, design: .rounded))
                            .tracking(0.6)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        if let rec = bestRecord, rec.medal != .none {
                            Image(systemName: "medal.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(rec.medal.color)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(Color(hex: 0x7DD3FC))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(Color(hex: 0x0E3A5D).opacity(0.86))
                    )
                    .overlay(Capsule().stroke(Color(hex: 0x67E8F9), lineWidth: 1.8))
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, isPortrait ? 10 : 2)

            // OPEN HERO 3D VIEWPORT — Hero bike on sunlit golden sandbar with cliffs & lighthouse!
            Spacer()

            // BOTTOM ARCADE POP ACTION DOCK (Option A iconic vibrant beveled buttons!)
            if isPortrait {
                portraitBottomDock
            } else {
                landscapeBottomDock
            }
        }
        .padding(.horizontal, isPortrait ? 18 : 26)
        .padding(.vertical, isPortrait ? 16 : 12)
    }

    private var portraitBottomDock: some View {
        HStack(alignment: .bottom, spacing: 10) {
            // Left: Vibrant Blue GARAGE card button
            Button {
                vm.openGarage()
            } label: {
                VStack(spacing: 4) {
                    Image(systemName: "bicycle")
                        .font(.system(size: 24, weight: .black))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.3), radius: 1, y: 2)
                    Text("GARAGE")
                        .font(.system(size: 12, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(width: 82, height: 78)
            }
            .buttonStyle(
                ArcadeBevelButtonStyle(
                    topColor: Color(hex: 0x38BDF8),
                    bottomColor: Color(hex: 0x0284C7),
                    lipColor: Color(hex: 0x075985),
                    cornerRadius: 20,
                    lipHeight: 6
                )
            )

            // Center: HUGE Juicy Lime-Green PLAY! button with golden border
            Button {
                vm.startRace()
            } label: {
                VStack(spacing: 2) {
                    HStack(spacing: 6) {
                        Text("PLAY!")
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .italic()
                            .foregroundStyle(.white)
                            .shadow(color: Color(hex: 0x14532D), radius: 1, y: 2.5)
                            .lineLimit(1)
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.system(size: 24, weight: .black))
                            .foregroundStyle(Color(hex: 0xFEF08A))
                            .shadow(color: Color(hex: 0x14532D), radius: 1, y: 2)
                    }
                    Text("\(vm.store.equippedBike.name.uppercased()) READY")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(Color(hex: 0xECFCCB))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 82)
            }
            .buttonStyle(
                ArcadeBevelButtonStyle(
                    topColor: Color(hex: 0x84E12C),
                    bottomColor: Color(hex: 0x22A82E),
                    lipColor: Color(hex: 0x146B1E),
                    borderColor: Color(hex: 0xFACC15),
                    cornerRadius: 22,
                    lipHeight: 7
                )
            )

            // Right: Stacked Golden TRACKS + Purple RANKS buttons
            VStack(spacing: 8) {
                Button {
                    vm.openTracks()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "flag.checkered")
                            .font(.system(size: 13, weight: .black))
                        Text("TRACKS")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .foregroundStyle(Color(hex: 0x291802))
                    .frame(width: 90, height: 37)
                }
                .buttonStyle(
                    ArcadeBevelButtonStyle(
                        topColor: Color(hex: 0xFFE45E),
                        bottomColor: Color(hex: 0xF59E0B),
                        lipColor: Color(hex: 0xB45309),
                        cornerRadius: 14,
                        lipHeight: 4
                    )
                )

                Button {
                    vm.gameCenter.openDashboard()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 12, weight: .black))
                            .foregroundStyle(Color(hex: 0xFDE047))
                        Text("RANKS")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(width: 90, height: 37)
                }
                .buttonStyle(
                    ArcadeBevelButtonStyle(
                        topColor: Color(hex: 0xC084FC),
                        bottomColor: Color(hex: 0x7E22CE),
                        lipColor: Color(hex: 0x4C1D95),
                        cornerRadius: 14,
                        lipHeight: 4
                    )
                )
            }
        }
        .padding(.bottom, 6)
    }

    private var landscapeBottomDock: some View {
        HStack(spacing: 12) {
            Button { vm.openGarage() } label: {
                HStack(spacing: 7) {
                    Image(systemName: "bicycle").font(.system(size: 16, weight: .black))
                    Text("GARAGE").font(.system(size: 14, weight: .black, design: .rounded)).lineLimit(1)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .frame(height: 52)
            }
            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x38BDF8), bottomColor: Color(hex: 0x0284C7), lipColor: Color(hex: 0x075985), cornerRadius: 16, lipHeight: 5))

            Button { vm.openTracks() } label: {
                HStack(spacing: 7) {
                    Image(systemName: "flag.checkered").font(.system(size: 15, weight: .black))
                    Text("TRACKS (5)").font(.system(size: 14, weight: .black, design: .rounded)).lineLimit(1)
                }
                .foregroundStyle(Color(hex: 0x291802))
                .padding(.horizontal, 18)
                .frame(height: 52)
            }
            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0xFFE45E), bottomColor: Color(hex: 0xF59E0B), lipColor: Color(hex: 0xB45309), cornerRadius: 16, lipHeight: 5))

            Button { vm.gameCenter.openDashboard() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "trophy.fill").font(.system(size: 14, weight: .black)).foregroundStyle(Color(hex: 0xFDE047))
                    Text("RANKS").font(.system(size: 14, weight: .black, design: .rounded)).foregroundStyle(.white).lineLimit(1)
                }
                .padding(.horizontal, 16)
                .frame(height: 52)
            }
            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0xC084FC), bottomColor: Color(hex: 0x7E22CE), lipColor: Color(hex: 0x4C1D95), cornerRadius: 16, lipHeight: 5))

            Spacer()

            Button { vm.startRace() } label: {
                HStack(spacing: 8) {
                    Text("PLAY!")
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 22, weight: .black))
                        .foregroundStyle(Color(hex: 0xFEF08A))
                }
                .padding(.horizontal, 34)
                .frame(height: 56)
            }
            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x84E12C), bottomColor: Color(hex: 0x22A82E), lipColor: Color(hex: 0x146B1E), borderColor: Color(hex: 0xFACC15), cornerRadius: 18, lipHeight: 6))
        }
        .padding(.bottom, 4)
    }
}

// MARK: - Option A 5-Track Picker (Portrait Vertical Scroll & Landscape Horizontal Scroll)

struct TrackPickerView: View {
    @Bindable var vm: GameViewModel
    let isPortrait: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ArcadeCircleButton(
                    icon: "chevron.left",
                    accessibilityLabel: "Back",
                    topColor: Color(hex: 0x38BDF8),
                    bottomColor: Color(hex: 0x0284C7),
                    lipColor: Color(hex: 0x075985),
                    size: 42
                ) {
                    vm.goHome()
                }

                VStack(alignment: .leading, spacing: 1) {
                    OutlinedArcadeText(text: "TRACKS", fontSize: 26)
                    Text("5 Coastal Sandbars • Collect Gems & Win Medals")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Spacer()

                ArcadeStatPill(borderColor: Color(hex: 0xFFC53D)) {
                    Image(systemName: "medal.fill")
                        .foregroundStyle(Color(hex: 0xFFC53D))
                    Text("\(vm.store.medalCount)/\(GameCatalog.tracks.count)")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                }
            }

            if isPortrait {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 14) {
                        ForEach(GameCatalog.tracks) { track in
                            TrackCard(
                                track: track,
                                record: vm.store.record(for: track.id),
                                isSelected: vm.store.selectedTrack.id == track.id,
                                compact: false
                            ) {
                                vm.selectTrack(track)
                            } onRideNow: {
                                vm.startRace(on: track)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    .padding(.bottom, 16)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(GameCatalog.tracks) { track in
                            TrackCard(
                                track: track,
                                record: vm.store.record(for: track.id),
                                isSelected: vm.store.selectedTrack.id == track.id,
                                compact: true
                            ) {
                                vm.selectTrack(track)
                            } onRideNow: {
                                vm.startRace(on: track)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .padding(.horizontal, isPortrait ? 18 : 24)
        .padding(.top, 14)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x0A2540).opacity(0.84), Color(hex: 0x071A2F).opacity(0.92)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
    }
}

private struct TrackCard: View {
    let track: RaceTrack
    let record: TrackRecord?
    let isSelected: Bool
    let compact: Bool
    let onSelect: () -> Void
    let onRideNow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Vivid coastal horizon banner
            ZStack(alignment: .topTrailing) {
                LinearGradient(
                    colors: [Color(hex: track.skyTopHex), Color(hex: track.skyMidHex), Color(hex: track.sandHex)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: compact ? 92 : 84)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(alignment: .bottomLeading) {
                    HStack(spacing: 6) {
                        Image(systemName: "flag.checkered")
                        Text(track.subtitle)
                            .lineLimit(1)
                    }
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color(hex: 0x0B1E36).opacity(0.75), in: Capsule())
                    .padding(8)
                }

                Text(track.difficultyLabel.uppercased())
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color(hex: track.accentHex), in: Capsule())
                    .overlay(Capsule().stroke(Color(hex: 0x10213A), lineWidth: 1.5))
                    .padding(8)
            }

            HStack {
                Text(track.name.uppercased())
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                if let rec = record, rec.medal != .none {
                    HStack(spacing: 4) {
                        Image(systemName: "medal.fill")
                        Text(rec.medal.label)
                            .font(.system(size: 11, weight: .black, design: .rounded))
                    }
                    .foregroundStyle(rec.medal.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.black.opacity(0.3), in: Capsule())
                }
            }

            Text(track.blurb)
                .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.84))
                .lineLimit(2)

            if let rec = record {
                Text("Best: \(GameViewModel.ordinal(rec.bestRank)) • \(GameViewModel.formatTime(rec.bestTime)) • \(rec.bestPoints) pts")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(hex: 0x5EEAD4))
                    .lineLimit(1)
            } else {
                Text("Finish Top 3 to earn a Coastal Medal!")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(hex: 0xFDE047).opacity(0.9))
                    .lineLimit(1)
            }

            HStack(spacing: 10) {
                Button(action: onSelect) {
                    Text(isSelected ? "SELECTED" : "SELECT")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                }
                .buttonStyle(
                    ArcadeBevelButtonStyle(
                        topColor: isSelected ? Color(hex: 0x38BDF8) : Color(hex: 0x475569),
                        bottomColor: isSelected ? Color(hex: 0x0284C7) : Color(hex: 0x1E293B),
                        lipColor: Color(hex: 0x0F172A),
                        cornerRadius: 13,
                        lipHeight: 4
                    )
                )

                Button(action: onRideNow) {
                    HStack(spacing: 5) {
                        Text("RIDE!")
                            .font(.system(size: 14, weight: .black, design: .rounded))
                            .italic()
                        Image(systemName: "play.fill")
                            .font(.system(size: 11, weight: .black))
                    }
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                }
                .buttonStyle(
                    ArcadeBevelButtonStyle(
                        topColor: Color(hex: 0x84E12C),
                        bottomColor: Color(hex: 0x22A82E),
                        lipColor: Color(hex: 0x146B1E),
                        cornerRadius: 13,
                        lipHeight: 4
                    )
                )
            }
            .padding(.bottom, 2)
        }
        .padding(14)
        .frame(width: compact ? 275 : nil)
        .frame(maxWidth: compact ? 275 : .infinity)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x17375E), Color(hex: 0x0D213B)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(isSelected ? Color(hex: 0xFACC15) : Color(hex: 0x38BDF8).opacity(0.45), lineWidth: isSelected ? 3 : 2)
        )
        .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
    }
}
