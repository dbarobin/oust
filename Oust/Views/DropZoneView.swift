import SwiftUI

struct DropZoneView: View {
    let model: AppModel
    let isTargeted: Bool
    @State private var isHovered = false
    @State private var dashPhase: CGFloat = 0

    private var isScanning: Bool { model.stage == .scanning }

    var body: some View {
        VStack(spacing: 14) {
            Button { model.chooseApps() } label: { zone }
                .buttonStyle(ZoneButtonStyle())
                .disabled(isScanning)
                .onHover { isHovered = $0 }
                .accessibilityLabel(tr("drop.title"))
                .accessibilityHint(tr("drop.subtitle"))
            Text(tr("drop.promise")).font(Typeface.caption).foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, 24)
        .padding(.top, 4)
        .padding(.bottom, 20)
        .onChange(of: isTargeted) { _, isTargeted in
            if isTargeted, !Motion.isReduced {
                withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) { dashPhase = -18 }
            } else {
                withAnimation(.linear(duration: 0.2)) { dashPhase = 0 }
            }
        }
    }

    private var zone: some View {
        let shape = RoundedRectangle(cornerRadius: Metrics.zoneRadius, style: .continuous)
        return VStack(spacing: 0) {
            ZStack {
                Socket(isLit: isTargeted)
                if isScanning {
                    ScanRing()
                    IncomingIcons(apps: model.incoming)
                } else {
                    DownArrow()
                        .stroke(isTargeted || isHovered ? AnyShapeStyle(Theme.beam) : AnyShapeStyle(Theme.textSecondary), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                        .frame(width: 24, height: 32)
                        .offset(y: isTargeted ? 6 : (isHovered ? 3 : 0))
                }
            }
            .frame(height: 100)
            Text(title).font(Typeface.title).foregroundStyle(Theme.text).lineLimit(1).truncationMode(.middle).padding(.top, 20)
            Text(isScanning ? tr("scan.subtitle") : tr("drop.subtitle")).font(.system(size: 13)).foregroundStyle(Theme.textSecondary).padding(.top, 5)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DotGrid(isLit: isTargeted || isScanning).clipShape(shape))
        .background(shape.fill(Theme.card).opacity(0.7))
        .background(shape.fill(Theme.accentSoft).opacity(isTargeted ? 1 : 0))
        .overlay {
            shape.strokeBorder(isTargeted ? AnyShapeStyle(Theme.beam) : AnyShapeStyle(Theme.dash), style: StrokeStyle(lineWidth: isTargeted ? 2 : 1.5, lineCap: .round, dash: [9, 9], dashPhase: dashPhase))
                .opacity(isScanning ? 0 : 1)
        }
        .shadow(color: isTargeted ? Theme.glow : .clear, radius: 26)
        .contentShape(shape)
        .scaleEffect(isTargeted ? 1.022 : 1)
        .animation(Motion.hover, value: isTargeted)
        .animation(Motion.hover, value: isHovered)
    }

    private var title: String {
        if isTargeted { return tr("drop.release") }
        guard isScanning else { return tr("drop.title") }
        return model.incoming.count == 1 ? tr("scan.one", model.incoming[0].name) : tr("scan.many", model.incoming.count)
    }
}

private struct ZoneButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.985 : 1).animation(Motion.press, value: configuration.isPressed)
    }
}

/// Up to three icons, one behind the other. They drop into the socket.
struct IncomingIcons: View {
    let apps: [AppInfo]
    @State private var hasLanded = false

    var body: some View {
        ZStack {
            ForEach(Array(apps.prefix(3).enumerated().reversed()), id: \.element.id) { index, app in
                FileIcon(url: app.url, size: 68)
                    .rotationEffect(.degrees(Double(index) * 9))
                    .offset(x: CGFloat(index) * 9, y: CGFloat(index) * -4)
            }
        }
        .scaleEffect(hasLanded ? 1 : 1.35)
        .opacity(hasLanded ? 1 : 0)
        .onAppear { withAnimation(Motion.hover) { hasLanded = true } }
    }
}

/// Light that runs around the socket while Oust searches.
private struct ScanRing: View {
    var body: some View {
        TimelineView(.animation(paused: Motion.isReduced)) { context in
            let angle = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.2) / 1.2 * 360
            RoundedRectangle(cornerRadius: 29, style: .continuous)
                .strokeBorder(AngularGradient(colors: [Theme.accent.opacity(0), Theme.accent.opacity(0), Theme.accent, Theme.ion], center: .center, angle: .degrees(angle)), lineWidth: 2.5)
                .shadow(color: Theme.glow, radius: 8)
                .frame(width: 102, height: 102)
        }
    }
}
