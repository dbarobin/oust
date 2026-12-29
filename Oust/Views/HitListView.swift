import SwiftUI

struct HitListView: View {
    @Bindable var model: AppModel
    @FocusState private var isSearching: Bool

    var body: some View {
        let apps = model.visibleApps
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                search
                SegmentedPill(segments: AppModel.Sort.allCases.map { .init(value: $0, title: tr("sort.\($0.rawValue)")) }, selection: model.sort, height: 34) { sort in
                    withAnimation(Motion.content) { model.sort = sort }
                }
                .fixedSize()
                .accessibilityLabel(tr("sort.label"))
            }
            .padding(.horizontal, 24)
            .padding(.top, 6)
            .padding(.bottom, 8)

            if apps.isEmpty {
                empty
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(apps) { item in
                            AppRow(item: item) { model.inspect([item.app.url]) }
                        }
                    }
                    .padding(6)
                    .card()
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 22)
                }
                .softScroll()
                footer(apps)
            }
        }
        .background { Button("") { isSearching = true }.keyboardShortcut("f").opacity(0).accessibilityHidden(true) }
    }

    private var search: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.textTertiary)
            TextField(tr("list.search"), text: $model.query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(Theme.text)
                .focused($isSearching)
                .onExitCommand { if model.query.isEmpty { isSearching = false } else { model.query = "" } }
            if !model.query.isEmpty {
                Button { model.query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.textTertiary) }
                    .buttonStyle(.plain).accessibilityLabel(tr("list.clearSearch"))
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 34)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.control))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.accent.opacity(isSearching ? 0.55 : 0), lineWidth: 1.5))
        .animation(.easeOut(duration: 0.15), value: isSearching)
    }

    private var empty: some View {
        VStack(spacing: 14) {
            if model.isListing {
                ProgressView().controlSize(.small)
            } else {
                Socket(size: 72)
                Text(model.query.isEmpty ? tr("list.empty") : tr("list.noResults", model.query)).font(.system(size: 13)).foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 60)
    }

    private func footer(_ apps: [AppModel.ListedApp]) -> some View {
        Text(tr("list.summary", apps.count, Format.size(apps.reduce(0) { $0 + ($1.size ?? 0) })))
            .font(Typeface.caption)
            .foregroundStyle(Theme.textTertiary)
            .contentTransition(.numericText())
            .padding(.bottom, 16)
            .padding(.top, 6)
    }
}

private struct AppRow: View {
    let item: AppModel.ListedApp
    let open: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: open) {
            HStack(spacing: 12) {
                FileIcon(url: item.app.url, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.app.name).font(.system(size: 13.5, weight: .medium)).foregroundStyle(Theme.text)
                    Text([item.app.version, Format.lastUsed(item.lastUsed)].compactMap { $0 }.joined(separator: "  ·  "))
                        .font(Typeface.caption).foregroundStyle(Theme.textTertiary)
                }
                .lineLimit(1)
                Spacer(minLength: 10)
                if item.isMeasured {
                    Text(Format.size(item.size)).font(Typeface.number).foregroundStyle(Theme.textSecondary)
                } else {
                    ProgressView().controlSize(.mini)
                }
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(isHovered ? Theme.accent : Theme.textTertiary)
                    .offset(x: isHovered ? 2 : 0)
            }
            .padding(.horizontal, 10)
            .frame(height: 56)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(isHovered ? Theme.cardHover : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovered)
    }
}
