import AppKit
import SwiftUI

@MainActor
final class MainWindowController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private let window: NSWindow
    private let spring: WindowSpring

    init(model: AppModel) {
        self.model = model
        window = NSWindow(contentRect: CGRect(origin: .zero, size: Metrics.compact),
                          styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
        spring = WindowSpring(window: window)
        super.init()
        window.title = "Oust"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.isRestorable = false
        window.delegate = self
        window.tabbingMode = .disallowed
        // An empty toolbar makes the title bar as high as the header and centers the traffic lights.
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unified

        let content = NSHostingView(rootView: MainWindowView(model: model))
        content.sizingOptions = []
        content.safeAreaRegions = []
        window.contentView = content

        // Next to the traffic lights, and at their height on every version of macOS.
        if let button = window.standardWindowButton(.closeButton), let titleBar = button.superview {
            let switcher = NSHostingView(rootView: ModeSwitcher(model: model))
            switcher.safeAreaRegions = []
            switcher.translatesAutoresizingMaskIntoConstraints = false
            titleBar.addSubview(switcher)
            NSLayoutConstraint.activate([
                switcher.trailingAnchor.constraint(equalTo: titleBar.trailingAnchor), switcher.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            ])
        }

        window.setFrame(CGRect(origin: .zero, size: Metrics.compact), display: false)
        window.center()
        // A little higher, so that it has room to unfold.
        window.setFrameOrigin(CGPoint(x: window.frame.minX, y: window.frame.minY + 60))
        model.window = window
        follow({ model.windowSize }) { [weak self] in self?.resize() }
    }

    func show() {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func resize() { spring.resize(to: model.windowSize, animated: true) }

    func windowShouldClose(_ sender: NSWindow) -> Bool { model.stage != .ousting }

    func windowWillClose(_ notification: Notification) {
        model.dismissDialog()
        model.goBack()
    }
}
