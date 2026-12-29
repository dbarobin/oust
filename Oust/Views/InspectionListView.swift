import SwiftUI

/// Everything that belongs to the chosen apps, to be checked before it goes.
struct InspectionListView: View {
    static let rowHeight: CGFloat = 50, sectionHeight: CGFloat = 44
    let model: AppModel

    private var isLeaving: Bool { model.stage == .ousting }

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.horizontal, 24).padding(.top, 6)
            SizeBar(model: model).padding(.horizontal, 24).padding(.top, 18).opacity(isLeaving ? 0 : 1)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(model.targets) { target in
                        if model.targets.count > 1 { sectionTitle(target.app) }
                        ForEach(Array(target.files.enumerated()), id: \.element.id) { index, file in
                            FileRow(file: file, isSelected: model.selection.contains(file.url), isMeasuring: model.isMeasuring,
                                    toggle: { model.toggle(file) }, reveal: { model.reveal(file.url) })
                                .offset(x: isLeaving && model.selection.contains(file.url) ? 90 : 0)
                                .opacity(isLeaving ? 0 : 1)
                                .animation(isLeaving ? Motion.exit.delay(Double(min(index, 12)) * 0.022) : nil, value: isLeaving)
                        }
                    }
                }
                .padding(6)
                .card()
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 22)
            }
            .softScroll()
            .padding(.top, 8)
            footer
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            icon
                .rotationEffect(.degrees(isLeaving ? 24 : 0))
                .offset(x: isLeaving ? 130 : 0, y: isLeaving ? -150 : 0)
                .opacity(isLeaving ? 0 : 1)
            VStack(alignment: .leading, spacing: 3) {
                if model.targets.count == 1, let app = model.targets.first?.app {
                    Text(app.name).font(Typeface.title).lineLimit(1).truncationMode(.middle)
                    Text(app.version.map { tr("review.version", $0) } ?? tr("review.noVersion")).font(.system(size: 12.5).monospacedDigit()).foregroundStyle(Theme.textSecondary)
                } else {
                    Text(tr("review.apps", model.targets.count)).font(Typeface.title)
                    Text(model.targets.map(\.app.name).joined(separator: ", ")).font(.system(size: 12.5)).foregroundStyle(Theme.textSecondary).lineLimit(1)
                }
            }
            Spacer(minLength: 12)
            VStack(alignment: .trailing, spacing: 2) {
                HStack(spacing: 8) {
                    if model.isMeasuring { ProgressView().controlSize(.small).scaleEffect(0.8) }
                    Text(Format.size(model.selectedSize)).font(Typeface.hero).contentTransition(.numericText(value: Double(model.selectedSize)))
                }
                Text(tr("review.willFree")).font(Typeface.caption).foregroundStyle(Theme.textSecondary)
            }
            .fixedSize()
            .accessibilityElement(children: .combine)
        }
        .foregroundStyle(Theme.text)
        .frame(height: 64)
    }

    private var icon: some View {
        ZStack {
            ForEach(Array(model.targets.prefix(3).enumerated().reversed()), id: \.element.id) { index, target in
                FileIcon(url: target.app.url, size: 60).rotationEffect(.degrees(Double(index) * 8)).offset(x: CGFloat(index) * 9)
            }
        }
        .frame(width: 60 + CGFloat(min(model.targets.count, 3) - 1) * 10, alignment: .leading)
    }

    private func sectionTitle(_ app: AppInfo) -> some View {
        HStack(spacing: 9) {
            FileIcon(url: app.url, size: 20)
            Text(app.name).font(Typeface.headline).foregroundStyle(Theme.text)
            Text(app.version ?? "").font(Typeface.caption).foregroundStyle(Theme.textTertiary)
            Spacer()
        }
        .padding(.horizontal, 10)
        .frame(height: Self.sectionHeight, alignment: .bottom)
        .padding(.bottom, 2)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button { model.goBack() } label: { Label(tr("action.back"), systemImage: "chevron.left") }
                .buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
            Button(model.isEverythingSelected ? tr("review.selectNone") : tr("review.selectAll")) { model.toggleEverything() }
                .buttonStyle(QuietButtonStyle())
            Spacer()
            Button { model.oust() } label: {
                HStack(spacing: 6) {
                    if model.isBusy { ProgressView().controlSize(.small).tint(.white) }
                    Text(tr("review.oust", Format.size(model.selectedSize))).contentTransition(.numericText(value: Double(model.selectedSize)))
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .keyboardShortcut(.defaultAction)
            .disabled(model.selection.isEmpty || model.isBusy)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 22)
        .disabled(isLeaving)
        .opacity(isLeaving ? 0.3 : 1)
    }
}

