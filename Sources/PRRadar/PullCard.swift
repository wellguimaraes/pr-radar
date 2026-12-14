import SwiftUI
import RadarCore

struct PullCardList: View {
    @ObservedObject var radar: Radar
    let cards: [ActivityCard]
    let showArchive: Bool

    var body: some View {
        ShadowScrollView {
            LazyVStack(spacing: 10) {
                ForEach(cards) { card in
                    PullCard(radar: radar, card: card, showArchive: showArchive)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 3)
            .padding(.bottom, 12)
        }
    }
}

private struct PullCard: View {
    @ObservedObject var radar: Radar
    let card: ActivityCard
    let showArchive: Bool

    private var repositoryName: String {
        guard let name = card.repository.split(separator: "/").last else { return card.repository }
        let suffix = "/" + name.lowercased()
        let ambiguous = radar.inbox.watches.contains {
            $0.id != card.repository && $0.id.lowercased().hasSuffix(suffix)
        }
        return ambiguous ? card.repository : String(name)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 7) {
                if let url = card.url {
                    Link(destination: url) {
                        heading
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(card.repository) #\(String(card.number)) \(card.title)")
                    .accessibilityValue(Text(verbatim: card.pull?.status ?? ""))
                }
                HStack(spacing: 5) {
                    Image(systemName: "person")
                    Text(card.role).fixedSize()
                    if let author = card.otherAuthor {
                        Text("·")
                        Text("PR by @\(author)")
                            .lineLimit(1).truncationMode(.middle)
                            .help("PR author: @\(author)")
                    }
                    Spacer(minLength: 0)
                    if showArchive, let pull = card.pull, pull.merged {
                        Button(card.archived ? "Restore" : "Archive") {
                            radar.archive(pull, repository: card.repository, archived: !card.archived)
                        }.controlSize(.small).fixedSize()
                    }
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            if !card.rows.isEmpty {
                Divider().padding(.horizontal, 14)
                VStack(spacing: 0) {
                    ForEach(card.rows) { row in
                        ActivityLine(row: row, unread: !radar.inbox.unread.isDisjoint(with: row.ids)) {
                            radar.open(row)
                        }
                    }
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 5)
            }
        }
        .background(Color(nsColor: .controlBackgroundColor), in: shape)
        .overlay(shape.strokeBorder(.primary.opacity(0.09)))
    }

    private var heading: some View {
        let number = Text("#\(String(card.number))").foregroundColor(.secondary)
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: "book.closed")
                    .font(.body)
                    .foregroundStyle(.secondary)
                Text(repositoryName)
                    .lineLimit(1).truncationMode(.middle)
                    .foregroundStyle(.secondary)
                    .help(card.repository)
                Spacer(minLength: 0)
                if let pull = card.pull {
                    StatusBadge(pull: pull)
                }
            }
            Text("\(number) \(card.title)")
                .fontWeight(.semibold)
                .multilineTextAlignment(.leading)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .help(card.title)
        }
        .font(.system(size: 15))
        .contentShape(Rectangle())
    }
}

private struct StatusBadge: View {
    let pull: PullRequest
    @Environment(\.colorScheme) private var scheme

    private var appearance: (symbol: String, color: NSColor) {
        if pull.merged { return ("arrow.triangle.merge", .systemPurple) }
        if pull.isDraft { return ("pencil", .systemGray) }
        switch pull.reviewDecision {
        case "CHANGES_REQUESTED": return ("exclamationmark.circle", .systemOrange)
        case "APPROVED": return ("checkmark.circle", .systemGreen)
        case "REVIEW_REQUIRED": return ("clock", .systemIndigo)
        default: return ("arrow.triangle.pull", .systemGreen)
        }
    }

    var body: some View {
        let style = appearance
        let ink = style.color.blended(withFraction: 0.4, of: scheme == .dark ? .white : .black) ?? .labelColor
        HStack(spacing: 4) {
            Image(systemName: style.symbol)
            Text(pull.status)
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(Color(nsColor: ink))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(nsColor: style.color).opacity(0.11), in: Capsule())
        .fixedSize()
    }
}

private struct ActivityLine: View {
    let row: EventRow
    let unread: Bool
    let open: () -> Void
    @State private var hovering = false

    private var symbol: String {
        switch row.latest.kind {
        case .comment: return "bubble.left"
        case .approval: return "checkmark.circle"
        case .mention: return "at"
        case .request: return "person.badge.clock"
        }
    }

    var body: some View {
        let event = row.latest
        Button(action: open) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .accessibilityLabel(Text(verbatim: event.kind.rawValue))
                    .frame(width: 15)
                    .foregroundStyle(.secondary)
                Text("@\(event.actor)").fontWeight(unread ? .semibold : .regular)
                    .lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                Text(event.date, format: .relative(presentation: .numeric, unitsStyle: .abbreviated))
                    .font(.caption).foregroundStyle(.secondary).fixedSize()
                Circle().fill(unread ? Color.accentColor : .clear).frame(width: 6, height: 6)
            }
            .padding(.horizontal, 7)
            .frame(minHeight: 28)
            .background(.primary.opacity(hovering ? 0.06 : 0), in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityValue(unread ? "Unread" : "Read")
        .help("\(event.kind.rawValue) · @\(event.actor) · \(event.date.formatted())")
    }
}
