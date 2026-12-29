import Foundation
import Testing
import UIKit
import UserNotifications

@testable import BearoundSDK

@Suite("Notification permissions")
struct NotificationPermissionCacheTests {
    @Test("Returning from Settings updates both grants and revocations without restarting")
    func settingsRoundTrip() {
        let center = NotificationCenter()
        var status = UNAuthorizationStatus.denied
        let cache = NotificationPermissionCache(center: center) { complete in complete(status) }
        #expect(cache.value == "denied")

        status = .authorized
        center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        #expect(cache.value == "authorized")

        status = .denied
        center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        #expect(cache.value == "denied")
    }

    @Test("A late startup read cannot undo a grant or trigger another foreground sync")
    func outOfOrderCallbacks() {
        let center = NotificationCenter()
        var callbacks: [(UNAuthorizationStatus) -> Void] = []
        let cache = NotificationPermissionCache(center: center) { callbacks.append($0) }
        #expect(cache.value == "not_determined")
        var payloads: [String] = []
        cache.refresh { payloads.append(cache.value) }
        #expect(payloads.isEmpty)
        center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        callbacks[1](.denied)
        #expect(payloads.isEmpty)
        callbacks[2](.authorized)
        callbacks[0](.denied)
        #expect(payloads == ["authorized"])
        #expect(cache.value == "authorized")
    }

    @Test("Foreground sync sees the refreshed wire value even before didBecomeActive")
    func foregroundSync() {
        var status = UNAuthorizationStatus.notDetermined
        let cache = NotificationPermissionCache(center: NotificationCenter()) { complete in complete(status) }
        var cases: [(UNAuthorizationStatus, String)] = [
            (.provisional, "provisional"), (.authorized, "authorized"),
            (.denied, "denied"), (.notDetermined, "not_determined")
        ]
        if #available(iOS 14.0, *) { cases.append((.ephemeral, "ephemeral")) }
        for (newStatus, value) in cases {
            status = newStatus
            var synced: String?
            cache.refresh { synced = cache.value }
            #expect(synced == value)
        }
    }

    @Test("A delayed system reply does not stall the foreground flush or fire it twice",
          .timeLimit(.minutes(1)))
    func slowSettings() async {
        var reply: ((UNAuthorizationStatus) -> Void)?
        let cache = NotificationPermissionCache(center: NotificationCenter()) { reply = $0 }
        reply?(.denied)
        let fallback: String = await withCheckedContinuation { continuation in
            cache.refresh { continuation.resume(returning: cache.value) }
        }
        #expect(fallback == "denied")
        reply?(.authorized)
        #expect(cache.value == "authorized")
    }

    @Test("The observer does not keep a discarded cache alive or issue another read")
    func releasesObserver() {
        let center = NotificationCenter()
        var reads = 0
        var cache: NotificationPermissionCache? = NotificationPermissionCache(center: center) { _ in reads += 1 }
        weak var observer = cache
        cache = nil
        center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        #expect(observer == nil)
        #expect(reads == 1)
    }
}
