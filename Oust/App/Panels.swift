import AppKit
import SwiftUI

/// The small windows next to the main one. Each is as large as its content.
@MainActor
final class Panels {
    enum Kind { case settings, about, update }

    private let model: AppModel
    private var windows: [Kind: NSWindow] = [:]

    init(model: AppModel) { self.model = model }

    func show(_ kind: Kind) {
        let window = windows[kind] ?? make(kind)
        windows[kind] = window
        if !window.isVisible { window.center() }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func updateTitles() { for (kind, window) in windows { window.title = title(kind) } }

    private func title(_ kind: Kind) -> String {
        switch kind {
        case .settings: tr("settings.title")
        case .about: tr("menu.about")
        case .update: tr("settings.updates")
        }
    }

    private func make(_ kind: Kind) -> NSWindow {
        let controller = NSHostingController(rootView: view(kind))
        controller.sizingOptions = .preferredContentSize
        controller.safeAreaRegions = []
        let window = NSWindow(contentViewController: controller)
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.title = title(kind)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.setContentSize(controller.view.fittingSize)
        return window
    }

    private func view(_ kind: Kind) -> AnyView {
        switch kind {
        case .settings: AnyView(PreferencesView(model: model, showUpdate: { [weak self] in self?.show(.update) }))
        case .about: AnyView(AboutView())
        case .update: AnyView(UpdateView(updates: model.updates, close: { [weak self] in self?.windows[.update]?.close() }))
        }
    }
}
