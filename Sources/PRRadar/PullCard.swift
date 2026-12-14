import SwiftUI
import RadarCore

struct PullCard: View {
    @ObservedObject var radar: Radar
    let card: ActivityCard
    let showArchive: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let url = card.url {
                Link(destination: url) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(card.repository)
                            .lineLimit(1).truncationMode(.middle).help(card.repository)
                        Text("#\(String(card.number)) \(card.title)")
                            .fontWeight(.semibold).lineLimit(3).help(card.title)
                    }
                    .font(.system(size: 15))
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            HStack(spacing: 8) {
                Text(card.role).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if let pull = card.pull {
                    HStack(spacing: 5) {
                        Circle().fill(statusColor(pull)).frame(width: 7, height: 7)
                        Text(pull.status).fontWeight(.medium)
                    }.fixedSize()
                    if showArchive && pull.merged {
                        Button(card.archived ? "Restore" : "Archive") {
                            radar.archive(pull, repository: card.repository, archived: !card.archived)
                        }.controlSize(.small)
                    }
                }
            }.font(.callout)
            ForEach(card.rows) { row in
                eventRow(row)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
    }

    private func eventRow(_ row: EventRow) -> some View {
        let event = row.latest
        let unread = !radar.inbox.unread.isDisjoint(with: row.ids)
        return Button { radar.open(row) } label: {
            HStack(spacing: 6) {
                Circle().fill(unread ? Color.accentColor : Color.secondary.opacity(0.5))
                    .frame(width: 7, height: 7)
                Text(event.kind.rawValue).fontWeight(unread ? .semibold : .regular)
                Divider().frame(height: 12)
                Text("@\(event.actor)").foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 0)
                Text(event.date, format: .relative(presentation: .numeric, unitsStyle: .abbreviated))
                    .font(.caption).foregroundStyle(.secondary).fixedSize()
            }
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
        .help("\(event.kind.rawValue) · @\(event.actor) · \(event.date.formatted())")
    }

    private func statusColor(_ pull: PullRequest) -> Color {
        if pull.merged { return .purple }
        if pull.isDraft { return .gray }
        switch pull.reviewDecision {
        case "CHANGES_REQUESTED": return .orange
        case "APPROVED": return .green
        default: return .blue
        }
    }
}
