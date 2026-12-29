import Observation
import ServiceManagement

/// The login item. macOS keeps its state, and people can change it in System Settings at any time.
@MainActor @Observable
final class LaunchAtLoginService {
    enum State { case off, on, needsApproval }
    private(set) var state = State.off
    private(set) var hasFailed = false

    init() { refresh() }

    func refresh() {
        state = switch SMAppService.mainApp.status {
        case .enabled: .on
        case .requiresApproval: .needsApproval
        default: .off
        }
        if state != .off { hasFailed = false }
    }

    func toggle() {
        let turnsOn = state == .off
        do {
            if turnsOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            hasFailed = false
        } catch {
            hasFailed = true
        }
        let failed = hasFailed
        refresh()
        // Registering also throws when it only needs approval, which has its own message.
        hasFailed = failed && (state == .off) == turnsOn
    }

    func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}
