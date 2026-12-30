import SwiftUI

/// Custom crisp vector impact-clash icon for SHOVE (replaces silly pointing finger!).
private struct ShoveClashIcon: View {
    let flipLeft: Bool

    var body: some View {
        ZStack {
            Image(systemName: "bolt.horizontal.fill")
                .font(.system(size: 22, weight: .black))
                .rotationEffect(.degrees(flipLeft ? 180 : 0))
                .offset(x: flipLeft ? -2 : 2)
            Image(systemName: "sparkle")
                .font(.system(size: 13, weight: .black))
                .foregroundStyle(Color(hex: 0xFEF08A))
                .offset(x: flipLeft ? -13 : 13, y: -8)
        }
    }
}

struct RaceHUDView: View {
    @Bindable var vm: GameViewModel
    let isPortrait: Bool

    @State private var dragActive = false
    @State private var dragSteerNormalized: CGFloat = 0
    @State private var shovePressed = false
    @State private var showSteerHint = true

    private var h: HUDState { vm.hud }

    var body: some View {
        ZStack {
            // Subtle edge wash tint when caught by the returning tide
            if h.washedOut {
                Color(hex: 0x06B6D4).opacity(0.40)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            // FULL-SCREEN INVISIBLE THUMB-DRAG STEERING (like Mario Kart Tour / Subway Surfers — ZERO ugly slider box!)
            if vm.store.profile.steeringMode == .thumbDrag {
                Color.clear
                    .contentShape(Rectangle())
                    .ignoresSafeArea()
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { val in
                                dragActive = true
                                if showSteerHint { showSteerHint = false }
                                let maxSwipe: CGFloat = isPortrait ? 84 : 96
                                let normX = max(-1, min(1, val.translation.width / maxSwipe))
                                dragSteerNormalized = normX
                                vm.steerInput = Float(normX)
                                let pullDown = max(0, (val.translation.height - 44) / 70)
                                vm.brakeInput = Float(min(1, pullDown))
                            }
                            .onEnded { _ in
                                dragActive = false
                                dragSteerNormalized = 0
                                vm.steerInput = 0
                                vm.brakeInput = 0
                            }
                    )
            }

            VStack(spacing: 0) {
                // ULTRA-CLEAN SINGLE-STRIP TOP HUD (zero 4-row pill clutter!)
                HStack(alignment: .top, spacing: 10) {
                    // Top-left: Clean frameless outlined Rank + compact Gem pill
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            OutlinedArcadeText(
                                text: GameViewModel.ordinal(h.rank),
                                fontSize: isPortrait ? 30 : 28,
                                fillTop: Color(hex: 0xFFFAD1),
                                fillBottom: Color(hex: 0xFFA41B),
                                strokeWidth: 1.8
                            )
                            Text("/\(h.totalRiders)")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundStyle(.white.opacity(0.9))
                                .shadow(color: Color(hex: 0x0E2240), radius: 2, y: 1)
                        }

                        HStack(spacing: 5) {
                            Image(systemName: "diamond.fill")
                                .font(.system(size: 12, weight: .black))
                                .foregroundStyle(Color(hex: 0x22F5FF))
                            Text("\(h.gems)")
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                            if h.gemCombo >= 3 {
                                Text("x\(h.gemCombo)")
                                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                                    .foregroundStyle(Color(hex: 0x0B1526))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color(hex: 0x22F5FF), in: Capsule())
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color(hex: 0x0B1E38).opacity(0.65), in: Capsule())
                    }

                    Spacer(minLength: 4)

                    // Top-center: Sleek slim Tide-to-Finish Progress Bar (with real Checkered Flag!)
                    VStack(spacing: 3) {
                        HStack(spacing: 6) {
                            Image(systemName: "water.waves")
                                .font(.system(size: 12, weight: .black))
                                .foregroundStyle(h.tideNear ? Color(hex: 0xFF5A3C) : Color(hex: 0x22F5FF))

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(.white.opacity(0.28))
                                        .frame(height: 6)

                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [Color(hex: 0x06B6D4), Color(hex: 0x22F5FF)],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: max(6, geo.size.width * h.tideProgress), height: 6)

                                    Circle()
                                        .fill(Color(hex: 0xFF5A3C))
                                        .frame(width: 13, height: 13)
                                        .overlay(Circle().stroke(.white, lineWidth: 2))
                                        .shadow(color: .black.opacity(0.35), radius: 2)
                                        .offset(x: max(0, min(geo.size.width - 13, geo.size.width * h.progress - 6.5)))
                                }
                                .frame(maxHeight: .infinity)
                            }
                            .frame(width: isPortrait ? 112 : 185, height: 15)

                            Image(systemName: "flag.checkered")
                                .font(.system(size: 12, weight: .black))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(hex: 0x0B1E38).opacity(0.68), in: Capsule())
                        .overlay(
                            Capsule().stroke(h.tideNear ? Color(hex: 0xFF5A3C) : .white.opacity(0.25), lineWidth: h.tideNear ? 2 : 1)
                        )

