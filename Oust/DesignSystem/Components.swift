import AppKit
import SwiftUI

// MARK: Surfaces

struct Vibrancy: NSViewRepresentable {
    var material = NSVisualEffectView.Material.underWindowBackground

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        view.material = material
        return view
    }
    func updateNSView(_ view: NSVisualEffectView, context: Context) { view.material = material }
}

struct WindowBackdrop: View {
    var body: some View {
        ZStack {
            Vibrancy()
            Theme.canvas
        }
        .ignoresSafeArea()
    }
}

private struct CardStyle: ViewModifier {
    var radius: CGFloat
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(shape.fill(Theme.card).shadow(color: Theme.shadow, radius: 9, y: 3))
            .overlay(shape.strokeBorder(LinearGradient(colors: [Theme.highlight, Theme.hairline], startPoint: .top, endPoint: .center), lineWidth: 1))
            .overlay(shape.strokeBorder(Theme.hairline, lineWidth: 0.5))
    }
}

extension View {
    func card(radius: CGFloat = Metrics.cardRadius) -> some View { modifier(CardStyle(radius: radius)) }
}

/// The place where an app sits, pressed into the surface. The app icon shows the same shape.
struct Socket: View {
    var size: CGFloat = 92
    var isLit = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
        shape
            .fill(Theme.socket.shadow(.inner(color: Theme.deepShadow, radius: 7, y: 4)))
            .overlay(shape.fill(Theme.accentSoft).opacity(isLit ? 1 : 0))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.clear, Theme.highlight], startPoint: .center, endPoint: .bottom), lineWidth: 1))
            .overlay(shape.strokeBorder(Theme.beam, lineWidth: 1.5).opacity(isLit ? 1 : 0))
            .frame(width: size, height: size)
    }
}

/// A fine grid of dots that fades out from the middle. It lights up when an app comes near.
struct DotGrid: View {
    var isLit = false

    var body: some View {
        ZStack {
            dots.foregroundStyle(Theme.dash).mask(fade(230))
            dots.foregroundStyle(Theme.beam).mask(fade(isLit ? 250 : 60)).opacity(isLit ? 1 : 0)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var dots: some View { DotPattern().fill() }
    private func fade(_ radius: CGFloat) -> some View {
        RadialGradient(colors: [.black, .black.opacity(0.35), .clear], center: .init(x: 0.5, y: 0.4), startRadius: 30, endRadius: radius)
    }

    private struct DotPattern: Shape {
        func path(in rect: CGRect) -> Path {
            Path { path in
                let step: CGFloat = 14, radius: CGFloat = 0.8
                for x in stride(from: rect.midX.truncatingRemainder(dividingBy: step), through: rect.maxX, by: step) {
                    for y in stride(from: step / 2, through: rect.maxY, by: step) {
                        path.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                    }
                }
            }
        }
    }
}

/// An arrow with a soft, round stroke.
struct DownArrow: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY - rect.width / 2))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - rect.width / 2))
        }
    }
}

struct Checkmark: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.55))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.36, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        }
    }
}

// MARK: Buttons

struct PrimaryButtonStyle: ButtonStyle {
    var isWide = false
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        configuration.label
            .font(Typeface.button)
            .foregroundStyle(.white)
            .lineLimit(1)
            .padding(.horizontal, 20)
            .frame(maxWidth: isWide ? .infinity : nil)
            .frame(height: 38)
            .background(shape.fill(Theme.fill))
            .overlay(shape.fill(.white.opacity(isHovered ? 0.09 : 0)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.38), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
            .shadow(color: Theme.glow.opacity(isEnabled ? (isHovered ? 0.95 : 0.6) : 0), radius: isHovered ? 13 : 8, y: 4)
            .contentShape(shape)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.4)
            .animation(Motion.press, value: configuration.isPressed)
            .animation(Motion.hover, value: isHovered)
            .onHover { isHovered = $0 }
    }
}

struct QuietButtonStyle: ButtonStyle {
    var isWide = false
    var height: CGFloat = 38
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: height * 0.29, style: .continuous)
        configuration.label
            .font(height < 34 ? Typeface.number : Typeface.button)
            .foregroundStyle(Theme.text)
            .lineLimit(1)
            .padding(.horizontal, height < 34 ? 12 : 16)
            .frame(maxWidth: isWide ? .infinity : nil)
            .frame(height: height)
            .background(shape.fill(isHovered ? Theme.controlHover : Theme.control))
            .contentShape(shape)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.4)
            .animation(Motion.press, value: configuration.isPressed)
            .animation(.easeOut(duration: 0.15), value: isHovered)
            .onHover { isHovered = $0 }
    }
}

