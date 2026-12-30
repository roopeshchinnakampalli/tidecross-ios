import SwiftUI

struct GarageOverlayView: View {
    @Bindable var vm: GameViewModel

    private var bike: BikeSpec { vm.displayedGarageBike }
    private var upgrades: BikeUpgrades { vm.store.upgrades(for: bike.id) }
    private var isUnlocked: Bool { vm.store.isBikeUnlocked(bike.id) }
    private var isEquipped: Bool { vm.store.profile.equippedBikeID == bike.id }
    private var points: Int { vm.store.profile.points }

    var body: some View {
        HStack(spacing: 16) {
            // Left: Top navigation + drag-to-orbit 3D showroom + bike switcher pill
            VStack {
                HStack {
                    GlassIconButton(icon: "chevron.left", accessibilityLabel: "Back to Home") {
                        vm.goHome()
                    }
                    Text("GARAGE")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .tracking(1.6)
                        .foregroundStyle(.white)
                    Spacer()
                }

                // Transparent drag area over the 3D RealityKit turntable
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                vm.scene.spinGarage(deltaRadians: Float(value.translation.width) * 0.0025)
                            }
                    )

                // Bike switcher pill matching approved mockup
                HStack(spacing: 18) {
                    Button { vm.cycleGarageBike(by: -1) } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .black))
                            .frame(width: 34, height: 34)
                            .background(.white.opacity(0.16), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Text("\(vm.garageBikeIndex + 1) of \(GameCatalog.bikes.count)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .monospacedDigit()

                    Button { vm.cycleGarageBike(by: 1) } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .black))
                            .frame(width: 34, height: 34)
                            .background(.white.opacity(0.16), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(.white.opacity(0.32), lineWidth: 1))
            }

            // Right: Floating Frosted Liquid Glass Spec, Paint & Upgrade Panel
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(bike.name.uppercased())
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                        Text(bike.blurb)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.8))
                            .lineLimit(2)
                    }
                    Spacer()
                    // Points wallet badge
                    HStack(spacing: 5) {
                        Image(systemName: "diamond.fill")
                            .foregroundStyle(Color(hex: 0x38F2E6))
                        Text("\(points.formatted())")
                            .font(.system(size: 14, weight: .black, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.28), in: Capsule())
                }

                // Live Speed / Agility / Weight Stat Bars (Base + Upgrade boost)
                VStack(spacing: 7) {
                    StatBarRow(label: "Speed", value: bike.effectiveSpeed(upgrades: upgrades), tint: Color(hex: 0xFF6B4A))
                    StatBarRow(label: "Agility", value: bike.effectiveAgility(upgrades: upgrades), tint: Color(hex: 0x38F2E6))
                    StatBarRow(label: "Weight", value: bike.effectiveWeight(upgrades: upgrades), tint: Color(hex: 0xFFC53D))
                }

                // 3 Bike Upgrade Tracks (Spend Points to upgrade Engine, Handling, Frame Lv 1 -> 5!)
                VStack(alignment: .leading, spacing: 6) {
                    Text("UPGRADES")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .tracking(1.3)
                        .foregroundStyle(.white.opacity(0.7))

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
                                            .font(.system(size: 10, weight: .bold))
                                        Text(category.title)
                                            .font(.system(size: 11, weight: .bold, design: .rounded))
                                    }
                                    Text("Lv \(lvl)/\(BikeUpgrades.maxLevel)")
                                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                                        .foregroundStyle(Color(hex: 0x5EEAD4))
                                    if let cost {
                                        Text("\(cost) pts")
                                            .font(.system(size: 10, weight: .bold, design: .rounded))
                                            .foregroundStyle(canBuy ? .white : .white.opacity(0.45))
                                    } else {
                                        Text("MAX")
                                            .font(.system(size: 10, weight: .black, design: .rounded))
                                            .foregroundStyle(Color(hex: 0xFFC53D))
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    canBuy ? Color(hex: 0x0F766E).opacity(0.65) : .black.opacity(0.24),
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(canBuy ? Color(hex: 0x38F2E6).opacity(0.8) : .white.opacity(0.16), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(!canBuy)
                        }
                    }
                }

                // 5 Coastal Paint Colorways
                VStack(alignment: .leading, spacing: 6) {
                    Text("COLORWAYS")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .tracking(1.3)
                        .foregroundStyle(.white.opacity(0.7))

                    HStack(spacing: 12) {
                        ForEach(GameCatalog.paints) { paint in
                            let selected = vm.store.profile.paintID == paint.id
                            Button {
                                vm.selectPaint(paint)
                            } label: {
                                Circle()
                                    .fill(Color(hex: paint.bodyHex))
                                    .frame(width: 30, height: 30)
                                    .overlay {
                                        if selected {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 12, weight: .black))
                                                .foregroundStyle(paint.id == "shell" ? .black : .white)
                                        }
                                    }
                                    .overlay(
                                        Circle().stroke(.white, lineWidth: selected ? 2.5 : 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(paint.name)
                        }
                    }
                }

                Spacer(minLength: 2)

                // Primary Unlock / Equip / Ride Action Button
                Button {
                    if isEquipped {
                        vm.startRace()
                    } else {
                        vm.buyOrEquipDisplayedBike()
                    }
                } label: {
                    HStack {
                        Text(primaryButtonTitle)
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .tracking(0.8)
                        Spacer()
                        Image(systemName: isEquipped ? "arrow.right" : (isUnlocked ? "checkmark.circle.fill" : "diamond.fill"))
                            .font(.system(size: 15, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 13)
                    .background(primaryButtonEnabled ? Color(hex: 0xFF5A3C) : Color.gray.opacity(0.45), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!primaryButtonEnabled)
            }
            .padding(18)
            .frame(width: 345)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(.white.opacity(0.32), lineWidth: 1))
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 18)
    }

    private var primaryButtonEnabled: Bool {
        isUnlocked || points >= bike.price
    }

    private var primaryButtonTitle: String {
        if isEquipped { return "RIDE THIS BIKE" }
        if isUnlocked { return "EQUIP \(bike.name.uppercased())" }
        let need = bike.price - points
        if need <= 0 { return "UNLOCK FOR \(bike.price.formatted()) PTS" }
        return "NEED \(need.formatted()) MORE PTS"
    }
}

private struct StatBarRow: View {
    let label: String
    let value: Float
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.85))
                Spacer()
                Text("\(Int(value.rounded()))")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.18))
                    Capsule()
                        .fill(tint)
                        .frame(width: geo.size.width * CGFloat(min(1, max(0, value / 100))))
                }
            }
            .frame(height: 6)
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
