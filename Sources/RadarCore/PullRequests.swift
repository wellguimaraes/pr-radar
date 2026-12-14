import Foundation

struct BaseRepository: Codable {
    struct Ref: Codable { let name: String }
    let defaultBranchRef: Ref?
}

public struct PullRequest: Codable, Identifiable {
    public enum Role: String, Codable, CaseIterable {
        case author, assignee, requested, reviewed

        var qualifier: String {
            switch self {
            case .requested: return "review-requested"
            case .reviewed: return "reviewed-by"
            default: return rawValue
            }
        }
    }

    public let id: String
    public let number: Int
    public let title: String
    public let url: URL
    public let state: String
    public let isDraft: Bool
    public let reviewDecision: String?
    public let updatedAt: Date
    public var roles: Set<Role>?
    var author: User?
    var viewerDidAuthor: Bool?
    var baseRefName, headRefName: String?
    var baseRefOid, headRefOid: String?
    var isCrossRepository: Bool?
    var baseRepository: BaseRepository?
    public var merged: Bool { state == "MERGED" }

    public var status: String {
        if merged { return "Merged" }
        if isDraft { return "Draft" }
        switch reviewDecision {
        case "APPROVED": return "Approved"
        case "CHANGES_REQUESTED": return "Changes requested"
        case "REVIEW_REQUIRED": return "Review required"
        default: return "Open"
        }
    }

    public var roleLabel: String {
        let roles = roles ?? []
        var labels: [String] = []
        if roles.contains(.author) { labels.append("Author") }
        if roles.contains(.assignee) { labels.append("Assignee") }
        if !roles.contains(.author) && !roles.isDisjoint(with: [.reviewed, .requested]) {
            labels.append("Reviewer")
        }
        return labels.joined(separator: " · ")
    }
}

public struct PullList: Codable {
    public private(set) var items: [PullRequest] = []
    public private(set) var lastCheck: Date?
    public private(set) var archived: Set<String> = []

    public init() {}

    public mutating func setArchived(_ id: String, _ value: Bool) {
        guard items.contains(where: { $0.id == id && $0.merged }) else { return }
        if value { archived.insert(id) } else { archived.remove(id) }
    }

    public mutating func update(_ results: [PullRequest], checkedAt: Date) {
        var byID = Dictionary(uniqueKeysWithValues: items.filter(\.merged).map { ($0.id, $0) })
        for pull in results where pull.state == "OPEN" || pull.merged {
            byID[pull.id] = pull
        }
        items = byID.values.sorted { $0.updatedAt > $1.updatedAt }
        lastCheck = checkedAt
    }
}

extension GitHub {
    private struct SearchPage: Decodable {
        struct Info: Decodable { let hasNextPage: Bool; let endCursor: String? }
        let pageInfo: Info
        let nodes: [PullRequest]
    }
    private struct SearchResponse: Decodable { let data: [String: SearchPage] }
    private struct NodeResponse: Decodable {
        struct Root: Decodable { let nodes: [PullRequest?] }
        let data: Root
    }

    public func pullRequests(repository: String, previous: PullList) throws -> [PullRequest] {
        let fields = """
        ... on PullRequest {
          id number title url state isDraft reviewDecision updatedAt author { login } viewerDidAuthor
          baseRefName headRefName baseRefOid headRefOid isCrossRepository
          baseRepository { defaultBranchRef { name } }
        }
        """
        // Include recent merges on first use and cover longer gaps after time offline.
        let since = min(previous.lastCheck ?? Date(), Date() - 7 * 86400)
        let day = ISO8601DateFormatter().string(from: since).prefix(10)
        let scope = "repo:\(repository) is:pr (is:open OR merged:>=\(day))"
        var roles = PullRequest.Role.allCases
        var cursors: [PullRequest.Role: String] = [:]
        var found: [String: PullRequest] = [:]
        // Batch independent searches so GitHub identifies each role, even on
        // PRs with long review histories or multiple matching roles.
        while !roles.isEmpty {
            var variables: [String] = []
            var selections: [String] = []
            var args = ["graphql"]
            for role in roles {
                let key = role.rawValue
                variables.append("$\(key):String!, $\(key)Cursor:String")
                args += ["-f", "\(key)=\(scope) \(role.qualifier):@me"]
                if let cursor = cursors[role] { args += ["-f", "\(key)Cursor=\(cursor)"] }
                selections.append("""
                \(key): search(type: ISSUE_ADVANCED, query: $\(key), first: 50, after: $\(key)Cursor) {
                  pageInfo { hasNextPage endCursor }
                  nodes { \(fields) }
                }
                """)
            }
            let query = "query(\(variables.joined(separator: ","))) { \(selections.joined(separator: " ")) }"
            let response: SearchResponse = try api(args + ["-f", "query=\(query)"])
            var more: [PullRequest.Role] = []
            for role in roles {
                guard let page = response.data[role.rawValue] else { throw CocoaError(.coderReadCorrupt) }
                for var pull in page.nodes {
                    pull.roles = (found[pull.id]?.roles ?? []).union([role])
                    found[pull.id] = pull
                }
                if page.pageInfo.hasNextPage {
                    guard let next = page.pageInfo.endCursor, next != cursors[role] else {
                        throw CocoaError(.coderReadCorrupt)
                    }
                    cursors[role] = next
                    more.append(role)
                }
            }
            roles = more
        }

        // GitHub can drop a pending review request at merge. Check missing
        // open PRs directly before discarding ones that no longer match.
        // Also fill in branch metadata for older cached merges once.
        let missing = previous.items.filter {
            (!$0.merged || $0.headRefName == nil) && found[$0.id] == nil
        }
        for start in stride(from: 0, to: missing.count, by: 50) {
            let batch = missing.dropFirst(start).prefix(50)
            let ids = String(decoding: try JSONEncoder().encode(batch.map(\.id)), as: UTF8.self)
            let response: NodeResponse = try api(["graphql", "-f", "query={ nodes(ids: \(ids)) { \(fields) } }"])
            for var pull in response.data.nodes.compactMap({ $0 }) where pull.merged {
                pull.roles = batch.first { $0.id == pull.id }?.roles
                found[pull.id] = pull
            }
        }
        return Array(found.values)
    }
}
