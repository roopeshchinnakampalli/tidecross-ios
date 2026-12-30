import SwiftUI

struct RaceHUDView: View {
    @Bindable var vm: GameViewModel
    let isPortrait: Bool

    @State private var thumbOffset: CGFloat = 0
    @State private var thumbHeld = false
    @State private var shovePressed = false

    private var h: HUDState { vm.hud }

    var body: some View {
        ZStack {
            // Subtle sea-wash flash when caught by the returning tide
            if h.washedOut {
                Color(hex: 0x06B6D4).opacity(0.42)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            VStack(spacing: 0) {
                // TOP ARCADE HUD BAR — bold, colorful, compact, keeping center road 100% unobstructed
                VStack(spacing: 6) {
                    HStack(alignment: .top, spacing: 8) {
                        // Top-left: Big yellow outlined Rank Badge + Cyan Gem Counter
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 4) {
                                Text(GameViewModel.ordinal(h.rank))
                                    .font(.system(size: isPortrait ? 24 : 22, weight: .black, design: .rounded))
                                    .italic()
                                    .foregroundStyle(
                                        LinearGradient(
                                            colors: [Color(hex: 0xFFF7AE), Color(hex: 0xFFB703)],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .shadow(color: Color(hex: 0x10213A), radius: 1, y: 2)
                                    .monospacedDigit()
                                Text("/\(h.totalRiders)")
                                    .font(.system(size: 13, weight: .black, design: .rounded))
                                    .foregroundStyle(.white.opacity(0.85))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Color(hex: 0x0E2442).opacity(0.88), in: Capsule())
                            .overlay(Capsule().stroke(Color(hex: 0xFACC15), lineWidth: 2))
                            .shadow(color: .black.opacity(0.3), radius: 4, y: 2)

                            HStack(spacing: 6) {
                                Image(systemName: "diamond.fill")
                                    .font(.system(size: 12, weight: .black))
                                    .foregroundStyle(Color(hex: 0x22F5FF))
                                Text("\(h.gems)")
                                    .font(.system(size: 13, weight: .black, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(.white)
                                Text("+\(h.livePoints)")
                                    .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(Color(hex: 0xFDE047))
                                if h.gemCombo >= 3 {
                                    Text("x\(h.gemCombo)")
                                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                                        .foregroundStyle(Color(hex: 0x0B1526))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1.5)
                                        .background(Color(hex: 0x22F5FF), in: Capsule())
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color(hex: 0x0E2442).opacity(0.84), in: Capsule())
                            .overlay(Capsule().stroke(Color(hex: 0x22F5FF).opacity(0.75), lineWidth: 1.5))
                        }

                        Spacer(minLength: 4)

                        // In Landscape, place Tide bar centered in top row
                        if !isPortrait {
                            tideProgressStrip(width: 190)
                            Spacer(minLength: 4)
                        }

                        // Top-right: Crisp Speed Pill + Juicy Orange Pause Button + Corner Callout Stack
                        VStack(alignment: .trailing, spacing: 5) {
                            HStack(spacing: 8) {
                                HStack(spacing: 3) {
                                    Text("\(h.speedKmh)")
                                        .font(.system(size: 16, weight: .black, design: .rounded))
                                        .italic()
                                        .monospacedDigit()
                                        .foregroundStyle(.white)
                                    Text("KM/H")
                                        .font(.system(size: 9.5, weight: .black, design: .rounded))
                                        .foregroundStyle(Color(hex: 0x7DD3FC))
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(Color(hex: 0x0E2442).opacity(0.88), in: Capsule())
                                .overlay(Capsule().stroke(Color(hex: 0x38BDF8), lineWidth: 2))

                                ArcadeCircleButton(
                                    icon: "pause.fill",
                                    accessibilityLabel: "Pause",
                                    topColor: Color(hex: 0xFB923C),
                                    bottomColor: Color(hex: 0xEA580C),
                                    lipColor: Color(hex: 0x9A3412),
                                    size: 40
                                ) {
                                    vm.togglePause()
                                }
                            }

                            // Peripheral right-edge callouts (NEVER over center road!)
                            VStack(alignment: .trailing, spacing: 4) {
                                ForEach(vm.callouts) { callout in
                                    Text(callout.text)
                                        .font(.system(size: 11.5, weight: .black, design: .rounded))
                                        .italic()
                                        .foregroundStyle(callout.tint)
                                        .lineLimit(1)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(Color(hex: 0x0B1B33).opacity(0.86), in: Capsule())
                                        .overlay(Capsule().stroke(callout.tint, lineWidth: 1.5))
                                }
                            }
                        }
                    }

                    // In Portrait, put sleek Tide-to-Lighthouse bar neatly right underneath top pills
                    if isPortrait {
                        tideProgressStrip(width: 220)
                    }
                }
                .padding(.top, isPortrait ? 6 : 2)

                Spacer()

                // BOTTOM CONTROLS — Ergonomic Portrait Thumb Drag Bar + Juicy Glossy SHOVE & SURGE Buttons
                HStack(alignment: .bottom, spacing: 12) {
                    if vm.store.profile.steeringMode == .thumbDrag {
                        arcadeSteerRail
                    } else {
                        tapSteeringButtons
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: isPortrait ? 10 : 14) {
                        shoveButton
                        surgeButton
                    }
                }
                .padding(.bottom, isPortrait ? 8 : 4)
            }
            .padding(.horizontal, isPortrait ? 14 : 22)
            .padding(.vertical, 12)

            // 3 - 2 - 1 - RIDE! Arcade Pop Countdown in upper sky
            if let countdown = h.countdownText {
                VStack {
                    OutlinedArcadeText(
                        text: countdown,
                        fontSize: countdown.count > 1 ? 58 : 78,
                        fillTop: Color(hex: 0xFFF7AE),
                        fillBottom: Color(hex: 0xFF6B35)
                    )
                    .padding(.top, isPortrait ? 140 : 86)
                    Spacer()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func tideProgressStrip(width: CGFloat) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: "water.waves")
                    .font(.system(size: 13, weight: .black))
                    .foregroundStyle(h.tideNear ? Color(hex: 0xFF5A3C) : Color(hex: 0x22F5FF))

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(.white.opacity(0.22))
                            .frame(height: 7)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0x06B6D4), Color(hex: 0x22F5FF)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(8, geo.size.width * h.tideProgress), height: 7)

                        Circle()
                            .fill(Color(hex: 0xFF5A3C))
                            .frame(width: 14, height: 14)
                            .overlay(Circle().stroke(.white, lineWidth: 2))
                            .shadow(color: .black.opacity(0.35), radius: 2)
                            .offset(x: max(0, min(geo.size.width - 14, geo.size.width * h.progress - 7)))
                    }
                    .frame(maxHeight: .infinity)
                }
                .frame(width: width, height: 16)

                Image(systemName: "building.columns.fill")
                    .font(.system(size: 12, weight: .black))
                    .foregroundStyle(Color(hex: 0xFDE047))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color(hex: 0x0E2442).opacity(0.86), in: Capsule())
            .overlay(
                Capsule().stroke(h.tideNear ? Color(hex: 0xFF5A3C) : Color(hex: 0x67E8F9).opacity(0.75), lineWidth: h.tideNear ? 2.5 : 1.5)
            )

            HStack(spacing: 6) {
                Text(h.tideNear ? "TIDE RIGHT BEHIND YOU!" : "Tide \(h.tideSeconds)s behind")
                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                    .foregroundStyle(h.tideNear ? Color(hex: 0xFDE047) : .white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background((h.tideNear ? Color(hex: 0xDC2626) : Color(hex: 0x0B1B33)).opacity(0.85), in: Capsule())

                if let warn = h.rivalWarning {
                    Text(warn.uppercased())
                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(Color(hex: 0xEA580C), in: Capsule())
                }
            }
        }
    }

    // MARK: - Responsive Horizontal Drag-to-Steer Bar (Ergonomic for Portrait!)

    private var arcadeSteerRail: some View {
        let railW: CGFloat = isPortrait ? 168 : 184
        let reach: CGFloat = (railW - 52) * 0.5

        return VStack(spacing: 4) {
            ZStack {
                Capsule()
                    .fill(Color(hex: 0x0E2442).opacity(0.78))
                    .frame(width: railW, height: 54)
                    .overlay(
                        Capsule().stroke(thumbHeld ? Color(hex: 0x22F5FF) : .white.opacity(0.5), lineWidth: 2.5)
                    )
                    .shadow(color: .black.opacity(0.35), radius: 6, y: 3)

                HStack {
                    Image(systemName: "chevron.left")
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .font(.system(size: 14, weight: .black))
                .foregroundStyle(.white.opacity(0.55))
                .padding(.horizontal, 16)
                .frame(width: railW)

                Circle()
                    .fill(
                        LinearGradient(
                            colors: thumbHeld ? [Color(hex: 0x67E8F9), Color(hex: 0x06B6D4)] : [.white, Color(hex: 0xCBD5E1)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 44, height: 44)
                    .overlay(Circle().stroke(Color(hex: 0x0E2442), lineWidth: 2.5))
                    .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                    .offset(x: thumbOffset)
            }
            .frame(width: railW + 18, height: 82)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { val in
                        thumbHeld = true
                        let dx = max(-reach, min(reach, val.translation.width))
                        let dy = max(0, min(60, val.translation.height))
                        thumbOffset = dx
                        vm.steerInput = Float(dx / reach)
                        vm.brakeInput = Float(max(0, (dy / 60.0 - 0.45) / 0.55))
                    }
                    .onEnded { _ in
                        thumbHeld = false
                        withAnimation(.spring(response: 0.18, dampingFraction: 0.72)) {
                            thumbOffset = 0
                        }
                        vm.steerInput = 0
                        vm.brakeInput = 0
                    }
            )

            Text("DRAG TO STEER")
                .font(.system(size: 9.5, weight: .black, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.6), radius: 2, y: 1)
        }
    }

    private var tapSteeringButtons: some View {
        HStack(spacing: 12) {
            tapSteerPad(icon: "chevron.left", dir: -1)
            tapSteerPad(icon: "chevron.right", dir: 1)
        }
    }

    private func tapSteerPad(icon: String, dir: Float) -> some View {
        Image(systemName: icon)
            .font(.system(size: 26, weight: .black))
            .foregroundStyle(.white)
            .frame(width: 68, height: 68)
            .background(
                LinearGradient(colors: [Color(hex: 0x38BDF8), Color(hex: 0x0284C7)], startPoint: .top, endPoint: .bottom),
                in: Circle()
            )
            .overlay(Circle().stroke(Color(hex: 0x0E2442), lineWidth: 2.5))
            .shadow(color: .black.opacity(0.35), radius: 5, y: 3)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in vm.steerInput = dir }
                    .onEnded { _ in if vm.steerInput == dir { vm.steerInput = 0 } }
            )
    }

    // MARK: - Juicy Glossy Circular SHOVE & SURGE Buttons

    private var shoveButton: some View {
        let size: CGFloat = isPortrait ? 72 : 78
        return VStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(Color(hex: 0x991B1B))
                    .frame(width: size, height: size)
                    .offset(y: shovePressed ? 1 : 5)

                Circle()
                    .fill(
                        LinearGradient(
                            colors: h.shoveReady
                                ? [Color(hex: 0xFF8A3D), Color(hex: 0xEF4444)]
                                : [Color(hex: 0xFB7185).opacity(0.85), Color(hex: 0xB91C1C).opacity(0.85)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: size, height: size)

                Circle()
                    .fill(LinearGradient(colors: [.white.opacity(0.45), .clear], startPoint: .top, endPoint: .center))
                    .frame(width: size - 6, height: size - 6)

                Circle()
                    .stroke(h.shoveReady ? Color(hex: 0xFDE047) : Color(hex: 0x10213A), lineWidth: h.shoveReady ? 3.5 : 2.5)
                    .frame(width: size, height: size)
                    .shadow(color: h.shoveReady ? Color(hex: 0xFF5A3C).opacity(0.8) : .clear, radius: 10)

                Image(systemName: h.shoveSide < 0 ? "hand.point.left.fill" : "hand.point.right.fill")
                    .font(.system(size: 26, weight: .black))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.35), radius: 1, y: 2)
            }
            .offset(y: shovePressed ? 4 : 0)
            .scaleEffect(shovePressed ? 0.92 : (h.shoveReady ? 1.05 : 1.0))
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
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.7), radius: 2, y: 1)
        }
    }

    private var surgeButton: some View {
        let size: CGFloat = isPortrait ? 78 : 84
        return VStack(spacing: 4) {
            ZStack {
                Circle()
                    .fill(Color(hex: 0x0E7490))
                    .frame(width: size, height: size)
                    .offset(y: vm.surgeHeld ? 1 : 5)

                Circle()
                    .fill(
                        LinearGradient(
                            colors: h.surgeReady
                                ? [Color(hex: 0x67E8F9), Color(hex: 0x0284C7)]
                                : [Color(hex: 0x334155), Color(hex: 0x1E293B)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: size, height: size)

                Circle()
                    .fill(LinearGradient(colors: [.white.opacity(0.45), .clear], startPoint: .top, endPoint: .center))
                    .frame(width: size - 6, height: size - 6)

                // Animated Charge Ring
                Circle()
                    .stroke(.white.opacity(0.24), lineWidth: 5)
                    .frame(width: size - 4, height: size - 4)

                Circle()
                    .trim(from: 0, to: CGFloat(h.surgeCharge))
                    .stroke(
                        Color(hex: 0x22F5FF),
                        style: StrokeStyle(lineWidth: 5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: size - 4, height: size - 4)
                    .shadow(color: h.surgeReady ? Color(hex: 0x22F5FF) : .clear, radius: 10)

                Circle()
                    .stroke(Color(hex: 0x10213A), lineWidth: 2.5)
                    .frame(width: size, height: size)

                Image(systemName: "bolt.fill")
                    .font(.system(size: 30, weight: .black))
                    .foregroundStyle(h.surgeReady ? Color(hex: 0xFEF08A) : .white.opacity(0.6))
                    .shadow(color: .black.opacity(0.35), radius: 1, y: 2)
            }
            .offset(y: vm.surgeHeld ? 4 : 0)
            .scaleEffect(vm.surgeHeld ? 0.92 : (h.surgeReady ? 1.04 : 1.0))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in vm.surgeHeld = true }
                    .onEnded { _ in vm.surgeHeld = false }
            )

            Text("SURGE")
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(h.surgeReady ? Color(hex: 0x67E8F9) : .white)
                .shadow(color: .black.opacity(0.7), radius: 2, y: 1)
        }
    }
}

