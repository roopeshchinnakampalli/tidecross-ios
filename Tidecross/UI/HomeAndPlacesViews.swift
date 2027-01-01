import SwiftUI

// MARK: - Option A "Arcade Pop" Polished UI Kit

/// Crisp glossy 3D beveled arcade button style with unified deep-navy border, top glass sheen, and tactile lip.
struct ArcadeBevelButtonStyle: ButtonStyle {
    var topColor: Color
    var bottomColor: Color
    var lipColor: Color
    var borderColor: Color = Color(hex: 0x0E1F38)
    var cornerRadius: CGFloat = 18
    var lipHeight: CGFloat = 4.5

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(lipColor)
                        .offset(y: pressed ? 1 : lipHeight)

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [topColor, bottomColor],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    // Subtle glossy top rim highlight
                    RoundedRectangle(cornerRadius: max(4, cornerRadius - 2.5), style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.white.opacity(0.38), .white.opacity(0.0)],
                                startPoint: .top,
                                endPoint: UnitPoint(x: 0.5, y: 0.48)
                            )
                        )
                        .padding(2.5)

                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(borderColor, lineWidth: 2)
                }
            )
            .offset(y: pressed ? lipHeight - 1 : 0)
            .scaleEffect(pressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.16, dampingFraction: 0.7), value: pressed)
    }
}

/// Clean translucent dark-navy arcade stat pill with subtle edge stroke.
struct ArcadeStatPill<Content: View>: View {
    var borderColor: Color = .white.opacity(0.35)
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(spacing: 6) {
            content()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(hex: 0x0B1E38).opacity(0.76), in: Capsule())
        .overlay(Capsule().stroke(borderColor, lineWidth: 1.5))
        .shadow(color: .black.opacity(0.22), radius: 5, y: 2)
    }
}

/// Crisp circular glossy arcade icon button.
struct ArcadeCircleButton: View {
    let icon: String
    let accessibilityLabel: String
    var topColor: Color = Color(hex: 0x38BDF8)
    var bottomColor: Color = Color(hex: 0x0284C7)
    var lipColor: Color = Color(hex: 0x075985)
    var size: CGFloat = 42
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.42, weight: .black))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.3), radius: 1, y: 1.5)
                .frame(width: size, height: size)
        }
        .buttonStyle(
            ArcadeBevelButtonStyle(
                topColor: topColor,
                bottomColor: bottomColor,
                lipColor: lipColor,
                cornerRadius: size * 0.5,
                lipHeight: 3.5
            )
        )
        .accessibilityLabel(accessibilityLabel)
    }
}

/// Bold outlined arcade display text (clean crisp outline, zero jagged artifacts).
struct OutlinedArcadeText: View {
    let text: String
    let fontSize: CGFloat
    var fillTop: Color = Color(hex: 0xFFF8B8)
    var fillBottom: Color = Color(hex: 0xFFAE19)
    var outlineColor: Color = Color(hex: 0x0E2240)
    var strokeWidth: CGFloat = 2.0

    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { idx in
                let angle = Double(idx) * (.pi / 4.0)
                Text(text)
                    .font(.system(size: fontSize, weight: .black, design: .rounded))
                    .italic()
                    .foregroundStyle(outlineColor)
                    .offset(x: cos(angle) * strokeWidth, y: sin(angle) * strokeWidth)
            }
            Text(text)
                .font(.system(size: fontSize, weight: .black, design: .rounded))
                .italic()
                .foregroundStyle(outlineColor.opacity(0.85))
                .offset(y: strokeWidth + 1.5)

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

/// Custom vector wave crest backing the TIDECROSS home emblem.
private struct WaveEmblemArc: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        p.move(to: CGPoint(x: w * 0.04, y: h * 0.78))
        p.addQuadCurve(to: CGPoint(x: w * 0.50, y: h * 0.64), control: CGPoint(x: w * 0.28, y: h * 0.98))
        p.addQuadCurve(to: CGPoint(x: w * 0.94, y: h * 0.28), control: CGPoint(x: w * 0.78, y: h * 0.52))
        p.addQuadCurve(to: CGPoint(x: w * 0.76, y: h * 0.14), control: CGPoint(x: w * 0.90, y: h * 0.06))
        p.addQuadCurve(to: CGPoint(x: w * 0.84, y: h * 0.34), control: CGPoint(x: w * 0.84, y: h * 0.24))
        p.addQuadCurve(to: CGPoint(x: w * 0.48, y: h * 0.82), control: CGPoint(x: w * 0.70, y: h * 0.72))
        p.addQuadCurve(to: CGPoint(x: w * 0.04, y: h * 0.78), control: CGPoint(x: w * 0.22, y: h * 0.96))
        p.closeSubpath()
        return p
    }
}

