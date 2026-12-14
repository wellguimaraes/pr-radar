import Foundation

private struct Failure: LocalizedError {
    let errorDescription: String?
    init(_ text: String) { errorDescription = text }
}

private struct User: Decodable { let login: String? }
private struct Repo: Decodable { let full_name: String }
private struct PageInfo: Decodable { let hasNextPage: Bool; let endCursor: String? }
private struct Page<T: Decodable>: Decodable {
    let pageInfo: PageInfo
    let nodes: [T]
    var next: String? { pageInfo.hasNextPage ? pageInfo.endCursor : nil }
}
private struct Pull: Decodable {
    let number: Int
    let title: String
    let url: URL
    let author: User?
    let updatedAt: Date
    let timelineItems: Page<Item>
}
private struct Item: Decodable {
    let __typename, id: String
    let author, actor, requestedReviewer: User?
    let createdAt, submittedAt: Date?
    let body, state: String?
    let url: URL?

    var event: Event? {
        guard let date = submittedAt ?? createdAt else { return nil }
        let content: Event.Content
        switch __typename {
        case "ReviewRequestedEvent": content = .request(requestedReviewer?.login)
        case "PullRequestReview": content = .review(body ?? "", approved: state == "APPROVED")
        default: content = .comment(body ?? "")
        }
        return Event(id: id, actor: (actor ?? author)?.login, date: date, url: url, content: content)
    }
}
private struct Inline: Decodable {
    let node_id, body: String
    let user: User?
    let created_at: Date
    let html_url, pull_request_url: URL
}
private struct Response: Decodable {
    struct Root: Decodable {
        struct Repository: Decodable {
            let pullRequests: Page<Pull>?
            let pullRequest: Pull?
        }
        let repository: Repository
        let viewer: User
    }
    let data: Root
}

