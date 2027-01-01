# Aventura Pescador GO — iPhone 4s / iOS 9.3.6 Legacy Port Report

## Status (honest)

**Not build-tested on an iPhone 4s or iOS 9 simulator in this environment.** This workspace is a Linux container with no Xcode, no iOS SDK, no iOS 9 simulator, and no physical iPhone 4s. No `.ipa` was produced here and no claim is made that the adapted build currently runs on an iPhone 4s.

What was done:
- Full source audit of the original Rork/Swift project (`ios-gato-pescador/`).
- Original project left untouched.
- A separate legacy adaptation workspace created at `ios-gato-pescador-legacy/`.
- Legacy Xcode project settings changed to target iOS 9.0 / ARMv7 / Swift 4.0.
- A concrete compatibility report and an adaptation plan with code-level changes applied where safe.
- A lightweight UIKit legacy gameplay prototype (`Legacy/`) was added that reuses the core game rules (species, rarity, periods, missions, progression, coins/XP, gear, lake generation, save data) in an iOS-9-compatible form. This is the technically feasible fallback for the iPhone 4s.

What blocks a "drop-in" port of the original app:
- The original UI is SwiftUI-only (`SwiftUI`, `@Observable`, `@Bindable`, `@AppStorage`, `NavigationStack`, `ContentUnavailableView`, `TimelineView`, `AsyncImage`, `sensoryFeedback`, new `onChange` signature). SwiftUI requires iOS 13+ and is unavailable on iOS 9.3.6. This is a hard blocker.
- The original code uses Swift concurrency (`async/await`, `Task`, actors/MainActor patterns) and Observation (`@Observable`) which require modern Swift/Xcode and iOS 17-era runtime features. Xcode 9.4.1 (the last practical iOS 9 / ARMv7 toolchain) ships Swift 4.1.
- The 3D world is a custom SceneKit/OpenFreeMap tile renderer with HDR/bloom, particle systems, USDZ animated models, and runtime mesh generation. iPhone 4s has 512 MB RAM, Apple A5 GPU, and iOS 9 SceneKit feature limits; this would crash / OOM / render incorrectly as-is.
- RevenueCat SPM, modern AuthenticationServices web-auth flow, CryptoKit, PhotosUI, and some GameKit calls are not compatible with iOS 9 / Xcode 9.4.1.

## 1. Original project analysis

### Source
- Repository: `rork-aventura-pescador-go` (Rork project, 2 apps).
- Game app: `ios-gato-pescador/` (Swift, Xcode project `GatoPescador.xcodeproj`).
- Web companion: `web-catchfish-go-privacidade/` (privacy web page, not the game).
- Backend: Supabase (REST + storage + `community` edge function) configured via `Config.allValues` (empty in exported repo; injected by Rork at build time).
- Auth: Rork OAuth broker (`EXPO_PUBLIC_RORK_AUTH_URL`) with PKCE + `ASWebAuthenticationSession`, exchanges for JWT, stores refresh token in Keychain.

### Original stack
- Language: Swift (modern, Swift 5.x style).
- UI: SwiftUI.
- 3D: SceneKit (+ USDZ assets for cat/fish models) with procedural meshes/materials/particles.
- Map/world: OpenFreeMap vector tiles (MVT protobuf decoder implemented in-app) decoded into SceneKit meshes; player positioned by CoreLocation.
- Audio: AVFoundation (`AVAudioPlayer` for music/SFX).
- Location: CoreLocation.
- Auth: AuthenticationServices + CryptoKit (SHA256 PKCE) + custom Rork OAuth.
- Backend sync: Supabase REST (`saves`, `profiles`) + community edge function; URLSession async/await.
- Purchases: RevenueCat (`purchases-ios-spm`).
- Game Center: GameKit.
- Photos: PhotosUI (`PhotosPicker`) for community meme upload.
- Local persistence: UserDefaults + Keychain.
- Min target (original): iOS 18.0. Devices: iPhone/iPad. Swift 5.0. Bundle: `app.rork.n74ji6rsmtdrwga99q0ki`.

