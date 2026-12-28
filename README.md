# Bearound iOS SDK

Detect nearby Bearound beacons, report device encounters and synchronize observations with Bearound. The SDK uses native CoreBluetooth and CoreLocation APIs, persists observations for retry and restores scanning intent across launches.

[Integration reference](docs/INTEGRATION.md) · [AI setup prompt](AI-AGENT-SETUP.md) · [Example app](BeAroundScan/README.md) · [Changelog](CHANGELOG.md) · [Releases](https://github.com/Bearound/bearound-ios-sdk/releases)

[Install](#installation) · [Permissions](#required-permissions) · [Swift example](#quick-start) · [Verify a sync](#monitoring--debugging) · [Background and relaunch](#terminated-app-detection)

## Requirements

- iOS 13 or later, as declared in the [podspec](BearoundSDK.podspec).
- A Swift-capable Xcode version supporting your app's deployment target.
- A Bearound business token and a physical device for Bluetooth and background verification.
- Beacons advertising the Bearound service UUID for CoreBluetooth background matching. An iBeacon-only advertisement does not provide that service filter.

Check the deployment target of an embedded XCFramework separately from the podspec. See [older iOS devices](docs/LEGACY-IOS-DEVICES.md).

## Installation

Add the SDK to your app target's `Podfile`, then run `pod install` and open the generated `.xcworkspace`.

```ruby
pod 'BearoundSDK', '~> 3.18'
```

The [podspec](BearoundSDK.podspec) identifies the version in this checkout. Review [release notes](CHANGELOG.md) before upgrading and use your lockfile to keep builds reproducible. Source on `main` can contain unreleased features.

For manual integration, run `./build_framework.sh`, add `build/BearoundSDK.xcframework` to your app and select **Embed & Sign**. The repository currently has no Swift Package Manager manifest.

## Required Permissions

Add a Bluetooth explanation to your app's effective `Info.plist`. Adapt permission text to the feature users see in your app.

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>Bluetooth helps detect nearby places supported by this app.</string>
```

The first access to `BeAroundSDK.shared` creates the Bluetooth manager and can trigger the system permission dialog. Bluetooth detection works without Location authorization. Background execution also requires the capabilities described below.

| Feature | Additional app configuration | User authorization |
| --- | --- | --- |
| Foreground Location | `NSLocationWhenInUseUsageDescription` | When In Use or Always |
| Beacon region monitoring and location-based visits | Both Location usage descriptions, `location` background mode where required | Always and Precise Location |
| Connected Wi-Fi information | Access WiFi Information entitlement | Location authorization, with availability dependent on app state |
| IDFA | `NSUserTrackingUsageDescription` | Tracking authorization explicitly requested by the app |
| Visible notifications | Push Notifications capability for remote pushes | Notification authorization requested by the app |

For Always requests, include both `NSLocationWhenInUseUsageDescription` and `NSLocationAlwaysAndWhenInUseUsageDescription`. Adding a usage description does not grant permission or display its dialog.

## Advanced Background Integration

Enable the background modes your integration uses in the app target. For the full background integration, the built app's `Info.plist` contains the following entries.

```xml
<key>UIBackgroundModes</key>
<array>
    <string>bluetooth-central</string>
    <string>location</string>
    <string>fetch</string>
    <string>processing</string>
    <string>remote-notification</string>
</array>
<key>BGTaskSchedulerPermittedIdentifiers</key>
<array>
    <string>io.bearound.sdk.sync</string>
    <string>io.bearound.sdk.processing</string>
</array>
```

`bluetooth-central` supports BLE background scanning and state restoration. `location` supports background location features. `fetch` and `processing` support opportunistic background work. `remote-notification` supports silent push, which additionally needs the Push Notifications capability and a valid APNs provisioning profile.

Initialize synchronously in the app delegate before launch finishes. Set the delegate before starting scanning. Forward the SDK's background URLSession completion handler and retain handlers for your other sessions. The example below includes this wiring.

## Basic Usage

### Quick Start

Add a nonempty `BearoundBusinessToken` string to your app's configuration, read here through `Info.plist`. Supply your own token through your build configuration and keep it out of source control and logs. This example starts Bluetooth detection with the default data-collection settings. It does not request Location, tracking or notification authorization.

```swift
import BearoundSDK
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate, BeAroundSDKDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // Register before SDK restoration can schedule background work.
        BackgroundTaskManager.shared.registerTasks()
        let sdk = BeAroundSDK.shared
        sdk.registerBackgroundTasks()
        sdk.delegate = self

        guard let value = Bundle.main.object(forInfoDictionaryKey: "BearoundBusinessToken") as? String,
              !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            print("BearoundBusinessToken is missing from the app configuration")
            return true
        }

        sdk.configure(businessToken: value)
        sdk.startScanning()
        return true
    }

    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        guard identifier == BeAroundSDK.backgroundURLSessionIdentifier else {
            // Replace this branch with your other session owner's handler, if present.
            completionHandler()
            return
        }
        BeAroundSDK.shared.handleBackgroundURLSessionEvents(
            identifier: identifier,
            completionHandler: completionHandler
        )
    }

    func didUpdateBeacons(_ beacons: [Beacon]) {
        print("Detected beacon count", beacons.count)
    }

    func didCompleteSync(beaconCount: Int, success: Bool, error: Error?) {
        print("Beacon sync completed", beaconCount, success)
    }

    func didFailWithError(_ error: Error) {
        let failure = error as NSError
        print("Bearound error", failure.domain, failure.code)
    }
}
```

For SwiftUI, remove `@main` from `AppDelegate` and connect it to your existing `App` using `@UIApplicationDelegateAdaptor(AppDelegate.self)`. Keep your scene and window setup. All delegate callbacks run on the main thread. The SDK retains its delegate weakly, so retain a separate delegate object if you use one.

Call `BeAroundSDK.shared.stopScanning()` to stop scanning and persist that intent. Call `startScanning()` to resume. `isScanning` reports scanner state, which by itself does not prove a beacon was detected or uploaded.

### Runtime Permissions

Request Location at a suitable point in your foreground UI, after adding the corresponding usage descriptions.

```swift
BeAroundSDK.shared.requestLocationAuthorization(.whenInUse)
// Request .always if your app needs background region monitoring or visits.
```

Requests are asynchronous. Check `BeAroundSDK.authorizationStatus()` after the user's decision. Always and When In Use are different capabilities, and Precise Location is a separate setting. The SDK's `detectionReadiness` and diagnostics help distinguish them.

The SDK does not display the App Tracking Transparency prompt automatically. If your app needs IDFA, add the tracking usage description and call `requestTrackingAuthorization()` while the app is active. See [advertising identifier setup](docs/INTEGRATION.md#advertising-identifier).

### Location and beacon detection

Beacon detection and device coordinates are separate outputs. The ordinary observation collector reads CoreLocation's cached fix. It can omit the top-level `location` block even when permission is granted, and its timestamp can be older than the upload. There is no SDK rule that removes coordinates solely because the app entered background.

Visit detection can request location fixes with Always and Precise Location. Dwell sampling is an additional feature on `main`, currently listed under [Unreleased](CHANGELOG.md#unreleased). Check the version you ship before relying on it. See [location and visits](docs/INTEGRATION.md#location-and-visits).

## Controlling what the SDK collects

`configure(...)` defaults `collectAdvertisingId`, `collectLocation` and `collectWifi` to `true`. Platform permissions and entitlements still apply. Set any unwanted signals to `false` when configuring the SDK.

| Parameter | When disabled |
| --- | --- |
| `collectAdvertisingId` | Omits IDFA and tracking-authorization fields, and suppresses the SDK's explicit ATT request |
| `collectLocation` | Stops coordinate collection and location-based visits, and removes location from pending payloads at delivery |
| `collectWifi` | Stops Wi-Fi collection and omits access-point observations |
| `collectMotionSensors` | Stops native activity and raw motion collection. If omitted, follows whether Location or Wi-Fi collection is enabled |

These choices persist across launches. Disabling coordinate collection leaves beacon region monitoring available when its authorization requirements are met. See [configuration defaults and limits](docs/INTEGRATION.md#configuration) and [telemetry and payloads](docs/INTEGRATION.md#telemetry-and-payloads).

## Push Notifications & Push Token

`registerBackgroundTasks()` installs the SDK's automatic APNs-token and Bearound silent-push handling unless `BearoundAppDelegateProxyEnabled` is `false`. Push delivery requires your app's Push Notifications capability, correct APNs environment and `remote-notification` background mode.

This integration does not request visible-notification permission. Your app owns that decision and notification presentation. If you already handle APNs tokens, forwarding the raw hex token with `setPushToken(_:)` is supported. Never log the token. Apps disabling the proxy must wire the token, silent pushes and notification tracking explicitly.

<a id="rich-push-images-carousel-video"></a>

See [push integration](docs/INTEGRATION.md#push-integration), [receipt and open measurement](docs/INTEGRATION.md#push-receipt--open-measurement) and [rich push extensions](docs/INTEGRATION.md#rich-push-images-carousel-video).

## Terminated App Detection

Background detection and process relaunch are controlled by iOS. Initialization during launch, saved scanning intent, authorization, radio state and matching beacon advertisements are all relevant.

| App state | What to verify |
| --- | --- |
| Foreground | Bluetooth authorized and powered on, fresh beacon callbacks, then a successful sync with a positive beacon count |
| Background or suspended | Relevant background modes, continued native collection and delivery when iOS grants execution |
| Terminated by the system | CoreBluetooth state restoration or an eligible CoreLocation region event can relaunch the process |
| Force-quit by the user | Test a swipe in the app switcher separately. iOS can suppress background launches until the user opens the app again, even with Always permission |

For CoreLocation beacon monitoring, the SDK expects Always and Precise Location. When In Use does not provide that background wake path. For BLE restoration, the app needs `bluetooth-central` and a registered filtered scan. BGTaskScheduler and silent push add opportunities for work, without guaranteeing an interval or keeping the process running.

### Known Limitations

- A foreground test or simulator run does not establish background or terminated behavior.
- Region detection, scanning callbacks and background execution can be delayed or suppressed by iOS.
- Low Power Mode, thermal state, Background App Refresh settings and force-quit affect available execution.
- An HTTP success alone does not prove map projection or current location. Adaptive uploads also require a matching durable acknowledgment.

See [the device verification procedure](docs/INTEGRATION.md#device-verification) for evidence to collect in each state.

## Monitoring & Debugging

Inspect SDK version, permission state, queue depth and recent results through the public diagnostics API. This example logs status only.

```swift
let state = BeAroundSDK.shared.diagnostics()
print("SDK version", state.sdkVersion)
print("Location authorization", state.authorizationStatus)
print("Bluetooth state", state.bluetoothState)
print("Detection readiness", state.detectionReadiness)
print("Pending batches", state.pendingBatches)
print("Last sync", state.lastSyncSuccess as Any, state.lastSyncBeaconCount as Any)
```

A successful registration uses `syncTrigger: "register"` and an empty beacon array. To verify beacon delivery, use `didCompleteSync` with `success == true` and `beaconCount > 0`. Confirm the actual framework version on the device, including when testing a wrapper.

Diagnostics summaries include device identifiers and a masked push token. Review them before sharing. See [troubleshooting](docs/INTEGRATION.md#troubleshooting) for missing coordinates, stale timestamps and retry-queue limitations.

## Reference

- [Configuration, permissions and background integration](docs/INTEGRATION.md)
- [Delegate callbacks](BearoundSDK/Protocols/BeAroundSDKDelegate.swift) and [beacon model](BearoundSDK/Models/Beacon.swift)
- [Adaptive sampling validation](docs/adaptive-sampling-bench.md)
- [Visit fence behavior](docs/visit-fence-inside-and-exit.md)
- [Framework freshness and device installation](CLAUDE.md)
- [SDK build and release process](PUBLISH.md)
- [Migration history](CHANGELOG.md) and [license](LICENSE)

### Set up with an AI agent

Open the [setup prompt](AI-AGENT-SETUP.md) in your coding assistant with the host app checked out. Review capabilities, permission text and the final configuration before running the [device checks](docs/INTEGRATION.md#device-verification).

<a id="wi-fi-visit-matching"></a>
<a id="monitored-regions-and-the-20-region-limit"></a>
For visit-based integrations, see [Wi-Fi visit matching](docs/INTEGRATION.md#wi-fi-visit-matching) and [monitored regions and the 20-region limit](docs/INTEGRATION.md#monitored-regions-and-the-20-region-limit).
