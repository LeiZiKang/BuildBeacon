import AppKit
import Foundation
import Observation
import ServiceManagement

/// Normalized macOS Login Item registration state for BuildBeacon.
enum LaunchAtLoginStatus: Equatable, Sendable {
    case disabled
    case enabled
    case requiresApproval

    init(serviceStatus: SMAppService.Status) {
        switch serviceStatus {
        case .enabled:
            self = .enabled
        case .requiresApproval:
            self = .requiresApproval
        case .notRegistered, .notFound:
            self = .disabled
        @unknown default:
            self = .disabled
        }
    }
}

/// Abstracts SMAppService.mainApp so previews and tests never mutate host Login Items.
@MainActor
protocol LaunchAtLoginServicing {
    var status: LaunchAtLoginStatus { get }
    func register() throws
    func unregister() throws
    func openSystemSettings()
}

@MainActor
struct MainAppLoginService: LaunchAtLoginServicing {
    var status: LaunchAtLoginStatus {
        LaunchAtLoginStatus(serviceStatus: SMAppService.mainApp.status)
    }

    func register() throws {
        try SMAppService.mainApp.register()
    }

    func unregister() throws {
        try SMAppService.mainApp.unregister()
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

@MainActor
private final class PreviewLoginService: LaunchAtLoginServicing {
    var status: LaunchAtLoginStatus

    init(status: LaunchAtLoginStatus) {
        self.status = status
    }

    func register() throws {
        status = .enabled
    }

    func unregister() throws {
        status = .disabled
    }

    func openSystemSettings() {}
}

/// Manages macOS Launch at Login via SMAppService.mainApp with approval and error reporting.
@MainActor
@Observable
final class LaunchAtLoginController {
    private(set) var status: LaunchAtLoginStatus
    private(set) var errorMessage: String?

    @ObservationIgnored private let service: any LaunchAtLoginServicing
    @ObservationIgnored private var activationObserver: NSObjectProtocol?

    var isEnabled: Bool {
        status == .enabled || status == .requiresApproval
    }

    init(
        service: any LaunchAtLoginServicing = MainAppLoginService(),
        observeActivation: Bool = true
    ) {
        self.service = service
        self.status = service.status
        self.errorMessage = nil
        self.activationObserver = nil

        if observeActivation {
            self.activationObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.refresh()
                }
            }
        }
    }

    deinit {
        if let activationObserver {
            NotificationCenter.default.removeObserver(activationObserver)
        }
    }

    static func preview(
        status: LaunchAtLoginStatus = .enabled,
        errorMessage: String? = nil
    ) -> LaunchAtLoginController {
        let controller = LaunchAtLoginController(
            service: PreviewLoginService(status: status),
            observeActivation: false
        )
        controller.errorMessage = errorMessage
        return controller
    }

    func refresh() {
        let latest = service.status
        status = latest
        if latest == .enabled {
            errorMessage = nil
        }
    }

    func setEnabled(_ enabled: Bool) {
        errorMessage = nil
        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
            status = service.status
        } catch {
            status = service.status
            errorMessage = Self.formattedError(error, enabling: enabled)
        }
    }

    func openSystemSettings() {
        service.openSystemSettings()
    }

    private static func formattedError(_ error: Error, enabling: Bool) -> String {
        let action = enabling ? "enable" : "disable"
        return "Could not \(action) Launch at Login: \(error.localizedDescription)"
    }
}