/// What the space is made of. The parts keep their color and order, whatever is selected.
private struct SizeBar: View {
    let model: AppModel

    var body: some View {
        let sizes = FileCategory.allCases.map { ($0, model.size(of: $0)) }
        let total = max(sizes.reduce(0) { $0 + $1.1 }, 1)
        VStack(spacing: 9) {
            GeometryReader { geometry in
                let shown = sizes.filter { $0.1 > 0 }
                let room = geometry.size.width - CGFloat(max(shown.count - 1, 0)) * 2
                // Even the smallest part stays visible.
                let least: CGFloat = 5
                let flexible = room - least * CGFloat(shown.count)
                HStack(spacing: 2) {
                    ForEach(shown, id: \.0) { category, size in
                        UnevenRoundedRectangle(topLeadingRadius: category == shown.first?.0 ? 4 : 1.5, bottomLeadingRadius: category == shown.first?.0 ? 4 : 1.5,
                                               bottomTrailingRadius: category == shown.last?.0 ? 4 : 1.5, topTrailingRadius: category == shown.last?.0 ? 4 : 1.5, style: .continuous)
                            .fill(Theme.color(category))
                            .frame(width: max(least + flexible * CGFloat(size) / CGFloat(total), 0))
                            .help("\(tr("category.\(category.rawValue)")) · \(Format.size(size))")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Theme.control).opacity(shown.isEmpty ? 1 : 0))
            }
            .frame(height: 8)
            HStack(spacing: 14) {
                ForEach(sizes, id: \.0) { category, size in
                    HStack(spacing: 5) {
                        Circle().fill(Theme.color(category)).frame(width: 7, height: 7)
                        Text(tr("category.\(category.rawValue)")).foregroundStyle(Theme.textSecondary)
                        Text(Format.size(size)).foregroundStyle(Theme.text).contentTransition(.numericText())
                    }
                    .opacity(size > 0 ? 1 : 0.45)
                    .accessibilityElement(children: .combine)
                }
                Spacer(minLength: 0)
            }
            .font(Typeface.caption)
            .lineLimit(1)
        }
    }
}

private struct FileRow: View {
    let file: FoundFile
    let isSelected: Bool
    let isMeasuring: Bool
    let toggle: () -> Void
    let reveal: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 11) {
            Button(action: toggle) {
                HStack(spacing: 11) {
                    CheckBox(isOn: isSelected)
                    FileIcon(url: file.url, size: 28).opacity(isSelected ? 1 : 0.55)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(file.url.lastPathComponent).font(Typeface.body).foregroundStyle(isSelected ? Theme.text : Theme.textSecondary).lineLimit(1).truncationMode(.middle)
                        HStack(spacing: 5) {
                            Text(detail).foregroundStyle(Theme.textTertiary).truncationMode(.middle)
                            if let note { Text(note).foregroundStyle(Theme.accent).fixedSize() }
                        }
                        .font(Typeface.caption)
                        .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(file.url.path)
            .accessibilityLabel("\(file.url.lastPathComponent), \(tr("location.\(file.location.rawValue)"))")
            .accessibilityValue(Format.size(file.size))
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            // Always there for VoiceOver and the keyboard, and visible under the pointer.
            IconButton(title: tr("action.reveal"), symbol: "magnifyingglass", action: reveal).opacity(isHovered ? 1 : 0)
            Group {
                if file.size == nil, isMeasuring { ProgressView().controlSize(.mini) } else { Text(Format.size(file.size)) }
            }
            .font(Typeface.number)
            .foregroundStyle(isSelected ? Theme.textSecondary : Theme.textTertiary)
            .frame(width: 70, alignment: .trailing)
            .help(file.size == nil && !isMeasuring ? tr("review.sizeUnknown") : "")
        }
        .padding(.horizontal, 10)
        .frame(height: InspectionListView.rowHeight)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(isHovered ? Theme.cardHover : .clear))
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovered)
    }

    private var detail: String { file.location == .application ? tr("location.application") : Format.folder(of: file.url) }

    private var note: String? {
        switch file.reason {
        case .shared(let other): tr("review.shared", other)
        case .name where !file.isSuggested: tr("review.byName")
        default: nil
        }
    }
}
