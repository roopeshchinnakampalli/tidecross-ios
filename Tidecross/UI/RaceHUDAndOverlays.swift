import SwiftUI

struct RaceHUDView: View {
    @Bindable var vm: GameViewModel

    @State private var thumbOffset: CGSize = .zero
    @State private var thumbHeld = false
    @State private var shovePressed = false

    private var h: HUDState { vm.hud }

    var body: some View {
        ZStack {
            // Subtle edge wash tint when caught by the tide
            if h.washedOut {
                Color(hex: 0x0EA5A8).opacity(0.38)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            VStack(spacing: 0) {
                // TOP HUD BAR — ultra clean, keeping center highway 100% open
                HStack(alignment: .top, spacing: 12) {
                    // Top-left: Rank + Live Gems & Points
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Image(systemName: "chart.bar.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color(hex: 0xFFC53D))
                            Text("\(GameViewModel.ordinal(h.rank))")
                                .font(.system(size: 20, weight: .black, design: .rounded))
                                .monospacedDigit()
                            Text("/ \(h.totalRiders)")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .opacity(0.75)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.32), lineWidth: 1))

                        HStack(spacing: 10) {
                            HStack(spacing: 4) {
                                Image(systemName: "diamond.fill")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Color(hex: 0x38F2E6))
                                Text("\(h.gems)")
                                    .font(.system(size: 13, weight: .black, design: .rounded))
                                    .monospacedDigit()
                            }
                            Text("+\(h.livePoints) pts")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(Color(hex: 0xFFC53D))
                            if h.gemCombo >= 3 {
                                Text("x\(h.gemCombo)")
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                    .foregroundStyle(Color(hex: 0x0B1020))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color(hex: 0x38F2E6), in: Capsule())
                            }
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(.ultraThinMaterial, in: Capsule())
                    }

                    Spacer()

                    // Top-center: Slim Tide Progress Bar matching our approved design
                    VStack(spacing: 4) {
                        HStack(spacing: 10) {
                            Image(systemName: "water.waves")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(h.tideNear ? Color(hex: 0xFF5A3C) : Color(hex: 0x38F2E6))

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(.white.opacity(0.24))
                                        .frame(height: 6)

                                    // Chasing tide fill
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [Color(hex: 0x0EA5A8), Color(hex: 0x38F2E6)],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: max(6, geo.size.width * h.tideProgress), height: 6)

                                    // Player coral dot
                                    Circle()
                                        .fill(Color(hex: 0xFF5A3C))
                                        .frame(width: 13, height: 13)
                                        .overlay(Circle().stroke(.white, lineWidth: 2))
                                        .offset(x: max(0, min(geo.size.width - 13, geo.size.width * h.progress - 6.5)))
                                }
                                .frame(maxHeight: .infinity)
                            }
                            .frame(width: 185, height: 16)

                            Image(systemName: "building.columns.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(
                            Capsule().stroke(h.tideNear ? Color(hex: 0xFF5A3C) : .white.opacity(0.32), lineWidth: h.tideNear ? 2 : 1)
                        )

                        Text(h.tideNear ? "Tide right behind you!" : "Tide \(h.tideSeconds)s behind")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(h.tideNear ? Color(hex: 0xFFD166) : .white.opacity(0.9))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(.black.opacity(0.35), in: Capsule())