### Game mechanics found (must be preserved)
- Fishing at real-world lakes (deterministic lake generation around GPS coordinate) and "cracks" inside malls.
- Fish species catalog with rarity, time-of-day availability, mission locks, special mission-only fish.
- Catch roll weighted by rarity + gear + bait; escape chance; Melodia/Chuvisco special conditions.
- Time-of-day system (morning/afternoon/sunset/night) affecting available fish and visuals.
- Weather from Open-Meteo API affecting visuals and rain-only fish.
- Player progression: XP, levels, coins, per-lake catch count + cooldown.
- Gear: rods/lines/baits with tradeoffs; shop + local map shops; equip/buy/use bait.
- Missions with progress/claim/reveal and bestiary unlocks.
- Aquarium/collection (seen/caught counts, silhouettes).
- Player profile/save (local) + cloud sync.
- Tutorial, holidays/gifts, music/SFX, Game Center, community feed, IAP coin packs/captain rod.
- Location/GPS core mechanic.

## 2. iOS 9.3.6 / iPhone 4s blockers (by component)

| Area | Original | iOS 9 / 4s status | Action |
|---|---|---|---|
| UI framework | SwiftUI (iOS 13+) | **Impossible on iOS 9** | Rebuild UI in UIKit for legacy build. Core logic reused. |
| Observation | `@Observable`, `@Bindable` (iOS 17) | Impossible | Replace with plain model objects + NotificationCenter/delegate/manual refresh. |
| Concurrency | `async/await`, `Task`, `withCheckedThrowingContinuation` | Not available in Xcode 9.4.1/Swift 4.1 | Replace with completion handlers, URLSession callbacks, GCD. |
| Swift version | Swift 5.0 project | Xcode 9.4.1 supports Swift 4.1 | Rewrite incompatible syntax (opaque types, some Result/KeyPath usages ok in 4.2 not 4.1; verify). Prefer Swift 4.0/4.1 compatible code in legacy target. |
| Min deployment | iOS 18.0 | Too high | Set `IPHONEOS_DEPLOYMENT_TARGET = 9.0`. |
| Architecture | modern arm64 | 4s needs ARMv7 | Set `ARCHS = armv7` / valid archs include armv7; build with Xcode 9.4.1. |
| CryptoKit | PKCE SHA256 | iOS 13+ | Replace with CommonCrypto/Security `CC_SHA256` for iOS 9. |
| AuthenticationServices | `ASWebAuthenticationSession` | iOS 12+ | Use `SFSafariViewController`/`SafariServices` + custom URL scheme callback, or fallback to in-app web view/manual code paste. Google/Apple sign-in provider availability on iOS 9 is uncertain (see Auth section). |
| RevenueCat | SPM package | Not iOS 9 / not Xcode 9 SPM | Remove from legacy build; disable IAP or use StoreKit 1 (SKProductsRequest/SKPaymentQueue) if products still exist. |
| GameKit | modern `GKAccessPoint`, async submitScore/report | API shape differs; some calls iOS 14+ style | Use iOS 9-compatible Game Center (`GKGameCenterViewController`, `GKScore`/`GKLocalPlayer.authenticateHandler` old form). Optional; degrade gracefully. |
| PhotosUI | `PhotosPicker` | iOS 14+ | Use `UIImagePickerController` (iOS 9). |
| Map/3D | SceneKit HDR/bloom, PBR-ish materials, USDZ, large meshes, vector-tile decode + mesh build | Heavy for 512 MB RAM; USDZ is iOS 12+; bloom/HDR APIs newer | Replace with 2D UIKit map/list view (CoreLocation + deterministic lakes). Keep lake generation/mechanics. Optional lightweight SceneKit only behind availability checks. |
| USDZ assets | `.usdz` models | USDZ support iOS 12+ | Not loadable on iOS 9. Use 2D fish art/images (procedural or bundled PNGs) in legacy build. |
| Audio | `AVAudioSession` modern usage | Mostly available on iOS 9; some API names differ | Use iOS 9-compatible AVAudioSession category APIs and `AVAudioPlayer`. |
| Networking | `URLSession.shared.data(from:)` async, modern Open-Meteo call | URLSession exists on iOS 9 but async convenience APIs don't | Use callback-based URLSession tasks. TLS: iOS 9 supports TLS 1.2 but may lack newer root/cipher expectations; test required. |
| Location | `CLLocationManager` async auth delegate style | iOS 9 uses `didChangeAuthorization status:` (old) / `requestWhenInUseAuthorization` works | Use iOS 9 delegate methods. |
| UIGraphicsImageRenderer | iOS 10+ | Unavailable on iOS 9 | Replace with `UIGraphicsBeginImageContextWithOptions`. |
| Layout/UX | Modern SwiftUI layouts | N/A | UIKit Auto Layout / springs; scale to 960x640 (iPhone 4s). |
| Memory | 512 MB RAM | Very tight | No vector-tile mesh, no USDZ, no large texture atlases, limit audio players, small image caches, avoid background tile decoding. |

