import Foundation

public struct EventRow: Identifiable {
    public let latest: Activity
    public let ids: Set<String>
    public var id: String { latest.id }
}

public struct ActivityCard: Identifiable {
    public let repository: String
    public let number: Int
    public let title: String
    public let pull: PullRequest?
    public let rows: [EventRow]
    public let archived: Bool
    public var id: String { Self.key(repository, number) }
    public var showsInEvents: Bool { !archived && !rows.isEmpty }
    public var url: URL? { pull?.url ?? URL(string: "https://github.com/\(repository)/pull/\(number)") }

    public var titleParts: (prefix: String, summary: String) {
        // Limit bare prefixes to common commit types so ordinary labels like "Note:" keep their weight.
        let pattern = #"^(?:build|chore|ci|docs|feat|fix|perf|refactor|revert|style|test)(?:\([^()]+\))?!?:(?= +\S)"#
        guard let range = title.range(of: pattern, options: [.regularExpression, .caseInsensitive]) else {
            return ("", title)
        }
        return (String(title[range]), String(title[range.upperBound...]))
    }

    public var otherAuthor: String? {
        guard pull?.viewerDidAuthor != true, pull?.roles?.contains(.author) != true else { return nil }
        if let login = pull?.author?.login { return login }
        // Only mentions and review requests are recorded on other people's PRs.
        return rows.lazy.compactMap { row in
            switch row.latest.kind {
            case .mention, .request: return row.latest.pullAuthor
            case .comment, .approval: return nil
            }
        }.first
    }

    public var role: String {
        if let label = pull?.roleLabel, !label.isEmpty { return label }
        // Mentions can belong to PRs outside the user's tracked roles.
        if rows.contains(where: { $0.latest.kind == .request }) { return "Reviewer" }
        if rows.contains(where: { $0.latest.kind != .mention }) { return "Author" }
        return "Mentioned"
    }

    private static func key(_ repo: String, _ number: Int) -> String {
        "\(repo.lowercased())#\(number)"
    }

    private struct RowKey: Hashable {
        let kind: Activity.Kind
        let actor: String
    }

    public static func build(events: [Activity], lists: [String: PullList]) -> [ActivityCard] {
        var grouped = Dictionary(grouping: events) { key($0.repository, $0.number) }
        func rows(_ events: [Activity]) -> [EventRow] {
            Dictionary(grouping: events) { RowKey(kind: $0.kind, actor: $0.actor.lowercased()) }
                .values.compactMap { group -> EventRow? in
                    guard let newest = group.max(by: { ($0.date, $0.id) < ($1.date, $1.id) }) else { return nil }
                    return EventRow(latest: newest, ids: Set(group.map(\.id)))
                }.sorted { ($0.latest.date, $0.id) > ($1.latest.date, $1.id) }
        }
        var cards: [ActivityCard] = []
        for (repo, list) in lists {
            for pull in list.items {
                let matches = grouped.removeValue(forKey: key(repo, pull.number)) ?? []
                cards.append(ActivityCard(repository: repo, number: pull.number, title: pull.title,
                    pull: pull, rows: rows(matches), archived: list.archived.contains(pull.id)))
            }
        }
        for events in grouped.values {
            let entries = rows(events)
            guard let event = entries.first?.latest else { continue }
            cards.append(ActivityCard(repository: event.repository, number: event.number, title: event.title,
                                      pull: nil, rows: entries, archived: false))
        }
        return cards.sorted {
            let left = $0.rows.first?.latest.date ?? .distantPast
            let right = $1.rows.first?.latest.date ?? .distantPast
            if left != right { return left > right }
            return ($0.pull?.updatedAt ?? .distantPast, $0.id) > ($1.pull?.updatedAt ?? .distantPast, $1.id)
        }
    }
}
