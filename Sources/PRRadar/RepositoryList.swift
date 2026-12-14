import SwiftUI
import RadarCore

struct RepositoryList: View {
    let accounts: [RepositoryCatalog.Account]
    @Binding var selection: Set<String>
    let errors: [String: String]
    @State private var collapsed = Set<String>()

    var body: some View {
        ShadowScrollView {
            LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                ForEach(accounts) { account in
                    Section {
                        if !collapsed.contains(account.id) {
                            rows(account)
                        }
                    } header: {
                        accountHeader(account)
                    }
                }
            }
            .padding(.bottom, 12)
        }
    }

    private func accountHeader(_ account: RepositoryCatalog.Account) -> some View {
        let isCollapsed = collapsed.contains(account.id)
        let selected = account.repositories.filter(selection.contains).count
        return Button {
            if isCollapsed { collapsed.remove(account.id) }
            else { collapsed.insert(account.id) }
        } label: {
            HStack(spacing: 8) {
                AccountMark(owner: account.owner)
                Text(account.owner).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                Text("\(account.repositories.count)")
                    .font(.callout.monospacedDigit()).foregroundStyle(.secondary).fixedSize()
                Spacer(minLength: 0)
                if isCollapsed && selected > 0 {
                    Text("\(selected) selected").font(.callout).foregroundStyle(Color.panelAccent)
                }
                Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary).frame(width: 16)
            }
            .padding(.leading, 16).padding(.trailing, 25)
            .padding(.vertical, 10)
            .background(Color(nsColor: .windowBackgroundColor.withAlphaComponent(1)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(account.owner)
        .accessibilityLabel("\(account.owner), ^[\(account.repositories.count) repository](inflect: true)")
        .accessibilityValue(isCollapsed ? "Collapsed" : "Expanded")
    }

    private func rows(_ account: RepositoryCatalog.Account) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return LazyVStack(spacing: 0) {
            ForEach(account.repositories, id: \.self) { name in
                if name != account.repositories.first {
                    Divider().opacity(0.45).padding(.leading, 38)
                }
                RepositoryRow(name: name, selected: selection.contains(name), error: errors[name]) {
                    if selection.contains(name) { selection.remove(name) }
                    else { selection.insert(name) }
                }
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(shape)
        .overlay { shape.strokeBorder(.primary.opacity(0.09)).allowsHitTesting(false) }
        .padding(.horizontal, 12)
    }
}

private struct AccountMark: View {
    let owner: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let colors: [Color] = [.indigo, .teal, .purple, .blue, .pink, .green]
        let color = colors[owner.lowercased().utf8.reduce(0) { $0 + Int($1) } % colors.count]
        let parts = owner.split(separator: "-")
        let initials = parts.count > 1 ? String(parts.prefix(2).compactMap(\.first)) : String(owner.prefix(2))
        Text(initials.uppercased())
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .foregroundStyle(color)
            .brightness(scheme == .dark ? 0.15 : -0.16)
            .frame(width: 24, height: 24)
            .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 7))
            .accessibilityHidden(true)
    }
}

private struct RepositoryRow: View {
    let name: String
    let selected: Bool
    let error: String?
    let toggle: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: 10) {
                Image(systemName: "book.closed")
                    .foregroundStyle(selected ? Color.panelAccent : .secondary)
                    .frame(width: 15)
                VStack(alignment: .leading, spacing: 3) {
                    Text(String(name.split(separator: "/").last ?? ""))
                        .font(.system(size: 13, weight: selected ? .semibold : .medium))
                        .lineLimit(1).truncationMode(.middle)
                    if let error {
                        Text(error).font(.caption).foregroundStyle(.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16))
                    .foregroundStyle(selected ? Color.indigo : .primary.opacity(hovering ? 0.45 : 0.2))
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .frame(minHeight: 36)
            .background(selected ? Color.indigo.opacity(0.09) : .clear)
            .background(.primary.opacity(hovering ? 0.045 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(name)
        .accessibilityLabel(name)
        .accessibilityValue(selected ? "Selected" : "Not selected")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityHint(error ?? "")
    }
}
