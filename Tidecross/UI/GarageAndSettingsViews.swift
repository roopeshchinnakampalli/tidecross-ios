import SwiftUI

struct GarageOverlayView: View {
    @Bindable var vm: GameViewModel
    let isPortrait: Bool

    private var bike: BikeSpec { vm.displayedGarageBike }
    private var upgrades: BikeUpgrades { vm.store.upgrades(for: bike.id) }
    private var isUnlocked: Bool { vm.store.isBikeUnlocked(bike.id) }
    private var isEquipped: Bool { vm.store.profile.equippedBikeID == bike.id }
    private var points: Int { vm.store.profile.points }

    var body: some View {
        if isPortrait {
            portraitLayout
        } else {
            landscapeLayout
        }
    }

    // MARK: - Portrait 3D Pier Garage (Upper 46% 3D Bike, Lower 54% Glossy Arcade Card)

    private var portraitLayout: some View {
        VStack(spacing: 10) {
            // Top bar: Back button, bold GARAGE title, Points pill
            HStack {
                ArcadeCircleButton(
                    icon: "chevron.left",
                    accessibilityLabel: "Back to Home",
                    topColor: Color(hex: 0x38BDF8),
                    bottomColor: Color(hex: 0x0284C7),
                    lipColor: Color(hex: 0x075985),
                    size: 42
                ) {
                    vm.goHome()
                }

                Spacer()

                OutlinedArcadeText(text: "GARAGE", fontSize: 28)

                Spacer()

                ArcadeStatPill(borderColor: Color(hex: 0x38F2E6)) {
                    Image(systemName: "diamond.fill")
                        .font(.system(size: 13, weight: .black))
                        .foregroundStyle(Color(hex: 0x38F2E6))
                    Text("\(points.formatted())")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
            }
            .padding(.top, 6)

            // Drag-to-spin 3D coastal pier viewport
            ZStack(alignment: .bottom) {
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                vm.scene.spinGarage(deltaRadians: Float(value.translation.width) * 0.0028)
                            }
                    )

                HStack(spacing: 6) {
                    Image(systemName: "arrow.left.and.right")
                        .font(.system(size: 10, weight: .black))
                    Text("DRAG TO SPIN")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .tracking(0.8)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Color(hex: 0x0C1C33).opacity(0.65), in: Capsule())
                .padding(.bottom, 4)
            }
            .frame(maxHeight: .infinity)

            // Glossy Dark-Navy Arcade Bike Spec, Paint & Upgrade Panel
            specPanel(compact: false)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: - Landscape Adaptive Layout

    private var landscapeLayout: some View {
        HStack(spacing: 16) {
            VStack {
                HStack {
                    ArcadeCircleButton(
                        icon: "chevron.left",
                        accessibilityLabel: "Back to Home",
                        topColor: Color(hex: 0x38BDF8),
                        bottomColor: Color(hex: 0x0284C7),
                        lipColor: Color(hex: 0x075985),
                        size: 40
                    ) {
                        vm.goHome()
                    }
                    OutlinedArcadeText(text: "GARAGE", fontSize: 24)
                    Spacer()
                }

                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                vm.scene.spinGarage(deltaRadians: Float(value.translation.width) * 0.0025)
                            }
                    )

                ArcadeStatPill(borderColor: Color(hex: 0x38F2E6)) {
                    Image(systemName: "diamond.fill").foregroundStyle(Color(hex: 0x38F2E6))
                    Text("\(points.formatted()) PTS")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                }
            }

            specPanel(compact: true)
                .frame(width: 356)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
    }

    // MARK: - Shared Glossy Arcade Spec & Upgrade Card

    private func specPanel(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 9 : 11) {
            // Bike Switcher Header (< SKIFF • 1 / 6 >)
            HStack(spacing: 10) {
                ArcadeCircleButton(
                    icon: "chevron.left",
                    accessibilityLabel: "Previous bike",
                    topColor: Color(hex: 0x38BDF8),
                    bottomColor: Color(hex: 0x0284C7),
                    lipColor: Color(hex: 0x075985),
                    size: 36
                ) {
                    vm.cycleGarageBike(by: -1)
                }

                VStack(spacing: 1) {
                    HStack(spacing: 6) {
                        Text(bike.name.uppercased())
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("• \(vm.garageBikeIndex + 1)/\(GameCatalog.bikes.count)")
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundStyle(Color(hex: 0x7DD3FC))
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                    Text(bike.blurb)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.78))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity)

                ArcadeCircleButton(
                    icon: "chevron.right",
                    accessibilityLabel: "Next bike",
                    topColor: Color(hex: 0x38BDF8),
                    bottomColor: Color(hex: 0x0284C7),
                    lipColor: Color(hex: 0x075985),
                    size: 36
                ) {
                    vm.cycleGarageBike(by: 1)
                }
            }