                        // Minimal single status line (only warns prominently when tide or rival is right on you)
                        if let warn = h.rivalWarning {
                            Text(warn.uppercased())
                                .font(.system(size: 10.5, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(Color(hex: 0xEF4444), in: Capsule())
                                .shadow(color: .black.opacity(0.35), radius: 3)
                        } else if h.tideNear {
                            Text("TIDE CLOSE!")
                                .font(.system(size: 10.5, weight: .black, design: .rounded))
                                .foregroundStyle(Color(hex: 0xFEF08A))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(Color(hex: 0xDC2626).opacity(0.9), in: Capsule())
                        } else {
                            Text("Tide \(h.tideSeconds)s")
                                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white.opacity(0.9))
                                .shadow(color: Color(hex: 0x0B1E38), radius: 2, y: 1)
                        }
                    }
                    .padding(.top, 4)

                    Spacer(minLength: 4)

                    // Top-right: Frameless Crisp Speedometer + Compact Pause Button + Floating Pop Callouts
                    VStack(alignment: .trailing, spacing: 6) {
                        HStack(spacing: 8) {
                            VStack(alignment: .trailing, spacing: -3) {
                                Text("\(h.speedKmh)")
                                    .font(.system(size: 24, weight: .black, design: .rounded))
                                    .italic()
                                    .monospacedDigit()
                                    .foregroundStyle(.white)
                                    .shadow(color: Color(hex: 0x0E2240), radius: 2, y: 2)
                                Text("KM/H")
                                    .font(.system(size: 9, weight: .black, design: .rounded))
                                    .foregroundStyle(Color(hex: 0xBAE6FD))
                                    .shadow(color: Color(hex: 0x0E2240), radius: 1, y: 1)
                            }

                            ArcadeCircleButton(
                                icon: "pause.fill",
                                accessibilityLabel: "Pause",
                                topColor: Color(hex: 0xFB923C),
                                bottomColor: Color(hex: 0xEA580C),
                                lipColor: Color(hex: 0x9A3412),
                                size: 38
                            ) {
                                vm.togglePause()
                            }
                        }

                        // Clean frameless outlined pop callouts (never heavy boxed pills!)
                        VStack(alignment: .trailing, spacing: 2) {
                            ForEach(vm.callouts) { callout in
                                OutlinedArcadeText(
                                    text: callout.text,
                                    fontSize: 13.5,
                                    fillTop: callout.tint,
                                    fillBottom: .white,
                                    strokeWidth: 1.4
                                )
                            }
                        }
                        .allowsHitTesting(false)
                    }
                }
                .padding(.top, isPortrait ? 6 : 2)

                Spacer()

                // BOTTOM CONTROLS — Clean & Unobstructed!
                HStack(alignment: .bottom) {
                    if vm.store.profile.steeringMode == .tapSides {
                        tapSteeringButtons
                    } else if dragActive {
                        // Subtle whisper-clean live steer feedback indicator ONLY while dragging
                        subtleSteerIndicator
                            .allowsHitTesting(false)
                    } else if showSteerHint {
                        HStack(spacing: 6) {
                            Image(systemName: "chevron.left")
                            Text("SLIDE TO STEER")
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .tracking(0.8)
                            Image(systemName: "chevron.right")
                        }
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color(hex: 0x0B1E38).opacity(0.55), in: Capsule())
                        .padding(.bottom, 16)
                        .allowsHitTesting(false)
                    }

                    Spacer()

                    HStack(spacing: 12) {
                        shoveButton
                        surgeButton
                    }
                }
                .padding(.bottom, isPortrait ? 10 : 4)
            }
            .padding(.horizontal, isPortrait ? 16 : 24)
            .padding(.vertical, 10)

            // 3 - 2 - 1 - RIDE! Arcade Pop Countdown
            if let countdown = h.countdownText {
                VStack {
                    OutlinedArcadeText(
                        text: countdown,
                        fontSize: countdown.count > 1 ? 58 : 78,
                        fillTop: Color(hex: 0xFFFAD1),
                        fillBottom: Color(hex: 0xFF6B35),
                        strokeWidth: 2.5
                    )
                    .padding(.top, isPortrait ? 132 : 82)
                    Spacer()
                }
                .allowsHitTesting(false)
            }
        }
        .onAppear {
            showSteerHint = true
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(3.0))
                withAnimation(.easeOut(duration: 0.4)) {
                    showSteerHint = false
                }
            }
        }
    }

    private var subtleSteerIndicator: some View {
        ZStack {
            Capsule()
                .fill(.white.opacity(0.24))
                .frame(width: 96, height: 6)
            Circle()
                .fill(Color(hex: 0x22F5FF))
                .frame(width: 16, height: 16)
                .overlay(Circle().stroke(.white, lineWidth: 2))
                .offset(x: dragSteerNormalized * 42)
        }
        .padding(.bottom, 26)
        .padding(.leading, 8)
    }

    private var tapSteeringButtons: some View {
        HStack(spacing: 12) {
            tapSteerPad(icon: "chevron.left", dir: -1)
            tapSteerPad(icon: "chevron.right", dir: 1)
        }
    }

    private func tapSteerPad(icon: String, dir: Float) -> some View {
        Image(systemName: icon)
            .font(.system(size: 24, weight: .black))
            .foregroundStyle(.white)
            .frame(width: 64, height: 64)
            .background(
                LinearGradient(colors: [Color(hex: 0x38BDF8), Color(hex: 0x0284C7)], startPoint: .top, endPoint: .bottom),
                in: Circle()
            )
            .overlay(Circle().stroke(Color(hex: 0x0E1F38), lineWidth: 2))
            .shadow(color: .black.opacity(0.32), radius: 5, y: 3)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in vm.steerInput = dir }
                    .onEnded { _ in if vm.steerInput == dir { vm.steerInput = 0 } }
            )
    }

    // MARK: - Crisp Compact SHOVE & SURGE Action Buttons

    private var shoveButton: some View {
        let size: CGFloat = isPortrait ? 66 : 74
        return VStack(spacing: 3) {
            ZStack {
                Circle()
                    .fill(Color(hex: 0x881337))
                    .frame(width: size, height: size)
                    .offset(y: shovePressed ? 1 : 4)

                Circle()
                    .fill(
                        LinearGradient(
                            colors: h.shoveReady
                                ? [Color(hex: 0xFF7B3D), Color(hex: 0xE11D48)]
                                : [Color(hex: 0xF43F5E).opacity(0.82), Color(hex: 0x9F1239).opacity(0.86)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: size, height: size)

                Circle()
                    .fill(LinearGradient(colors: [.white.opacity(0.38), .clear], startPoint: .top, endPoint: .center))
                    .frame(width: size - 5, height: size - 5)

                Circle()
                    .stroke(h.shoveReady ? Color(hex: 0xFEF08A) : Color(hex: 0x0E1F38), lineWidth: h.shoveReady ? 3 : 2)
                    .frame(width: size, height: size)
                    .shadow(color: h.shoveReady ? Color(hex: 0xFF5A3C).opacity(0.85) : .clear, radius: 10)

                ShoveClashIcon(flipLeft: h.shoveSide < 0)
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 1, y: 1.5)
            }
            .offset(y: shovePressed ? 3 : 0)
            .scaleEffect(shovePressed ? 0.92 : (h.shoveReady ? 1.06 : 1.0))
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

            Text("SHOVE")
                .font(.system(size: 9.5, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: Color(hex: 0x0E1F38), radius: 2, y: 1)
        }
    }

    private var surgeButton: some View {
        let size: CGFloat = isPortrait ? 74 : 82
        return VStack(spacing: 3) {
            ZStack {
                Circle()
                    .fill(Color(hex: 0x0E7490))
                    .frame(width: size, height: size)
                    .offset(y: vm.surgeHeld ? 1 : 4)

                Circle()
                    .fill(
                        LinearGradient(
                            colors: h.surgeReady
                                ? [Color(hex: 0x67E8F9), Color(hex: 0x0284C7)]
                                : [Color(hex: 0x334155).opacity(0.88), Color(hex: 0x1E293B).opacity(0.92)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: size, height: size)

                Circle()
                    .fill(LinearGradient(colors: [.white.opacity(0.4), .clear], startPoint: .top, endPoint: .center))
                    .frame(width: size - 5, height: size - 5)

                Circle()
                    .stroke(.white.opacity(0.22), lineWidth: 4.5)
                    .frame(width: size - 4, height: size - 4)

                Circle()
                    .trim(from: 0, to: CGFloat(h.surgeCharge))
                    .stroke(
                        Color(hex: 0x22F5FF),
                        style: StrokeStyle(lineWidth: 4.5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: size - 4, height: size - 4)
                    .shadow(color: h.surgeReady ? Color(hex: 0x22F5FF) : .clear, radius: 10)

                Circle()
                    .stroke(Color(hex: 0x0E1F38), lineWidth: 2)
                    .frame(width: size, height: size)

                Image(systemName: "bolt.fill")
                    .font(.system(size: 28, weight: .black))
                    .foregroundStyle(h.surgeReady ? Color(hex: 0xFEF08A) : .white.opacity(0.55))
                    .shadow(color: .black.opacity(0.35), radius: 1, y: 1.5)
            }
            .offset(y: vm.surgeHeld ? 3 : 0)
            .scaleEffect(vm.surgeHeld ? 0.92 : (h.surgeReady ? 1.05 : 1.0))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in vm.surgeHeld = true }
                    .onEnded { _ in vm.surgeHeld = false }
            )

            Text("SURGE")
                .font(.system(size: 9.5, weight: .black, design: .rounded))
                .foregroundStyle(h.surgeReady ? Color(hex: 0x67E8F9) : .white)
                .shadow(color: Color(hex: 0x0E1F38), radius: 2, y: 1)
        }
    }
}

// MARK: - Pause Overlay

struct PauseOverlayView: View {
    @Bindable var vm: GameViewModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.52).ignoresSafeArea()
            VStack(spacing: 14) {
                OutlinedArcadeText(text: "PAUSED", fontSize: 32)

                VStack(spacing: 10) {
                    Button { vm.togglePause() } label: {
                        Text("RESUME")
                            .font(.system(size: 17, weight: .black, design: .rounded))
                            .italic()
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                    }
                    .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x7FE32A), bottomColor: Color(hex: 0x1FA62C), lipColor: Color(hex: 0x11631A), borderColor: Color(hex: 0xFEF08A), cornerRadius: 15, lipHeight: 4.5))

                    Button { vm.startRace() } label: {
                        Text("RESTART")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x38BDF8), bottomColor: Color(hex: 0x0284C7), lipColor: Color(hex: 0x075985), cornerRadius: 14, lipHeight: 4))

                    Button { vm.goHome() } label: {
                        Text("HOME")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x64748B), bottomColor: Color(hex: 0x334155), lipColor: Color(hex: 0x1E293B), cornerRadius: 14, lipHeight: 4))
                }
            }
            .padding(22)
            .frame(maxWidth: 310)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(hex: 0x0E2340).opacity(0.96))
            )
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(.white.opacity(0.28), lineWidth: 2))
            .shadow(color: .black.opacity(0.45), radius: 16, y: 8)
            .padding(.horizontal, 24)
        }
    }
}

