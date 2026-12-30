import Combine
import RealityKit
import SwiftUI

struct RootContentView: View {
    @State private var vm = GameViewModel()
    @Environment(\.scenePhase) private var scenePhase

    private var track: RaceTrack { vm.store.selectedTrack }

    var body: some View {
        GeometryReader { geo in
            let isPortrait = geo.size.height >= geo.size.width

            ZStack {
                // Vivid sunlit tropical sky backdrop behind the transparent RealityView
                skyBackdrop(isPortrait: isPortrait)
                    .ignoresSafeArea()

                // Native Metal-accelerated 3D RealityKit viewport (iOS 18+ virtual camera, zero AR permissions)
                RealityView { content in
                    content.camera = .virtual
                    content.add(vm.scene.rootEntity)
                    vm.frameSubscription = content.subscribe(to: SceneEvents.Update.self) { event in
                        vm.tick(deltaTime: event.deltaTime)
                    }
                }
                .ignoresSafeArea()

                // Active Native SwiftUI Screen Layer (Portrait-first & Landscape-adaptive)
                switch vm.screen {
                case .home:
                    HomeOverlayView(vm: vm, isPortrait: isPortrait)
                case .tracks:
                    TrackPickerView(vm: vm, isPortrait: isPortrait)
                case .garage:
                    GarageOverlayView(vm: vm, isPortrait: isPortrait)
                case .race:
                    RaceHUDView(vm: vm, isPortrait: isPortrait)
                case .paused:
                    RaceHUDView(vm: vm, isPortrait: isPortrait)
                    PauseOverlayView(vm: vm)
                case .finish:
                    FinishOverlayView(vm: vm)
                }
            }
            .onAppear {
                vm.scene.isPortrait = isPortrait
            }
            .onChange(of: isPortrait) { _, newVal in
                vm.scene.isPortrait = newVal
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .sheet(isPresented: $vm.showSettings) {
            SettingsSheetView(vm: vm)
                .presentationDetents([.medium, .large])
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                vm.handleAppForegrounded()
            case .inactive, .background:
                vm.handleAppBackgrounded()
            @unknown default:
                break
            }
        }
    }

    private func skyBackdrop(isPortrait: Bool) -> some View {
        Group {
            if vm.screen == .garage {
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: 0x1CA8E8), Color(hex: 0x6BE0F2), Color(hex: 0xC6F6FA)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    RadialGradient(
                        colors: [Color(hex: 0xFFF7C2).opacity(0.75), .clear],
                        center: UnitPoint(x: 0.78, y: 0.16),
                        startRadius: 8,
                        endRadius: 240
                    )
                }
            } else {
                ZStack {
                    LinearGradient(
                        colors: track.isNight
                            ? [Color(hex: 0x0B1535), Color(hex: 0x1A365D), Color(hex: 0x22687A)]
                            : [Color(hex: 0x1E90E8), Color(hex: 0x5CC8F7), Color(hex: 0xB8F0FA), Color(hex: 0xFFF2C8)],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    // Bright tropical sun glow in upper sky
                    if !track.isNight {
                        RadialGradient(
                            colors: [Color(hex: 0xFFFBE6).opacity(0.9), Color(hex: 0xFFE58F).opacity(0.35), .clear],
                            center: UnitPoint(x: isPortrait ? 0.82 : 0.76, y: 0.16),
                            startRadius: 6,
                            endRadius: isPortrait ? 220 : 280
                        )
                    }
                }
            }
        }
    }
}
