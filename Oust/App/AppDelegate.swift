import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private let model = AppModel(settings: AppSettings())
    private lazy var mainWindow = MainWindowController(model: model)
    private lazy var panels = Panels(model: model)

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if DebugTools.run() { return }
        #endif
        model.openSettings = { [weak self] in self?.panels.show(.settings) }
        NSApp.appearance = model.settings.appearance.nsAppearance
        follow({ LocalizationManager.shared.language }) { [weak self] in self?.buildMenu(); self?.panels.updateTitles() }
        follow({ [model] in model.settings.appearance }) { [weak self] in self?.crossfadeAppearance() }
        buildMenu()
        // At login Oust waits in the Dock until it is needed.
        if !isLoginLaunch { mainWindow.show() }
        checkForUpdatesDaily()
    }

    private var isLoginLaunch: Bool {
        let event = NSAppleEventManager.shared().currentAppleEvent
        return event?.eventID == kAEOpenApplication && event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        mainWindow.show()
        model.inspect(urls.filter(\.isFileURL))
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { mainWindow.show() }
        return true
    }

    /// Someone who starts Oust at login wants it to stay.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { model.launchAtLogin.state != .on }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        model.stage == .ousting ? .terminateCancel : .terminateNow
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        model.refreshAccess()
        model.launchAtLogin.refresh()
        if model.mode == .hitList, model.stage == .idle { model.refreshList() }
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

    // MARK: Following changes

    private func crossfadeAppearance() {
        for window in NSApp.windows where window.isVisible {
            guard let view = window.contentView, !Motion.isReduced else { continue }
            view.wantsLayer = true
            let fade = CATransition()
            fade.type = .fade
            fade.duration = 0.35
            fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            view.layer?.add(fade, forKey: "appearance")
        }
        NSApp.appearance = model.settings.appearance.nsAppearance
    }

    // MARK: Updates

    private func checkForUpdatesDaily() {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            while let self {
                let settings = self.model.settings
                if settings.checksForUpdates, settings.lastUpdateCheck.map({ $0.timeIntervalSinceNow < -86400 }) ?? true {
                    settings.lastUpdateCheck = .now
                    if await self.model.updates.check() != nil { self.panels.show(.update) }
                }
                try? await Task.sleep(for: .seconds(3600))
            }
        }
    }

    // MARK: Menu

    private func buildMenu() {
        func item(_ key: String, _ action: Selector?, _ shortcut: String = "", _ modifiers: NSEvent.ModifierFlags = .command, target: AnyObject? = nil) -> NSMenuItem {
            let item = NSMenuItem(title: tr(key), action: action, keyEquivalent: shortcut)
            item.keyEquivalentModifierMask = modifiers
            item.target = target
            return item
        }
        func menu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
            let holder = NSMenuItem(), menu = NSMenu(title: title)
            items.forEach(menu.addItem)
            holder.submenu = menu
            return holder
        }
        let separator = { NSMenuItem.separator() }
        let services = NSMenuItem(title: tr("menu.services"), action: nil, keyEquivalent: "")
        services.submenu = NSMenu(title: tr("menu.services"))

        let windows = menu(tr("menu.window"), [
            item("menu.minimize", #selector(NSWindow.performMiniaturize(_:)), "m"), item("menu.zoom", #selector(NSWindow.performZoom(_:))),
            separator(), item("menu.front", #selector(NSApplication.arrangeInFront(_:))),
        ])
        let help = menu(tr("menu.help"), [
            item("menu.website", #selector(openWebsite), target: self), item("menu.issue", #selector(openIssues), target: self),
            separator(), item("menu.sponsor", #selector(sponsor), target: self), item("menu.donate", #selector(donate), target: self),
        ])
        let main = NSMenu()
        for entry in [
            menu("Oust", [
                item("menu.about", #selector(showAbout), target: self), item("menu.update", #selector(checkForUpdates), target: self), separator(),
                item("menu.settings", #selector(showSettings), ",", target: self), separator(), services, separator(),
                item("menu.hide", #selector(NSApplication.hide(_:)), "h"), item("menu.hideOthers", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
                item("menu.showAll", #selector(NSApplication.unhideAllApplications(_:))), separator(), item("menu.quit", #selector(NSApplication.terminate(_:)), "q"),
            ]),
            menu(tr("menu.file"), [
                item("menu.choose", #selector(chooseApps), "o", target: self), item("menu.openTrash", #selector(openTrash), target: self),
                separator(), item("menu.close", #selector(NSWindow.performClose(_:)), "w"),
            ]),
            menu(tr("menu.edit"), [
                item("menu.undo", Selector(("undo:")), "z"), item("menu.redo", Selector(("redo:")), "z", [.command, .shift]), separator(),
                item("menu.cut", #selector(NSText.cut(_:)), "x"), item("menu.copy", #selector(NSText.copy(_:)), "c"),
                item("menu.paste", #selector(NSText.paste(_:)), "v"), item("menu.selectAll", #selector(NSText.selectAll(_:)), "a"),
            ]),
            menu(tr("menu.view"), [
                item("mode.dropZone", #selector(showDropZone), "1", target: self), item("mode.hitList", #selector(showHitList), "2", target: self),
            ]),
            windows, help,
        ] { main.addItem(entry) }
        NSApp.mainMenu = main
        NSApp.servicesMenu = services.submenu
        NSApp.windowsMenu = windows.submenu
        NSApp.helpMenu = help.submenu
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(showDropZone): item.state = model.mode == .dropZone ? .on : .off
        case #selector(showHitList): item.state = model.mode == .hitList ? .on : .off
        default: return true
        }
        return model.stage != .ousting && model.dialog == nil
    }

    @objc private func showAbout() { panels.show(.about) }
    @objc private func showSettings() { panels.show(.settings) }
    @objc private func checkForUpdates() {
        panels.show(.settings)
        Task { if await model.updates.check() != nil { panels.show(.update) } }
    }
    @objc private func chooseApps() { mainWindow.show(); model.chooseApps() }
    @objc private func openTrash() { model.openTrash() }
    @objc private func showDropZone() { mainWindow.show(); model.show(.dropZone) }
    @objc private func showHitList() { mainWindow.show(); model.show(.hitList) }
    @objc private func openWebsite() { NSWorkspace.shared.open(Links.repository) }
    @objc private func openIssues() { NSWorkspace.shared.open(Links.issues) }
    @objc private func sponsor() { NSWorkspace.shared.open(Links.sponsors) }
    @objc private func donate() { NSWorkspace.shared.open(Links.donation) }
}

/// Calls `changed` each time the observed value is different, for as long as the app runs.
@MainActor
func follow<Value: Equatable>(_ value: @escaping @MainActor () -> Value, changed: @escaping @MainActor () -> Void) {
    Follower(value: value, changed: changed).watch()
}

@MainActor
private final class Follower<Value: Equatable> {
    private let value: @MainActor () -> Value
    private let changed: @MainActor () -> Void
    private var last: Value

    init(value: @escaping @MainActor () -> Value, changed: @escaping @MainActor () -> Void) {
        (self.value, self.changed, last) = (value, changed, value())
    }

    func watch() {
        withObservationTracking { _ = value() } onChange: {
            // Called before the change; the task runs after it.
            Task { @MainActor in
                let new = self.value()
                let isDifferent = new != self.last
                self.last = new
                self.watch()
                if isDifferent { self.changed() }
            }
        }
    }
}
