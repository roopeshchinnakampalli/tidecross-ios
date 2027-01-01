import SwiftUI

/// Custom crisp vector impact-clash icon for SHOVE.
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
                .offset(x: flipLeft ? -14 : 14, y: -8)
        }
    }
}

// MARK: - Subway-Surfers-Inspired Live Race HUD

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
            if h.washedOut {
                Color(hex: 0x06B6D4).opacity(0.40)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            // Full-screen invisible swipe-anywhere steering (zero clunky slider box!)
            if vm.store.profile.steeringMode == .thumbDrag {
                Color.clear
                    .contentShape(Rectangle())
                    .ignoresSafeArea()
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { val in
                                dragActive = true
                                if showSteerHint { showSteerHint = false }
                                let maxSwipe: CGFloat = isPortrait ? 82 : 94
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
                // CLEAN SINGLE-ROW TOP HUD
                HStack(alignment: .top, spacing: 10) {
                    // Top-left: Outlined Rank + Gleaming Golden Star Counter & Combo Multiplier
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            OutlinedArcadeText(
                                text: GameViewModel.ordinal(h.rank),
                                fontSize: isPortrait ? 30 : 28,
                                fillTop: .white,
                                fillBottom: Color(hex: 0xE0F2FE),
                                strokeWidth: 2.0
                            )
                            Text("/\(h.totalRiders)")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundStyle(.white.opacity(0.92))
                                .shadow(color: Color(hex: 0x0E2240), radius: 2, y: 1)
                        }

                        HStack(spacing: 5) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 14, weight: .black))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [Color(hex: 0xFFF4A3), Color(hex: 0xFFA41B)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
                            Text("\(h.gems)")
                                .font(.system(size: 15, weight: .black, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                            if h.gemCombo >= 2 {
                                Text("x\(h.gemCombo)")
                                    .font(.system(size: 12, weight: .black, design: .rounded))
                                    .italic()
                                    .foregroundStyle(Color(hex: 0xFFE45E))
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color(hex: 0x0B1E38).opacity(0.76), in: Capsule())
                        .overlay(Capsule().stroke(Color(hex: 0xFACC15).opacity(0.7), lineWidth: 1.5))
                    }

                    Spacer(minLength: 4)

                    // Top-center: Sleek Tide-to-Finish bar with Checkered Flag
                    VStack(spacing: 3) {
                        HStack(spacing: 6) {
                            Image(systemName: "water.waves")
                                .font(.system(size: 12, weight: .black))
                                .foregroundStyle(h.tideNear ? Color(hex: 0xFF5A3C) : Color(hex: 0x22F5FF))

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(.white.opacity(0.28))
                                        .frame(height: 7)

                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [Color(hex: 0xEF4444), Color(hex: 0xFACC15)],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: max(6, geo.size.width * h.tideProgress), height: 7)

                                    Circle()
                                        .fill(Color(hex: 0x22F5FF))
                                        .frame(width: 14, height: 14)
                                        .overlay(Circle().stroke(.white, lineWidth: 2))
                                        .shadow(color: .black.opacity(0.35), radius: 2)
                                        .offset(x: max(0, min(geo.size.width - 14, geo.size.width * h.progress - 7)))
                                }
                                .frame(maxHeight: .infinity)
                            }
                            .frame(width: isPortrait ? 114 : 185, height: 16)

                            Image(systemName: "flag.checkered")
                                .font(.system(size: 12, weight: .black))
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(hex: 0x0B1E38).opacity(0.72), in: Capsule())
                        .overlay(
                            Capsule().stroke(h.tideNear ? Color(hex: 0xFF5A3C) : .white.opacity(0.3), lineWidth: h.tideNear ? 2 : 1.2)
                        )

                        if let warn = h.rivalWarning {
                            Text(warn.uppercased())
                                .font(.system(size: 10.5, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(Color(hex: 0xEF4444), in: Capsule())
                        } else if h.tideNear {
                            Text("TIDE CLOSE!")
                                .font(.system(size: 10.5, weight: .black, design: .rounded))
                                .foregroundStyle(Color(hex: 0xFEF08A))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2.5)
                                .background(Color(hex: 0xDC2626).opacity(0.92), in: Capsule())
                        } else {
                            Text("Tide \(h.tideSeconds)s")
                                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white.opacity(0.92))
                                .shadow(color: Color(hex: 0x0B1E38), radius: 2, y: 1)
                        }
                    }
                    .padding(.top, 3)

                    Spacer(minLength: 4)

                    // Top-right: Bold Outlined Speed + Orange Pause Circle + Frameless Star Popups
                    VStack(alignment: .trailing, spacing: 6) {
                        VStack(alignment: .trailing, spacing: -4) {
                            OutlinedArcadeText(
                                text: "\(h.speedKmh)",
                                fontSize: 26,
                                fillTop: .white,
                                fillBottom: Color(hex: 0xE0F2FE),
                                strokeWidth: 1.8
                            )
                            Text("KM/H")
                                .font(.system(size: 9.5, weight: .black, design: .rounded))
                                .foregroundStyle(Color(hex: 0xFFE45E))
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

                // BOTTOM CONTROLS — Open road left, stacked glossy rounded-square SHOVE & SURGE right!
                HStack(alignment: .bottom) {
                    if vm.store.profile.steeringMode == .tapSides {
                        tapSteeringButtons
                    } else if dragActive {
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
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color(hex: 0x0B1E38).opacity(0.58), in: Capsule())
                        .padding(.bottom, 16)
                        .allowsHitTesting(false)
                    }

                    Spacer()

                    if isPortrait {
                        VStack(spacing: 12) {
                            shoveTileButton
                            surgeTileButton
                        }
                    } else {
                        HStack(spacing: 12) {
                            shoveTileButton
                            surgeTileButton
                        }
                    }
                }
                .padding(.bottom, isPortrait ? 10 : 4)
            }
            .padding(.horizontal, isPortrait ? 16 : 24)
            .padding(.vertical, 10)

            // 3 - 2 - 1 - RIDE! Countdown
            if let countdown = h.countdownText {
                VStack {
                    OutlinedArcadeText(
                        text: countdown,
                        fontSize: countdown.count > 1 ? 58 : 80,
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
                .fill(Color(hex: 0xFFE45E))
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
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.white.opacity(0.8), lineWidth: 2))
            .shadow(color: .black.opacity(0.32), radius: 5, y: 3)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in vm.steerInput = dir }
                    .onEnded { _ in if vm.steerInput == dir { vm.steerInput = 0 } }
            )
    }

    // MARK: - Subway-Surfers-Style Stacked Rounded-Square SHOVE & SURGE Buttons

    private var shoveTileButton: some View {
        let size: CGFloat = isPortrait ? 72 : 76
        return ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(hex: 0x991B1B))
                .frame(width: size, height: size)
                .offset(y: shovePressed ? 1 : 4)

            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: h.shoveReady
                            ? [Color(hex: 0xFF7B54), Color(hex: 0xE63946)]
                            : [Color(hex: 0xF87171).opacity(0.86), Color(hex: 0xDC2626).opacity(0.88)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size, height: size)

            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(LinearGradient(colors: [.white.opacity(0.42), .clear], startPoint: .top, endPoint: .center))
                .frame(width: size - 6, height: size - 6)

            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(h.shoveReady ? Color(hex: 0xFEF08A) : .white.opacity(0.85), lineWidth: h.shoveReady ? 3 : 2)
                .frame(width: size, height: size)
                .shadow(color: h.shoveReady ? Color(hex: 0xFF5A3C).opacity(0.85) : .black.opacity(0.28), radius: 8, y: 3)

            VStack(spacing: 2) {
                ShoveClashIcon(flipLeft: h.shoveSide < 0)
                    .foregroundStyle(.white)
                Text("SHOVE")
                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: Color(hex: 0x7F1D1D), radius: 1, y: 1)
            }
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
                .onEnded { _ in shovePressed = false }
        )
    }

    private var surgeTileButton: some View {
        let size: CGFloat = isPortrait ? 76 : 80
        return ZStack {
            RoundedRectangle(cornerRadius: 21, style: .continuous)
                .fill(Color(hex: 0x075985))
                .frame(width: size, height: size)
                .offset(y: vm.surgeHeld ? 1 : 4)

            RoundedRectangle(cornerRadius: 21, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: h.surgeReady
                            ? [Color(hex: 0x5EEAD4), Color(hex: 0x0284C7)]
                            : [Color(hex: 0x334155).opacity(0.88), Color(hex: 0x1E293B).opacity(0.92)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size, height: size)

            // Live charge fill bar along bottom edge of Surge tile
            VStack {
                Spacer()
                GeometryReader { geo in
                    Capsule()
                        .fill(Color(hex: 0xFFE45E))
                        .frame(width: max(6, geo.size.width * CGFloat(h.surgeCharge)), height: 5)
                }
                .frame(width: size - 18, height: 5)
                .padding(.bottom, 6)
            }
            .frame(width: size, height: size)

            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(colors: [.white.opacity(0.42), .clear], startPoint: .top, endPoint: .center))
                .frame(width: size - 6, height: size - 6)

            RoundedRectangle(cornerRadius: 21, style: .continuous)
                .stroke(h.surgeReady ? Color(hex: 0x67E8F9) : .white.opacity(0.7), lineWidth: h.surgeReady ? 3 : 2)
                .frame(width: size, height: size)
                .shadow(color: h.surgeReady ? Color(hex: 0x22F5FF).opacity(0.8) : .black.opacity(0.28), radius: 10, y: 3)

            VStack(spacing: 1) {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 26, weight: .black))
                    .foregroundStyle(h.surgeReady ? Color(hex: 0xFEF08A) : .white.opacity(0.55))
                    .shadow(color: .black.opacity(0.3), radius: 1, y: 1.5)
                Text("SURGE")
                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: Color(hex: 0x0C4A6E), radius: 1, y: 1)
            }
            .padding(.bottom, 4)
        }
        .offset(y: vm.surgeHeld ? 3 : 0)
        .scaleEffect(vm.surgeHeld ? 0.92 : (h.surgeReady ? 1.05 : 1.0))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in vm.surgeHeld = true }
                .onEnded { _ in vm.surgeHeld = false }
        )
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

