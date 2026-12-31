import AppKit
import Observation
import SwiftUI

/// What the main window shows, and everything it can do.
@MainActor @Observable
final class AppModel {
    enum Mode: Hashable { case dropZone, hitList }
    enum Stage: Equatable { case idle, scanning, review, ousting, done }
    enum Sort: String, CaseIterable { case name, size, lastUsed }

    struct ListedApp: Identifiable, Equatable {
        let app: AppInfo
        var size: Int64?
        var isMeasured = false
        var lastUsed: Date?
        var id: URL { app.url }
    }

    struct Dialog {
        enum Icon { case app(URL), symbol(String) }
        struct Action {
            let title: String
            let perform: @MainActor () -> Void
            /// Whether the Escape key does it, as a secondary action.
            var isCancel = true
        }
        let icon: Icon
        let title: String
        let message: String
        let primary: Action
        var secondary: Action?
    }

    let settings: AppSettings
    let updates = UpdateChecker()
    let launchAtLogin = LaunchAtLoginService()
    @ObservationIgnored let effects = SoundAndFlashEngine()
    @ObservationIgnored weak var window: NSWindow?
    @ObservationIgnored var openSettings: () -> Void = {}

    private(set) var mode = Mode.dropZone
    private(set) var stage = Stage.idle
    /// Apps that are being looked at, before their files are known.
    private(set) var incoming: [AppInfo] = []
    private(set) var targets: [Target] = []
    private(set) var selection = Set<URL>()
    private(set) var isMeasuring = false
    private(set) var outcome = TrashService.Outcome()
    private(set) var isBusy = false
    private(set) var dialog: Dialog?

    private(set) var apps: [ListedApp] = []
    private(set) var isListing = false
    var query = ""
    var sort = Sort.name

    /// Asked once; after that the result says what stayed.
    @ObservationIgnored private var goesWithoutFullDiskAccess = false
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var listing: Task<Void, Never>?

    init(settings: AppSettings) { self.settings = settings }

    // MARK: Layout

    var windowSize: CGSize {
        switch stage {
        case .review, .ousting:
            let rows = targets.reduce(0) { $0 + $1.files.count }
            let headers = targets.count > 1 ? targets.count : 0
            let height = 312 + CGFloat(rows) * InspectionListView.rowHeight + CGFloat(headers) * InspectionListView.sectionHeight
            return CGSize(width: Metrics.reviewWidth, height: min(max(height, 460), 700))
        case .done where !outcome.failures.isEmpty: return CGSize(width: 480, height: 500 + CGFloat(min(outcome.failures.count, 3)) * 34)
        case .done, .scanning: return Metrics.compact
        case .idle: return mode == .dropZone ? Metrics.compact : Metrics.list
        }
    }

    // MARK: Modes

    func show(_ mode: Mode) {
        guard stage != .ousting, dialog == nil else { return }
        work?.cancel()
        withAnimation(Motion.content) {
            self.mode = mode
            clear()
        }
        if mode == .hitList { refreshList() }
    }

    /// Back to where the app was chosen.
    func goBack() {
        guard stage != .ousting else { return }
        work?.cancel()
        withAnimation(Motion.content) { clear() }
        if mode == .hitList { refreshList() }
    }

    private func clear() {
        stage = .idle
        incoming = []
        targets = []
        selection = []
        isMeasuring = false
        outcome = .init()
    }

    // MARK: Choosing