// MARK: - Finish Results Overlay

struct FinishOverlayView: View {
    @Bindable var vm: GameViewModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.56).ignoresSafeArea()
            if let summary = vm.lastSummary {
                VStack(spacing: 14) {
                    VStack(spacing: 4) {
                        if summary.medal != .none {
                            Image(systemName: "trophy.fill")
                                .font(.system(size: 38))
                                .foregroundStyle(summary.medal.color)
                                .shadow(color: summary.medal.color.opacity(0.6), radius: 8)
                        }

                        OutlinedArcadeText(
                            text: summary.washedOut ? "WASHED OUT!" : "\(GameViewModel.ordinal(summary.rank).uppercased()) PLACE!",
                            fontSize: 32,
                            fillTop: summary.washedOut ? Color(hex: 0xFCA5A5) : Color(hex: 0xFFFAD1),
                            fillBottom: summary.washedOut ? Color(hex: 0xEF4444) : Color(hex: 0xFFA21A)
                        )

                        Text(
                            summary.washedOut
                                ? "Caught by the tide at \(Int(summary.distanceCovered)) m"
                                : (summary.isNewBest ? "New Personal Best on \(summary.track.name)!" : "Beat the tide by \(String(format: "%.1f", summary.tideLeadSeconds))s")
                        )
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: 0xBAE6FD))
                        .multilineTextAlignment(.center)
                    }

                    VStack(spacing: 8) {
                        if !summary.washedOut {
                            summaryRow("Finish Time", GameViewModel.formatTime(summary.finishTime))
                            summaryRow("Placement Purse", "+\(summary.placementPoints) pts", accent: Color(hex: 0x5EEAD4))
                        }
                        summaryRow("Sea Gems", "\(summary.gemsCollected)  (+\(summary.gemPoints) pts)", accent: Color(hex: 0x22F5FF))
                        summaryRow("Shoves & Close Calls", "\(summary.knocks) KO • \(summary.closeCalls) Near  (+\(summary.bonusPoints))", accent: Color(hex: 0xFDE047))
                        Divider().overlay(.white.opacity(0.2))
                        HStack {
                            Text("TOTAL EARNED")
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                            Spacer()
                            HStack(spacing: 5) {
                                Image(systemName: "diamond.fill").foregroundStyle(Color(hex: 0x22F5FF))
                                Text("+\(summary.totalPointsEarned)")
                                    .font(.system(size: 20, weight: .black, design: .rounded))
                                    .foregroundStyle(Color(hex: 0xFDE047))
                            }
                        }
                    }
                    .padding(14)
                    .background(Color(hex: 0x091628).opacity(0.75), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    VStack(spacing: 10) {
                        Button {
                            if !summary.washedOut && summary.rank <= 3 {
                                vm.startNextTrack()
                            } else {
                                vm.startRace()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(!summary.washedOut && summary.rank <= 3 ? "NEXT TRACK" : "TRY AGAIN")
                                    .font(.system(size: 18, weight: .black, design: .rounded))
                                    .italic()
                                Image(systemName: "play.fill")
                                    .font(.system(size: 15, weight: .black))
                                    .foregroundStyle(Color(hex: 0xFEF08A))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                        }
                        .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x7FE32A), bottomColor: Color(hex: 0x1FA62C), lipColor: Color(hex: 0x11631A), borderColor: Color(hex: 0xFEF08A), cornerRadius: 16, lipHeight: 5))

                        HStack(spacing: 10) {
                            Button { vm.openGarage() } label: {
                                Text("GARAGE")
                                    .font(.system(size: 14, weight: .black, design: .rounded))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                            }
                            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x38BDF8), bottomColor: Color(hex: 0x0284C7), lipColor: Color(hex: 0x075985), cornerRadius: 14, lipHeight: 4))

                            Button { vm.goHome() } label: {
                                Text("HOME")
                                    .font(.system(size: 14, weight: .black, design: .rounded))
                                    .foregroundStyle(.white)
                                    .frame(width: 96, height: 44)
                            }
                            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x64748B), bottomColor: Color(hex: 0x334155), lipColor: Color(hex: 0x1E293B), cornerRadius: 14, lipHeight: 4))
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 360)
                .background(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(Color(hex: 0x0E2340).opacity(0.96))
                )
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Color(hex: 0xFACC15), lineWidth: 2))
                .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
                .padding(.horizontal, 18)
            }
        }
    }

    private func summaryRow(_ label: String, _ value: String, accent: Color = .white) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.8))
            Spacer()
            Text(value)
                .font(.system(size: 12.5, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(accent)
        }
    }
}
