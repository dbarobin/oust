#if DEBUG
import AppKit
import SwiftUI

/// Tools for development, in debug builds only. None of them changes a file.
///   Oust --scan <app>...        print what would be found
///   Oust --snapshots <folder> [name]   draw every window with sample data, or those whose name starts so
@MainActor
enum DebugTools {
    static func run() -> Bool {
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "--scan") {
            let installed = AppDiscoveryService().installedApps()
            let apps = arguments.count > index + 1 ? arguments[(index + 1)...].compactMap { AppInfo(bundleAt: URL(filePath: $0)) } : installed
            for app in apps {
                print("\(app.name) [\(app.bundleID ?? "-")]")
                for file in ResidualScanner().scan(app, installed: installed).files.dropFirst() {
                    print("  \(file.isSuggested ? "x" : " ") \(file.reason) \(Format.folder(of: file.url))/\(file.url.lastPathComponent)")
                }
            }
            exit(0)
        }
        if let index = arguments.firstIndex(of: "--snapshots"), arguments.count > index + 1 {
            NSApp.setActivationPolicy(.accessory)
            Task { await snapshots(URL(filePath: arguments[index + 1]), only: arguments.count > index + 2 ? arguments[index + 2] : ""); exit(0) }
            return true
        }
        return false
    }

    // MARK: Snapshots

    private static func snapshots(_ folder: URL, only prefix: String) async {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let language = LocalizationManager.shared.language
        defer { LocalizationManager.shared.language = language }
        for language in [AppLanguage.english, .chinese] {
            LocalizationManager.shared.language = language
            for appearance in [AppAppearance.light, .dark] {
                NSApp.appearance = appearance.nsAppearance
                let suffix = "\(language == .english ? "en" : "zh")-\(appearance.rawValue).png"
                func save(_ name: String, _ size: CGSize? = nil, _ view: some View) async { if name.hasPrefix(prefix) { await draw(view, size, to: folder.appending(path: "\(name)-\(suffix)")) } }
                func main(_ name: String, _ prepare: (AppModel) -> Void) async {
                    let model = AppModel(settings: AppSettings(defaults: UserDefaults(suiteName: "io.github.dbarobin.oust.snapshots")!))
                    prepare(model)
                    await save(name, model.windowSize, MainWindowView(model: model).overlay(alignment: .topTrailing) { ModeSwitcher(model: model) }.overlay(alignment: .topLeading) { TrafficLights() })
                }
                let one = sampleTarget("Jink", 1), all = one.files
                await main("drop") { _ in }
                await main("scan") { $0.stage(.scanning, incoming: [one.app]) }
                await main("review") { $0.stage(.review, targets: [one]) }
                await main("review-many") { $0.stage(.review, targets: [one, sampleTarget("Sneck", 0.4)]) }
                await main("done") { $0.stage(.done, targets: [one], outcome: .init(moved: all.map { .init(file: $0, trashed: $0.url) })) }
                await main("failed") { model in
                    model.stage(.done, targets: [one], outcome: .init(moved: all.dropFirst().map { .init(file: $0, trashed: $0.url) }, failures: [.init(file: all[0], app: one.app, reason: .permission)]))
                }
                await main("failed-admin") { model in
                    model.stage(.done, targets: [one], outcome: .init(moved: all.dropFirst().map { .init(file: $0, trashed: $0.url) }, failures: [.init(file: all[0], app: one.app, reason: .administrator)]))
                }
                await main("failed-access") { model in
                    model.stage(.done, targets: [one], outcome: .init(moved: [.init(file: all[0], trashed: all[0].url)], failures: all.dropFirst().prefix(4).map { .init(file: $0, app: one.app, reason: .fullDiskAccess) }))
                }
                await main("dialog-access") { model in
                    model.stage(.review, targets: [one])
                    model.present(model.fullDiskAccessQuestion)
                }
                await main("list") { $0.stage(.idle, mode: .hitList, apps: sampleList) }
                await main("dialog") { model in
                    model.stage(.review, targets: [one])
                    model.present(.init(icon: .app(one.app.url), title: tr("running.title", "Jink"), message: tr("running.message"), primary: .init(title: tr("running.quit")) {}, secondary: .init(title: tr("action.cancel")) {}))
                }
                let model = AppModel(settings: AppSettings(defaults: UserDefaults(suiteName: "io.github.dbarobin.oust.snapshots")!))
                await save("settings", nil, PreferencesView(model: model, showUpdate: {}).overlay(alignment: .topLeading) { TrafficLights(inset: 0) })
                await save("settings-small", nil, PreferencesView(model: model, showUpdate: {}, maxHeight: 700).overlay(alignment: .topLeading) { TrafficLights(inset: 0) })
                model.stage(.needsReopening)
                await save("settings-reopen", nil, PreferencesView(model: model, showUpdate: {}).overlay(alignment: .topLeading) { TrafficLights(inset: 0) })
                await main("dialog-reopen") { model in
                    model.stage(.review, targets: [sampleTarget("Jink", 1)])
                    model.stage(.needsReopening)
                    model.present(model.fullDiskAccessQuestion)
                }
                await save("about", nil, AboutView().overlay(alignment: .topLeading) { TrafficLights(inset: 0) })
            }
        }
    }

    private static func sampleApp(_ name: String) -> AppInfo {
        let url = URL(filePath: "/Applications/\(name).app")
        return AppInfo(bundleAt: url) ?? AppInfo(url: url, bundleID: "com.example.\(name)", name: name, version: "1.0")
    }

    private static func sampleTarget(_ name: String, _ factor: Double) -> Target {
        let app = sampleApp(name), id = app.bundleID ?? name, home = Roots.system
        func file(_ location: Location, _ name: String, _ megabytes: Double, _ reason: FoundFile.Reason = .identifier, _ isSuggested: Bool = true) -> FoundFile {
            FoundFile(url: home.url(location)!.appending(path: name), location: location, reason: reason, size: Int64(megabytes * factor * 1e6), isSuggested: isSuggested)
        }
        return Target(app: app, files: [
            FoundFile(url: app.url, location: .application, reason: .application, size: Int64(214.6 * factor * 1e6), isSuggested: true),
            file(.applicationSupport, id, 96.2), file(.groupContainers, "group.\(id)", 12.4, .shared(with: "Sneck"), false),
            file(.caches, id, 88.1), file(.webKit, id, 26.3), file(.preferences, "\(id).plist", 0.004), file(.savedState, "\(id).savedState", 3.3), file(.launchAgents, "\(name).plist", 0.004, .launchAgent),
        ])
    }

    private static var sampleList: [AppModel.ListedApp] {
        [("Firefox", 402, 0.1), ("Jink", 11, 0.2), ("Sketch", 268, 9), ("Sneck", 6, 1), ("Spotify", 318, 2), ("Sublime Text", 121, 30), ("Telegram", 262, 1), ("Transmit", 74, 65), ("Visual Studio Code", 702, 3), ("Vivaldi", 688, 120)].map { name, size, days in
            .init(app: sampleApp(name), size: Int64(Double(size) * 1e6), isMeasured: true, lastUsed: Date(timeIntervalSinceNow: -86400 * days))
        }
    }

    private struct TrafficLights: View {
        var inset: CGFloat = 6
        var body: some View {
            HStack(spacing: 9) {
                ForEach([Color(red: 1, green: 0.37, blue: 0.34), Color(red: 1, green: 0.74, blue: 0.18), Color(red: 0.16, green: 0.79, blue: 0.25)], id: \.self) { Circle().fill($0).frame(width: 14, height: 14) }
            }
            .padding(13 + inset)
        }
    }

    /// Draws in a window that is never shown. The blur behind windows is missing there, so a plain color stands in.
    private static func draw(_ view: some View, _ size: CGSize?, to url: URL) async {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        let framed = view.frame(width: size?.width, height: size?.height)
            .background(Color(nsColor: .windowBackgroundColor)).clipShape(shape)
            .overlay(shape.strokeBorder(Theme.hairline, lineWidth: 1))
        let host = NSHostingView(rootView: framed)
        host.safeAreaRegions = []
        let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: -5000, y: -5000), size: size ?? host.fittingSize), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.backgroundColor = .clear
        window.isOpaque = false
        window.contentView = host
        window.orderBack(nil)
        try? await Task.sleep(for: .milliseconds(900))
        let scale = 2.0, bounds = host.bounds
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(bounds.width * scale), pixelsHigh: Int(bounds.height * scale), bitsPerSample: 8, samplesPerPixel: 4,
                                            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        bitmap.size = bounds.size
        host.cacheDisplay(in: bounds, to: bitmap)
        window.orderOut(nil)
        try? bitmap.representation(using: .png, properties: [:])?.write(to: url)
    }
}
#endif
