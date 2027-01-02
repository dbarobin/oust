import SwiftUI

struct AboutView: View {
    @State private var showsCredits = false
    @State private var isShown = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 34) {
                OustIcon(size: 176)
                    .shadow(color: Theme.glow.opacity(0.7), radius: 34, y: 12)
                    .scaleEffect(isShown ? 1 : 0.9)
                    .rotationEffect(.degrees(isShown ? 0 : -5))
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: "Oust").font(.system(size: 42, weight: .bold)).tracking(-1)
                    Text(tr("about.version", UpdateChecker.version, UpdateChecker.build)).font(.system(size: 12.5).monospacedDigit()).foregroundStyle(Theme.textSecondary).textSelection(.enabled)
                    Text(tr("about.tagline")).font(.system(size: 14, weight: .medium)).padding(.top, 16)
                    Text(tr("about.credits")).font(.system(size: 12)).foregroundStyle(Theme.textSecondary).lineSpacing(3).padding(.top, 6)
                    Text(verbatim: "Copyright © 2026 Robin Wen").font(.system(size: 11)).foregroundStyle(Theme.textTertiary).padding(.top, 16)
                }
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.leading, 34)
            .padding(.trailing, 24)
            .frame(height: 284)
            HStack(spacing: 10) {
                Button(tr("about.acknowledgements")) { showsCredits = true }
                Spacer()
                Button { NSWorkspace.shared.open(Links.sponsors) } label: { Label(tr("about.sponsor"), systemImage: "heart") }
                Button { NSWorkspace.shared.open(Links.donation) } label: { Label(tr("about.donate"), systemImage: "cup.and.saucer") }
                Button { NSWorkspace.shared.open(Links.repository) } label: { Label(tr("about.website"), systemImage: "arrow.up.right") }
            }
            .buttonStyle(QuietButtonStyle(height: 30))
            .padding(.horizontal, 18)
            .frame(height: 58)
            .background(Theme.control)
            .background(.ultraThinMaterial)
        }
        .frame(width: 580)
        .background(AmbientLight())
        .background(WindowBackdrop())
        .onAppear { withAnimation(.spring(response: 0.7, dampingFraction: 0.62)) { isShown = true } }
        .sheet(isPresented: $showsCredits) { AcknowledgementsView { showsCredits = false } }
    }
}

/// Indigo light behind the icon and cyan on the other side.
private struct AmbientLight: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isDark = colorScheme == .dark
        ZStack {
            RadialGradient(colors: [Color(red: 0.38, green: 0.30, blue: 1).opacity(isDark ? 0.42 : 0.26), .clear], center: UnitPoint(x: 0.2, y: 0.42), startRadius: 10, endRadius: 330)
            RadialGradient(colors: [Color(red: 0.10, green: 0.80, blue: 1).opacity(isDark ? 0.22 : 0.24), .clear], center: UnitPoint(x: 1, y: 0), startRadius: 0, endRadius: 380)
        }
        .ignoresSafeArea()
    }
}

private struct AcknowledgementsView: View {
    let close: () -> Void
    private let license = Bundle.main.url(forResource: "LICENSE", withExtension: nil).flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "MIT License"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("about.acknowledgements")).font(Typeface.title).foregroundStyle(Theme.text)
            Text(tr("credits.text")).font(.system(size: 12.5)).foregroundStyle(Theme.textSecondary).lineSpacing(3).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
            ScrollView {
                Text(license).font(.system(size: 11)).foregroundStyle(Theme.textSecondary).lineSpacing(2).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(14)
            }
            .card()
            .padding(.top, 16)
            Button(tr("action.done"), action: close).buttonStyle(PrimaryButtonStyle()).keyboardShortcut(.defaultAction).frame(maxWidth: .infinity, alignment: .trailing).padding(.top, 18)
        }
        .padding(24)
        .frame(width: 480, height: 440)
        .background(Theme.canvas)
    }
}