// MARK: - Celebratory Confetti Rain (Pure SwiftUI Canvas, 60 FPS)

private struct ConfettiRainView: View {
    let active: Bool
    @State private var startDate = Date()

    var body: some View {
        if active {
            TimelineView(.animation) { timeline in
                let elapsed = timeline.date.timeIntervalSince(startDate)
                Canvas { ctx, size in
                    let colors: [Color] = [
                        Color(hex: 0xFFE45E), Color(hex: 0x22F5FF), Color(hex: 0xFF5A3C),
                        Color(hex: 0x7FE32A), Color(hex: 0xC084FC), Color(hex: 0xFFFFFF)
                    ]
                    let count = 46
                    for i in 0..<count {
                        let seed = Double(i) * 13.37 + 1.1
                        let xBase = (sin(seed * 2.1) * 0.5 + 0.5) * size.width
                        let drift = sin(elapsed * (1.8 + Double(i % 4) * 0.4) + seed) * 26
                        let speed = 85.0 + Double(i % 5) * 32.0
                        let yRaw = (elapsed * speed + Double(i) * 42.0).truncatingRemainder(dividingBy: Double(size.height + 80)) - 40
                        let x = xBase + drift
                        let angle = Angle.radians(elapsed * (2.5 + Double(i % 3)) + seed)

                        ctx.saveGState()
                        ctx.translateBy(x: x, y: yRaw)
                        ctx.rotate(by: angle)
                        let w: CGFloat = (i % 2 == 0) ? 11 : 8
                        let h: CGFloat = (i % 3 == 0) ? 6 : 14
                        let rect = CGRect(x: -w * 0.5, y: -h * 0.5, width: w, height: h)
                        ctx.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(colors[i % colors.count].opacity(0.92)))
                        ctx.restoreGState()
                    }
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .onAppear { startDate = Date() }
        }
    }
}

// MARK: - Super Rewarding Subway-Surfers-Inspired Victory & Bonus Chest Screen

struct FinishOverlayView: View {
    @Bindable var vm: GameViewModel