/// A round button with only a symbol. The title is its tooltip and what VoiceOver says.
struct IconButton: View {
    let title: String
    let symbol: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(isHovered ? Theme.text : Theme.textSecondary)
                .frame(width: 26, height: 26)
                .background(Circle().fill(isHovered ? Theme.controlHover : Theme.control))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.15), value: isHovered)
    }
}

// MARK: Controls

/// The box itself; put it in a button or a `CheckRow`.
struct CheckBox: View {
    let isOn: Bool
    var isMixed = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        ZStack {
            shape.fill(Theme.control)
            shape.strokeBorder(Theme.dash, lineWidth: 1)
            shape.fill(Theme.fill)
                .opacity(isOn || isMixed ? 1 : 0)
                .scaleEffect(isOn || isMixed ? 1 : 0.6)
            Checkmark()
                .trim(from: 0, to: isOn ? 1 : 0)
                .stroke(.white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .frame(width: 9, height: 7)
            Capsule().fill(.white).frame(width: 8, height: 2).opacity(isMixed && !isOn ? 1 : 0)
        }
        .frame(width: 18, height: 18)
        .animation(Motion.hover, value: isOn)
        .animation(Motion.hover, value: isMixed)
    }
}

struct Switch: View {
    let title: String
    let isOn: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            Capsule()
                .fill(isOn ? AnyShapeStyle(Theme.fill) : AnyShapeStyle(Theme.controlHover))
                .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
                .overlay(alignment: isOn ? .trailing : .leading) {
                    Circle().fill(.white).shadow(color: .black.opacity(0.22), radius: 2, y: 1).padding(2.5)
                }
                .frame(width: 40, height: 24)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(Motion.hover, value: isOn)
        .accessibilityRepresentation { Toggle(title, isOn: Binding(get: { isOn }, set: { _ in toggle() })) }
    }
}

/// Segments with a thumb that slides from one to the next.
struct SegmentedPill<Value: Hashable>: View {
    struct Segment {
        let value: Value
        let title: String
        var symbol: String?
    }

    let segments: [Segment]
    let selection: Value
    var height: CGFloat = 28
    let select: (Value) -> Void
    @Namespace private var namespace

    var body: some View {
        HStack(spacing: 0) {
            ForEach(segments, id: \.value) { segment in
                let isSelected = segment.value == selection
                Button { select(segment.value) } label: {
                    Group {
                        if let symbol = segment.symbol {
                            Image(systemName: symbol).font(.system(size: 12, weight: .semibold)).frame(width: 34)
                        } else {
                            Text(segment.title).font(Typeface.number).lineLimit(1).fixedSize().padding(.horizontal, 12)
                        }
                    }
                    .foregroundStyle(isSelected ? Theme.text : Theme.textSecondary)
                    .frame(height: height - 4)
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: height * 0.29, style: .continuous)
                                .fill(Theme.thumb)
                                .shadow(color: Theme.shadow, radius: 2, y: 1)
                                .matchedGeometryEffect(id: "thumb", in: namespace)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(segment.symbol == nil ? "" : segment.title)
                .accessibilityLabel(segment.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: height * 0.36, style: .continuous).fill(Theme.control))
        .animation(Motion.hover, value: selection)
    }
}

/// Oust's own icon, from the bundle: the one macOS hands out may be an older one from its cache.
struct OustIcon: View {
    let size: CGFloat
    private static let image = NSImage(contentsOf: Bundle.main.bundleURL.appending(path: "Contents/Resources/AppIcon.icns")) ?? NSApp.applicationIconImage!

    var body: some View {
        Image(nsImage: Self.image).resizable().interpolation(.high).frame(width: size, height: size).accessibilityHidden(true)
    }
}

extension View {
    /// Lets the content of a scroll view fade out at the edges, without a bar that takes up room.
    func softScroll() -> some View {
        scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 8)
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 22)
                }
            }
    }
}

/// The icon of an app or file as Finder shows it.
struct FileIcon: View {
    let url: URL
    var size: CGFloat = 32

    var body: some View {
        Image(nsImage: IconCache.icon(url)).resizable().interpolation(.high).frame(width: size, height: size).accessibilityHidden(true)
    }
}

@MainActor
enum IconCache {
    private static let cache = NSCache<NSURL, NSImage>()

    static func icon(_ url: URL) -> NSImage {
        if let icon = cache.object(forKey: url as NSURL) { return icon }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        cache.setObject(icon, forKey: url as NSURL)
        return icon
    }
}
