# Tidecross (Native iPhone & iPad)

100% native **SwiftUI + RealityKit** coastal motorbike racing game for iPhone and iPad — zero WebView, zero third-party packages.

Race across 5 sunlit low-tide sandbars toward the lighthouse while the returning tide chases you. Collect shimmering **Sea Gems** and **Gold Tide Gems**, shove rivals off your line, charge **Surge** on the wet sand edge, and spend your **Points** in the 3D Garage to unlock all 6 bikes and upgrade Engine, Handling, and Frame.

## Run on Your iPhone or iPad

1. Clone this repository on your Mac:
   ```bash
   git clone https://github.com/roopeshchinnakampalli/tidecross-ios.git
   cd tidecross-ios
   open Tidecross.xcodeproj
   ```
2. In **Xcode**, click **Tidecross** in the left navigator → **Signing & Capabilities** → select your **Apple Developer Team**.
3. Pick your plugged-in **iPhone** or **iPad** (or an iOS Simulator) and press **Run (▶)**.

## Tech Stack (100% Apple Native)
- **SwiftUI** — Home, 5-Track Picker, 3D Garage & Upgrades, Live Race HUD, Pause, Finish, Settings
- **RealityKit (`RealityView`)** — Metal-accelerated 3D sandbar, procedural bikes/riders, glowing Sea Gems, lighthouse, chasing wave wall, and spray
- **AVAudioEngine + UIKit Haptics** — Real-time engine synth, rising surf, coastal music, sound effects, and Taptic Engine feedback
- **UserDefaults + iCloud (`NSUbiquitousKeyValueStore`)** — Automatic progress sync across iPhone & iPad
- **GameKit** — Native Apple Game Center authentication & leaderboards
