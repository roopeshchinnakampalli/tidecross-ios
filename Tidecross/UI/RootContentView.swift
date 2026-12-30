import Combine
import RealityKit
import SwiftUI

struct RootContentView: View {
    @State private var vm = GameViewModel()
    @Environment(\.scenePhase) private var scenePhase

    private var track: RaceTrack { vm.store.selectedTrack }

    var body: some View {
        ZStack {
            // Dynamic sunlit coastal sky gradient behind the transparent RealityView
            skyBackdrop
                .ignoresSafeArea()

            // Native Metal-accelerated 3D RealityKit viewport (iOS 18+ virtual camera, zero AR permissions needed)
            RealityView { content in
                content.camera = .virtual
                content.add(vm.scene.rootEntity)
                vm.frameSubscription = content.subscribe(to: SceneEvents.Update.self) { event in
                    vm.tick(deltaTime: event.deltaTime)
                }
            }
            .ignoresSafeArea()

            // Active Native SwiftUI Screen Layer
            switch vm.screen {
            case .home:
                HomeOverlayView(vm: vm)
            case .tracks:
                TrackPickerView(vm: vm)
            case .garage:
                GarageOverlayView(vm: vm)
            case .race:
                RaceHUDView(vm: vm)
            case .paused:
                RaceHUDView(vm: vm)
                PauseOverlayView(vm: vm)
            case .finish:
                FinishOverlayView(vm: vm)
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

    private var skyBackdrop: some View {
        Group {
            if vm.screen == .garage {
                LinearGradient(
                    colors: [Color(hex: 0x8ED3CC), Color(hex: 0xD8F1EC), Color(hex: 0xF5E3C8)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else {
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(hex: track.skyTopHex),
                            Color(hex: track.skyMidHex),
                            Color(hex: track.skyHorizonHex)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    // Soft sunlit coastal solar glow
                    RadialGradient(
                        colors: [Color(hex: track.sunHex).opacity(0.65), .clear],
                        center: UnitPoint(x: 0.25, y: 0.26),
                        startRadius: 10,
                        endRadius: 240
                    )
                }
            }
        }
    }
}
