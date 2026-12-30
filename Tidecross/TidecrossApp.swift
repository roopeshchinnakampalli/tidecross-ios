import SwiftUI
import UIKit

final class TidecrossAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        UIDevice.current.userInterfaceIdiom == .pad ? .all : .allButUpsideDown
    }
}

@main
struct TidecrossApp: App {
    @UIApplicationDelegateAdaptor(TidecrossAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            RootContentView()
        }
    }
}
