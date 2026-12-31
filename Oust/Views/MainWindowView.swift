import SwiftUI
import UniformTypeIdentifiers

struct MainWindowView: View {
    let model: AppModel
    @State private var isTargeted = false

    var body: some View {
        ZStack(alignment: .top) {
            WindowBackdrop()
            content
                .padding(.top, Metrics.header)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .disabled(model.dialog != nil)
                .accessibilityHidden(model.dialog != nil)
            Text(verbatim: "Oust")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(height: Metrics.header)
                .allowsHitTesting(false)
            if let dialog = model.dialog { DialogView(dialog: dialog).transition(.opacity) }
        }
        .clipped()
        .ignoresSafeArea()
        .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
            guard model.stage != .ousting, model.dialog == nil else { return false }
            Task {
                var urls: [URL] = []
                for provider in providers { if let url = await Self.url(provider) { urls.append(url) } }
                model.inspect(urls)
            }
            return true
        }
    }

    @ViewBuilder private var content: some View {
        switch model.stage {
        case .review, .ousting:
            InspectionListView(model: model).transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 18)), removal: .opacity))
        case .done:
            ResultView(model: model).transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.96)), removal: .opacity))
        case .scanning:
            DropZoneView(model: model, isTargeted: false).transition(.opacity)
        case .idle where model.mode == .hitList:
            HitListView(model: model).transition(.opacity)
        case .idle:
            DropZoneView(model: model, isTargeted: isTargeted).transition(.opacity)
        }
    }

    private static func url(_ provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { url, _ in continuation.resume(returning: url) }
        }
    }
}

/// Sits in the title bar, opposite the traffic lights.
struct ModeSwitcher: View {
    let model: AppModel

    var body: some View {
        SegmentedPill(segments: [
            .init(value: AppModel.Mode.dropZone, title: tr("mode.dropZone"), symbol: "square.and.arrow.down"),
            .init(value: .hitList, title: tr("mode.hitList"), symbol: "list.bullet"),
        ], selection: model.mode) { model.show($0) }
        .disabled(model.stage == .ousting || model.dialog != nil)
        .padding(.trailing, 14)
        .frame(width: 90, height: Metrics.header, alignment: .trailing)
    }
}

/// A question or warning on top of the window.
struct DialogView: View {
    let dialog: AppModel.Dialog
    @State private var isShown = false

    var body: some View {
        ZStack {
            Theme.scrim
            VStack(spacing: 0) {
                icon.frame(height: 60).padding(.bottom, 14)
                Text(dialog.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.text)
                Text(dialog.message).font(.system(size: 12.5)).foregroundStyle(Theme.textSecondary).lineSpacing(2).padding(.top, 6)
                HStack(spacing: 10) {
                    if let secondary = dialog.secondary {
                        Button(secondary.title, action: secondary.perform).buttonStyle(QuietButtonStyle(isWide: true)).keyboardShortcut(secondary.isCancel ? .cancelAction : nil)
                    }
                    Button(dialog.primary.title, action: dialog.primary.perform).buttonStyle(PrimaryButtonStyle(isWide: true)).keyboardShortcut(.defaultAction)
                }
                .padding(.top, 20)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(22)
            .frame(width: 330)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.raised).shadow(color: Theme.deepShadow, radius: 28, y: 14)
            }
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
            .scaleEffect(isShown ? 1 : 0.92)
            .onAppear { withAnimation(Motion.hover) { isShown = true } }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
    }

    @ViewBuilder private var icon: some View {
        switch dialog.icon {
        case .app(let url): FileIcon(url: url, size: 60)
        case .symbol(let name): Image(systemName: name).font(.system(size: 36, weight: .light)).foregroundStyle(Theme.accent)
        }
    }
}
