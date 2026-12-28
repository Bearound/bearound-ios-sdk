# 🐻 ``BearoundSDK``

[![CocoaPods](https://img.shields.io/cocoapods/v/BearoundSDK.svg)](https://cocoapods.org/pods/BearoundSDK)

Swift SDK for iOS — secure BLE beacon detection and indoor positioning by Bearound.

> [!TIP]
> **⚡ Set it up with an AI agent.** Don't wire the iOS background integration by hand — hand [one prompt](./AI-AGENT-SETUP.md) to your AI coding agent (Claude Code, Cursor, Copilot) and let it pilot the whole install, pausing only for the few human-only steps. → [Set up with an AI agent](#set-up-with-an-ai-agent)

[![Agent setup prompt](https://img.shields.io/badge/Agent_setup_prompt-open_%26_copy-2563eb?style=for-the-badge)](./AI-AGENT-SETUP.md)

## Overview

BearoundSDK provides BLE beacon detection and indoor location technology for iOS applications. The SDK offers real-time beacon monitoring, delegate-based event callbacks, automatic API synchronization, and comprehensive device telemetry.

**Current version:** the badge above always shows the latest published release. The source of truth is the `spec.version` in [`BearoundSDK.podspec`](BearoundSDK.podspec) — this README intentionally does not hardcode a version number.

> **Version 2.0 Breaking Changes**: Complete SDK rewrite with new architecture. See migration guide below.
> **Version 2.3 Breaking Changes**: `foregroundScanInterval`/`backgroundScanInterval` replaced by `scanPrecision` (`.high`/`.medium`/`.low`). See Advanced Configuration.
> **Version 3.0 migration** removed the old `BeAroundLocationCapture` type and its start and completion callbacks. Current versions can include coordinates in the payload. See [Location and beacon detection](#location-and-beacon-detection) and the [changelog](CHANGELOG.md).

## Topics

### Features

- **Real-time Beacon Detection**: Continuous monitoring using CoreLocation and CoreBluetooth
- **Delegate-Based Architecture**: Clean, protocol-based event handling with `BeAroundSDKDelegate`
- **Automatic API Synchronization**: Configurable sync intervals for beacon data
- **Smart Scanning Mode**: Configurable scan precision (high/medium/low) with automatic duty cycle management
- **Background Support**: Seamless transition between foreground and background modes
- **Bluetooth Metadata**: Optional enhanced beacon data (firmware, battery, temperature)
- **User Properties**: Attach custom user data to all beacon events
- **Robust Error Handling**: Circuit breaker pattern with exponential backoff retry logic
- **Comprehensive Device Info**: Automatic collection of device telemetry
- **Type-Safe API**: Modern Swift with proper type safety

### Requirements

- **Minimum iOS version**: 13.0+
- **Swift**: 5.0+
- **Xcode**: 11.0+
- **Bluetooth** — the primary detection path (Bluetooth eye). No Location permission is required for foreground/background detection.
- **Location** is optional for Bluetooth detection. The SDK uses Always authorization and Precise Location for beacon region monitoring. See [Runtime Permissions](#runtime-permissions).

The podspec declares iOS 13. Check the deployment targets your installed Xcode supports.
For example, Xcode 27.3 requires iOS 15 or later when building for the simulator.
If you support older devices, use a compatible toolchain and check the deployment target
of every embedded framework. A framework built for a newer OS can fail at launch on an
older device with `dyld: Symbol not found`. See the [legacy device checklist](docs/LEGACY-IOS-DEVICES.md).

### Installation

#### CocoaPods

Add to your `Podfile`:
```ruby
pod 'BearoundSDK', '~> 3.4'
```

Then run:
```bash
pod install
```

#### Manual Integration

1. Build the XCFramework: `./build_framework.sh`
2. Add `build/BearoundSDK.xcframework` to your project
3. Embed & Sign in your target's Frameworks

#### Swift Package Manager (SPM)

Not available yet — the repository does not ship a `Package.swift`. SPM support is planned; use CocoaPods or the manual XCFramework in the meantime.

**Note**: Keep the SDK version updated. Check for the latest releases on the repository.

### Set up with an AI agent

Instead of wiring the intricate iOS background setup by hand, hand it to an **AI coding agent** (Claude Code, Cursor, Copilot, …). This README is written to be **agent-readable** — the agent reads it and does the whole integration. There's one ready-made prompt to give it:

[![Agent setup prompt](https://img.shields.io/badge/Agent_setup_prompt-open_%26_copy-2563eb?style=for-the-badge)](./AI-AGENT-SETUP.md)

Open [`AI-AGENT-SETUP.md`](./AI-AGENT-SETUP.md) and click the **copy icon** on its code block — GitHub shows one on every code block, and it drops the prompt on your clipboard. Then paste it into your agent with your app's repo open. Web-capable agents can fetch its [raw URL](https://raw.githubusercontent.com/Bearound/bearound-ios-sdk/main/AI-AGENT-SETUP.md) directly.

**The agent will pause for these human-only steps** — they need your Apple account and a physical device, so no SDK or agent can do them:

- **Xcode → Push Notifications capability** on your app target, signed with **your** push-enabled App ID / provisioning profile. Set `aps-environment` to `development` for Debug and `production` for Release — see [Push Notifications & Push Token](#push-notifications--push-token).
- **Xcode → Background Modes capability** → enable **Remote notifications** (plus **Location updates** and **Uses Bluetooth LE accessories**).
- **On device**, enable Background App Refresh for background tests. Test Always and Precise Location when your app needs beacon region monitoring.

Prefer to wire it by hand? Everything the prompt references is spelled out in the sections below.

### Required Permissions

Add the following key to your `Info.plist` (required — Bluetooth is the primary detection path):

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>This app uses Bluetooth to detect nearby Bearound beacons.</string>
```

That single Bluetooth permission also covers the **encounter layer**: besides listening
for beacons, the device advertises a fixed Bearound service and recognises other
SDK-carrying devices nearby, reporting "saw identifier X at Y dBm" in the regular sync.
Nothing stable goes on the air (a random identifier rotating every 15 minutes), there is
no extra prompt, and no additional `Info.plist` key — it runs whenever scanning runs and
stops with `stopScanning()`. In foreground the device also interleaves an iBeacon-format
frame with a reserved major (`65535`) so nearby devices' region monitoring can fire on
its proximity; that frame is filtered out of detection on every receive path.

For foreground location requests, include `NSLocationWhenInUseUsageDescription`. Add `NSLocationAlwaysAndWhenInUseUsageDescription` if you also request Always. Describe your actual use of location in these strings.

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>We use your location to show nearby content.</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
<string>We use your location in the background to deliver timely notifications.</string>
```

#### Wi-Fi observations (optional)

Alongside each beacon sighting the SDK can report the **access point the device is joined
to**.

##### Turning it on — two steps

**1. Add the capability** (Xcode, one-time — this is not a runtime prompt):

> Select your app target → **Signing & Capabilities** → **+ Capability** → **Access WiFi
> Information**

Xcode adds it to your `.entitlements` file:

```xml
<key>com.apple.developer.networking.wifi-info</key>
<true/>
```

The capability must also be enabled on your App ID in the Apple Developer portal — Xcode
usually handles that with automatic signing. If your provisioning profile is managed
manually, regenerate it after enabling the capability, otherwise the build installs but iOS
silently returns nothing.

**2. Request location authorization** when the user enables a feature that needs it.

```swift
BeAroundSDK.shared.requestLocationAuthorization(.whenInUse)
```

With the location-based Wi-Fi access path, enable Precise Location and test on a connected device.
When In Use covers foreground use. For background observations, test the Always path separately.
An entitlement and permission alone cannot guarantee a connected access point or a background
callback. If iOS returns no access point, the SDK omits the Wi-Fi fields. Bluetooth detection
can continue.

The identity that matters is `apId`: a one-way SHA-256 hash of the access point's hardware
address, canonicalised so that the same router yields the same identifier on iOS and on
Android.

> **`ssid` and `network.wifiSSID` carry the network name**, sent alongside the hashed
> `apId`. Because a network name identifies a place (and at home a household), both are
> personal data and ship only while Wi-Fi collection is on. `configure(collectWifi: false)` drops them with the rest of the Wi-Fi
> block; see [Controlling what the SDK collects](#controlling-what-the-sdk-collects).

> **What iOS can and cannot give.** There is no public API for scanning neighbouring
> networks — iOS reports only the access point you are connected to, and its signal-strength
> value proved unreliable in practice (it measured `0` on real hardware), so the SDK
> deliberately sends **no RSSI** rather than a fabricated one. Android fills the same
> structure with the neighbours and their real dBm.
>
> `network.apId` joins `network.wifiSSID`: a stable identifier for the access point,
> reported next to the name rather than instead of it.

> **When does the Bluetooth prompt appear?** The first time your code touches
> `BeAroundSDK.shared`, the SDK creates its `CBCentralManager` — and iOS shows the
> Bluetooth authorization prompt at that exact moment (if not yet determined). You
> control the timing by controlling when you first access the singleton. Keep in mind
> that for terminated-app wake-up the singleton must be touched inside
> `application(_:didFinishLaunchingWithOptions:)` (see Quick Start).

#### Wi-Fi visit matching

From 3.14.0 the SDK can also detect a visit at a place through the Wi-Fi network the device is
joined to, on places configured for it. Visits are reported as ordinary `visit` events.

It needs what [Wi-Fi observations](#wi-fi-observations-optional) already needs, nothing more:

- the **Access WiFi Information** capability (`com.apple.developer.networking.wifi-info`)
  on your app target;
- location authorisation **Always**, which iOS also requires for visit detection.

The SDK requests no new permission. Without the entitlement or the authorisation it stays
inert and everything else behaves as before; `BeAroundSDK.shared.diagnostics().wifiStatus`
says why (`missingEntitlement`, `locationNotAuthorized`, `notConnected` or `ready`).

On iOS only the network the device is joined to is visible. `configure(collectWifi: false)`,
`collectLocation: false` or disabling visit detection switch it off.

#### Dwell sampling

This feature is listed under [Unreleased](CHANGELOG.md#unreleased). The iOS 3.18.0 framework packaged with the [Unity SDK](https://github.com/Bearound/bearound-unity-sdk) predates it.

On places configured for it, the SDK confirms a stay with a short series of fresh location fixes
after the device enters the place's geofence, one `/ingest` request per fix
(`syncTrigger: "dwell"`). The pace comes with the place configuration; the SDK caps it at one
fix every 30 s, 60 min per stay and 8 stays per day, and ends early on geofence exit, when the
device moves away from the place, in Low Power Mode or at 20% battery or less while not charging.

It needs what visit detection already needs (location authorisation **Always**, Precise
Location, `collectLocation` on) plus `location` in `UIBackgroundModes`, which background beacon
detection already requires. While it runs, iOS shows the location arrow in the status bar.
`configure(collectLocation: false)` or disabling visit detection switch it off.

#### Advertising identifier (IDFA — optional)

The SDK can report the **IDFA**, the identifier iOS provides for advertising.

**The SDK never shows the App Tracking Transparency prompt by itself.** When (and whether)
to ask is your app's decision. Two steps:

1. Add the usage description to your `Info.plist`:

```xml
<key>NSUserTrackingUsageDescription</key>
<string>We use this identifier to measure visits and show you more relevant offers.</string>
```

2. Ask at the moment your flow chooses, with the app in the foreground (iOS silently ignores
   the request in any other state):

```swift
BeAroundSDK.shared.requestTrackingAuthorization { status in
    // "authorized" | "denied" | "restricted" | "notDetermined" | "unavailable" (iOS < 14)
    print("ATT: \(status)")
}
```

If your app already asks through `ATTrackingManager.requestTrackingAuthorization` directly,
skip step 2: the SDK reads the resulting status either way. Until tracking is authorised,
payloads carry no IDFA; every other feature is unchanged.

Safe to call on every launch: iOS shows the dialog only once per install, and later calls
return the stored decision with no UI. To read the state without prompting, use
`BeAroundSDK.trackingAuthorizationStatus()`.

> **Upgrading from 3.9.x**: earlier versions raised the prompt automatically after
> `configure()` whenever the key was present. That no longer happens, so an app that relied
> on it must now call `requestTrackingAuthorization()` itself. `requestTrackingOnStart` is
> deprecated and ignored.

The payload carries `device.permissions.advertisingId` only while authorised, plus
`trackingAuthorization` always — so a refusal is distinguishable from a prompt that was never
shown.

> **App Store**: prompting for tracking obliges you to declare it in your **privacy label**
> (App Privacy → Tracking). Add the key and the call only when you intend to collect the IDFA.

If your app collects the IDFA for its own purposes but you do not want it sent to Bearound,
pass `collectAdvertisingId: false` — see
[Controlling what the SDK collects](#controlling-what-the-sdk-collects). It keeps the
identifier out of every payload even if your app authorises tracking on its own, and turns
`requestTrackingAuthorization()` into a call that only reports the current status.

For background mode support, add:

```xml
<key>UIBackgroundModes</key>
<array>
   <string>fetch</string>
   <string>location</string>
   <string>processing</string>
   <string>bluetooth-central</string>
</array>
```

For BGTaskScheduler support (iOS 13+), declare **both** task identifiers the SDK registers (see `BackgroundTaskManager`):

```xml
<key>BGTaskSchedulerPermittedIdentifiers</key>
<array>
   <string>io.bearound.sdk.sync</string>
   <string>io.bearound.sdk.processing</string>
</array>
```

- `io.bearound.sdk.sync` — `BGAppRefreshTask`, the **periodic reconciliation**: a short background execution (~30s) that requests to run no earlier than the configured interval, checks the current scan health, opens a short BLE collection window only when needed, and syncs pending data through the existing pipeline.
- `io.bearound.sdk.processing` — `BGProcessingTask`, longer opportunistic execution (requires network).

Both are registered with a single call: `BeAroundSDK.shared.registerBackgroundTasks()` in `application(_:didFinishLaunchingWithOptions:)`. If either identifier is missing from `Info.plist`, that task silently never runs.

#### Periodic reconciliation — configuration

The reconciliation cadence is configurable at `configure(...)` time:

```swift
BeAroundSDK.shared.configure(
    businessToken: "your-business-token-here",
    periodicReconciliationEnabled: true,      // default: true
    periodicReconciliationInterval: 10 * 60,  // default: 20 min (accepted range: 10 min – 24 h)
    periodicScanDuration: 12                  // default: 12s (clamped to 3–15s)
)
```

Out-of-range values are clamped with a diagnostic log rather than honored — these bounds are product guard rails, not bureaucracy: an interval below 10 minutes turns into scan+radio+upload many times per hour on devices where iOS grants a generous budget (the end user's battery pays for it), and a scan window past 15s eats the task's ~30s total budget, making every run expire — which teaches iOS to stop granting executions at all.

To disable the layer entirely (pending future requests are cancelled):

```swift
BeAroundSDK.shared.configure(
    businessToken: "your-business-token-here",
    periodicReconciliationEnabled: false
)
```

**Scheduling.** The interval sets the earliest time the task may run. iOS decides whether and when to schedule it based on app usage, battery and system conditions. Do not rely on periodic execution after a user force-quit. CoreBluetooth and CoreLocation remain the primary detection paths.

**What one execution does.** The task always re-arms the next attempt first. Then, honoring the host's intent and the device state: if the host called `stopScanning()`, it only drains pending data (never arms a scan); in Low Power Mode or serious/critical thermal state it never opens a new scan window (at most synchronizes what's already collected); otherwise it revives the BLE scan if iOS dropped it (or refreshes a live one), waits up to `periodicScanDuration` for data, and syncs through the SDK's normal single-flight pipeline — same persistence, same batching, same background `URLSession`.

**Important**: The user must allow at least Location or Bluetooth access for the SDK to function properly (the SDK errors via `didFailWithError` when both are denied).

### Push Notifications & Push Token

The SDK captures the device's **APNs push token automatically** and sends it to the backend (mapped to the stable `deviceId`) so the device can be targeted for push — both the silent/background sync the SDK uses today and user-facing notifications in the future.

#### What the SDK does for you (no code required)

As soon as you call `BeAroundSDK.shared.configure(...)`, the SDK:

1. Triggers APNs registration (`registerForRemoteNotifications()`) — this only fetches the token and does **not** prompt the user.
2. Captures the token from your `AppDelegate` via method swizzling (the same technique Firebase/OneSignal use), even if your app never implements `didRegisterForRemoteNotificationsWithDeviceToken`.
3. Sends it with the next sync (as `device.pushToken`) plus `device.apnsEnvironment` (`sandbox`/`production`, so the backend routes to the right APNs host). Re-sends when the token changes **or** after 7 days (self-healing heartbeat).
4. Handles Bearound **silent pushes** (`content-available` carrying a `"bearound"` marker) by waking, refreshing the BLE scan and syncing — also via swizzle, no code required.

You do **not** need to write any token-forwarding code.

#### ⚠️ The one step you MUST do (it cannot be automated)

Enable the **Push Notifications** capability in your app target — this adds the signed `aps-environment` entitlement, which no SDK can add on your behalf:

> Xcode → your target → **Signing & Capabilities** → **+ Capability** → **Push Notifications**

For the **silent background sync** to wake the app, also enable **Background Modes** and check **Remote notifications** (plus **Location updates** and **Uses Bluetooth LE accessories**):

> **+ Capability** → **Background Modes** → ✅ Remote notifications

Without the Push Notifications capability, APNs will not issue a token and there is nothing to capture.

#### Showing user-facing notifications (separate from the token)

Fetching the token needs **no** user permission. Asking permission to **display** alerts/banners (`UNUserNotificationCenter.requestAuthorization`) shows a system prompt and is intentionally left to you — call it when it makes sense in your UX, only if/when you plan to send *visible* notifications.

#### Opting out / manual mode

If you prefer to forward the token yourself (e.g. you already manage `UNUserNotificationCenter`, or your app has no classic `AppDelegate`), disable the automatic capture by adding to your **Info.plist**:

```xml
<key>BearoundAppDelegateProxyEnabled</key>
<false/>
```

Then forward the token manually from your `AppDelegate`:

```swift
func application(_ application: UIApplication,
                 didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    let token = deviceToken.map { String(format: "%02x", $0) }.joined()
    BeAroundSDK.shared.setPushToken(token)
}
```

#### React Native & Flutter

The capture lives in the native `configure()`, so it works **automatically** in the React Native and Flutter wrappers too — the swizzle runs on the app's native `AppDelegate` (RN's / Flutter's) when you call `configure()` from JS/Dart. The **Push Notifications capability** still has to be enabled in the wrapper app's iOS target (the unavoidable manual step above).

### Push Receipt & Open Measurement

For pushes the backend sends with a `bearound: { sid, d, tr }` marker (measurable sends, as
opposed to the sync scheduler's plain silent pushes), the SDK reports two events back to the
Bearound tracker, as `GET {tr}/v1/push:received?d=…` and `GET {tr}/v1/push:open?d=…`. `d` is a
delivery context the backend sealed for this device, so the request carries no credential:

- **`received`**: the notification reached the device. Reuses the same silent-push handling
  described above; no extra code required.
- **`opened`**: the user tapped the notification. Detected by swizzling
  `UNUserNotificationCenter.setDelegate:`, so whatever delegate your app installs (now or
  later) gets patched automatically. If your app never sets a delegate, the SDK installs a
  minimal one that preserves the default system presentation behavior for your own
  notifications.

Both events go through a small persisted queue (separate from the beacon batch queue),
delivered best-effort with retry, so a tap that cold-launches the app before `configure()`
runs is not lost.

You do **not** need to write any code for this to work, **unless** you opted out via
`BearoundAppDelegateProxyEnabled = NO` above. In that case, call these from your own
`UNUserNotificationCenterDelegate`:

```swift
func userNotificationCenter(_ center: UNUserNotificationCenter,
                             didReceive response: UNNotificationResponse,
                             withCompletionHandler completionHandler: @escaping () -> Void) {
    BeAroundSDK.shared.handleNotificationResponse(response)
    // ... your own handling ...
    completionHandler()
}
```

Or, if you only have the raw `userInfo` (e.g. a bridge like the RN Expo plugin's
`didReceiveRemoteNotification` override):

```swift
BeAroundSDK.shared.trackNotificationReceived(userInfo: userInfo)
BeAroundSDK.shared.trackNotificationOpened(userInfo: userInfo)
```

A `userInfo`/response with no `bearound.sid` (a non-Bearound push, or a sync silent push) is
a no-op.

### Rich push (images, carousel, video)

From 3.13.0 a push can carry images: one image (`IMAGE`), two side-by-side cards
(`TWO_IMAGES`), a paged carousel of 2 to 5 cards (`CAROUSEL`) or a real video (`PLAY`, an
MP4 up to 15 MB). iOS only draws these through **app extensions that your app ships**, so
the SDK provides two ready-made classes and you add two small targets.

**Without these extensions nothing breaks:** the device still gets the standard notification
(title and body). The rich formats and the attached image appear once the extensions are in.

#### 1. Add the two extension targets

In Xcode: **File > New > Target**:

- **Notification Service Extension** (e.g. `NotificationService`): downloads the image and
  attaches it to the notification. For `PLAY` it downloads the MP4 and attaches the video,
  so expanding the notification plays it in the system player; if the video fails or is
  over 15 MB, it attaches the poster image instead. It also shows the fallback image of
  older pushes.
- **Notification Content Extension** (e.g. `NotificationContent`): draws the image,
  two-card and carousel layouts when the user expands the notification. It does not handle
  `PLAY`: the video relies only on the Service Extension attachment.

Set both targets to iOS 13.0 or later.

#### 2. Add the pods per target

The extensions ship as a **separate pod**, `BearoundSDKNotificationExtensions`, with its own
module. Install that same pod in **both** extension targets:

```ruby
target 'YourApp' do
  use_frameworks!                      # keep whatever your app already uses
  pod 'BearoundSDK', '~> 3.13'
end

target 'NotificationService' do
  use_frameworks!                      # dynamic or :linkage => :static, both work
  pod 'BearoundSDKNotificationExtensions', '~> 3.13'
end

target 'NotificationContent' do
  use_frameworks!                      # dynamic or :linkage => :static, both work
  pod 'BearoundSDKNotificationExtensions', '~> 3.13'
end
```

`pod 'BearoundSDK'` still installs exactly the core SDK, unchanged. The extensions pod does
**not** depend on the core (no Bluetooth, location or background modes inside an extension)
and only uses extension-safe APIs. Apps without `use_frameworks!` (static libraries, the
React Native default) need nothing extra.

> **Why one pod, in both targets:** with dynamic frameworks CocoaPods copies every
> extension's frameworks into the app's `Frameworks/` folder. Each pod has its own module
> name (`BearoundSDK`, `BearoundSDKNotificationExtensions`), so the two never overwrite each
> other. Use the same pod line in both extension targets: that way both get the one framework
> that holds both classes.

#### 3. Subclass the two classes

`NotificationService/NotificationService.swift`, the whole file:

```swift
import BearoundSDKNotificationExtensions

class NotificationService: BearoundNotificationService {}
```

`NotificationContent/NotificationViewController.swift`, the whole file:

```swift
import BearoundSDKNotificationExtensions

class NotificationViewController: BearoundNotificationViewController {}
```

The class names are `BearoundNotificationService` and `BearoundNotificationViewController`;
the module to import is `BearoundSDKNotificationExtensions` (not `BearoundSDK`).

Delete the storyboard Xcode generated for the content extension (the view is drawn in
code), and in its Info.plist replace `NSExtensionMainStoryboard` with
`NSExtensionPrincipalClass` = `$(PRODUCT_MODULE_NAME).NotificationViewController`.

#### 4. Declare the categories in the content extension's Info.plist

```xml
<key>NSExtension</key>
<dict>
    <key>NSExtensionAttributes</key>
    <dict>
        <key>UNNotificationExtensionCategory</key>
        <array>
            <string>BEAROUND_IMAGE</string>
            <string>BEAROUND_TWO_IMAGES</string>
            <string>BEAROUND_CAROUSEL</string>
        </array>
        <key>UNNotificationExtensionInitialContentSizeRatio</key>
        <real>0.75</real>
        <key>UNNotificationExtensionUserInteractionEnabled</key>
        <true/>
    </dict>
    <key>NSExtensionPointIdentifier</key>
    <string>com.apple.usernotifications.content-extension</string>
    <key>NSExtensionPrincipalClass</key>
    <string>$(PRODUCT_MODULE_NAME).NotificationViewController</string>
</dict>
```

The same ids are available in code as `BearoundPushCategory.contentExtension`.
`UNNotificationExtensionUserInteractionEnabled` is what makes the cards tappable.

**Do not add `BEAROUND_PLAY` here.** A content extension that claims a category replaces
the system view of that notification, and for `PLAY` the system view is the video player.
Left out, the notification shows the attached video with the native player controls.

#### What happens on a tap

- A card with an `http(s)` link opens it through the Bearound tracker, which records the
  click for that card and redirects.
- A card with a deep link opens it directly, **only if your app declares that URL scheme**
  in its `CFBundleURLTypes` (the content extension reads your app's Info.plist). Any other
  scheme is ignored and the tap opens your app instead.
- A card without a link opens your app, like tapping a regular notification.
- A `PLAY` notification opens your app, like tapping a regular notification; your app
  decides what to do (the video already played in the expanded notification, so no custom
  player is needed).
- A card tap that opens a link reports the open only after iOS confirms the link opened.

Images and videos must be served over `https` (App Transport Security blocks plain `http`
inside the extensions); tap links may be `http` or `https`.

Opens keep being measured as described in [Push Receipt & Open Measurement](#push-receipt--open-measurement).

### Advanced Background Integration

For maximum reliability when the app is completely closed, implement the following in your `AppDelegate`:

#### 1. Register Background Tasks (single entry point)

`BeAroundSDK.shared.registerBackgroundTasks()` is the one call that wires everything: it registers **both** BGTasks (`io.bearound.sdk.sync` + `io.bearound.sdk.processing`) and installs the APNs push-token capture early. It is safe on every iOS version (BGTask registration is skipped below iOS 13) and idempotent.

```swift
import BearoundSDK

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        
        // Registers io.bearound.sdk.sync + io.bearound.sdk.processing and touches
        // the singleton early (required for state restoration — see Quick Start).
        BeAroundSDK.shared.registerBackgroundTasks()
        
        // Set minimum background fetch interval
        application.setMinimumBackgroundFetchInterval(UIApplication.backgroundFetchIntervalMinimum)
        
        return true
    }
}
```

#### 2. Handle Background Fetch

```swift
// AppDelegate.swift
func application(_ application: UIApplication, performFetchWithCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
    BeAroundSDK.shared.performBackgroundFetch { success in
        completionHandler(success ? .newData : .noData)
    }
}
```

#### Background Execution Summary

The SDK can use the following mechanisms to sync beacon data in the background.

| Mechanism | Trigger | Permission required | Reliability |
|-----------|---------|--------------------|-------------|
| **CoreBluetooth State Restoration** | BLE advertisement with the Bearound service UUID | Bluetooth | May restore the app after system termination |
| **CoreLocation Region Monitoring** | Beacon region entry or exit | Always and Precise Location | iOS controls background delivery and relaunch |
| **Background Fetch** | iOS periodically wakes app | — | Low — not guaranteed timing |
| **BGTaskScheduler** (`io.bearound.sdk.sync` / `io.bearound.sdk.processing`) | iOS schedules when resources available | — | Medium — opportunistic |
| **Silent push** (Bearound `content-available` push) | Backend pushes to the device's APNs token | Push Notifications capability | Medium — subject to APNs/iOS budget |

A user force-quit can prevent background relaunch until the next manual launch. See [Known Limitations](#known-limitations).

### Basic Usage

#### Quick Start

The SDK uses a singleton pattern with delegate-based callbacks. **Configure it inside `application(_:didFinishLaunchingWithOptions:)` — not in `viewDidLoad`/`onAppear`.**

Why: when iOS relaunches your terminated app for a beacon event (CoreBluetooth state restoration or a CoreLocation region entry), the SDK must rebuild its managers with the same restore identifiers **before `didFinishLaunchingWithOptions` returns**. A view's `viewDidLoad` runs too late — the restore window is missed and the wake-up event is lost.

```swift
import BearoundSDK
import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        // 1. Register background tasks + touch the singleton EARLY (state restoration).
        //    Note: the first touch of BeAroundSDK.shared triggers the Bluetooth
        //    permission prompt if the user hasn't decided yet.
        BeAroundSDK.shared.registerBackgroundTasks()

        // 2. Configure the SDK (once per launch)
        BeAroundSDK.shared.configure(
            businessToken: "your-business-token-here"
            // Uses defaults: scanPrecision .high, queue 100 failed batches
        )
        // Note: appId is automatically extracted from Bundle.main.bundleIdentifier

        // 3. Set delegate, then start scanning
        BeAroundSDK.shared.delegate = self
        BeAroundSDK.shared.startScanning()

        return true
    }
}

extension AppDelegate: BeAroundSDKDelegate {

    func didUpdateBeacons(_ beacons: [Beacon]) {
        print("Found \(beacons.count) beacons")
        beacons.forEach { beacon in
            print("  \(beacon.major).\(beacon.minor) - RSSI: \(beacon.rssi)dB - Distance: \(String(format: "%.2f", beacon.accuracy))m")
        }
    }

    func didFailWithError(_ error: Error) {
        print("SDK Error: \(error.localizedDescription)")
    }

    func didChangeScanning(isScanning: Bool) {
        print("Scanning: \(isScanning ? "Active" : "Stopped")")
    }

    func willStartSync(beaconCount: Int) {
        print("Syncing \(beaconCount) beacon(s)...")
    }

    func didCompleteSync(beaconCount: Int, success: Bool, error: Error?) {
        print("Sync \(success ? "OK" : "FAILED") (\(beaconCount) beacon(s))\(error.map { " — \($0.localizedDescription)" } ?? "")")
    }
}
```

SwiftUI apps: bridge the same AppDelegate with `@UIApplicationDelegateAdaptor(AppDelegate.self)`.

> **Device registration (v3.4.0+):** `startScanning()` immediately fires a device
> register — a `POST /ingest` with `beacons: []` and `syncTrigger: "register"` — so the
> device shows up in the Control Hub right away, even if it never gets near a beacon.
> The register is re-sent when the fingerprint changes (business token, appId, SDK
> version, OS version or app build) or after 24 h.

#### Stopping Scanning

To stop beacon detection:

```swift
BeAroundSDK.shared.stopScanning()
```

**Important Notes:**
- Bluetooth detection can run without Location authorization. Location access enables additional features described below.
- The SDK automatically handles background/foreground transitions
- Use `configure()` only once during app lifecycle

#### Runtime Permissions

iOS can show the Bluetooth prompt when the SDK first creates its central manager.
In the quick start this can happen during app launch, when the app first accesses
`BeAroundSDK.shared`. Request location separately when the user enables the relevant feature.

```swift
// Request foreground access from a user action.
BeAroundSDK.shared.requestLocationAuthorization(.whenInUse)

// Read the resulting state after the user responds or returns from Settings.
let sdk = BeAroundSDK.shared
print(BeAroundSDK.authorizationStatus())
print(sdk.detectionReadiness.rawValue)
print(sdk.diagnostics().bluetoothState)
```

For background region monitoring, explain why the feature needs it and request
`BeAroundSDK.shared.requestLocationAuthorization(.always)`. Check the resulting authorization.
The request is asynchronous and the user may keep When In Use.

#### Location and beacon detection

| Device state | What to expect |
| --- | --- |
| Bluetooth allowed, Location denied or disabled | CoreBluetooth can detect supported BLE advertisements. The app cannot rely on CoreLocation ranging, region events or a current position. |
| When In Use with Precise Location | CoreLocation can range beacons in the foreground. The SDK does not arm its background region monitor at this level. |
| Always with Precise Location | The SDK can monitor beacon regions. iOS controls when the app runs in the background. |
| Precise Location off on iOS 14 or later | [Reduced accuracy](https://developer.apple.com/documentation/corelocation/cllocationmanager/accuracyauthorization) disables CoreLocation ranging and region monitoring. Bluetooth can still work and an authorized position may be approximate. |
| Bluetooth denied or restricted and no usable CoreLocation ranging | `detectionReadiness` reports `.blind`. |

Readiness describes permission and background capabilities. Check the actual radio state
and `didUpdateBeacons` to confirm observations. A powered-off radio cannot detect a beacon.

**Coordinates in a normal beacon upload** come from the last valid position CoreLocation
makes available to the SDK when `collectLocation` is enabled (the default). Reading this
cache does not start GPS updates. The `location` block may be absent even with permission.
Its `timestamp` is the time of the fix in Unix milliseconds. Compare it with the sighting
time before using the coordinates. The beacon's `accuracy` estimates distance to the beacon.

Configured visit detection can request a fresh position. [Dwell sampling](#dwell-sampling)
can also start location updates at configured places. Set `collectLocation: false` to
disable coordinate collection and these location-based visit features. Bluetooth detection
and authorized beacon region monitoring remain available. [Wi-Fi observations](#wi-fi-observations-optional)
have their own switch and capability.

### Advanced Configuration

#### Scan Precision Configuration

Configure the scan precision mode to balance accuracy vs. battery consumption:

```swift
BeAroundSDK.shared.configure(
    businessToken: "your-business-token-here",
    scanPrecision: .medium,                  // Balanced accuracy and battery
    maxQueuedPayloads: .large                // Store up to 200 failed batches
)
```

The SDK keeps the CoreBluetooth scan filter registered across precision profiles.
iOS schedules radio activity. These timer intervals are targets while the app can execute.

| Profile | Sync timer | CoreLocation desired accuracy |
| --- | --- | --- |
| `.high` (default) | 15 s | 10 m |
| `.medium` | 60 s | 10 m |
| `.low` | 60 s | 100 m |

Desired accuracy is a request to CoreLocation. It cannot change the accuracy of an
existing cached position or override the user's Precise Location setting.

- **Retry Queue Size** (`maxQueuedPayloads`)
  - `.small` - 50 failed batches
  - `.medium` - 100 failed batches (default)
  - `.large` - 200 failed batches
  - `.xlarge` - 500 failed batches

The SDK handles foreground and background transitions and queues failed batches for retry.

#### Bluetooth Metadata

Beacons automatically include metadata when available (firmware, battery, temperature):

```swift
// Metadata is automatically attached to beacons when detected via Bluetooth
func didUpdateBeacons(_ beacons: [Beacon]) {
    beacons.forEach { beacon in
        if let metadata = beacon.metadata {
            print("Battery: \(metadata.batteryLevel)%")
            print("Firmware: \(metadata.firmwareVersion)")
            print("Temperature: \(metadata.temperature)°C")
            print("TX Power: \(metadata.txPower ?? 0) dBm")
        }
    }
}
```

#### User Properties

`internalId` is **your own id for the user** (e.g. from your CRM / user spreadsheet) — a user property. Set it (and any other user data) via `setUserProperties` right after `configure()`, so every beacon event is tied back to that user on the backend:

```swift
BeAroundSDK.shared.configure(businessToken: "your-business-token-here")
BeAroundSDK.shared.setUserProperties(UserProperties(internalId: "user-12345"))

// Discovered more later? Call it again — fields you omit are kept:
BeAroundSDK.shared.setUserProperties(
    UserProperties(email: "user@example.com", name: "John Doe",
                   customProperties: ["tier": "premium", "region": "US-West"])
)

// Clear everything on logout (also clears the persisted id)
BeAroundSDK.shared.clearUserProperties()
```

- `setUserProperties` **merges** — omitted fields are kept, so adding `email`/`name` later does **not** wipe a previously-set `internalId`.
- `internalId` is **persisted** and restored when iOS relaunches the app in the background, so background events stay attributed to the user.

#### Checking SDK State

```swift
// Check if scanning (true if either BLE or CoreLocation is scanning)
if BeAroundSDK.shared.isScanning {
    print("SDK is scanning")
}

// Check current scan precision
if let precision = BeAroundSDK.shared.currentScanPrecision {
    print("Scan precision: \(precision)")
}

// Check pending failed batches
print("Pending batches: \(BeAroundSDK.shared.pendingBatchCount)")
```

### Controlling what the SDK collects

Three of the signals in the payload describe the **person**, not the sighting: the
advertising identifier (IDFA), the device's own coordinates, and the Wi-Fi access points
around it. Your app may collect them for its own purposes and still not want to share them
with Bearound — a different legal basis, a privacy label you do not want to extend, or a
client policy that simply says no.

Each one has a switch in `configure(...)`:

```swift
BeAroundSDK.shared.configure(
    businessToken: "your-business-token-here",
    collectAdvertisingId: false,  // default: true — my app collects the IDFA, but don't send it
    collectLocation: false,        // default: true — don't send the device's coordinates
    collectWifi: true              // default: true
)
```

**All three default to `true`**, so an integration that does not mention them keeps behaving
exactly as it does today.

A switch turned off means **collect nothing**, not "collect and withhold": the value is never
read from the platform in the first place.

| Switch | What disappears from the payload | Also |
|--------|----------------------------------|------|
| `collectAdvertisingId: false` | `device.permissions.advertisingId`, `device.permissions.trackingAuthorization` | `requestTrackingAuthorization()` does not show the App Tracking Transparency prompt; it only reports the current status |
| `collectLocation: false` | the top-level `location` block | `device.permissions.location` / `locationAccuracy` **stay** — they report the authorisation the user granted, not where they are |
| `collectWifi: false` | the top-level `wifis` array, `device.network.apId`, `device.network.wifiSSID` | No Wi-Fi read is issued at all |

**Beacon detection is never affected.** CoreLocation region monitoring is the background
wake-up mechanism, not a data source: with `collectLocation: false` the SDK still wakes,
still ranges, still reports beacons — it just stops saying *where* the device was.

What it does affect is the **empty-scan report** (`presenceHeartbeatInterval`): a scan that
found no beacon and no peer only reports in when it has a location or an access point to
carry. Turn both off and there is nothing left to report, so the heartbeat stops firing —
by design.

The choice is persisted with the rest of the configuration, so it survives the background
relaunches iOS performs on the SDK's behalf.

### Device Telemetry (Collected Automatically)

The SDK automatically collects comprehensive device information (see the [API Payload Format](#api-payload-format) for the exact wire shape):

#### SDK Information
- Version (read from the framework bundle — matches the podspec)
- Platform (`ios`)
- App ID (Bundle identifier)
- Build number
- Technology (`ios-native`, or a wrapper value such as `unity`, `react-native` or `flutter`)

#### Device Information
- Stable device ID (Keychain UUID — **not** IDFA/IDFV)
- Advertising identifier (IDFA) — only when the host opts in and the user authorises tracking
- APNs push token + APNs environment (`sandbox`/`production`), when pending sync
- Manufacturer (Apple) and device model code (e.g. `iPhone17,2`)
- OS and OS version
- Timezone and timestamp
- Battery level, charging status, low power mode
- Bluetooth state (`powered_on`/`powered_off`)
- Location permission (`authorized_always`, `authorized_when_in_use`, `denied`, ...) and accuracy level (`full`/`reduced`)
- Notification permission
- Network type, cellular generation, Wi-Fi SSID and carrier name (when available)
- RAM total and available, available storage
- Screen resolution
- App state (foreground/background), app uptime, cold start detection
- Device name, system language, thermal state, system uptime

See [Location and beacon detection](#location-and-beacon-detection) for cached coordinates and visit sampling. The [advertising identifier](#advertising-identifier-idfa--optional) requires tracking authorization. [Collection settings](#controlling-what-the-sdk-collects) control each signal separately.

### Beacon Data Model

Each `Beacon` object contains:

```swift
public struct Beacon {
    public let uuid: UUID                   // Always the Bearound UUID (E25B8D3C-947A-452F-A13F-589CB706D2E5)
    public let major: Int                   // Major value
    public let minor: Int                   // Minor value
    public let rssi: Int                    // Signal strength (dBm)
    public let proximity: BeaconProximity   // .immediate, .near, .far, .bt, .unknown
    public let accuracy: Double             // Estimated distance in meters (-1 for BLE-only detections)
    public let timestamp: Date              // Detection timestamp
    public let metadata: BeaconMetadata?    // Optional BLE metadata
    public let txPower: Int?                // Transmission power
    public let discoverySources: Set<BeaconDiscoverySource>  // Which eye(s) saw it
    public internal(set) var alreadySynced: Bool  // Already delivered to /ingest
    public internal(set) var syncedAt: Date?      // Last successful sync for this beacon
}
```

`proximity` is the SDK's own enum (not `CLProximity`):

```swift
public enum BeaconProximity: Int, Codable {
    case unknown = 0
    case immediate = 1
    case near = 2
    case far = 3
    case bt = 4   // Detected via Bluetooth-only (no CoreLocation ranging data)
}
```

`discoverySources` tells you which detection path(s) produced the reading:

```swift
public enum BeaconDiscoverySource: String, Codable {
    case serviceUUID = "Service UUID"   // BLE service-data frame (Bluetooth eye)
    case name = "Name"                  // BLE advertisement name match
    case coreLocation = "CoreLocation"  // iBeacon ranging / region monitoring (Location eye)
}
```

Optional `BeaconMetadata` (when Bluetooth scanning is enabled):

```swift
struct BeaconMetadata {
    let firmwareVersion: String  // Beacon firmware
    let batteryLevel: Int        // Battery % (0-100)
    let movements: Int           // Movement count
    let temperature: Int         // Temperature (°C)
    let txPower: Int?            // TX power from BLE
    let rssiFromBLE: Int?        // RSSI from BLE scan
    let isConnectable: Bool?     // Connectivity status
}
```

### Background Behavior

When the app moves to the background, iOS controls the time available for scanning
and synchronization. To verify continuity, compare native scan and sync timestamps before
and after resuming the app.

### Terminated App Detection

The SDK supports two ways for iOS to relaunch an app after **system termination**.
A Bluetooth advertisement can trigger CoreBluetooth restoration. A monitored iBeacon
region entry can trigger CoreLocation delivery. Configure the paths that fit your app.
A manual force-quit is a separate case. See [Known Limitations](#known-limitations).

#### Path A — Bluetooth-only (Location off or denied)

Uses `CBCentralManager` state preservation & restoration over the `bluetooth-central` background mode. **No Location permission required.**

**Beacon firmware requirement:** the beacon must advertise the Bearound BLE service UUID alongside (or instead of) the iBeacon frame. Pure iBeacon advertisements use Apple manufacturer data and carry no service UUID — CoreBluetooth background matching cannot fire on them. The Bearound reference firmware emits a dual advertisement (iBeacon + service UUID) and works out of the box.

**Host app requirements:**
1. `bluetooth-central` in `UIBackgroundModes` (Info.plist)
2. `NSBluetoothAlwaysUsageDescription` in Info.plist
3. **Touch `BeAroundSDK.shared` synchronously inside `application(_:didFinishLaunchingWithOptions:)`** — before any SwiftUI view renders. The singleton's `init()` rebuilds the `CBCentralManager` with the same restore identifier, which is what iOS targets when relaunching the process. Touching the SDK only from a view's `onAppear` will miss the restore window.
4. The user must have called `startScanning()` at least once during a foreground session (the SDK persists this and only auto-resumes if scanning was active before termination)
5. Bluetooth must be toggled on in Control Center and the app must hold `.allowedAlways` Bluetooth authorization

**How it works:**
- iOS keeps a low-power BLE scan filtered by the Bearound service UUID running while the app is suspended or terminated
- When a matching advertisement is seen, iOS can relaunch the app in the background and provide `launchOptions[.bluetoothCentrals]`
- The SDK receives `centralManager(_:willRestoreState:)`, switches to ACTIVE scan mode, and fires `didEnterBluetoothZone()` on the delegate

#### Path B — CoreLocation Region Monitoring (Location authorized)

The SDK uses iBeacon region monitoring with **Always** authorization and **Precise Location**.

**Host app requirements:**
1. `location` in `UIBackgroundModes` (and `fetch` for periodic sync)
2. `NSLocationAlwaysAndWhenInUseUsageDescription` + `NSLocationWhenInUseUsageDescription` in Info.plist
3. User grants Always and enables Precise Location on iOS 14 or later
4. Background App Refresh enabled in device Settings

**How it works:**
- CoreLocation monitors beacon regions at the kernel level even with the app terminated
- When a beacon region is entered, iOS can wake the app and provide `launchOptions[.location]`
- The SDK can scan and sync during the time iOS allows before suspending the app again

#### Monitored regions and the 20-region limit

iOS allows at most 20 monitored regions per app, shared by the host app and the SDK. The SDK
only ever touches regions it owns, identified as follows:

| Identifier | What it is |
|------------|------------|
| `BeAroundRegion` | The beacon region (always reserved, even before it is armed) |
| `bearound.visit.refresh` | Visit detection: the fence that triggers a refresh of the nearby places |
| `bearound.visit.env.<environmentId>` | Visit detection: one circular region per nearby environment |

Every identifier starting with `bearound.visit.` belongs to the SDK: do not reuse that prefix
for your own regions, because the SDK stops them when it re-plans or when visit detection is
turned off (`stopScanning()`, `collectLocation: false`, "Always" or Precise Location revoked).
Your own regions are never stopped or replaced.

Budget: visit detection uses at most 10 environment regions plus the refresh fence, and it
always leaves 5 slots free for your app. With `H` host regions it registers
`min(10, 20 - H - 1 - 1 - 5)` environments (never fewer than 0), nearest first.

#### Host app integration checklist

For wake-up to work reliably, your AppDelegate must look like this:

```swift
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {

        // CRITICAL: touch the singleton synchronously here. This rebuilds the
        // CBCentralManager with the restore identifier that iOS targets when
        // relaunching the process for a BLE match.
        BeAroundSDK.shared.registerBackgroundTasks()

        if launchOptions?[.bluetoothCentrals] != nil {
            NSLog("Relaunched by iOS due to BLE state restoration")
        }
        if launchOptions?[.location] != nil {
            NSLog("Relaunched by iOS due to CoreLocation region event")
        }

        return true
    }
}

@main
struct MyApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    // ...
}
```

#### Testing terminated app detection

1. Use a physical iPhone and a beacon advertising the Bearound service. Start scanning and confirm a foreground sighting.
2. Test CoreBluetooth with Bluetooth allowed and Location denied. Background the app and record the time of a new advertisement.
3. Test CoreLocation separately with Always, Precise Location and Background App Refresh enabled. Leave the monitored region and re-enter it.
4. Check the native launch reason, restoration or region callback, and upload result. Count a relaunch only if the process actually restarted. A callback in the original process demonstrates background operation.
5. Test manual force-quit separately. Reopen the app before repeating the other scenarios.

### Error Handling & Retry Logic

The SDK includes robust error handling:

- **Circuit Breaker**: After 10 consecutive API failures, triggers alert
- **Retry Queue**: Stores failed beacon batches for retry (configurable via `maxQueuedPayloads`: 50-500 batches)
- **Exponential Backoff**: Retries with delays: 5s, 10s, 20s, 40s (max 60s)
- **Automatic Recovery**: Resumes normal operation when API recovers

### Error telemetry

The SDK ships **first-party error telemetry** to help us keep it reliable in the field. When an
error originates **inside the Bearound SDK**, a compact report is sent to Bearound's ingest
endpoint (`POST https://ingest.bearound.io/sdk-errors`). This mirrors the Android SDK's
`ErrorReporter`, so both platforms behave identically.

**What is reported**

- Uncaught `NSException`s **only when a stack frame belongs to the Bearound SDK** — host-app
  crashes are never reported by us.
- SDK-internal failures already surfaced through the delegate/diagnostics: BLE/beacon manager
  errors, device-register failures, beacon-sync and retry-drain failures, and `startScanning`
  configuration/permission errors.

**What is NOT reported**

- Your app's own errors or crashes.
- Normal operational network errors from the beacon-upload client (these are transient and
  already handled by the retry logic above).

**Guarantees (never destabilizes your app)**

- It **never throws** and never breaks the host app.
- The uncaught-exception handler is **always chained**: any handler you already installed
  (Crashlytics, Sentry, Bugsnag, a custom one) is captured before ours and always invoked
  afterwards — we never replace or swallow it.
- Delivery is **fire-and-forget** over an isolated `URLSession` with a 5-second timeout, never
  the beacon-upload session. Reports are **rate-limited** (max 20/hour) and **de-duplicated**
  (identical errors collapse within a 5-minute window), and stack traces are capped at 8000
  characters.

**Payload shape** (`error`, `device` with per-platform `permissions`/`systemState`, `sdk`,
`occurredAt`). The `device` block reuses the same collector as the beacon payload, and the
`Authorization` header carries your business token when available (the endpoint also accepts
anonymous reports).

**Opt out** at any time — enabled by default:

```swift
BeAroundSDK.shared.setErrorReportingEnabled(false)
```

Disabling stops report delivery immediately; it does not affect scanning, sync, or your app's
own crash reporting.

> **Note — no POSIX signal handlers.** This version deliberately does **not** install signal
> handlers (`SIGABRT`, `SIGSEGV`, `SIGBUS`, …). Signal handlers are process-global and
> single-slot per signal; installing ours would clash with the host's crash reporter
> (Crashlytics/Sentry/Bugsnag), and a handler running inside an already-corrupted process can
> deadlock or re-crash. `NSException` coverage plus the reported internal errors are safe and
> sufficient. If signal capture is added later, it will be strictly chained and
> async-signal-safe.

### Monitoring & Debugging

The SDK logs important events with tag `[BeAroundSDK]`:

- `[BeAroundSDK] App launched in background (likely by beacon monitoring)`
- `[BeAroundSDK] App entered background - switching to continuous ranging mode`
- `[BeAroundSDK] App entered foreground - restoring periodic mode`
- `[BeAroundSDK] Sending N beacons to {API}/ingest`
- `[BeAroundSDK] Successfully sent N beacons (HTTP 200)`
- `[BeAroundSDK] Failed to send beacons - {error}`
- `[BeAroundSDK] Circuit breaker triggered - API may be down`
- `[BeAroundSDK] Cached metadata for beacon X.Y`

#### Diagnostics snapshot

`BeAroundSDK.shared.diagnostics()` returns a `BeAroundDiagnostics` (device id, masked push token + last-sent, `apnsEnvironment`, scanning state, pending batches, last scan/sync/push, recent errors, `wifiStatus`). Use `.summary()` for a log-friendly string. Reads in-memory state only, no network.

### Security & Privacy

- The SDK checks Bluetooth and Location authorization separately. Bluetooth-only detection can run with Location denied.
- Respects iOS privacy guidelines
- Ships Apple's **Privacy Manifest** (`PrivacyInfo.xcprivacy`) inside the framework — bundled automatically, no action needed by your app
- All beacon data is transmitted to the Bearound ingest endpoint — **`https://ingest.bearound.io`**, hardcoded in the SDK (not configurable) — with business token authentication
- Authorization header sent as `Authorization: {businessToken}` (no Bearer prefix)
- Configuration and pending observation batches can persist locally across launches.
- Identity is a per-app stable device id (Keychain UUID), never the IDFA. The IDFA is reported only as an **opt-in** extra, after the user authorises tracking
- The advertising identifier, the device location and the Wi-Fi observations can each be switched off at `configure(...)` time — see [Controlling what the SDK collects](#controlling-what-the-sdk-collects). A switch turned off means the value is never read, and the choice survives background relaunches
- Comprehensive device telemetry for analytics

### Testing

#### Requirements

Use a physical iPhone and a known beacon to verify radio reception. The simulator can test
permission handling and bridge responses. Check each case on the device.

1. Allow Bluetooth and deny Location. Verify beacon callbacks for supported advertisements and inspect a newly generated payload for the absence of coordinates.
2. Grant When In Use with Precise Location. Verify foreground ranging. Check `location.timestamp` when a cached fix is available.
3. Turn off Precise Location, then revoke Location in Settings. Check readiness and inspect new payloads after each change.
4. Repeat with `collectLocation: false`. Check that the top-level `location` block is absent even if the app has a cached fix.
5. For background monitoring, enable Always and Precise Location and follow [Testing terminated app detection](#testing-terminated-app-detection).

#### Test Checklist
- [ ] Foreground beacon detection
- [ ] Background beacon detection
- [ ] API synchronization
- [ ] Scan precision modes (high/medium/low)
- [ ] Bluetooth metadata scanning
- [ ] User properties attachment
- [ ] Error handling and retries
- [ ] App state transitions (background ↔ foreground)
- [ ] Circuit breaker activation
- [ ] Permission handling

### How It Works

1. **Beacon detection** uses CoreBluetooth and, when authorized, CoreLocation ranging and region monitoring.
2. **Metadata Collection**: Optional CoreBluetooth scanning for enhanced data
3. **Data Aggregation**: Collects beacons and enriches with metadata
4. **Automatic Sync**: Sends beacon batches to API at configured intervals
5. **Error Recovery**: Retries failed requests with exponential backoff
6. **Background Mode**: Continues monitoring when app is backgrounded

### Migration from v1.x to v2.0

Version 2.0 is a complete rewrite with breaking changes.

#### API Changes

**Old API (v1.x):**
```swift
import BeAround

let bearound = Bearound(clientToken: token, isDebugEnable: true)
bearound.startServices()

// Listeners
class MyListener: BeaconListener {
    func onBeaconsDetected(_ beacons: [Beacon], eventType: String) {
        // Handle beacons
    }
}
bearound.addBeaconListener(MyListener())

// Access beacons
let active = bearound.getActiveBeacons()
let all = bearound.getAllBeacons()
```

**New API (v2.3+):**
```swift
import BearoundSDK

class MyViewController: BeAroundSDKDelegate {
    func setup() {
        BeAroundSDK.shared.configure(
            businessToken: "your-business-token-here"
            // Optional: scanPrecision (.high/.medium/.low), maxQueuedPayloads
        )
        // appId is now automatically extracted from Bundle ID
        BeAroundSDK.shared.delegate = self
        BeAroundSDK.shared.startScanning()
    }

    // Delegate methods
    func didUpdateBeacons(_ beacons: [Beacon]) {
        // Handle beacons
    }
}
```

#### Key Changes

1. **Singleton Pattern**: Use `BeAroundSDK.shared` instead of creating instances
2. **Delegate, not Listeners**: Implement `BeAroundSDKDelegate` protocol
3. **Configuration**: Use `configure(businessToken:...)` with `ScanPrecision` mode (v2.3+)
   - **businessToken parameter is now required**: Pass your business API token directly
   - **appId removed**: Now automatically extracted from `Bundle.main.bundleIdentifier`
   - **Authorization header**: Token sent as `Authorization: {businessToken}` (no Bearer prefix)
   - **Scan precision**: Use `ScanPrecision` enum (`.high`, `.medium`, `.low`) instead of separate foreground/background intervals
4. **Scanning Methods**: `startScanning()` / `stopScanning()` (was `startServices()` / `stopServices()`)
5. **Beacon Access**: Beacons delivered via delegate callbacks only
6. **No More Event Types**: No `enter`/`exit`/`lost` distinction

### Building the Framework

To build the XCFramework for distribution:

```bash
./build_framework.sh
```

Creates `build/BearoundSDK.xcframework` with:
- `ios-arm64` - Physical devices
- `ios-arm64_x86_64-simulator` - Simulators (Intel + Apple Silicon)

Use CocoaPods or embed the resulting XCFramework manually.

### API Payload Format

The SDK sends `POST https://ingest.bearound.io/ingest` (header `Authorization: {businessToken}`) with this structure (generated by `APIClient.sendBeacons`):

```json
{
  "beacons": [
    {
      "uuid": "E25B8D3C-947A-452F-A13F-589CB706D2E5",
      "major": 1000,
      "minor": 2000,
      "rssi": -63,
      "accuracy": 1.8,
      "proximity": "near",
      "timestamp": 1735940400000,
      "txPower": -59,
      "metadata": {
        "battery": 87,
        "firmware": "2.1.0",
        "movements": 42,
        "temperature": 24,
        "txPower": -59,
        "rssiFromBLE": -61,
        "isConnectable": true
      }
    }
  ],
  "sdk": {
    "version": "3.4.2",
    "platform": "ios",
    "appId": "com.example.app",
    "build": 210,
    "technology": "ios-native"
  },
  "device": {
    "deviceId": "5F2A9C1E-8B3D-4E6F-A1B2-C3D4E5F60718",
    "timestamp": 1735940400000,
    "timezone": "America/Sao_Paulo",
    "hardware": {
      "manufacturer": "Apple",
      "model": "iPhone17,2",
      "os": "iOS",
      "osVersion": "18.2"
    },
    "screen": { "width": 1320, "height": 2868 },
    "battery": { "level": 78, "isCharging": false, "lowPowerMode": false },
    "network": { "type": "wifi" },
    "permissions": {
      "location": "authorized_always",
      "notifications": "authorized",
      "bluetooth": "powered_on",
      "locationAccuracy": "full"
    },
    "memory": { "totalMb": 8192, "availableMb": 1280 },
    "appState": { "inForeground": true, "uptimeMs": 12345, "coldStart": false },
    "deviceName": "iPhone",
    "systemLanguage": "pt-BR",
    "thermalState": "nominal",
    "systemUptimeMs": 86400000,
    "carrierName": "Vivo",
    "availableStorageMb": 45012,
    "pushToken": "a1b2c3d4e5f6...64-hex-chars",
    "apnsEnvironment": "production"
  },
  "syncTrigger": "precision_high_timer",
  "userProperties": {
    "internalId": "user-12345",
    "email": "user@example.com",
    "name": "John Doe",
    "customProperties": {
      "tier": "premium"
    }
  }
}
```

Field notes (verified against `APIClient.swift` / `DeviceInfoCollector.swift`):

- **`device.deviceId`** is a per-app Keychain UUID.
- **`location`** depends on `collectLocation` and an available position. Wi-Fi collection is independent.
- **`device.permissions.advertisingId`** requires `collectAdvertisingId` and tracking authorization.
- **`device.pushToken` / `device.apnsEnvironment`** — APNs token (hex) and target environment (`sandbox`/`production`). `pushToken` is present only while it still needs syncing: sent once, re-sent on token rotation or after the 7-day heartbeat.
- **`device.permissions`** — location: `not_determined` / `restricted` / `denied` / `authorized_always` / `authorized_when_in_use`; bluetooth: `powered_on` / `powered_off`; `locationAccuracy` (`full`/`reduced`) present only when location is authorized.
- **`syncTrigger`** — what caused this upload. Values include `register` (device registration, `beacons: []`), `precision_high_timer` / `precision_medium_timer` / `precision_low_timer`, `bluetooth_zone_enter`, `ble_detection`, `first_valid_beacon`, `display_on`, `background_ranging_complete`, `background_fetch`, `bg_task_refresh`, `bg_task_processing`, `silent_push`, `retry_drain`, `stop_scanning`.
- **`beacons[].metadata`** — keys on the wire are `battery`/`firmware` (not `batteryLevel`/`firmwareVersion`); optional per advertisement.
- **`carrierName`, `availableStorageMb`, `network.cellularGeneration`, `network.apId`, `network.wifiSSID`** — included only when available.
- **`userProperties`** — included only when at least one property was set via `setUserProperties`.

### Complete Example

Here's a complete example integrating all features (configuration lives in the AppDelegate — see Quick Start for why):

```swift
import BearoundSDK
import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {

        // Register BGTasks + touch the singleton early (state restoration)
        BeAroundSDK.shared.registerBackgroundTasks()

        // Configure SDK with advanced options
        BeAroundSDK.shared.configure(
            businessToken: "your-business-token-here",
            scanPrecision: .medium,                 // Balanced sync cadence and battery
            maxQueuedPayloads: .large               // Queue up to 200 failed batches
        )
        // Note: appId automatically extracted from Bundle Identifier

        // Set user properties
        let properties = UserProperties(
            internalId: "user-123",
            email: "user@example.com",
            name: "John Doe",
            customProperties: ["tier": "gold"]
        )
        BeAroundSDK.shared.setUserProperties(properties)

        // Request Always separately when the user enables background region monitoring.

        // Set delegate, then start scanning
        BeAroundSDK.shared.delegate = self
        BeAroundSDK.shared.startScanning()

        return true
    }
}

extension AppDelegate: BeAroundSDKDelegate {

    func didUpdateBeacons(_ beacons: [Beacon]) {
        print("📍 Found \(beacons.count) beacons")

        for beacon in beacons {
            let distance = String(format: "%.1f", beacon.accuracy)
            print("  Beacon \(beacon.major).\(beacon.minor)")
            print("    RSSI: \(beacon.rssi)dB | Distance: ~\(distance)m | Sources: \(beacon.discoverySources)")

            if let meta = beacon.metadata {
                print("    Battery: \(meta.batteryLevel)% | Temp: \(meta.temperature)°C")
            }
        }
    }

    func didFailWithError(_ error: Error) {
        print("❌ Error: \(error.localizedDescription)")
    }

    func didChangeScanning(isScanning: Bool) {
        print(isScanning ? "🔍 Scanning started" : "⏸️ Scanning stopped")
    }

    func willStartSync(beaconCount: Int) {
        print("⏱️ Syncing \(beaconCount) beacon(s)...")
    }

    func didCompleteSync(beaconCount: Int, success: Bool, error: Error?) {
        if success {
            print("✅ Synced \(beaconCount) beacon(s)")
        } else {
            print("❌ Sync failed: \(error?.localizedDescription ?? "unknown")")
        }
    }

    func didEnterBluetoothZone() {
        print("👁 Bluetooth eye — entered beacon zone")
    }

    func didEnterBeaconRegion() {
        print("👁 Location eye — entered beacon region")
    }
}
```

## Known Limitations

- **Manual force-quit** can suppress background execution until the user reopens the app. Apple describes [background execution limits](https://developer.apple.com/forums/thread/685525) and warns that exceptions can change. Avoid promising relaunch after a swipe-up.
- **System termination** can allow CoreBluetooth restoration or a monitored region event to relaunch the app. Timing depends on iOS, radio conditions and background settings.
- **Reduced accuracy** disables CoreLocation beacon ranging and region monitoring. See [Location and beacon detection](#location-and-beacon-detection).

### Support

For issues, feature requests, or questions:
- 📧 Email: support@bearound.com
- 🐛 Issues: GitHub Issues
- 📖 Docs: Full documentation at docs.bearound.com

### License

MIT © Bearound
