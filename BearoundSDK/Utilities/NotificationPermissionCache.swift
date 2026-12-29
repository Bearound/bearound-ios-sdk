import Foundation
import UIKit
import UserNotifications

/// The sync and error collectors report the same app-wide notification setting.
/// Reading settings never requests permission or registers for remote notifications.
final class NotificationPermissionCache: @unchecked Sendable {
    static let shared = NotificationPermissionCache { finish in
        UNUserNotificationCenter.current().getNotificationSettings { finish($0.authorizationStatus) }
    }

    private let center: NotificationCenter
    private let read: (@escaping (UNAuthorizationStatus) -> Void) -> Void
    private var observer: NSObjectProtocol?
    private let lock = NSLock()
    private var revision: UInt64 = 0
    private var status = "not_determined"
    private var pendingSync: (revision: UInt64, run: () -> Void)?

    init(center: NotificationCenter = .default,
         read: @escaping (@escaping (UNAuthorizationStatus) -> Void) -> Void) {
        self.center = center
        self.read = read
        // Also covers the system permission sheet, which need not background the app.
        observer = center.addObserver(forName: UIApplication.didBecomeActiveNotification,
                                      object: nil, queue: nil) { [weak self] _ in
            self?.refresh()
        }
        refresh()
    }

    deinit {
        if let observer { center.removeObserver(observer) }
    }

    var value: String {
        lock.lock()
        defer { lock.unlock() }
        return status
    }

    /// A foreground flush can precede didBecomeActive. Hold it for the newest
    /// settings response, with a bounded fallback so offline replay cannot stall.
    func refresh(beforeSync: (() -> Void)? = nil) {
        lock.lock()
        revision &+= 1
        let request = revision
        if let beforeSync { pendingSync = (request, beforeSync) }
        lock.unlock()

        if beforeSync != nil {
            DispatchQueue.global().asyncAfter(deadline: .now() + 1) { [weak self] in
                self?.flushIfPending(request)
            }
        }
        read { [weak self] authorization in
            self?.accept(authorization, for: request)
        }
    }

    private func accept(_ authorization: UNAuthorizationStatus, for request: UInt64) {
        lock.lock()
        guard request == revision else {
            lock.unlock()
            return
        }
        switch authorization {
        case .authorized: status = "authorized"
        case .denied: status = "denied"
        case .notDetermined: status = "not_determined"
        case .provisional: status = "provisional"
        case .ephemeral: status = "ephemeral"
        @unknown default: status = "unknown"
        }
        let sync = pendingSync
        pendingSync = nil
        lock.unlock()
        sync?.run()
    }

    private func flushIfPending(_ request: UInt64) {
        lock.lock()
        let sync = pendingSync?.revision == request ? pendingSync : nil
        if sync != nil { pendingSync = nil }
        lock.unlock()
        sync?.run()
    }
}