// MARK: - Polished Portrait-First Home Screen

struct HomeOverlayView: View {
    @Bindable var vm: GameViewModel
    let isPortrait: Bool

    private var track: RaceTrack { vm.store.selectedTrack }
    private var bestRecord: TrackRecord? { vm.store.record(for: track.id) }

    var body: some View {
        VStack(spacing: 0) {
            // Minimal, clean top bar (Rider Level + Golden Stars + Medals left, Settings right)
            HStack(spacing: 8) {
                ArcadeStatPill(borderColor: Color(hex: 0x38BDF8).opacity(0.8)) {
                    Text("LV.\(vm.store.riderLevel)")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: 0x7DD3FC))
                        .lineLimit(1)
                }

                ArcadeStatPill(borderColor: Color(hex: 0xFACC15).opacity(0.85)) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 13, weight: .black))
                        .foregroundStyle(Color(hex: 0xFFE45E))
                    Text("\(vm.store.profile.points.formatted())")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                ArcadeStatPill(borderColor: Color(hex: 0x5EEAD4).opacity(0.75)) {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 12, weight: .black))
                        .foregroundStyle(Color(hex: 0xFACC15))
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
                    topColor: Color(hex: 0x475569),
                    bottomColor: Color(hex: 0x1E293B),
                    lipColor: Color(hex: 0x0F172A),
                    size: 40
                ) {
                    vm.audio.play(.tap)
                    vm.showSettings = true
                }
            }
            .padding(.top, isPortrait ? 6 : 2)

            // Crisp Arcade Pop TIDECROSS Logo Emblem with vector wave swoosh
            ZStack {
                WaveEmblemArc()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x67E8F9), Color(hex: 0x0284C7)],
                            startPoint: .topTrailing,
                            endPoint: .bottomLeading
                        )
                    )
                    .overlay(WaveEmblemArc().stroke(Color(hex: 0x0E2240), lineWidth: 2))
                    .frame(width: isPortrait ? 280 : 230, height: isPortrait ? 72 : 56)
                    .offset(y: 10)
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 3)

                OutlinedArcadeText(
                    text: "TIDECROSS",
                    fontSize: isPortrait ? 48 : 38,
                    fillTop: Color(hex: 0xFFFAD1),
                    fillBottom: Color(hex: 0xFFA21A),
                    strokeWidth: 2.5
                )
            }
            .padding(.top, isPortrait ? 14 : 2)

            // Wide-open central 3D showcase of hero motorbike, golden sandbar, palm cliffs & lighthouse
            Spacer()

            // Bottom stack: sleek Track Strip cleanly anchored right above the Arcade Pop Action Dock
            VStack(spacing: 12) {
                Button {
                    vm.openTracks()
                } label: {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color(hex: track.accentHex))
                            .frame(width: 9, height: 9)
                        Text(track.name.uppercased())
                            .font(.system(size: 13, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("• \(track.subtitle)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.78))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Spacer(minLength: 4)
                        if let rec = bestRecord, rec.medal != .none {
                            Image(systemName: "medal.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(rec.medal.color)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(Color(hex: 0x7DD3FC))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color(hex: 0x0B1E38).opacity(0.78), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(.white.opacity(0.28), lineWidth: 1.5)
                    )
                }
                .buttonStyle(.plain)

                if isPortrait {
                    portraitBottomDock
                } else {
                    landscapeBottomDock
                }
            }
            .padding(.bottom, 6)
        }
        .padding(.horizontal, isPortrait ? 18 : 26)
        .padding(.vertical, isPortrait ? 14 : 10)
    }

    private var portraitBottomDock: some View {
        VStack(spacing: 10) {
            // Hero full-width juicy lime-green PLAY! button
            Button {
                vm.startRace()
            } label: {
                HStack(spacing: 10) {
                    Text("PLAY")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .italic()
                        .tracking(1.0)
                    Image(systemName: "play.fill")
                        .font(.system(size: 20, weight: .black))
                        .foregroundStyle(Color(hex: 0xFEF08A))
                }
                .foregroundStyle(.white)
                .shadow(color: Color(hex: 0x14532D), radius: 1, y: 2)
                .frame(maxWidth: .infinity)
                .frame(height: 60)
            }
            .buttonStyle(
                ArcadeBevelButtonStyle(
                    topColor: Color(hex: 0x7FE32A),
                    bottomColor: Color(hex: 0x1FA62C),
                    lipColor: Color(hex: 0x11631A),
                    borderColor: Color(hex: 0xFEF08A),
                    cornerRadius: 20,
                    lipHeight: 6
                )
            )

            // Clean symmetrical 3-button Arcade Pop utility row: GARAGE | TRACKS | RANKS
            HStack(spacing: 10) {
                Button { vm.openGarage() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "wrench.and.screwdriver.fill")
                            .font(.system(size: 14, weight: .black))
                        Text("GARAGE")
                            .font(.system(size: 13, weight: .black, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.28), radius: 1, y: 1.5)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                }
                .buttonStyle(
                    ArcadeBevelButtonStyle(
                        topColor: Color(hex: 0x38BDF8),
                        bottomColor: Color(hex: 0x0284C7),
                        lipColor: Color(hex: 0x075985),
                        cornerRadius: 15,
                        lipHeight: 4.5
                    )
                )
                .overlay(alignment: .topTrailing) {
                    if vm.store.hasAffordableUpgradeOrBike {
                        Text("UPGRADE!")
                            .font(.system(size: 8.5, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(Color(hex: 0xEF4444), in: Capsule())
                            .overlay(Capsule().stroke(.white, lineWidth: 1.2))
                            .offset(x: 4, y: -8)
                    }
                }

                Button { vm.openTracks() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "flag.checkered")
                            .font(.system(size: 14, weight: .black))
                        Text("TRACKS")
                            .font(.system(size: 13, weight: .black, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(Color(hex: 0x261502))
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                }
                .buttonStyle(
                    ArcadeBevelButtonStyle(
                        topColor: Color(hex: 0xFFE45E),
                        bottomColor: Color(hex: 0xF59E0B),
                        lipColor: Color(hex: 0xB45309),
                        cornerRadius: 15,
                        lipHeight: 4.5
                    )
                )

                Button { vm.gameCenter.openDashboard() } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 13, weight: .black))
                            .foregroundStyle(Color(hex: 0xFEF08A))
                        Text("RANKS")
                            .font(.system(size: 13, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .shadow(color: .black.opacity(0.28), radius: 1, y: 1.5)
                    .frame(width: 96, height: 46)
                }
                .buttonStyle(
                    ArcadeBevelButtonStyle(
                        topColor: Color(hex: 0xA855F7),
                        bottomColor: Color(hex: 0x7E22CE),
                        lipColor: Color(hex: 0x4C1D95),
                        cornerRadius: 15,
                        lipHeight: 4.5
                    )
                )
            }
        }
    }

    private var landscapeBottomDock: some View {
        HStack(spacing: 10) {
            Button { vm.openGarage() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "wrench.and.screwdriver.fill").font(.system(size: 14, weight: .black))
                    Text("GARAGE").font(.system(size: 13, weight: .black, design: .rounded)).lineLimit(1)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .frame(height: 50)
            }
            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x38BDF8), bottomColor: Color(hex: 0x0284C7), lipColor: Color(hex: 0x075985), cornerRadius: 15, lipHeight: 4.5))

            Button { vm.openTracks() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "flag.checkered").font(.system(size: 14, weight: .black))
                    Text("TRACKS").font(.system(size: 13, weight: .black, design: .rounded)).lineLimit(1)
                }
                .foregroundStyle(Color(hex: 0x261502))
                .padding(.horizontal, 18)
                .frame(height: 50)
            }
            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0xFFE45E), bottomColor: Color(hex: 0xF59E0B), lipColor: Color(hex: 0xB45309), cornerRadius: 15, lipHeight: 4.5))

            Button { vm.gameCenter.openDashboard() } label: {
                HStack(spacing: 5) {
                    Image(systemName: "trophy.fill").font(.system(size: 13, weight: .black)).foregroundStyle(Color(hex: 0xFEF08A))
                    Text("RANKS").font(.system(size: 13, weight: .black, design: .rounded)).foregroundStyle(.white).lineLimit(1)
                }
                .padding(.horizontal, 16)
                .frame(height: 50)
            }
            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0xA855F7), bottomColor: Color(hex: 0x7E22CE), lipColor: Color(hex: 0x4C1D95), cornerRadius: 15, lipHeight: 4.5))

            Spacer()

            Button { vm.startRace() } label: {
                HStack(spacing: 8) {
                    Text("PLAY").font(.system(size: 24, weight: .black, design: .rounded)).italic()
                    Image(systemName: "play.fill").font(.system(size: 18, weight: .black)).foregroundStyle(Color(hex: 0xFEF08A))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 36)
                .frame(height: 54)
            }
            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x7FE32A), bottomColor: Color(hex: 0x1FA62C), lipColor: Color(hex: 0x11631A), borderColor: Color(hex: 0xFEF08A), cornerRadius: 18, lipHeight: 5))
        }
    }
}