// MARK: - Option A Pause Overlay

struct PauseOverlayView: View {
    @Bindable var vm: GameViewModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 14) {
                OutlinedArcadeText(text: "PAUSED", fontSize: 32)

                VStack(spacing: 10) {
                    Button { vm.togglePause() } label: {
                        Text("KEEP RIDING!")
                            .font(.system(size: 17, weight: .black, design: .rounded))
                            .italic()
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                    }
                    .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x84E12C), bottomColor: Color(hex: 0x22A82E), lipColor: Color(hex: 0x146B1E), borderColor: Color(hex: 0xFACC15), cornerRadius: 16, lipHeight: 5))

                    Button { vm.startRace() } label: {
                        Text("RESTART RACE")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x38BDF8), bottomColor: Color(hex: 0x0284C7), lipColor: Color(hex: 0x075985), cornerRadius: 15, lipHeight: 4))

                    Button { vm.goHome() } label: {
                        Text("LEAVE RACE")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x64748B), bottomColor: Color(hex: 0x334155), lipColor: Color(hex: 0x1E293B), cornerRadius: 15, lipHeight: 4))
                }
            }
            .padding(22)
            .frame(maxWidth: 320)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0x17375E), Color(hex: 0x0C1E38)], startPoint: .top, endPoint: .bottom))
            )
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Color(hex: 0x67E8F9), lineWidth: 2.5))
            .shadow(color: .black.opacity(0.45), radius: 16, y: 8)
            .padding(.horizontal, 24)
        }
    }
}