                        if let warn = h.rivalWarning {
                            Text(warn.uppercased())
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 3)
                                .background(Color(hex: 0xFF5A3C), in: Capsule())
                        }
                    }

                    Spacer()

                    // Top-right: Pause button + compact non-blocking corner event feed
                    VStack(alignment: .trailing, spacing: 6) {
                        HStack(spacing: 8) {
                            Text("\(h.speedKmh) KM/H")
                                .font(.system(size: 12, weight: .black, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(.ultraThinMaterial, in: Capsule())

                            GlassIconButton(icon: "pause.fill", accessibilityLabel: "Pause") {
                                vm.togglePause()
                            }
                        }

                        // Peripheral corner callouts (NEVER over the center highway!)
                        VStack(alignment: .trailing, spacing: 4) {
                            ForEach(vm.callouts) { callout in
                                Text(callout.text)
                                    .font(.system(size: 12, weight: .black, design: .rounded))
                                    .italic()
                                    .foregroundStyle(callout.tint)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(.black.opacity(0.62), in: Capsule())
                                    .overlay(Capsule().stroke(callout.tint.opacity(0.6), lineWidth: 1))
                            }
                        }
                    }
                }

                Spacer()

                // BOTTOM CONTROLS — Simultaneous Left-Thumb Steering + Right-Thumb SHOVE & SURGE
                HStack(alignment: .bottom) {
                    if vm.store.profile.steeringMode == .thumbDrag {
                        thumbSteeringPad
                    } else {
                        tapSteeringButtons
                    }

                    Spacer()

                    HStack(spacing: 16) {
                        shoveButton
                        surgeButton
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 16)

            // 3 - 2 - 1 - RIDE! Countdown tucked in upper sky (only while stationary at start)
            if let countdown = h.countdownText {
                VStack {
                    Text(countdown)
                        .font(.system(size: countdown.count > 1 ? 52 : 68, weight: .black, design: .rounded))
                        .italic()
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.45), radius: 12, y: 4)
                        .padding(.top, 92)
                    Spacer()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private var thumbSteeringPad: some View {
        let reach: CGFloat = 46
        return ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 118, height: 118)
                .overlay(Circle().stroke(.white.opacity(thumbHeld ? 0.65 : 0.32), lineWidth: 1.5))

            // Subtle directional chevrons matching approved mockup
            HStack {
                Image(systemName: "chevron.left")
                Spacer()
                Image(systemName: "chevron.right")
            }
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white.opacity(0.45))
            .padding(.horizontal, 12)
            .frame(width: 118)

            Circle()
                .fill(.white.opacity(thumbHeld ? 0.85 : 0.55))
                .frame(width: 48, height: 48)
                .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
                .offset(thumbOffset)
        }
        .frame(width: 146, height: 146)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { val in
                    thumbHeld = true
                    let dx = max(-reach, min(reach, val.translation.width))
                    let dy = max(0, min(reach, val.translation.height))
                    thumbOffset = CGSize(width: dx, height: dy)
                    vm.steerInput = Float(dx / reach)
                    vm.brakeInput = Float(max(0, (dy / reach - 0.42) / 0.58))
                }
                .onEnded { _ in
                    thumbHeld = false
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) {
                        thumbOffset = .zero
                    }
                    vm.steerInput = 0
                    vm.brakeInput = 0
                }
        )
    }

    private var tapSteeringButtons: some View {
        HStack(spacing: 14) {
            tapSteerPad(icon: "chevron.left", dir: -1)
            tapSteerPad(icon: "chevron.right", dir: 1)
        }
    }

    private func tapSteerPad(icon: String, dir: Float) -> some View {
        Image(systemName: icon)
            .font(.system(size: 26, weight: .black))
            .foregroundStyle(.white)
            .frame(width: 74, height: 74)
            .background(.ultraThinMaterial, in: Circle())
            .overlay(Circle().stroke(.white.opacity(0.35), lineWidth: 1.5))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in vm.steerInput = dir }
                    .onEnded { _ in if vm.steerInput == dir { vm.steerInput = 0 } }
            )
    }

    private var shoveButton: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 82, height: 82)
            Circle()
                .stroke(
                    h.shoveReady ? Color(hex: 0xFF5A3C) : .white.opacity(0.28),
                    lineWidth: h.shoveReady ? 4 : 2
                )
                .frame(width: 82, height: 82)
                .shadow(color: h.shoveReady ? Color(hex: 0xFF5A3C).opacity(0.65) : .clear, radius: 10)

            VStack(spacing: 2) {
                Image(systemName: h.shoveSide < 0 ? "arrow.left" : "arrow.right")
                    .font(.system(size: 16, weight: .black))
                Text("SHOVE")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .tracking(0.6)
            }
            .foregroundStyle(h.shoveReady ? Color(hex: 0xFF8368) : .white.opacity(0.85))
        }
        .scaleEffect(shovePressed ? 0.92 : 1.0)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !shovePressed {
                        shovePressed = true
                        vm.triggerShove()
                    }
                }
                .onEnded { _ in
                    shovePressed = false
                }
        )
    }

    private var surgeButton: some View {
        ZStack {
            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 86, height: 86)

            Circle()
                .stroke(.white.opacity(0.22), lineWidth: 5)
                .frame(width: 82, height: 82)

            Circle()
                .trim(from: 0, to: CGFloat(h.surgeCharge))
                .stroke(
                    Color(hex: 0x38F2E6),
                    style: StrokeStyle(lineWidth: 5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: 82, height: 82)
                .shadow(color: h.surgeReady ? Color(hex: 0x38F2E6).opacity(0.7) : .clear, radius: 10)

            VStack(spacing: 2) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 17, weight: .black))
                Text("SURGE")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .tracking(0.6)
            }
            .foregroundStyle(h.surgeReady ? Color(hex: 0x99F6E4) : .white.opacity(0.6))
        }
        .scaleEffect(vm.surgeHeld ? 0.92 : 1.0)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in vm.surgeHeld = true }
                .onEnded { _ in vm.surgeHeld = false }
        )
    }
}

