import Foundation

public struct Activity: Codable, Identifiable, Equatable {
    public enum Kind: String, Codable {
        case comment = "New comment"
        case approval = "Approved"
        case mention = "Mentioned you"
        case request = "Review requested"
    }

    public let id: String
    public let repository: String
    public let number: Int
    public let title: String
    public let actor: String
    public let date: Date
    public let url: URL
    public let kind: Kind
    var pullAuthor: String?
    var baseBranch, headBranch: String?
}

struct Event {
    enum Content {
        case comment(String)
        case review(String, approved: Bool)
        case request(String?)
    }

    let id: String
    let actor: String?
    let date: Date
    let url: URL?
    let content: Content

    func classify(viewer: String, author: String?) -> Activity.Kind? {
        let login = viewer.lowercased()
        guard actor?.lowercased() != login else { return nil }
        let mine = author?.lowercased() == login
        let body: String
        switch content {
        case .request(let reviewer):
            return !mine && reviewer?.lowercased() == login ? .request : nil
        case .review(let text, let approved):
            if mine && approved { return .approval }
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
            body = text
        case .comment(let text):
            body = text
        }
        if mine { return .comment }
        let name = NSRegularExpression.escapedPattern(for: login)
        let pattern = #"(?<![\w@])@"# + name + #"(?![\w/-])"#
        return body.lowercased().range(of: pattern, options: .regularExpression) == nil ? nil : .mention
    }
}

// Keep a short overlap for events indexed while a paginated scan is running.
public struct Watch: Codable, Identifiable {
    public let id: String
    public let start: Date
    public private(set) var lastCheck: Date?
    private var seen: [String: Date] = [:]

    public init(repository: String, start: Date = Date()) {
        id = repository
        self.start = start
    }

    public var since: Date { max(start, (lastCheck ?? start).addingTimeInterval(-120)) }

    public mutating func accept(_ events: [Activity], checkedAt: Date) -> [Activity] {
        let cutoff = since
        let fresh = events.filter {
            $0.date >= cutoff && seen.updateValue($0.date, forKey: $0.id) == nil
        }
        lastCheck = checkedAt
        seen = seen.filter { $0.value >= since }
        return fresh
    }
}