// MARK: - Option A Finish Results Overlay

struct FinishOverlayView: View {
    @Bindable var vm: GameViewModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.58).ignoresSafeArea()
            if let summary = vm.lastSummary {
                VStack(spacing: 14) {
                    VStack(spacing: 4) {
                        if summary.medal != .none {
                            Image(systemName: "trophy.fill")
                                .font(.system(size: 40))
                                .foregroundStyle(summary.medal.color)
                                .shadow(color: summary.medal.color.opacity(0.6), radius: 8)
                        }

                        OutlinedArcadeText(
                            text: summary.washedOut ? "WASHED OUT!" : "\(GameViewModel.ordinal(summary.rank).uppercased()) PLACE!",
                            fontSize: 32,
                            fillTop: summary.washedOut ? Color(hex: 0xFCA5A5) : Color(hex: 0xFFF7AE),
                            fillBottom: summary.washedOut ? Color(hex: 0xEF4444) : Color(hex: 0xFFA41B)
                        )

                        Text(
                            summary.washedOut
                                ? "The tide caught you at \(Int(summary.distanceCovered)) m"
                                : (summary.isNewBest ? "New Personal Best on \(summary.track.name)!" : "Beat the tide by \(String(format: "%.1f", summary.tideLeadSeconds))s")
                        )
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(Color(hex: 0xBAE6FD))
                        .multilineTextAlignment(.center)
                    }

                    // Points Breakdown Card
                    VStack(spacing: 8) {
                        if !summary.washedOut {
                            summaryRow("Finish Time", GameViewModel.formatTime(summary.finishTime))
                            summaryRow("Placement Purse", "+\(summary.placementPoints) pts", accent: Color(hex: 0x5EEAD4))
                        }
                        summaryRow("Sea Gems", "\(summary.gemsCollected)  (+\(summary.gemPoints) pts)", accent: Color(hex: 0x22F5FF))
                        summaryRow("Shoves & Close Calls", "\(summary.knocks) KO • \(summary.closeCalls) Near  (+\(summary.bonusPoints))", accent: Color(hex: 0xFDE047))
                        Divider().overlay(.white.opacity(0.22))
                        HStack {
                            Text("TOTAL EARNED")
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                            Spacer()
                            HStack(spacing: 5) {
                                Image(systemName: "diamond.fill").foregroundStyle(Color(hex: 0x22F5FF))
                                Text("+\(summary.totalPointsEarned) PTS")
                                    .font(.system(size: 20, weight: .black, design: .rounded))
                                    .foregroundStyle(Color(hex: 0xFDE047))
                            }
                        }
                    }
                    .padding(14)
                    .background(Color(hex: 0x091628).opacity(0.72), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(.white.opacity(0.16), lineWidth: 1))

                    // Action Buttons (Portrait-friendly stack!)
                    VStack(spacing: 10) {
                        Button {
                            if !summary.washedOut && summary.rank <= 3 {
                                vm.startNextTrack()
                            } else {
                                vm.startRace()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(!summary.washedOut && summary.rank <= 3 ? "NEXT TRACK!" : "TRY AGAIN!")
                                    .font(.system(size: 18, weight: .black, design: .rounded))
                                    .italic()
                                Image(systemName: "arrow.right.circle.fill")
                                    .font(.system(size: 18, weight: .black))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                        }
                        .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x84E12C), bottomColor: Color(hex: 0x22A82E), lipColor: Color(hex: 0x146B1E), borderColor: Color(hex: 0xFACC15), cornerRadius: 16, lipHeight: 5))

                        HStack(spacing: 10) {
                            Button { vm.openGarage() } label: {
                                Text("UPGRADE BIKE")
                                    .font(.system(size: 14, weight: .black, design: .rounded))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                            }
                            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x38BDF8), bottomColor: Color(hex: 0x0284C7), lipColor: Color(hex: 0x075985), cornerRadius: 14, lipHeight: 4))

                            Button { vm.goHome() } label: {
                                Text("HOME")
                                    .font(.system(size: 14, weight: .black, design: .rounded))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .frame(width: 96, height: 44)
                            }
                            .buttonStyle(ArcadeBevelButtonStyle(topColor: Color(hex: 0x64748B), bottomColor: Color(hex: 0x334155), lipColor: Color(hex: 0x1E293B), cornerRadius: 14, lipHeight: 4))
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 370)
                .background(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: 0x17375E), Color(hex: 0x0B1B33)], startPoint: .top, endPoint: .bottom))
                )
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Color(hex: 0xFACC15), lineWidth: 2.5))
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