struct PauseOverlayView: View {
    @Bindable var vm: GameViewModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("PAUSED")
                    .font(.system(size: 28, weight: .black, design: .rounded))
                    .foregroundStyle(.white)

                VStack(spacing: 10) {
                    Button { vm.togglePause() } label: {
                        Text("Keep Riding")
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Color(hex: 0xFF5A3C), in: Capsule())
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)

                    Button { vm.startRace() } label: {
                        Text("Restart Race")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(.white.opacity(0.16), in: Capsule())
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)

                    Button { vm.goHome() } label: {
                        Text("Leave Race")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(.white.opacity(0.10), in: Capsule())
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(24)
            .frame(width: 300)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(.white.opacity(0.32), lineWidth: 1))
        }
    }
}

struct FinishOverlayView: View {
    @Bindable var vm: GameViewModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.50).ignoresSafeArea()
            if let summary = vm.lastSummary {
                VStack(spacing: 14) {
                    // Header: Placement & Medal
                    HStack(spacing: 12) {
                        if summary.medal != .none {
                            Image(systemName: "medal.fill")
                                .font(.system(size: 34))
                                .foregroundStyle(summary.medal.color)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(summary.washedOut ? "WASHED OUT" : "\(GameViewModel.ordinal(summary.rank).uppercased()) PLACE")
                                .font(.system(size: 30, weight: .black, design: .rounded))
                                .foregroundStyle(summary.washedOut ? Color(hex: 0xFF6B6B) : .white)
                            Text(
                                summary.washedOut
                                    ? "The tide caught you at \(Int(summary.distanceCovered)) m"
                                    : (summary.isNewBest ? "New personal best on \(summary.track.name)!" : "Beat the tide by \(String(format: "%.1f", summary.tideLeadSeconds))s")
                            )
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.82))
                        }
                        Spacer()
                    }

                    // Breakdown Card
                    VStack(spacing: 7) {
                        if !summary.washedOut {
                            summaryRow("Finish Time", GameViewModel.formatTime(summary.finishTime))
                            summaryRow("Placement Purse", "+\(summary.placementPoints) pts", accent: Color(hex: 0x5EEAD4))
                        }
                        summaryRow("Sea Gems Collected", "\(summary.gemsCollected)  (+\(summary.gemPoints) pts)", accent: Color(hex: 0x38F2E6))
                        summaryRow("Knockdowns & Close Calls", "\(summary.knocks) KO • \(summary.closeCalls) Near  (+\(summary.bonusPoints) pts)", accent: Color(hex: 0xFFC53D))
                        Divider().overlay(.white.opacity(0.2))
                        HStack {
                            Text("TOTAL POINTS EARNED")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                            Spacer()
                            Text("+\(summary.totalPointsEarned) PTS")
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundStyle(Color(hex: 0xFFC53D))
                        }
                    }
                    .padding(14)
                    .background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    // Action Buttons
                    HStack(spacing: 10) {
                        Button {
                            if !summary.washedOut && summary.rank <= 3 {
                                vm.startNextTrack()
                            } else {
                                vm.startRace()
                            }
                        } label: {
                            Text(!summary.washedOut && summary.rank <= 3 ? "Next Track" : "Try Again")
                                .font(.system(size: 15, weight: .black, design: .rounded))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(Color(hex: 0xFF5A3C), in: Capsule())
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)

                        Button { vm.openGarage() } label: {
                            Text("Upgrade Bike")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .background(.white.opacity(0.18), in: Capsule())
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)

                        Button { vm.goHome() } label: {
                            Text("Home")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .padding(.horizontal, 18)
                                .padding(.vertical, 13)
                                .background(.white.opacity(0.12), in: Capsule())
                                .foregroundStyle(.white.opacity(0.9))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(22)
                .frame(width: 440)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(.white.opacity(0.32), lineWidth: 1))
            }
        }
    }

    private func summaryRow(_ label: String, _ value: String, accent: Color = .white) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.78))
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(accent)
        }
    }
}
