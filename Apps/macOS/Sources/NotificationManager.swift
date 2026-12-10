import AppKit
import BuildBeaconCore
import Foundation
import UserNotifications

/// Posts native macOS notifications when an active Xcode Cloud build finishes or fails.
@MainActor
final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    private nonisolated static let urlKey = "buildURL"

    func configure() {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        // Use async/await instead of the ObjC completion handler so Swift 6 does not
        // infer @MainActor isolation on a closure invoked on UNUserNotificationCenter's background XPC queue.
        Task {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
        }
    }

    func post(events: [BuildCompletionEvent]) {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }
        let center = UNUserNotificationCenter.current()
        for event in events {
            let build = event.build
            let content = UNMutableNotificationContent()
            let numberSuffix = build.buildNumber.map { " #\($0)" } ?? ""
            switch build.state {
            case .succeeded:
                content.title = "\(build.projectName)\(numberSuffix) Succeeded"
            case .failed:
                content.title = "\(build.projectName)\(numberSuffix) Failed"
            case .canceled:
                content.title = "\(build.projectName)\(numberSuffix) Canceled"
            default:
                continue
            }
            content.body = [build.workflowName, build.branch].compactMap { $0 }.joined(separator: " · ")
            content.sound = .default
            if let url = build.webURL?.absoluteString {
                content.userInfo = [Self.urlKey: url]
            }
            let request = UNNotificationRequest(
                identifier: "buildbeacon.\(build.id).\(build.state.rawValue)",
                content: content,
                trigger: nil
            )
            Task {
                try? await center.add(request)
            }
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if let raw = response.notification.request.content.userInfo[Self.urlKey] as? String,
           let url = URL(string: raw) {
            Task { @MainActor in
                NSWorkspace.shared.open(url)
            }
        }
        completionHandler()
    }
}