// MARK: - Polished 5-Track Picker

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
                    size: 40
                ) {
                    vm.goHome()
                }

                OutlinedArcadeText(text: "TRACKS", fontSize: 28, strokeWidth: 2.0)

                Spacer()

                ArcadeStatPill(borderColor: Color(hex: 0xFACC15).opacity(0.8)) {
                    Image(systemName: "medal.fill").foregroundStyle(Color(hex: 0xFACC15))
                    Text("\(vm.store.medalCount)/\(GameCatalog.tracks.count)")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                }
            }

            if isPortrait {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 12) {
                        ForEach(Array(GameCatalog.tracks.enumerated()), id: \.element.id) { idx, track in
                            TrackCard(
                                index: idx + 1,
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
                        ForEach(Array(GameCatalog.tracks.enumerated()), id: \.element.id) { idx, track in
                            TrackCard(
                                index: idx + 1,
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
                colors: [Color(hex: 0x0A2442).opacity(0.88), Color(hex: 0x07182E).opacity(0.95)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        )
    }
}

private struct TrackCard: View {
    let index: Int
    let track: RaceTrack
    let record: TrackRecord?
    let isSelected: Bool
    let compact: Bool
    let onSelect: () -> Void
    let onRideNow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    colors: [Color(hex: track.skyTopHex), Color(hex: track.skyMidHex), Color(hex: track.sandHex)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: compact ? 86 : 74)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(alignment: .bottomLeading) {
                    HStack(spacing: 6) {
                        Text(String(format: "0%d", index))
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(Color(hex: 0x0E2240))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color(hex: 0xFEF08A), in: Capsule())
                        Text(track.subtitle)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    .padding(8)
                }
                .overlay(alignment: .topTrailing) {
                    Text(track.difficultyLabel.uppercased())
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color(hex: track.accentHex), in: Capsule())
                        .padding(8)
                }
            }

            HStack {
                Text(track.name.uppercased())
                    .font(.system(size: 17, weight: .black, design: .rounded))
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
                }
            }

            Text(record.map { "Best: \(GameViewModel.ordinal($0.bestRank)) • \(GameViewModel.formatTime($0.bestTime)) • \($0.bestPoints) pts" } ?? track.blurb)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(record != nil ? Color(hex: 0x5EEAD4) : .white.opacity(0.76))
                .lineLimit(2)

            HStack(spacing: 10) {
                Button(action: onSelect) {
                    Text(isSelected ? "SELECTED" : "SELECT")
                        .font(.system(size: 12.5, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                }
                .buttonStyle(
                    ArcadeBevelButtonStyle(
                        topColor: isSelected ? Color(hex: 0x38BDF8) : Color(hex: 0x475569),
                        bottomColor: isSelected ? Color(hex: 0x0284C7) : Color(hex: 0x1E293B),
                        lipColor: Color(hex: 0x0F172A),
                        cornerRadius: 12,
                        lipHeight: 3.5
                    )
                )

                Button(action: onRideNow) {
                    HStack(spacing: 5) {
                        Text("RACE")
                            .font(.system(size: 13.5, weight: .black, design: .rounded))
                            .italic()
                        Image(systemName: "play.fill")
                            .font(.system(size: 10, weight: .black))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                }
                .buttonStyle(
                    ArcadeBevelButtonStyle(
                        topColor: Color(hex: 0x7FE32A),
                        bottomColor: Color(hex: 0x1FA62C),
                        lipColor: Color(hex: 0x11631A),
                        cornerRadius: 12,
                        lipHeight: 3.5
                    )
                )
            }
            .padding(.bottom, 2)
        }
        .padding(13)
        .frame(width: compact ? 270 : nil)
        .frame(maxWidth: compact ? 270 : .infinity)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(hex: 0x112949).opacity(0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(isSelected ? Color(hex: 0xFACC15) : .white.opacity(0.22), lineWidth: isSelected ? 2.5 : 1.5)
        )
    }
}
