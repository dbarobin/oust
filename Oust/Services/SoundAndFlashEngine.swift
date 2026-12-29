import AppKit
import SwiftUI

/// The moment an app goes: a short sound and one soft wave of light around the window.
@MainActor
final class SoundAndFlashEngine {
    private var overlay: NSWindow?
    private lazy var sound = Bundle.main.url(forResource: "oust", withExtension: "wav").flatMap { NSSound(contentsOf: $0, byReference: false) }

    func play(from window: NSWindow?) {
        sound?.stop()
        sound?.play()
        // A flash is the last thing somebody who asked for less motion wants.
        guard !Motion.isReduced, let window, let screen = window.screen else { return }
        flash(on: screen, around: window.frame)
    }

    private func flash(on screen: NSScreen, around frame: CGRect) {
        overlay?.orderOut(nil)
        let panel = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.animationBehavior = .none
        let center = UnitPoint(x: (frame.midX - screen.frame.minX) / screen.frame.width, y: (screen.frame.maxY - frame.midY) / screen.frame.height)
        panel.contentView = NSHostingView(rootView: FlashView(center: center))
        panel.setFrame(screen.frame, display: true)
        panel.orderFrontRegardless()
        overlay = panel
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(900))
            panel.orderOut(nil)
            if self?.overlay === panel { self?.overlay = nil }
        }
    }
}

private struct FlashView: View {
    let center: UnitPoint
    @State private var isOn = false
    @State private var scale = 0.25

    var body: some View {
        RadialGradient(colors: [.white.opacity(0.62), Color(red: 0.40, green: 0.80, blue: 1).opacity(0.32), Color(red: 0.42, green: 0.36, blue: 1).opacity(0.16), .clear], center: center, startRadius: 0, endRadius: 1000)
            .scaleEffect(scale, anchor: center)
            .opacity(isOn ? 1 : 0)
            .ignoresSafeArea()
            .onAppear {
                withAnimation(.easeOut(duration: 0.7)) { scale = 1 }
                withAnimation(.easeOut(duration: 0.10)) { isOn = true } completion: {
                    withAnimation(.easeOut(duration: 0.55)) { isOn = false }
                }
            }
    }
}
