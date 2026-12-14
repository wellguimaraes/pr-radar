import SwiftUI
import RadarCore

struct PullCardList: View {
    @ObservedObject var radar: Radar
    let stacks: [PullStack]
    let tab: PanelTab

    var body: some View {
        ShadowScrollView {
            LazyVStack(spacing: 10) {
                ForEach(stacks) { stack in
                    PullCard(radar: radar, stack: stack, showArchive: tab == .pulls)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, tab == .events ? 12 : 3)
            .padding(.bottom, 12)
        }
    }
}

private struct PullCard: View {
    @ObservedObject var radar: Radar
    let stack: PullStack
    let showArchive: Bool

    var body: some View {
        let stacked = stack.cards.count > 1
        VStack(alignment: .leading, spacing: 0) {
            if stacked, let first = stack.cards.first {
                HStack {
                    RepositoryLabel(repository: first.repository, watches: radar.inbox.watches)
                    Spacer()
                    HStack(spacing: 5) {
                        LucideIcon(.layers, size: .detail)
                        Text("Stack of \(stack.cards.count)")
                    }
                    .font(.callout).foregroundStyle(.secondary).fixedSize()
                }
                .padding(.horizontal, 14).padding(.top, 12)
            }
            ForEach(stack.cards) { card in
                if card.id != stack.cards.first?.id {
                    Color.clear
                        .frame(height: 6)
                        .anchorPreference(key: StackDividers.self, value: .center) { [$0] }
                        .accessibilityHidden(true)
                }
                PullSection(radar: radar, card: card, stacked: stacked, showArchive: showArchive)
            }
        }
        .backgroundPreferenceValue(StackDividers.self) { dividers in
            GeometryReader { bounds in
                TicketBackground(seams: dividers.map { bounds[$0].y })
            }
        }
    }
}

private struct StackDividers: PreferenceKey {
    static let defaultValue: [Anchor<CGPoint>] = []

    static func reduce(value: inout [Anchor<CGPoint>], nextValue: () -> [Anchor<CGPoint>]) {
        value.append(contentsOf: nextValue())
    }
}

private struct TicketBackground: View {
    let seams: [CGFloat]

    var body: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5)
            let card = RoundedRectangle(cornerRadius: 12, style: .continuous).path(in: bounds)
            let notches = CGMutablePath()
            var dashes = Path()
            let radius: CGFloat = 8
            for y in seams {
                for x in [bounds.minX, bounds.maxX] {
                    notches.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
                }
                dashes.move(to: CGPoint(x: 14, y: y))
                dashes.addLine(to: CGPoint(x: size.width - 14, y: y))
            }
            let outline = seams.isEmpty ? card : Path(card.cgPath.subtracting(notches))
            context.fill(outline, with: .color(Color(nsColor: .controlBackgroundColor)))
            context.stroke(outline, with: .color(.primary.opacity(0.09)), lineWidth: 1)
            context.stroke(dashes, with: .color(.primary.opacity(0.18)),
                           style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 5]))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct RepositoryLabel: View {
    let repository: String
    let watches: [Watch]

    private var repositoryName: String {
        guard let name = repository.split(separator: "/").last else { return repository }
        let suffix = "/" + name.lowercased()
        let ambiguous = watches.contains {
            $0.id != repository && $0.id.lowercased().hasSuffix(suffix)
        }
        return ambiguous ? repository : String(name)
    }

    var body: some View {
        HStack(spacing: 6) {
            LucideIcon(.bookBookmark)
            Text(repositoryName)
                .font(.system(size: 15))
                .lineLimit(1).truncationMode(.middle)
        }
        .foregroundStyle(.secondary)
        .help(repository)
    }
}

private struct PullSection: View {
    @ObservedObject var radar: Radar
    @Environment(\.colorScheme) private var scheme
    let card: ActivityCard
    let stacked: Bool
    let showArchive: Bool

    var body: some View {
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
                ViewThatFits(in: .horizontal) {
                    HStack {
                        role.fixedSize()
                        Spacer(minLength: 0)
                        actions
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        role
                        actions
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            if !card.rows.isEmpty {
                Divider().opacity(0.5).padding(.horizontal, 14)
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
    }

    private var role: some View {
        HStack(spacing: 5) {
            LucideIcon(.user, size: .detail)
            Text(card.role).fixedSize()
            if let author = card.otherAuthor {
                Text("·")
                Text("PR by @\(author)")
                    .lineLimit(1).truncationMode(.middle)
                    .help("PR author: @\(author)")
            }
        }
        .font(.callout)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder private var actions: some View {
        if let pull = card.pull {
            HStack(spacing: 8) {
                if stacked { StatusBadge(pull: pull) }
                if showArchive && pull.merged {
                    Button(card.archived ? "Restore" : "Archive") {
                        radar.archive(pull, repository: card.repository, archived: !card.archived)
                    }.controlSize(.small).fixedSize()
                }
            }
        }
    }

    private var heading: some View {
        let number = Text("#\(String(card.number))")
            .foregroundColor(card.pull?.statusColor(in: scheme) ?? .secondary)
        let title = card.titleParts
        let prefix = Text(verbatim: title.prefix).fontWeight(.regular)
        return VStack(alignment: .leading, spacing: 7) {
            if !stacked {
                HStack(spacing: 6) {
                    RepositoryLabel(repository: card.repository, watches: radar.inbox.watches)
                    Spacer(minLength: 0)
                    if let pull = card.pull { StatusBadge(pull: pull) }
                }
            }
            Text("\(number) \(prefix)\(title.summary)")
                .font(.system(size: 15, weight: .semibold))
                .multilineTextAlignment(.leading)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .help(card.title)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

private extension PullRequest {
    var statusStyle: (icon: Lucide, color: NSColor) {
        if merged { return (.gitMerge, .systemPurple) }
        if isDraft { return (.gitPullRequestDraft, .systemGray) }
        switch reviewDecision {
        case "CHANGES_REQUESTED": return (.circleAlert, .systemOrange)
        case "APPROVED": return (.circleCheck, .systemGreen)
        case "REVIEW_REQUIRED": return (.clock, .systemIndigo)
        default: return (.gitPullRequest, .systemGreen)
        }
    }

    func statusColor(in scheme: ColorScheme) -> Color {
        let ink = statusStyle.color.blended(withFraction: 0.4, of: scheme == .dark ? .white : .black)
        return Color(nsColor: ink ?? .labelColor)
    }
}

private struct StatusBadge: View {
    let pull: PullRequest
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let style = pull.statusStyle
        HStack(spacing: 4) {
            LucideIcon(style.icon, size: .badge)
            Text(pull.status)
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(pull.statusColor(in: scheme))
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

    private var icon: Lucide {
        switch row.latest.kind {
        case .comment: return .messageSquare
        case .approval: return .circleCheck
        case .mention: return .atSign
        case .request: return .userClock
        }
    }

    var body: some View {
        let event = row.latest
        Button(action: open) {
            HStack(spacing: 6) {
                LucideIcon(icon, size: .detail)
                    .accessibilityLabel(Text(verbatim: event.kind.rawValue))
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