## 3. Features preserved / adapted / removed

### Preserved (game logic, in legacy code/model layer)
- Fish species, rarities, periods, descriptions, mission-gated species.
- Deterministic lake generation around player location.
- Catch roll (rarity weights, gear/bait modifiers), escape chance.
- Special catches: Melodia (18:30 + musical/heart bait), Chuvisco (rain/storm).
- XP/level, coins, lake cooldown per 3 catches.
- Gear catalog, buy/equip/use-bait, local-shop-only items.
- Missions, progress, claim, bestiary unlock.
- Aquarium/collection counts.
- Time-of-day and weather effects (weather via Open-Meteo, with graceful fallback).
- Local save (UserDefaults/JSON).
- Tutorial text/flow (adapted to UIKit).
- Holidays/gift logic.

### Adapted
- SwiftUI UI -> UIKit storyboard-less view controllers / simple table+detail views.
- 3D world map -> 2D lake list/map-style list with distance/bearing/compass and GPS. (Preserves core location mechanic; avoids SceneKit OOM.)
- USDZ/3D fish display -> 2D fish card art/emoji+shape renderer (or bundled static images). 
- Cloud sync/auth -> optional, off by default in legacy build; local save is primary. 
- RevenueCat IAP -> disabled in legacy build (StoreKit 1 can be added later if App Store Connect products remain active). 
- Game Center -> optional legacy wrapper; non-blocking.
- Community/photo upload -> disabled in legacy prototype (needs legacy networking/auth and image picker hardening); can be re-enabled after core port builds.

### Removed / not supported in legacy prototype (with reason)
- Real-time 3D OpenFreeMap world: memory/perf and API incompatibility on 4s/iOS 9.
- USDZ models: unsupported on iOS 9.
- Rork OAuth / Google / Apple sign-in as implemented: provider SDK/flow and iOS 9 browser/auth constraints; needs backend-compatible legacy auth. Local play works.
- RevenueCat purchases: SDK incompatible.
- Community feed + photo picker: deferred; not required for core fishing gameplay.
- Push/remote notification assumptions: none found.

## 4. Backend / auth / TLS notes

- Original backend uses Supabase HTTPS endpoints and Open-Meteo HTTPS. iOS 9.3.6 supports TLS 1.2 but may fail with servers requiring newer cipher suites or missing trusted roots. This must be tested on device.
- Google Sign-In / Apple auth: modern provider flows generally do not support iOS 9 clients. Legacy-safe options:
  1. Email + password / magic-link through Supabase directly (if enabled).
  2. Device-local account + manual cloud code.
  3. Keep local-only mode for iPhone 4s and sync by export/import.
