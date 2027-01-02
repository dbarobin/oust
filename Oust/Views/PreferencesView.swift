import SwiftUI

struct PreferencesView: View {
    let model: AppModel
    let showUpdate: () -> Void
    /// The window has to fit on a small screen; what is left over scrolls.
    var maxHeight = (NSScreen.main?.visibleFrame.height ?? 800) - 20

    private static let header: CGFloat = 40
    private var settings: AppSettings { model.settings }
    private var language: LocalizationManager { .shared }

    var body: some View {
        CappedHeight(limit: maxHeight - Self.header) {
            ScrollView {
                sections
                .padding(.horizontal, 24)
                .padding(.top, 16)
                .padding(.bottom, 26)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.top, Self.header)
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .top) {
            Text(tr("settings.title")).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.text).padding(.top, 8).allowsHitTesting(false)
        }
        .background(WindowBackdrop())
        .onAppear {
            model.launchAtLogin.refresh()
            model.refreshAccess()
        }
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: 20) {
            section(tr("settings.general")) {
                row(tr("settings.login"), loginNote, isWarning: model.launchAtLogin.state == .needsApproval || model.launchAtLogin.hasFailed) {
                    if model.launchAtLogin.state == .needsApproval {
                        Button(tr("settings.login.open")) { model.launchAtLogin.openSystemSettings() }.buttonStyle(QuietButtonStyle(height: 28))
                    }
                    Switch(title: tr("settings.login"), isOn: model.launchAtLogin.state != .off) { model.launchAtLogin.toggle() }
                }
                row(tr("settings.appearance")) {
                    SegmentedPill(segments: AppAppearance.allCases.map { .init(value: $0, title: tr("appearance.\($0.rawValue)")) }, selection: settings.appearance) { settings.appearance = $0 }
                }
                row(tr("settings.language")) {
                    // The languages keep their own names, so that everybody can find theirs.
                    SegmentedPill(segments: [.init(value: AppLanguage.system, title: tr("appearance.system")), .init(value: .english, title: "English"),
                                             .init(value: .chinese, title: "简体中文")], selection: language.language) { language.language = $0 }
                }
            }
            section(tr("settings.permissions")) {
                row(tr("settings.disk"), diskNote, isWarning: model.fullDiskAccess != .granted) {
                    switch model.fullDiskAccess {
                    case .granted:
                        Label(tr("settings.allowed"), systemImage: "checkmark.circle.fill").font(Typeface.caption.weight(.semibold)).foregroundStyle(Theme.positive).fixedSize()
                        Button(tr("settings.manage")) { model.openFullDiskAccess() }.buttonStyle(QuietButtonStyle(height: 28))
                    case .missing:
                        Button(tr("settings.setUp")) { model.openFullDiskAccess() }.buttonStyle(QuietButtonStyle(height: 28))
                    case .needsReopening:
                        Button(tr("settings.manage")) { model.openFullDiskAccess() }.buttonStyle(QuietButtonStyle(height: 28))
                        Button(tr("access.reopen")) { model.reopen() }.buttonStyle(QuietButtonStyle(height: 28))
                    }
                }
                row(tr("settings.apps"), tr("settings.apps.note")) {
                    Button(tr("settings.manage")) { model.openAppManagement(addingAgain: false) }.buttonStyle(QuietButtonStyle(height: 28))
                    Button(tr("settings.addAgain")) { model.openAppManagement(addingAgain: true) }.buttonStyle(QuietButtonStyle(height: 28))
                }
            }
            section(tr("settings.updates")) {
                HStack(spacing: 12) {
                    CheckRow(title: tr("settings.autoUpdate"), note: updateNote, isOn: settings.checksForUpdates) { settings.checksForUpdates.toggle() }
                    Button { check() } label: { Text(tr("settings.checkNow")) }
                        .buttonStyle(QuietButtonStyle(height: 28))
                        .disabled(model.updates.state == .checking)
                        .padding(.trailing, 14)
                }
            }
            section(tr("settings.safety")) {
                CheckRow(title: tr("settings.protect"), note: tr("settings.protect.note"), isOn: settings.protectsAppleApps) {
                    withAnimation(Motion.content) { settings.protectsAppleApps.toggle() }
                }
                CheckRow(title: tr("settings.effects"), note: tr("settings.effects.note"), isOn: settings.playsEffects) { settings.playsEffects.toggle() }
            }
            section(tr("settings.support")) {
                row(tr("donate.title"), tr("donate.hint")) {
                    HStack(spacing: 8) {
                        Button { NSWorkspace.shared.open(Links.sponsors) } label: { Label(tr("donate.sponsor"), systemImage: "heart") }
                        Button { NSWorkspace.shared.open(Links.donation) } label: { Label(tr("donate.action"), systemImage: "cup.and.saucer") }
                    }
                    .fixedSize()
                    .buttonStyle(QuietButtonStyle(height: 30))
                }
            }
        }
    }

    private var loginNote: String? {
        if model.launchAtLogin.hasFailed { return tr("settings.login.failed") }
        return model.launchAtLogin.state == .needsApproval ? tr("settings.login.approval") : tr("settings.login.note")
    }

    private var diskNote: String {
        switch model.fullDiskAccess {
        case .granted: tr("settings.disk.granted")
        case .missing: tr("settings.disk.missing")
        case .needsReopening: tr("settings.disk.reopen")
        }
    }

    private var updateNote: String {
        switch model.updates.state {
        case .idle: tr("update.current", UpdateChecker.version)
        case .checking: tr("update.checking")
        case .upToDate: tr("update.upToDate", UpdateChecker.version)
        case .available(let release): tr("update.available", release.version)
        case .failed: tr("update.failed")
        }
    }

    private func check() {
        Task { if await model.updates.check() != nil { showUpdate() } }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.textSecondary).padding(.leading, 6).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) { content() }.padding(.vertical, 5).frame(maxWidth: .infinity, alignment: .leading).card()
        }
    }

    private func row(_ title: String, _ note: String? = nil, isWarning: Bool = false, @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(Typeface.body).foregroundStyle(Theme.text)
                if let note { Text(note).font(Typeface.caption).foregroundStyle(isWarning ? Theme.accent : Theme.textSecondary).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 8)
            control()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(minHeight: 44)
    }
}

/// As tall as its content, up to a limit.
private struct CappedHeight: Layout {
    let limit: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(.init(width: proposal.width, height: nil)) ?? .zero
        return CGSize(width: size.width, height: min(size.height, limit))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: .init(bounds.size))
    }
}

/// A check box with a title and an explanation. All of it can be clicked.
private struct CheckRow: View {
    let title: String
    let note: String
    let isOn: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(alignment: .top, spacing: 11) {
                CheckBox(isOn: isOn)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(Typeface.body).foregroundStyle(Theme.text).padding(.top, 1)
                    Text(note).font(Typeface.caption).foregroundStyle(Theme.textSecondary).lineSpacing(1.5).fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: Binding(get: { isOn }, set: { _ in toggle() })) { Text(title); Text(note) } }
    }
}