    @State private var revealedStars: Int = 0
    @State private var animatedTotal: Int = 0
    @State private var xpBarFill: CGFloat = 0
    @State private var chestBounce: Bool = false
    @State private var chestBurstScale: CGFloat = 0.6

    var body: some View {
        ZStack {
            // Warm celebratory backdrop tint + colorful raining confetti!
            LinearGradient(
                colors: [Color(hex: 0x091A33).opacity(0.72), Color(hex: 0x061022).opacity(0.84)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            if let summary = vm.lastSummary {
                ConfettiRainView(active: !summary.washedOut || vm.chestOpened)

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 12) {
                        // 1. HUGE SEQUENTIAL 3-STAR SLAM (★ ★ ★)
                        HStack(alignment: .bottom, spacing: 10) {
                            victoryStar(index: 1, earned: summary.victoryStars >= 1, size: 50, tilt: -14)
                            victoryStar(index: 2, earned: summary.victoryStars >= 2, size: 64, tilt: 0)
                                .offset(y: -10)
                            victoryStar(index: 3, earned: summary.victoryStars >= 3, size: 50, tilt: 14)
                        }
                        .padding(.top, 12)

                        // 2. GOLDEN VICTORY RIBBON BANNER + NEW RECORD STAMP
                        ZStack(alignment: .topTrailing) {
                            VStack(spacing: 2) {
                                OutlinedArcadeText(
                                    text: summary.washedOut ? "WASHED OUT!" : "\(GameViewModel.ordinal(summary.rank).uppercased()) PLACE!",
                                    fontSize: 34,
                                    fillTop: summary.washedOut ? Color(hex: 0xFCA5A5) : Color(hex: 0xFFFAD1),
                                    fillBottom: summary.washedOut ? Color(hex: 0xEF4444) : Color(hex: 0xFFA21A),
                                    strokeWidth: 2.2
                                )
                                Text(
                                    summary.washedOut
                                        ? "Reached \(Int(summary.distanceCovered)) m — keep upgrading!"
                                        : "Beat the tide by \(String(format: "%.1f", summary.tideLeadSeconds))s • \(GameViewModel.formatTime(summary.finishTime))"
                                )
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                .foregroundStyle(Color(hex: 0xBAE6FD))
                            }
                            .padding(.horizontal, 22)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: summary.washedOut
                                                ? [Color(hex: 0x7F1D1D).opacity(0.9), Color(hex: 0x450A0A).opacity(0.95)]
                                                : [Color(hex: 0xB45309).opacity(0.9), Color(hex: 0x78350F).opacity(0.95)],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                            )
                            .overlay(Capsule().stroke(Color(hex: 0xFDE047), lineWidth: 2.5))

                            if summary.isNewBest {
                                Text("NEW RECORD!")
                                    .font(.system(size: 10, weight: .black, design: .rounded))
                                    .foregroundStyle(Color(hex: 0x261502))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color(hex: 0xFFE45E), in: Capsule())
                                    .overlay(Capsule().stroke(Color(hex: 0x0E1F38), lineWidth: 1.5))
                                    .rotationEffect(.degrees(9))
                                    .offset(x: 8, y: -10)
                            }
                        }

                        // 3. DEEP-NAVY GOLD-BORDERED VICTORY REWARDS CARD
                        VStack(spacing: 11) {
                            Text("VICTORY REWARDS")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .tracking(1.4)
                                .foregroundStyle(Color(hex: 0xFEF08A))

                            // Animated Tally Rows
                            VStack(spacing: 7) {
                                rewardRow(icon: "star.fill", iconColor: Color(hex: 0xFFE45E), label: "Stars Collected", value: "★ \(summary.gemsCollected)  (+\(summary.gemPoints))", accent: Color(hex: 0xFFE45E))
                                if !summary.washedOut {
                                    rewardRow(icon: "flag.checkered", iconColor: Color(hex: 0x5EEAD4), label: "Race Purse", value: "+\(summary.placementPoints)", accent: Color(hex: 0x5EEAD4))
                                }
                                rewardRow(icon: "flame.fill", iconColor: Color(hex: 0xFB923C), label: "Combo & KO Bonus", value: "\(summary.knocks) KO • +\(summary.bonusPoints)", accent: Color(hex: 0xFDE047))
                            }
                            .padding(11)
                            .background(Color(hex: 0x081529).opacity(0.8), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                            // Glowing Total Pill (animates counting up!)
                            HStack {
                                Text("TOTAL EARNED")
                                    .font(.system(size: 14, weight: .black, design: .rounded))
                                    .foregroundStyle(.white)
                                Spacer()
                                HStack(spacing: 5) {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 16, weight: .black))
                                        .foregroundStyle(Color(hex: 0xFFE45E))
                                    Text("+\((animatedTotal + (vm.chestOpened ? summary.chestBonusPoints : 0) + vm.levelUpBonusPoints).formatted())")
                                        .font(.system(size: 22, weight: .black, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(Color(hex: 0xFFE45E))
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(Color(hex: 0x0A1D38), in: Capsule())
                            .overlay(Capsule().stroke(Color(hex: 0xFACC15), lineWidth: 2))

                            // 4. RIDER LEVEL & XP PROGRESS BAR
                            VStack(spacing: 5) {
                                HStack {
                                    HStack(spacing: 5) {
                                        Text("RIDER LV. \(vm.store.riderLevel)")
                                            .font(.system(size: 12.5, weight: .black, design: .rounded))
                                            .foregroundStyle(.white)
                                        if vm.leveledUpThisRace {
                                            Text("LEVEL UP! +\(vm.levelUpBonusPoints)")
                                                .font(.system(size: 10, weight: .black, design: .rounded))
                                                .foregroundStyle(Color(hex: 0x0B1526))
                                                .padding(.horizontal, 7)
                                                .padding(.vertical, 2)
                                                .background(Color(hex: 0x7FE32A), in: Capsule())
                                        }
                                    }
                                    Spacer()
                                    Text("+\(summary.xpEarned) XP")
                                        .font(.system(size: 12, weight: .black, design: .rounded))
                                        .foregroundStyle(Color(hex: 0x22F5FF))
                                }

                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule()
                                            .fill(Color(hex: 0x081529))
                                            .overlay(Capsule().stroke(Color(hex: 0x38BDF8).opacity(0.6), lineWidth: 1.5))
                                        Capsule()
                                            .fill(
                                                LinearGradient(
                                                    colors: [Color(hex: 0x06B6D4), Color(hex: 0x22F5FF), Color(hex: 0xFEF08A)],
                                                    startPoint: .leading,
                                                    endPoint: .trailing
                                                )
                                            )
                                            .frame(width: max(12, geo.size.width * xpBarFill))
                                        Text("\(vm.store.riderXPInLevel) / \(vm.store.riderXPNeeded) XP")
                                            .font(.system(size: 10, weight: .black, design: .rounded))
                                            .foregroundStyle(.white)
                                            .shadow(color: .black.opacity(0.7), radius: 1, y: 1)
                                            .frame(maxWidth: .infinity)
                                    }
                                }
                                .frame(height: 20)
                            }

                            // 5. INTERACTIVE "TAP TO OPEN" GOLDEN BONUS CHEST!
                            bonusChestButton(summary: summary)
                        }
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color(hex: 0x163864), Color(hex: 0x0B1D38)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(
                                    LinearGradient(
                                        colors: [Color(hex: 0xFEF08A), Color(hex: 0xD97706)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 3
                                )
                        )
                        .shadow(color: .black.opacity(0.45), radius: 18, y: 8)

                        // 6. JUICY ACTION BUTTONS + SMART "UPGRADE!" GARAGE BADGE
                        VStack(spacing: 10) {
                            Button {
                                if !summary.washedOut && summary.rank <= 3 {
                                    vm.startNextTrack()
                                } else {
                                    vm.startRace()
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Text(!summary.washedOut && summary.rank <= 3 ? "NEXT TRACK!" : "TRY AGAIN!")
                                        .font(.system(size: 20, weight: .black, design: .rounded))
                                        .italic()
                                    Image(systemName: "chevron.right.circle.fill")
                                        .font(.system(size: 19, weight: .black))
                                        .foregroundStyle(Color(hex: 0xFEF08A))
                                }
                                .foregroundStyle(.white)
                                .shadow(color: Color(hex: 0x14532D), radius: 1, y: 2)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                            }
                            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x7FE32A), bottomColor: Color(hex: 0x1FA62C), lipColor: Color(hex: 0x11631A), borderColor: Color(hex: 0xFEF08A), cornerRadius: 16, lipHeight: 5))

                            HStack(spacing: 10) {
                                Button { vm.openGarage() } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "wrench.and.screwdriver.fill")
                                            .font(.system(size: 14, weight: .black))
                                        Text("GARAGE")
                                            .font(.system(size: 15, weight: .black, design: .rounded))
                                    }
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 46)
                                }
                                .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x38BDF8), bottomColor: Color(hex: 0x0284C7), lipColor: Color(hex: 0x075985), cornerRadius: 14, lipHeight: 4.5))
                                .overlay(alignment: .topTrailing) {
                                    if vm.store.hasAffordableUpgradeOrBike {
                                        Text("UPGRADE!")
                                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(Color(hex: 0xEF4444), in: Capsule())
                                            .overlay(Capsule().stroke(.white, lineWidth: 1.5))
                                            .offset(x: 4, y: -9)
                                    }
                                }

                                Button { vm.goHome() } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "house.fill")
                                            .font(.system(size: 13, weight: .black))
                                        Text("HOME")
                                            .font(.system(size: 14, weight: .black, design: .rounded))
                                    }
                                    .foregroundStyle(Color(hex: 0x1E293B))
                                    .frame(width: 112, height: 46)
                                }
                                .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0xF8FAFC), bottomColor: Color(hex: 0xCBD5E1), lipColor: Color(hex: 0x64748B), cornerRadius: 14, lipHeight: 4.5))
                            }
                        }
                        .padding(.bottom, 16)
                    }
                    .frame(maxWidth: 368)
                    .padding(.horizontal, 16)
                }
                .onAppear {
                    startCelebrationSequence(summary: summary)
                }
            }
        }
    }

    private func victoryStar(index: Int, earned: Bool, size: CGFloat, tilt: Double) -> some View {
        let shown = earned && revealedStars >= index
        return ZStack {
            if shown {
                Circle()
                    .fill(RadialGradient(colors: [Color(hex: 0xFFE45E).opacity(0.65), .clear], center: .center, startRadius: 2, endRadius: size * 0.72))
                    .frame(width: size * 1.4, height: size * 1.4)
            }
            Image(systemName: "star.fill")
                .font(.system(size: size, weight: .black))
                .foregroundStyle(
                    shown
                        ? LinearGradient(colors: [Color(hex: 0xFFFAD1), Color(hex: 0xFFB703), Color(hex: 0xEA580C)], startPoint: .top, endPoint: .bottom)
                        : LinearGradient(colors: [Color.white.opacity(0.18), Color.white.opacity(0.10)], startPoint: .top, endPoint: .bottom)
                )
                .shadow(color: shown ? Color(hex: 0x78350F) : .clear, radius: 2, y: 3)
                .scaleEffect(shown ? 1.0 : 0.72)
                .rotationEffect(.degrees(tilt))
                .animation(.spring(response: 0.32, dampingFraction: 0.52), value: shown)
        }
        .frame(width: size + 10, height: size + 10)
    }

    private func bonusChestButton(summary: RaceSummary) -> some View {
        Button {
            if !vm.chestOpened {
                vm.openBonusChest()
                withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) {
                    chestBurstScale = 1.12
                }
            }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [Color(hex: vm.chestOpened ? 0x22F5FF : 0xFFE45E).opacity(0.65), .clear],
                                center: .center,
                                startRadius: 2,
                                endRadius: 30
                            )
                        )
                        .frame(width: 54, height: 54)

                    Image(systemName: vm.chestOpened ? "sparkles" : "gift.fill")
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(
                            LinearGradient(
                                colors: vm.chestOpened
                                    ? [Color(hex: 0x67E8F9), Color(hex: 0xFFE45E)]
                                    : [Color(hex: 0xFFFAD1), Color(hex: 0xF59E0B)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: .black.opacity(0.45), radius: 2, y: 2)
                        .scaleEffect(vm.chestOpened ? chestBurstScale : (chestBounce ? 1.12 : 0.96))
                        .rotationEffect(.degrees(vm.chestOpened ? 0 : (chestBounce ? -6 : 6)))
                }

                VStack(alignment: .leading, spacing: 2) {
                    if vm.chestOpened {
                        Text("BONUS CHEST OPENED!")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(Color(hex: 0x67E8F9))
                        Text("+\(summary.chestBonusPoints) BONUS POINTS!")
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .foregroundStyle(Color(hex: 0xFFE45E))
                    } else {
                        Text("BONUS TREASURE CHEST")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .foregroundStyle(Color(hex: 0xFEF08A))
                        Text("TAP TO OPEN REWARD!")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                    }
                }

                Spacer()

                if !vm.chestOpened {
                    Image(systemName: "hand.tap.fill")
                        .font(.system(size: 18, weight: .black))
                        .foregroundStyle(Color(hex: 0xFFE45E))
                } else {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 22, weight: .black))
                        .foregroundStyle(Color(hex: 0x7FE32A))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: vm.chestOpened
                                ? [Color(hex: 0x0F4C5C), Color(hex: 0x0B2B40)]
                                : [Color(hex: 0x92400E), Color(hex: 0x78350F)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(vm.chestOpened ? Color(hex: 0x22F5FF) : Color(hex: 0xFFE45E), lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
        .disabled(vm.chestOpened)
    }

    private func rewardRow(icon: String, iconColor: Color, label: String, value: String, accent: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .black))
                .foregroundStyle(iconColor)
                .frame(width: 18)
            Text(label)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.88))
            Spacer()
            Text(value)
                .font(.system(size: 13.5, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(accent)
        }
    }

    private func startCelebrationSequence(summary: RaceSummary) {
        revealedStars = 0
        animatedTotal = 0
        xpBarFill = 0

        // Gentle bouncing loop on the unopened Bonus Chest
        withAnimation(.easeInOut(duration: 0.65).repeatForever(autoreverses: true)) {
            chestBounce = true
        }

        // Sequential 3-Star Slam with audio chimes & haptics!
        for i in 1...max(1, summary.victoryStars) where i <= summary.victoryStars {
            let delayMs = 220 + (i - 1) * 320
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(delayMs))
                revealedStars = i
                vm.audio.play(i == 3 ? .goldGem : .gem)
                vm.audio.haptic(i == 3 ? .heavy : .medium)
            }
        }

        // Smooth animated counting tally roll-up
        let target = summary.totalPointsEarned
        let steps = 18
        for s in 1...steps {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(160 + s * 32))
                animatedTotal = Int(Double(target) * Double(s) / Double(steps))
            }
        }

        // Smooth Rider XP bar fill animation
        let targetFill = CGFloat(vm.store.riderXPInLevel) / CGFloat(max(1, vm.store.riderXPNeeded))
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(360))
            withAnimation(.spring(response: 0.85, dampingFraction: 0.78)) {
                xpBarFill = max(0.06, min(1.0, targetFill))
            }
            if vm.leveledUpThisRace {
                vm.audio.play(.upgrade)
                vm.audio.haptic(.success)
            }
        }
    }
}