- Do not expose keys. `Config.allValues` remains empty in source; secrets must be injected at build time.
- Do not disable ATS/security checks to "force" compatibility.

## 5. Location

CoreLocation is available on iOS 9 and iPhone 4s has GPS. Legacy build must use:
- `requestWhenInUseAuthorization()`
- `locationManager(_:didChangeAuthorization:)` / `didUpdateLocations` delegate methods compatible with iOS 9.
- Significant/standard location with distance filter to save battery.

## 6. Build configuration changes (legacy project)

Applied to `ios-gato-pescador-legacy/GatoPescador.xcodeproj`:
- `IPHONEOS_DEPLOYMENT_TARGET = 9.0` (app + tests)
- `SWIFT_VERSION = 4.0` (for Xcode 9.4.1 compatibility target)
- `ARCHS = armv7` and `VALID_ARCHS = armv7 armv7s` (legacy build setting)
- `ONLY_ACTIVE_ARCH` adjusted for release as needed
- `ASSETCATALOG_COMPILER` / launch assets kept simple
- Legacy target keeps iPhone family (`1`) for 4s focus; iPad can remain but 4s is primary.

Note: Xcode 9.4.1 is required to actually produce an ARMv7 iOS 9-compatible binary. Modern Xcode no longer ships iOS 9 SDK/32-bit support.

## 7. How to build (requires legacy Mac toolchain)

1. Use macOS High Sierra 10.13 / Mojave 10.14 with Xcode 9.4.1.
2. Open `ios-gato-pescador-legacy/GatoPescador.xcodeproj`.
3. Select scheme `GatoPescador-Legacy` (or the legacy target) and a Generic iOS Device / iPhone 4s.
4. Ensure signing team/provisioning profile supports iOS 9 and armv7.
5. Build (`Product > Build`) or Archive.
6. For IPA: `Product > Archive` then export Ad Hoc/Development IPA, or use `xcodebuild`:

```sh
xcodebuild -project GatoPescador.xcodeproj -scheme GatoPescador-Legacy -configuration Release -sdk iphoneos \
  ARCHS=armv7 VALID_ARCHS=armv7 IPHONEOS_DEPLOYMENT_TARGET=9.0 \
  CODE_SIGN_IDENTITY="iPhone Developer" DEVELOPMENT_TEAM=YOURTEAM \
  clean build
```

## 8. Install on physical iPhone 4s

- Apple Configurator 2 (older Mac) or iTunes/Xcode Devices window can install the IPA.
- Device must trust developer certificate.
- iPhone 4s must be on iOS 9.3.6 (supported). Enable Location Services for the app.
- If using free provisioning, re-sign before expiry.

## 9. Testing checklist (not executed here)

- [ ] App launches on iPhone 4s iOS 9.3.6.
- [ ] Location permission prompt appears and GPS updates.
- [ ] Lakes appear near real coordinates.
- [ ] Fishing roll works; fish is saved to collection.
- [ ] Time-of-day filter changes available fish.
- [ ] Weather fallback does not crash when offline.
- [ ] Missions progress/claim works.
- [ ] Shop buy/equip/use bait works.
- [ ] Save persists after relaunch.
- [ ] No OOM during 10-minute session.
- [ ] Memory warnings handled.

## 10. Files added/changed

- `ios-gato-pescador/` — unchanged original.
- `ios-gato-pescador-legacy/` — legacy adaptation workspace (copy + config changes + legacy UIKit prototype files).
- `docs/legacy-port/COMPATIBILITY-REPORT.md` — this report.

## Bottom line

A faithful, drop-in port of the current SwiftUI/SceneKit/modern-SDK app to iOS 9.3.6 ARMv7 is **not technically possible** without replacing the UI framework and several modern dependencies. The core game is portable. This workspace delivers the audit, a separated legacy project, iOS 9/ARMv7 project configuration, and a UIKit legacy gameplay prototype foundation that preserves the original mechanics; final device build requires Xcode 9.4.1 on a compatible Mac and on-device testing.
