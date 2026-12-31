import SwiftUI

/// The socket is empty: what went, how to get it back, and what stayed.
struct ResultView: View {
    let model: AppModel
    @State private var isDrawn = false

    private var failures: [TrashService.Failure] { model.outcome.failures }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            ZStack {
                Socket(size: failures.isEmpty ? 92 : 72)
                if model.outcome.files.isEmpty {
                    Image(systemName: "lock").font(.system(size: 28, weight: .medium)).foregroundStyle(Theme.textSecondary)
                } else {
                    Checkmark()
                        .trim(from: 0, to: isDrawn ? 1 : 0)
                        .stroke(Theme.positive, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                        .frame(width: 34, height: 25)
                }
            }
            Text(title).font(Typeface.title).foregroundStyle(Theme.text).lineLimit(1).truncationMode(.middle).padding(.top, failures.isEmpty ? 22 : 16)
            if !model.outcome.files.isEmpty {
                Text(tr("result.freed", Format.size(model.outcome.size))).font(Typeface.body.monospacedDigit()).foregroundStyle(Theme.textSecondary).padding(.top, 6)
                Text(tr("result.hint")).font(Typeface.caption).foregroundStyle(Theme.textTertiary).padding(.top, 4)
            }
            if !failures.isEmpty { failureList.padding(.top, 20).padding(.bottom, 18) }
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                if model.canPutBack {
                    Button(tr("result.putBack")) { model.putBack() }.buttonStyle(QuietButtonStyle(isWide: true)).help(tr("result.putBackHelp"))
                }
                if !model.outcome.files.isEmpty {
                    Button(tr("result.openTrash")) { model.openTrash() }.buttonStyle(QuietButtonStyle(isWide: true))
                }
                Button(tr("action.done")) { model.goBack() }.buttonStyle(PrimaryButtonStyle(isWide: true)).keyboardShortcut(.defaultAction)
            }
            .disabled(model.isBusy)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .multilineTextAlignment(.center)
        .onAppear { withAnimation(.spring(response: 0.5, dampingFraction: 0.8).delay(0.15)) { isDrawn = true } }
    }

    private var title: String {
        if model.outcome.files.isEmpty { return failures.isEmpty ? tr("result.nothing") : tr("result.failed") }
        let gone = model.oustedApps
        switch gone.count {
        case 0: return tr("result.leftovers")
        case 1: return tr("result.one", gone[0].name)
        default: return tr("result.many", gone.count)
        }
    }

    private var failureList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("result.stayed", failures.count)).font(Typeface.headline).foregroundStyle(Theme.text)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(failures) { failure in
                        HStack(spacing: 9) {
                            FileIcon(url: failure.file.url, size: 22)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(failure.file.url.lastPathComponent).font(Typeface.number).foregroundStyle(Theme.text).lineLimit(1).truncationMode(.middle)
                                Text(reason(failure)).font(Typeface.caption).foregroundStyle(Theme.textTertiary).lineLimit(2)
                            }
                        }
                        .help(failure.file.url.path)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollIndicators(.never)
            .frame(height: min(CGFloat(failures.count) * 36, 100))
            if model.canUseFinder {
                Text(hint).font(Typeface.caption).foregroundStyle(Theme.textSecondary).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button(tr("result.useFinder")) { model.retryWithFinder() }
                    if model.needsFullDiskAccess {
                        Button(tr("result.openPrivacy")) { model.openFullDiskAccess() }
                    } else if model.needsAppManagement {
                        Button(tr("result.openPrivacy")) { model.openAppManagement(addingAgain: true) }
                    }
                }
                .buttonStyle(QuietButtonStyle(height: 30))
            }
        }
        .multilineTextAlignment(.leading)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var hint: String {
        if model.needsFullDiskAccess { return tr("result.accessHint") }
        return model.needsAppManagement ? tr("result.permissionHint") : tr("result.administratorHint")
    }

    private func reason(_ failure: TrashService.Failure) -> String {
        switch failure.reason {
        case .permission: tr("failure.permission")
        case .administrator: tr("failure.administrator")
        case .fullDiskAccess: tr("failure.fullDiskAccess")
        case .refused: tr("failure.refused")
        case .other(let text): text
        }
    }
}
