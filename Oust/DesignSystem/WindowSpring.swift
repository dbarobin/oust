import AppKit
import QuartzCore

/// Moves a window to a new size like a spring, in step with the display. The top edge stays where it is.
@MainActor
final class WindowSpring: NSObject {
    private weak var window: NSWindow?
    private var link: CADisplayLink?
    private var start = CGRect.zero, end = CGRect.zero
    private var startTime: CFTimeInterval?

    init(window: NSWindow) { self.window = window }

    func resize(to size: CGSize, animated: Bool) {
        guard let window else { return }
        var target = window.frame
        target.origin.x += (target.width - size.width) / 2
        target.origin.y += target.height - size.height
        target.size = size
        if let screen = window.screen?.visibleFrame {
            target.origin.y = max(target.origin.y, screen.minY)
            target.origin.x = min(max(target.origin.x, screen.minX), max(screen.minX, screen.maxX - size.width))
        }
        stop()
        guard animated, window.isVisible, !Motion.isReduced, let view = window.contentView else {
            window.setFrame(target, display: true)
            return
        }
        start = window.frame
        end = target
        startTime = nil
        link = view.displayLink(target: self, selector: #selector(step(_:)))
        link?.add(to: .main, forMode: .common)
    }

    private func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func step(_ link: CADisplayLink) {
        guard let window else { return stop() }
        let begin = startTime ?? link.timestamp
        startTime = begin
        let time = link.targetTimestamp - begin
        guard time < Motion.windowResponse * 2.2 else {
            stop()
            window.setFrame(end, display: true)
            return
        }
        let progress = Self.spring(time, response: Motion.windowResponse, damping: Motion.windowDamping)
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * progress }
        // The top edge is worked out from the rounded height, so it does not shiver.
        let height = mix(start.height, end.height).rounded(), top = mix(start.maxY, end.maxY).rounded()
        window.setFrame(CGRect(x: mix(start.minX, end.minX).rounded(), y: top - height, width: mix(start.width, end.width).rounded(), height: height), display: true)
    }

    /// Where an underdamped spring from 0 to 1 is after `time`.
    static func spring(_ time: Double, response: Double, damping: Double) -> Double {
        let omega = 2 * .pi / response, damped = omega * (1 - damping * damping).squareRoot()
        return 1 - exp(-damping * omega * time) * (cos(damped * time) + damping * omega / damped * sin(damped * time))
    }
}
