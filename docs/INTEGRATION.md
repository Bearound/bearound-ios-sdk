# iOS integration reference

[Back to SDK setup](../README.md) · [Configuration](#configuration) · [Push](#push-integration) · [Device verification](#device-verification) · [Troubleshooting](#troubleshooting)

This guide covers optional features and operational details beyond the [launch example](../README.md#quick-start). Check the [changelog](../CHANGELOG.md) for differences between a release and `main`.

## Configuration

Call `configure(businessToken:...)` during launch, before `startScanning()`. Apply configuration through the SDK instead of modifying its stored defaults. The business token is required and `appId` comes from the host bundle identifier.

| Parameter | Default | Behavior |
| --- | --- | --- |
| `scanPrecision` | `.high` | Baseline sync cadence of 15 seconds for high and 60 seconds for medium or low |
| `maxQueuedPayloads` | `.medium` | Queue capacity, with `.small` 50, `.medium` 100, `.large` 200 and `.xlarge` 500 |
| `technology` | `"ios-native"` | Identifies the integration. Wrappers supply their own value |
| `adaptiveSamplingEnabled` | `true` | Uses negotiated adaptive delivery when the backend grants a valid capability |
| `collectAdvertisingId` | `true` | Reads IDFA only if tracking is authorized |
| `collectLocation` | `true` | Allows coordinate collection and location-based visits |
| `collectWifi` | `true` | Allows connected-access-point collection when available |
| `collectMotionSensors` | `nil` | Defaults to enabled if either Location or Wi-Fi collection is enabled |
| `periodicReconciliationEnabled` | `true` | Enables opportunistic BGTask scan reconciliation |
| `periodicReconciliationInterval` | 1,200 seconds | Earliest requested execution, clamped to 600 through 86,400 seconds |
| `periodicScanDuration` | 12 seconds | Collection window for eligible reconciliation tasks, clamped to 3 through 15 seconds |
| `presenceHeartbeatInterval` | 300 seconds | Reports an empty scan only when location or Wi-Fi is available. Use 0 to disable |

Positive heartbeat intervals are clamped to 60 through 3,600 seconds. Nonfinite values fall back to defaults. All time arguments above use seconds.

These are configuration values, not delivery guarantees. Adaptive sampling can change live, summary and complementary-context cadence. iOS schedules background execution independently. The BLE scanner also uses its own active and idle states. With no usable Location wake path, the SDK keeps BLE scanning continuous instead of relying on an idle-cycle wake event.

`scanPrecision` does not promise a new GPS fix or a measured location accuracy. Coordinate context can come from an older CoreLocation cache. Adaptive capability and measured mode are available in `diagnostics().adaptiveSampling`.

### User properties

Use `setUserProperties(_:)` with a `UserProperties` value when your integration needs application identity or custom attributes. Call `clearUserProperties()` when removing that association. These are separate from the SDK's persistent device identifier. Review the [model](../BearoundSDK/Models/UserProperties.swift) before sending personal data.

## Location and visits

The ordinary observation collector reads a cached `CLLocation` without starting location updates. The top-level `location` contains latitude, longitude, fix timestamp and available accuracy or altitude. A missing or invalid fix produces no block. The timestamp belongs to the fix, not the network request.

Visit detection uses CoreLocation visits and circular geofences, and can request fresh fixes. It requires `collectLocation`, Always authorization and Precise Location. Visits are persisted and sent through the retry pipeline with their captured context. A location-based visit can carry `source: "gnss"`. A Wi-Fi-only visit can omit coordinates.

Disabling coordinate collection stops location-based visits and removes location and visit context from queued observations at delivery. Beacon region monitoring remains independently governed by its authorization and scanning intent.

### Wi-Fi observations (optional)

Enable **Access WiFi Information** on the host app target. Verify the built app's entitlement contains `com.apple.developer.networking.wifi-info` and that the provisioning profile supports it. Location authorization is also required. With When In Use, expect availability to change when the app leaves the foreground.

Only the access point the iPhone is connected to is available through this integration. It does not scan neighboring access points. The read is asynchronous, so a new result may appear in a later payload. Wi-Fi may be absent without an SDK error if the device is disconnected or the entitlement or authorization is missing.

### Wi-Fi visit matching

Configured places can also match the connected access point. Visit matching needs the Wi-Fi entitlement, Always and Precise Location, and both `collectWifi` and `collectLocation` enabled. It requests no additional permission.

Inspect `diagnostics().wifiStatus` for `ready`, `missingEntitlement`, `locationNotAuthorized`, `notConnected` or `notRun`. See [visit fence behavior](visit-fence-inside-and-exit.md).

### Dwell sampling

Dwell sampling is currently [unreleased](../CHANGELOG.md#unreleased). The iOS 3.18.0 framework packaged with the Unity SDK predates this feature.

On configured places, fresh location fixes can confirm a stay after geofence entry. Each fix is submitted with `syncTrigger: "dwell"`. Configuration is bounded to one fix every 30 seconds, 60 minutes per stay and eight stays per day. Exit, displacement, Low Power Mode or an unplugged battery at 20 percent or below can end the session early.

It requires Always, Precise Location, `collectLocation` and the `location` background mode. iOS can display its location indicator while the session runs. Check the [implementation](../BearoundSDK/VisitDetection/DwellSampler.swift) for the version you ship.

## Advertising identifier

The SDK never automatically displays the App Tracking Transparency dialog. Add `NSUserTrackingUsageDescription` only when your app intends to request tracking. Request it at a suitable point with the app active.

```swift
BeAroundSDK.shared.requestTrackingAuthorization { status in
    print("Tracking authorization", status)
}
```

Authorization can also be requested through Apple's API by your host app. `BeAroundSDK.trackingAuthorizationStatus()` reads the current status. `collectAdvertisingId: false` prevents the SDK from reading IDFA and prevents its explicit authorization method from showing the dialog. The deprecated `requestTrackingOnStart` argument is ignored.

## Push integration

Enable the app's **Push Notifications** capability and use the matching APNs environment in its signed entitlements. Add `remote-notification` to `UIBackgroundModes` for silent pushes. These settings do not request permission to display alerts.

With the default proxy enabled, `registerBackgroundTasks()` installs APNs-token capture and Bearound silent-push handling. `configure()` also attempts installation. Initialize during launch so a cold-launch push is handled before a view or wrapper runtime starts.

If the app already receives APNs tokens, forwarding them explicitly is supported.

```swift
func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
) {
    let hex = deviceToken.map { String(format: "%02x", $0) }.joined()
    BeAroundSDK.shared.setPushToken(hex)
}
```

Keep the token out of logs. Registration failures such as a missing `aps-environment` require signing and capability checks. Do not interpret them as notification authorization denial.

To display notifications, request `UNUserNotificationCenter` authorization in your own UI flow and retain your notification delegate. Notification authorization is separate from APNs token registration and silent background delivery.

### Manual proxy integration

Set `BearoundAppDelegateProxyEnabled` to `false` in `Info.plist` to disable automatic interception. Then explicitly register for remote notifications, forward tokens, handle Bearound silent pushes and forward notification tracking. Preserve the host's existing push routes.

Inside your remote notification callback, the Bearound branch can perform the following work.

```swift
BeAroundSDK.shared.performBackgroundBLERefreshAndSync(
    bleScanDuration: 10,
    trigger: "silent_push"
) { started in
    completionHandler(started ? .newData : .noData)
}
```

Run that branch only for Bearound notifications, identified by the `bearound` entry in `userInfo`. Forward other notifications to their owner. Complete every system handler exactly once. Add `trackNotificationReceived(userInfo:)` for measurable receipts when using manual handling.

## Push Receipt & Open Measurement

Pushes carrying the backend's Bearound delivery marker can report receipt and open events. Automatic handling observes notification delivery and notification responses. Events use a persisted queue separate from beacon retries.

When the proxy is disabled, forward notification responses from your `UNUserNotificationCenterDelegate`.

```swift
func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
) {
    BeAroundSDK.shared.handleNotificationResponse(response)
    completionHandler()
}
```

Import `UserNotifications` for these callback types. When you have only `userInfo`, use `trackNotificationReceived(userInfo:)` or `trackNotificationOpened(userInfo:)` at the corresponding event. Nonmeasurable pushes are ignored. These events establish receipt or interaction, not beacon ingestion.

## Rich push (images, carousel, video)

A push can carry one image (`IMAGE`), two side-by-side cards
(`TWO_IMAGES`), a paged carousel of 2 to 5 cards (`CAROUSEL`) or a real video (`PLAY`, an
MP4 up to 15 MB). iOS only draws these through **app extensions that your app ships**, so
the SDK provides two ready-made classes and you add two small targets.

The standard notification title and body remain available without these extensions. Add the extensions to display attachments and rich layouts.

#### 1. Add the two extension targets

In Xcode, select **File > New > Target** and create the following targets.

- A **Notification Service Extension**, such as `NotificationService`, downloads the image and
  attaches it to the notification. For `PLAY` it downloads the MP4 and attaches the video,
  so expanding the notification plays it in the system player. if the video fails or is
  over 15 MB, it attaches the poster image instead. It also shows the fallback image of
  older pushes.
- A **Notification Content Extension**, such as `NotificationContent`, draws the image,
  two-card and carousel layouts when the user expands the notification. It does not handle
  `PLAY`, which uses the Service Extension attachment.

Set both targets to iOS 13.0 or later.

#### 2. Add the pods per target

The extensions ship as a **separate pod**, `BearoundSDKNotificationExtensions`, with its own
module. Install that same pod in both extension targets.

```ruby
target 'YourApp' do
  use_frameworks!                      # keep whatever your app already uses
  pod 'BearoundSDK', '~> 3.18'
end

target 'NotificationService' do
  use_frameworks!                      # dynamic or :linkage => :static, both work
  pod 'BearoundSDKNotificationExtensions', '~> 3.18'
end

target 'NotificationContent' do
  use_frameworks!                      # dynamic or :linkage => :static, both work
  pod 'BearoundSDKNotificationExtensions', '~> 3.18'
end
```

`pod 'BearoundSDK'` still installs exactly the core SDK, unchanged. The extensions pod does
**not** depend on the core (no Bluetooth, location or background modes inside an extension)
and only uses extension-safe APIs. Apps without `use_frameworks!` (static libraries, the
React Native default) need nothing extra.

> With dynamic frameworks CocoaPods copies every
> extension's frameworks into the app's `Frameworks/` folder. Each pod has its own module
> name (`BearoundSDK`, `BearoundSDKNotificationExtensions`), so the two never overwrite each
> other. Use the same pod line in both extension targets so both get the framework
> that holds both classes.

#### 3. Subclass the two classes

Use the following implementation in `NotificationService/NotificationService.swift`.

```swift
import BearoundSDKNotificationExtensions

class NotificationService: BearoundNotificationService {}
```

Use the following implementation in `NotificationContent/NotificationViewController.swift`.

```swift
import BearoundSDKNotificationExtensions

class NotificationViewController: BearoundNotificationViewController {}
```

Import the extension module `BearoundSDKNotificationExtensions` for these classes.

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

A content extension that claims a category replaces
the system view of that notification. Leave `BEAROUND_PLAY` out of this list to retain the native video player for video attachments.

#### What happens on a tap

- A card with an `http(s)` link opens it through the Bearound tracker, which records the
  click for that card and redirects.
- A card with a deep link opens it directly, **only if your app declares that URL scheme**
  in its `CFBundleURLTypes` (the content extension reads your app's Info.plist). Any other
  scheme is ignored and the tap opens your app instead.
- A card without a link opens your app, like tapping a regular notification.
- A `PLAY` notification opens your app, like tapping a regular notification. your app
  decides what to do (the video already played in the expanded notification, so no custom
  player is needed).
- A card tap that opens a link reports the open only after iOS confirms the link opened.

Images and videos must be served over `https` (App Transport Security blocks plain `http`
inside the extensions). tap links may be `http` or `https`.

Opens keep being measured as described in [Push Receipt & Open Measurement](#push-receipt--open-measurement).


## Monitored regions and the 20-region limit

iOS allows at most 20 monitored regions per app, shared by the host app and the SDK. The SDK
updates its own regions using the following identifiers.

| Identifier | What it is |
|------------|------------|
| `BeAroundRegion` | The beacon region (always reserved, even before it is armed) |
| `bearound.visit.refresh` | Visit detection fence that triggers a refresh of nearby places |
| `bearound.visit.env.<environmentId>` | One visit detection region per nearby environment |

Every identifier starting with `bearound.visit.` belongs to the SDK. Reserve that prefix
for the SDK, which stops those regions when it re-plans or when visit detection is
turned off (`stopScanning()`, `collectLocation: false`, "Always" or Precise Location revoked).
Your own regions are never stopped or replaced.

Visit detection uses at most 10 environment regions plus the refresh fence, and it
always leaves 5 slots free for your app. With `H` host regions it registers
`min(10, 20 - H - 1 - 1 - 5)` environments (never fewer than 0), nearest first.


## Telemetry and payloads

Observations are submitted to `/ingest`. The envelope includes `sdk`, `device`, `beacons` and `syncTrigger`, with optional `location`, `wifis`, encounters, visits and user properties. The complete wire mapping is in [APIClient.swift](../BearoundSDK/Network/APIClient.swift).

- `sdk.version` identifies the framework actually running. Wrappers can set `sdk.technology`, including `unity`, `flutter` and `react-native`.
- `device.deviceId` is a persistent per-app identifier. It is separate from IDFA.
- `device.permissions.location` distinguishes `authorized_always`, `authorized_when_in_use`, `denied`, `restricted` and `not_determined`.
- `device.permissions.locationAccuracy` reports `full` or `reduced` when authorized.
- `location.timestamp` identifies the fix. `beacons[].timestamp` identifies the observation.
- `beacons[].metadata` uses wire keys such as `battery` and `firmware`, which differ from some Swift property names.
- `sampling` identifies negotiated live, summary, transition or replay delivery. Historical windows retain their original context.

Disabling a collection switch affects pending payloads at delivery as well as future collection. It does not erase the permission-state fields used for diagnosis. Review [DataCollectionPolicy](../BearoundSDK/Models/DataCollectionPolicy.swift) and the bundled [Privacy Manifest](../BearoundSDK/PrivacyInfo.xcprivacy) together with your app's data disclosures.

### Error telemetry

First-party SDK error reporting is enabled by default. It sends SDK-origin errors through a separate transport and applies the active collection policy. Use `setErrorReportingEnabled(false)` to disable its delivery. Review [ErrorReporter.swift](../BearoundSDK/Telemetry/ErrorReporter.swift) for report fields and retention of pending reports. This switch does not stop scanning or ordinary observation uploads.

### Legacy background fetch

The launch example uses BGTaskScheduler. Older integrations can forward `performFetchWithCompletionHandler` to `performBackgroundFetch(completion:)`, mapping its Boolean result to `.newData` or `.noData` and completing once. Apple's legacy `setMinimumBackgroundFetchInterval` API is deprecated from iOS 13. Declaring a background mode alone does not establish that its callback will execute.

## Device verification

Use a signed physical device and matching beacon firmware. Record the framework version, app build, permission states and times without including tokens, coordinates or personal identifiers in a shared report.

1. **Foreground.** Start scanning and confirm fresh beacon callbacks. Check `didCompleteSync` reports success and a positive count. A successful device registration with zero beacons does not establish beacon detection.
2. **Background.** Move the app out of the foreground without stopping scanning. Confirm lifecycle transition, subsequent native detection and successful delivery. Check Background App Refresh, radios and declared modes. A still-running process or a screenshot alone does not establish collection.
3. **System termination and relaunch.** Confirm the old process exited, then observe a new process without manually opening the app. Correlate CoreBluetooth restoration or a CoreLocation event with restored configuration and a successful sync. Record the actual termination cause when known.
4. **User force-quit.** Test separately from system termination. Record the gesture and any later process launch. Keep this result distinct from background, suspension and an externally induced SIGKILL.
5. **Permission changes.** Repeat with Location denied, When In Use, Always and Precise Location off. Test Bluetooth denial and radio off independently. Verify collection switches against payload fields, not only the UI.

BGTaskScheduler or push-triggered tests establish those specific paths. Manually launching the app with a background flag does not establish automatic relaunch. A simulated task does not prove iOS will schedule it in the field.

For performance comparisons, keep the same app, device, beacon exposure, app state and measurement interval. Compare collection enabled and disabled, and report CPU, memory, network and power observations with their test conditions. Avoid inferring battery performance from a short successful scan.

## Troubleshooting

| Symptom | Checks |
| --- | --- |
| Scanning reports true, no beacons | Bluetooth permission and radio, matching advertisements, physical callbacks and their age |
| Register succeeds, map remains empty | Positive beacon count on successful sync, delivery acknowledgment and backend projection |
| `location` absent | `collectLocation`, actual cached fix, coordinate validity and adaptive context refresh |
| Fix timestamp repeats | Cached CoreLocation fix, retained summary context or replay. Compare fix, observation and upload times separately |
| Location monitoring denied | Always versus When In Use, Precise Location, region budget and CoreLocation errors |
| No background task execution | Register during launch, verify both permitted identifiers and Background App Refresh. Scheduling remains discretionary |
| No silent push | APNs capability, environment, token forwarding, background mode and proxy ownership |
| Retry count differs from listed batches | `pendingBatches` omits stored observation envelopes in 3.18.0, while `pendingBatchCount` includes them |

`diagnostics()` includes recent scan and sync results, declared background modes, Location and Bluetooth state, detection readiness and queue depth. `bleDiagnosticInfo` reports numeric Location authorization, with 3 for Always and 4 for When In Use. A log saying authorization was requested describes the request, not the user's decision.

`Device register succeeded` establishes registration. `Sync SUCCESS` belongs to one conventional delivery path and can include zero beacons. Adaptive delivery is better verified through `didCompleteSync`, since that path does not print the same success marker. An upload's HTTP success precedes adaptive acknowledgment validation. Neither proves downstream map projection.

### Build and test the native SDK

The example links a prebuilt XCFramework. Editing Swift files and rebuilding only the example can leave an older SDK embedded. Use `./install_example.sh` to rebuild and check freshness before device installation. See [repository guidance](../CLAUDE.md) and [release instructions](../PUBLISH.md).

The test scheme is `BearoundSDKTests`. Select an available simulator supported by your installed Xcode. Unit tests cover policy and serialization behavior, while physical-device tests are needed for radio, background and relaunch behavior.

For older API migrations, consult [the changelog](../CHANGELOG.md). For integration issues, include version, app state, permission state, a minimal reproduction and redacted diagnostics in a [GitHub issue](https://github.com/Bearound/bearound-ios-sdk/issues).