    func chooseApps() {
        guard stage != .ousting, dialog == nil else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(filePath: "/Applications")
        panel.message = tr("panel.message")
        panel.prompt = tr("panel.choose")
        let finish: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            if response == .OK { self?.inspect(panel.urls) }
        }
        if let window, window.isVisible { panel.beginSheetModal(for: window, completionHandler: finish) } else { panel.begin(completionHandler: finish) }
    }

    func inspect(_ urls: [URL]) {
        guard stage != .ousting, dialog == nil, !urls.isEmpty else { return }
        let safety = SafetyGuard()
        var accepted: [AppInfo] = []
        var refusal: Dialog?
        for url in urls {
            guard let app = AppInfo(bundleAt: url) else {
                refusal = refusal ?? note(.symbol("questionmark.app.dashed"), tr("refuse.notApp.title", url.lastPathComponent), tr("refuse.notApp.message"))
                continue
            }
            if app.url == Bundle.main.bundleURL.standardizedFileURL || app.bundleID == Bundle.main.bundleIdentifier {
                refusal = refusal ?? note(.app(url), tr("refuse.self.title"), tr("refuse.self.message"))
            } else if safety.isPartOfSystem(app.url) {
                refusal = refusal ?? note(.app(url), tr("refuse.system.title", app.name), tr("refuse.system.message"))
            } else if app.isApple, settings.protectsAppleApps {
                var warning = note(.app(url), tr("refuse.apple.title", app.name), tr("refuse.apple.message"))
                warning.secondary = .init(title: tr("action.openSettings")) { [weak self] in self?.dismissDialog(); self?.openSettings() }
                refusal = refusal ?? warning
            } else if !accepted.contains(where: { $0.url == app.url }) {
                accepted.append(app)
            }
        }
        if let refusal { present(refusal) }
        if !accepted.isEmpty { scan(accepted) }
    }

    private func scan(_ apps: [AppInfo]) {
        work?.cancel()
        withAnimation(Motion.content) {
            clear()
            incoming = apps
            stage = .scanning
        }
        work = Task {
            let start = ContinuousClock.now
            let found = await Task.detached(priority: .userInitiated) {
                let installed = AppDiscoveryService().installedApps(), scanner = ResidualScanner()
                // A file that two of the apps claim is listed once.
                var seen = Set<URL>()
                return apps.map { app in
                    var target = scanner.scan(app, installed: installed, removing: apps)
                    target.files.removeAll { !seen.insert($0.url).inserted }
                    return target
                }
            }.value
            // Long enough to see what is going on.
            try? await Task.sleep(until: start + .milliseconds(750))
            guard !Task.isCancelled else { return }
            withAnimation(Motion.content) {
                targets = found.filter { !$0.files.isEmpty }
                selection = Set(found.flatMap(\.files).filter(\.isSuggested).map(\.url))
                isMeasuring = true
                stage = .review
            }
            await measure()
        }
    }

    /// Fills in the sizes one after another; the list is there already.
    private func measure() async {
        await withTaskGroup(of: (URL, Int64?).self) { group in
            for file in targets.flatMap(\.files) {
                group.addTask(priority: .userInitiated) { (file.url, FileSizer.size(of: file.url)) }
            }
            for await (url, size) in group {
                guard !Task.isCancelled else { group.cancelAll(); return }
                for index in targets.indices {
                    guard let row = targets[index].files.firstIndex(where: { $0.url == url }) else { continue }
                    withAnimation(Motion.content) { targets[index].files[row].size = size }
                }
            }
        }
        if !Task.isCancelled { withAnimation(Motion.content) { isMeasuring = false } }
    }

    // MARK: Reviewing

    var files: [FoundFile] { targets.flatMap(\.files) }
    var selectedFiles: [FoundFile] { files.filter { selection.contains($0.url) } }
    var selectedSize: Int64 { selectedFiles.reduce(0) { $0 + ($1.size ?? 0) } }
    var isEverythingSelected: Bool { selection.count == files.count }

    func size(of category: FileCategory) -> Int64 {
        selectedFiles.reduce(0) { $0 + ($1.location.category == category ? $1.size ?? 0 : 0) }
    }

    func toggle(_ file: FoundFile) {
        guard stage == .review else { return }
        withAnimation(Motion.content) {
            if selection.remove(file.url) == nil { selection.insert(file.url) }
        }
    }

    func toggleEverything() {
        guard stage == .review else { return }
        withAnimation(Motion.content) { selection = isEverythingSelected ? [] : Set(files.map(\.url)) }
    }

    func reveal(_ url: URL) { NSWorkspace.shared.activateFileViewerSelecting([url]) }

    // MARK: Ousting

    func oust() {
        guard stage == .review, !selection.isEmpty, dialog == nil else { return }
        // Asked first: the permission needs a restart of Oust, and by then the app would be gone and its data hard to find.
        if !goesWithoutFullDiskAccess, selectedFiles.contains(where: { $0.location.needsFullDiskAccess }), !FullDiskAccess.isGranted {
            return present(fullDiskAccessQuestion)
        }
        let running = runningApps()
        guard let first = running.first else { return perform() }
        let names = Set(running.map { $0.localizedName ?? "" }).sorted().formatted(.list(type: .and).locale(LocalizationManager.shared.locale))
        var question = Dialog(icon: first.bundleURL.map { .app($0) } ?? .symbol("app.dashed"), title: tr("running.title", names), message: tr("running.message"),
                              primary: .init(title: tr("running.quit")) { [weak self] in self?.quitAndOust(running, force: false) })
        question.secondary = cancelAction
        present(question)
    }

    var fullDiskAccessQuestion: Dialog {
        let isWaiting = fullDiskAccess == .needsReopening
        return Dialog(icon: .symbol("externaldrive.badge.person.crop"), title: tr("access.title"), message: isWaiting ? tr("access.reopen.message") : tr("access.message"),
               primary: .init(title: isWaiting ? tr("access.reopen") : tr("action.openSettings")) { [weak self] in
                   self?.dismissDialog()
                   if isWaiting { self?.reopen() } else { self?.openFullDiskAccess() }
               },
               secondary: .init(title: tr("access.skip"), perform: { [weak self] in
                   self?.goesWithoutFullDiskAccess = true
                   self?.dismissDialog()
                   self?.oust()
               }, isCancel: false))
    }

    // MARK: Permissions

    enum Access { case granted, missing, needsReopening }

    /// What macOS really allows, which can differ from the switch in System Settings.
    private(set) var fullDiskAccess = Access.missing

    func refreshAccess() {
        if FullDiskAccess.isGranted { fullDiskAccess = .granted } else if fullDiskAccess == .granted { fullDiskAccess = .missing }
    }

    /// macOS does not list Oust by itself, so Finder shows it, ready to be dragged into the list.
    func openFullDiskAccess() {
        refreshAccess()
        if fullDiskAccess != .granted {
            // Only once: after that the entry may be a new one that waits for Oust to be reopened.
            if fullDiskAccess == .missing { PrivacyList.fullDiskAccess.forgetOust() }
            fullDiskAccess = .needsReopening
            reveal(Bundle.main.bundleURL)
        }
        NSWorkspace.shared.open(Links.fullDiskAccess)
    }

    /// macOS does not say whether this permission works, so the entry only goes when it is known to be useless or when asked to.
    func openAppManagement(addingAgain: Bool) {
        if addingAgain {
            PrivacyList.appManagement.forgetOust()
            reveal(Bundle.main.bundleURL)
        }
        NSWorkspace.shared.open(Links.appManagement)
    }

    /// Quits, and opens Oust again once it is gone.
    func reopen() {
        guard stage != .ousting, !isBusy else { return }
        let helper = Process()
        helper.executableURL = URL(filePath: "/bin/sh")
        // The values are arguments, so nothing in them is run as a script.
        helper.arguments = ["-c", "for i in $(seq 100); do kill -0 \"$1\" 2>/dev/null || exec /usr/bin/open \"$2\"; sleep 0.1; done", "sh",
                            String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundleURL.path]
        guard (try? helper.run()) != nil else { return }
        NSApp.terminate(nil)
    }

    /// The apps themselves and helpers inside their bundles.
    private func runningApps() -> [NSRunningApplication] {
        let affected = targets.filter { target in target.files.contains { selection.contains($0.url) } }
        return NSWorkspace.shared.runningApplications.filter { process in
            guard let path = process.bundleURL?.standardizedFileURL.path else { return false }
            return affected.contains { path == $0.app.url.path || path.hasPrefix($0.app.url.path + "/") }
        }.sorted { ($0.activationPolicy.rawValue, $0.processIdentifier) < ($1.activationPolicy.rawValue, $1.processIdentifier) }
    }

    private func quitAndOust(_ running: [NSRunningApplication], force: Bool) {
        dismissDialog()
        guard !isBusy else { return }
        isBusy = true
        for process in running { _ = force ? process.forceTerminate() : process.terminate() }
        work = Task {
            // An app may ask to save something first.
            for _ in 0..<(force ? 20 : 60) where !runningApps().isEmpty { try? await Task.sleep(for: .milliseconds(150)) }
            isBusy = false
            guard !Task.isCancelled, stage == .review else { return }
            let stubborn = runningApps()
            guard !stubborn.isEmpty else { return perform() }
            askToForce(stubborn)
        }
    }

    private func askToForce(_ stubborn: [NSRunningApplication]) {
        NSApp.activate()
        var question = Dialog(icon: stubborn[0].bundleURL.map { .app($0) } ?? .symbol("app.dashed"), title: tr("stubborn.title", stubborn[0].localizedName ?? ""),
                              message: tr("stubborn.message"),
                              primary: .init(title: tr("stubborn.force")) { [weak self] in self?.quitAndOust(stubborn, force: true) })
        question.secondary = cancelAction
        present(question)
    }

    private func perform() {
        let chosen = targets.map { target in
            var target = target
            target.files.removeAll { !selection.contains($0.url) }
            return target
        }
        // Kept, because the files themselves are gone in a moment.
        for target in targets { _ = IconCache.icon(target.app.url) }
        withAnimation(Motion.exit) { stage = .ousting }
        if settings.playsEffects { effects.play(from: window) }
        Task {
            async let pause: Void? = try? Task.sleep(for: .milliseconds(620))
            let result = await Task.detached(priority: .userInitiated) { TrashService().trash(chosen) }.value
            _ = await pause
            withAnimation(Motion.content) {
                outcome = result
                stage = .done
            }
        }
    }

    // MARK: Afterwards

    /// The names of the apps that are gone, or nothing when only leftovers were removed.
    var oustedApps: [AppInfo] {
        let gone = Set(outcome.files.filter { $0.location == .application }.map(\.url))
        return targets.map(\.app).filter { gone.contains($0.url) }
    }

    func openTrash() {
        let trash = try? FileManager.default.url(for: .trashDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
        NSWorkspace.shared.open(trash ?? FileManager.default.homeDirectoryForCurrentUser.appending(path: ".Trash"))
    }

    var canPutBack: Bool { !outcome.moved.isEmpty && !isBusy }

    func putBack() {
        guard stage == .done, canPutBack else { return }
        isBusy = true
        let moved = outcome.moved
        Task {
            let left = await Task.detached(priority: .userInitiated) { TrashService().restore(moved) }.value
            isBusy = false
            if left.isEmpty {
                goBack()
            } else {
                withAnimation(Motion.content) { outcome.moved = left }
                present(note(.symbol("arrow.uturn.backward"), tr("restore.failed.title", left.count), tr("restore.failed.message")))
            }
        }
    }

    var canUseFinder: Bool { !isBusy && outcome.failures.contains(where: \.canUseFinder) }
    var needsFullDiskAccess: Bool { outcome.failures.contains { $0.reason == .fullDiskAccess } }
    var needsAppManagement: Bool { outcome.failures.contains { $0.reason == .permission } }

    func retryWithFinder() {
        guard stage == .done, canUseFinder else { return }
        isBusy = true
        let failures = outcome.failures
        Task {
            let moved = await Task.detached(priority: .userInitiated) { TrashService().trashWithFinder(failures) }.value
            isBusy = false
            NSApp.activate()
            withAnimation(Motion.content) {
                outcome.movedByFinder += moved
                outcome.failures.removeAll { failure in moved.contains { $0.url == failure.file.url } }
            }
        }
    }

    // MARK: Hit List

    var visibleApps: [ListedApp] {
        let words = query.trimmingCharacters(in: .whitespaces)
        let shown = apps.filter { item in
            !(settings.protectsAppleApps && item.app.isApple)
                && (words.isEmpty || item.app.aliases.contains { $0.localizedStandardContains(words) } || item.app.bundleID?.localizedCaseInsensitiveContains(words) == true)
        }
        func byName(_ a: ListedApp, _ b: ListedApp) -> Bool { a.app.name.localizedStandardCompare(b.app.name) == .orderedAscending }
        return shown.sorted { a, b in
            switch sort {
            case .name: return byName(a, b)
            case .size: return a.size == b.size ? byName(a, b) : (a.size ?? -1) > (b.size ?? -1)
            case .lastUsed: return a.lastUsed == b.lastUsed ? byName(a, b) : (a.lastUsed ?? .distantPast) > (b.lastUsed ?? .distantPast)
            }
        }
    }

    func refreshList() {
        listing?.cancel()
        isListing = apps.isEmpty
        listing = Task {
            let found = await Task.detached(priority: .userInitiated) {
                let safety = SafetyGuard()
                return AppDiscoveryService().installedApps()
                    .filter { !safety.isPartOfSystem($0.url) && $0.bundleID != Bundle.main.bundleIdentifier }
                    .map { ($0, AppDiscoveryService.lastUsed($0.url)) }
            }.value
            guard !Task.isCancelled else { return }
            // Sizes from before stay until they are measured again.
            let known = Dictionary(apps.map { ($0.id, $0) }) { first, _ in first }
            withAnimation(Motion.content) {
                apps = found.map { app, date in
                    let old = known[app.url].flatMap { $0.app == app ? $0 : nil }
                    return ListedApp(app: app, size: old?.size, isMeasured: old?.isMeasured ?? false, lastUsed: date)
                }
                isListing = false
            }
            await measureList(apps.filter { !$0.isMeasured }.map(\.id))
        }
    }

    private func measureList(_ urls: [URL]) async {
        await withTaskGroup(of: (URL, Int64?).self) { group in
            var waiting = urls.makeIterator()
            func next() {
                guard let url = waiting.next() else { return }
                group.addTask(priority: .utility) { (url, FileSizer.size(of: url)) }
            }
            for _ in 0..<4 { next() }
            for await (url, size) in group {
                guard !Task.isCancelled else { group.cancelAll(); return }
                if let index = apps.firstIndex(where: { $0.id == url }) {
                    withAnimation(Motion.content) {
                        apps[index].size = size
                        apps[index].isMeasured = true
                    }
                }
                next()
            }
        }
    }

    // MARK: Dialogs

    func present(_ dialog: Dialog) { withAnimation(Motion.content) { self.dialog = dialog } }
    func dismissDialog() { withAnimation(Motion.content) { dialog = nil } }

    private var cancelAction: Dialog.Action { .init(title: tr("action.cancel")) { [weak self] in self?.dismissDialog() } }

    private func note(_ icon: Dialog.Icon, _ title: String, _ message: String) -> Dialog {
        Dialog(icon: icon, title: title, message: message, primary: .init(title: tr("action.ok")) { [weak self] in self?.dismissDialog() })
    }

    #if DEBUG
    /// Puts sample data on show, for the pictures in the README.
    func stage(_ stage: Stage, mode: Mode = .dropZone, incoming: [AppInfo] = [], targets: [Target] = [], outcome: TrashService.Outcome = .init(), apps: [ListedApp] = []) {
        (self.stage, self.mode, self.incoming, self.targets, self.outcome, self.apps) = (stage, mode, incoming, targets, outcome, apps)
        selection = Set(targets.flatMap(\.files).filter(\.isSuggested).map(\.url))
    }

    func stage(_ access: Access) { fullDiskAccess = access }
    #endif
}