            // 5 Vibrant Coastal Paint Swatches
            HStack(spacing: 14) {
                Spacer()
                ForEach(GameCatalog.paints) { paint in
                    let selected = vm.store.profile.paintID == paint.id
                    Button {
                        vm.selectPaint(paint)
                    } label: {
                        Circle()
                            .fill(Color(hex: paint.bodyHex))
                            .frame(width: 34, height: 34)
                            .overlay {
                                if selected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .black))
                                        .foregroundStyle(paint.id == "shell" ? Color(hex: 0x0F172A) : .white)
                                }
                            }
                            .overlay(
                                Circle().stroke(selected ? Color(hex: 0xFACC15) : .white.opacity(0.7), lineWidth: selected ? 3.5 : 1.5)
                            )
                            .shadow(color: selected ? Color(hex: 0xFACC15).opacity(0.6) : .black.opacity(0.3), radius: 5, y: 2)
                            .scaleEffect(selected ? 1.08 : 1.0)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(paint.name)
                }
                Spacer()
            }

            // Animated SPEED / HANDLING / ARMOR Stat Bars
            VStack(spacing: 6) {
                ArcadeStatBar(label: "SPEED", value: bike.effectiveSpeed(upgrades: upgrades), startHex: 0x38BDF8, endHex: 0xFF6B4A)
                ArcadeStatBar(label: "HANDLING", value: bike.effectiveAgility(upgrades: upgrades), startHex: 0x2DD4BF, endHex: 0x38F2E6)
                ArcadeStatBar(label: "ARMOR", value: bike.effectiveWeight(upgrades: upgrades), startHex: 0xF59E0B, endHex: 0xFDE047)
            }

            // 3 Side-by-Side Glossy Beveled Upgrade Cards (Engine, Handling, Frame Lv 1-5)
            HStack(spacing: 8) {
                ForEach(UpgradeCategory.allCases) { category in
                    let lvl = upgrades.level(for: category)
                    let cost = upgrades.nextCost(for: category, bikeBasePrice: bike.price)
                    let canBuy = isUnlocked && cost != nil && points >= (cost ?? Int.max)

                    Button {
                        vm.upgradeDisplayedBike(category)
                    } label: {
                        VStack(spacing: 3) {
                            HStack(spacing: 4) {
                                Image(systemName: category.icon)
                                    .font(.system(size: 11, weight: .black))
                                    .foregroundStyle(canBuy ? Color(hex: 0xFEF08A) : Color(hex: 0x7DD3FC))
                                Text(category.title.uppercased())
                                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                            }
                            Text("Lv.\(lvl)/\(BikeUpgrades.maxLevel)")
                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                .foregroundStyle(Color(hex: 0x5EEAD4))
                                .lineLimit(1)

                            if let cost {
                                HStack(spacing: 3) {
                                    Image(systemName: "diamond.fill")
                                        .font(.system(size: 9))
                                        .foregroundStyle(Color(hex: 0x38F2E6))
                                    Text("\(cost)")
                                        .font(.system(size: 11, weight: .black, design: .rounded))
                                        .monospacedDigit()
                                        .lineLimit(1)
                                }
                                .foregroundStyle(canBuy ? .white : .white.opacity(0.5))
                            } else {
                                Text("MAXED!")
                                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                                    .foregroundStyle(Color(hex: 0xFACC15))
                            }
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(
                        ArcadeBevelButtonStyle(
                            topColor: canBuy ? Color(hex: 0x14B8A6) : Color(hex: 0x263B59),
                            bottomColor: canBuy ? Color(hex: 0x0F766E) : Color(hex: 0x172740),
                            lipColor: canBuy ? Color(hex: 0x064E3B) : Color(hex: 0x0B1526),
                            borderColor: canBuy ? Color(hex: 0x5EEAD4) : Color(hex: 0x334E73),
                            cornerRadius: 14,
                            lipHeight: 4
                        )
                    )
                    .disabled(!canBuy)
                }
            }

            // Full-Width Juicy Primary CTA (RIDE NOW / EQUIP / UNLOCK)
            Button {
                if isEquipped {
                    vm.startRace()
                } else {
                    vm.buyOrEquipDisplayedBike()
                }
            } label: {
                HStack(spacing: 8) {
                    Text(primaryButtonTitle)
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .italic()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Image(systemName: isEquipped ? "play.fill" : (isUnlocked ? "checkmark.circle.fill" : "diamond.fill"))
                        .font(.system(size: 16, weight: .black))
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.3), radius: 1, y: 1.5)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
            }
            .buttonStyle(
                ArcadeBevelButtonStyle(
                    topColor: primaryTopColor,
                    bottomColor: primaryBottomColor,
                    lipColor: primaryLipColor,
                    borderColor: primaryButtonEnabled ? Color(hex: 0xFACC15) : Color(hex: 0x334155),
                    cornerRadius: 16,
                    lipHeight: 5
                )
            )
            .disabled(!primaryButtonEnabled)
            .padding(.bottom, 3)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x163459).opacity(0.95), Color(hex: 0x0B1B33).opacity(0.97)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color(hex: 0x67E8F9).opacity(0.65), lineWidth: 2.5)
        )
        .shadow(color: .black.opacity(0.42), radius: 14, y: 6)
    }

    private var primaryButtonEnabled: Bool {
        isUnlocked || points >= bike.price
    }

    private var primaryButtonTitle: String {
        if isEquipped { return "RACE NOW!" }
        if isUnlocked { return "EQUIP \(bike.name.uppercased())" }
        let need = bike.price - points
        if need <= 0 { return "UNLOCK FOR \(bike.price.formatted()) PTS" }
        return "NEED \(need.formatted()) MORE PTS"
    }

    private var primaryTopColor: Color {
        if !primaryButtonEnabled { return Color(hex: 0x475569) }
        if isEquipped { return Color(hex: 0x84E12C) }
        if isUnlocked { return Color(hex: 0x38BDF8) }
        return Color(hex: 0xFFE45E)
    }

    private var primaryBottomColor: Color {
        if !primaryButtonEnabled { return Color(hex: 0x334155) }
        if isEquipped { return Color(hex: 0x22A82E) }
        if isUnlocked { return Color(hex: 0x0284C7) }
        return Color(hex: 0xF59E0B)
    }

    private var primaryLipColor: Color {
        if !primaryButtonEnabled { return Color(hex: 0x1E293B) }
        if isEquipped { return Color(hex: 0x146B1E) }
        if isUnlocked { return Color(hex: 0x075985) }
        return Color(hex: 0xB45309)
    }
}