public actor GitHub {
    public init() {}

    private func api<T: Decodable>(_ arguments: [String]) throws -> T {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (env["PATH"] ?? "/usr/bin:/bin")
        env["GH_PROMPT_DISABLED"] = "1"
        env["GH_PAGER"] = "cat"
        process.environment = env
        process.arguments = ["gh", "api", "--hostname", "github.com"] + arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 90, execute: timeout)
        defer { timeout.cancel() }
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let message = String(decoding: output, as: UTF8.self).split(separator: "\n").last
            throw Failure(String(message?.prefix(240) ?? "GitHub check timed out"))
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(T.self, from: output)
    }

    public func repositories() throws -> (login: String, names: [String]) {
        struct Result: Decodable {
            struct Root: Decodable {
                struct Viewer: Decodable {
                    struct Repository: Decodable { let nameWithOwner: String }
                    let login: String
                    let repositories: Page<Repository>
                }
                let viewer: Viewer
            }
            let data: Root
        }
        let document = """
        query($endCursor: String) {
          viewer {
            login
            repositories(first: 100, after: $endCursor,
              ownerAffiliations: [OWNER, COLLABORATOR, ORGANIZATION_MEMBER],
              orderBy: {field: PUSHED_AT, direction: DESC}) {
              pageInfo { hasNextPage endCursor }
              nodes { nameWithOwner }
            }
          }
        }
        """
        let pages: [Result] = try api(["graphql", "--paginate", "--slurp", "-f", "query=\(document)"])
        guard let login = pages.first?.data.viewer.login else { throw Failure("Couldn't read your account.") }
        var seen = Set<String>()
        let names = pages.flatMap { $0.data.viewer.repositories.nodes.map(\.nameWithOwner) }
        return (login, names.filter { seen.insert($0.lowercased()).inserted })
    }

    public func resolve(_ input: String) throws -> String {
        var path = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let prefix = "https://github.com/"
        if path.hasPrefix(prefix) { path.removeFirst(prefix.count) }
        if path.hasSuffix("/") { path.removeLast() }
        if path.hasSuffix(".git") { path.removeLast(4) }
        guard path.range(of: #"^[a-zA-Z0-9-]+/[a-zA-Z0-9_.-]+$"#, options: .regularExpression) != nil,
              ![".", ".."].contains(String(path.split(separator: "/").last!)) else {
            throw Failure("Enter owner/repo or a GitHub repository URL.")
        }
        let repo: Repo = try api(["repos/\(path)"])
        return repo.full_name
    }

    // List by last update across all states, including PRs merged between checks.
    // A single-PR query continues long timelines and resolves inline comment parents.
    private func query(_ repo: String, _ since: String, number: Int? = nil, cursor: String? = nil) throws -> Response.Root {
        let parts = repo.split(separator: "/")
        let timelineCursor = number == nil ? "" : ", after: $cursor"
        let fields = """
        number title url updatedAt author { login }
        timelineItems(first: 50, since: $since\(timelineCursor),
          itemTypes: [ISSUE_COMMENT, PULL_REQUEST_REVIEW, REVIEW_REQUESTED_EVENT]) {
          pageInfo { hasNextPage endCursor }
          nodes {
            __typename
            ... on IssueComment { id author { login } createdAt body url }
            ... on PullRequestReview { id author { login } submittedAt body state url }
            ... on ReviewRequestedEvent { id actor { login } createdAt requestedReviewer { ... on User { login } } }
          }
        }
        """
        let selection: String
        if let number {
            selection = "pullRequest(number: \(number)) { \(fields) }"
        } else {
            selection = """
            pullRequests(first: 20, after: $cursor, orderBy: {field: UPDATED_AT, direction: DESC}) {
              pageInfo { hasNextPage endCursor }
              nodes { \(fields) }
            }
            """
        }
        let document = """
        query($owner: String!, $name: String!, $since: DateTime!, $cursor: String) {
          viewer { login }
          repository(owner: $owner, name: $name) { \(selection) }
        }
        """
        var args = ["graphql", "-f", "query=\(document)", "-f", "owner=\(parts[0])",
                    "-f", "name=\(parts[1])", "-f", "since=\(since)"]
        if let cursor { args += ["-f", "cursor=\(cursor)"] }
        let response: Response = try api(args)
        return response.data
    }

    public func scan(_ watch: Watch) throws -> [Activity] {
        let repo = watch.id
        let since = ISO8601DateFormatter().string(from: watch.since)
        var pulls: [Int: Pull] = [:]
        var result: [Activity] = []
        var cursor: String?
        var viewer = ""
        func record(_ event: Event, on pull: Pull) {
            guard event.date >= watch.since,
                  let kind = event.classify(viewer: viewer, author: pull.author?.login) else { return }
            result.append(Activity(id: event.id, repository: repo, number: pull.number, title: pull.title,
                                   actor: event.actor ?? "Ghost", date: event.date, url: event.url ?? pull.url, kind: kind))
        }
        repeat {
            let root = try query(repo, since, cursor: cursor)
            guard let login = root.viewer.login, let page = root.repository.pullRequests else {
                throw Failure("Couldn't read GitHub pull requests.")
            }
            viewer = login
            for pull in page.nodes where pull.updatedAt >= watch.since {
                pulls[pull.number] = pull
                var timeline = pull.timelineItems
                while true {
                    for event in timeline.nodes.compactMap(\.event) { record(event, on: pull) }
                    guard let next = timeline.next else { break }
                    guard let more = try query(repo, since, number: pull.number, cursor: next).repository.pullRequest
                    else { throw Failure("Couldn't load PR #\(pull.number).") }
                    timeline = more.timelineItems
                }
            }
            cursor = (page.nodes.last?.updatedAt ?? .distantPast) >= watch.since ? page.next : nil
        } while cursor != nil

        // The timeline doesn't include individual inline comments or replies.
        let pages: [[Inline]] = try api(["--paginate", "--slurp", "repos/\(repo)/pulls/comments?since=\(since)&per_page=100"])
        for comment in pages.joined() where comment.created_at >= watch.since {
            guard let number = Int(comment.pull_request_url.lastPathComponent) else { continue }
            if pulls[number] == nil {
                pulls[number] = try query(repo, since, number: number).repository.pullRequest
            }
            guard let pull = pulls[number] else { throw Failure("Couldn't load PR #\(number).") }
            record(Event(id: comment.node_id, actor: comment.user?.login, date: comment.created_at,
                         url: comment.html_url, content: .comment(comment.body)), on: pull)
        }
        return result
    }
}
