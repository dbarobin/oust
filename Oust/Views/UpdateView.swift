import SwiftUI

struct UpdateView: View {
    let updates: UpdateChecker
    let close: () -> Void
    @State private var hasCopied = false

    var body: some View {
        if case .available(let release) = updates.state {
            VStack(spacing: 0) {
                OustIcon(size: 88)
                    .shadow(color: Theme.glow.opacity(0.5), radius: 20, y: 8)
                Text(tr("update.title", release.version)).font(Typeface.title.monospacedDigit()).foregroundStyle(Theme.text).padding(.top, 12)
                Text(tr("update.current", UpdateChecker.version)).font(Typeface.caption).foregroundStyle(Theme.textSecondary).padding(.top, 4)
                if !release.notes.isEmpty {
                    Text(release.notes).font(.system(size: 12)).foregroundStyle(Theme.textSecondary).lineSpacing(3).lineLimit(10)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(14).card().padding(.top, 18)
                }
                Button { copy() } label: {
                    HStack(spacing: 8) {
                        Text(verbatim: Links.upgradeCommand).font(.system(size: 12, design: .monospaced))
                        Spacer()
                        Label(hasCopied ? tr("update.copied") : tr("update.copy"), systemImage: hasCopied ? "checkmark" : "doc.on.doc").foregroundStyle(hasCopied ? Theme.positive : Theme.textSecondary)
                    }
                }
                .buttonStyle(QuietButtonStyle(isWide: true))
                .padding(.top, 12)
                HStack(spacing: 10) {
                    Button(tr("update.later"), action: close).buttonStyle(QuietButtonStyle(isWide: true)).keyboardShortcut(.cancelAction)
                    Button(tr("update.download")) { NSWorkspace.shared.open(release.page); close() }.buttonStyle(PrimaryButtonStyle(isWide: true)).keyboardShortcut(.defaultAction)
                }
                .padding(.top, 18)
            }
            .padding(24)
            .padding(.top, 14)
            .frame(width: 400)
            .fixedSize(horizontal: false, vertical: true)
            .background(WindowBackdrop())
        }
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(Links.upgradeCommand, forType: .string)
        withAnimation(Motion.hover) { hasCopied = true }
        Task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation(Motion.hover) { hasCopied = false }
        }
    }
}