private struct ArcadeStatBar: View {
    let label: String
    let value: Float
    let startHex: UInt32
    let endHex: UInt32

    var body: some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(Color(hex: 0xBAE6FD))
                .frame(width: 68, alignment: .leading)
                .lineLimit(1)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(hex: 0x091426))
                        .overlay(Capsule().stroke(.white.opacity(0.18), lineWidth: 1))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: startHex), Color(hex: endHex)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(8, geo.size.width * CGFloat(min(1, max(0, value / 100)))))
                }
            }
            .frame(height: 10)

            Text("\(Int(value.rounded()))")
                .font(.system(size: 12, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .frame(width: 28, alignment: .trailing)
        }
    }
}

struct SettingsSheetView: View {
    @Bindable var vm: GameViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false

    var body: some View {
        @Bindable var store = vm.store

        NavigationStack {
            Form {
                Section("Audio & Haptics") {
                    Toggle("Music", isOn: $store.profile.musicEnabled)
                    Toggle("Sound Effects", isOn: $store.profile.sfxEnabled)
                    Toggle("Haptic Feedback", isOn: $store.profile.hapticsEnabled)
                }

                Section("Controls") {
                    Picker("Steering Style", selection: $store.profile.steeringMode) {
                        ForEach(SteeringMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    VStack(alignment: .leading) {
                        HStack {
                            Text("Steering Sensitivity")
                            Spacer()
                            Text("\(Int((store.profile.steeringSensitivity * 100).rounded()))%")
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $store.profile.steeringSensitivity, in: 0.6...1.6, step: 0.1)
                    }
                }

                Section("Progress & iCloud") {
                    HStack {
                        Text("iCloud Sync")
                        Spacer()
                        Text("Automatic")
                            .foregroundStyle(.secondary)
                    }
                    Button("Reset Career Progress", role: .destructive) {
                        confirmReset = true
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        vm.syncAudioSettings()
                        vm.store.persist()
                        dismiss()
                    }
                }
            }
            .onChange(of: vm.store.profile.musicEnabled) { _, _ in vm.syncAudioSettings(); vm.store.persist() }
            .onChange(of: vm.store.profile.sfxEnabled) { _, _ in vm.syncAudioSettings(); vm.store.persist() }
            .onChange(of: vm.store.profile.hapticsEnabled) { _, _ in vm.syncAudioSettings(); vm.store.persist() }
            .onChange(of: vm.store.profile.steeringMode) { _, _ in vm.store.persist() }
            .onChange(of: vm.store.profile.steeringSensitivity) { _, _ in vm.store.persist() }
            .confirmationDialog("Reset all points, bikes, upgrades, and track records?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset Everything", role: .destructive) {
                    vm.store.resetAllProgress()
                    vm.goHome()
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}
