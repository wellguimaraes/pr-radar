import XCTest
@testable import RadarCore

final class ActivityCardTests: XCTestCase {
    private func event(_ time: Int, _ actor: String, _ kind: Activity.Kind, repo: String = "a/b", number: Int = 1) -> Activity {
        Activity(id: String(time), repository: repo, number: number, title: "Example", actor: actor,
                 date: Date(timeIntervalSince1970: Double(time)), url: URL(string: "https://github.com")!, kind: kind)
    }

    func testConventionalTitlePrefixPreservesOriginalText() {
        for (title, expected) in [
            ("feat(APP-42): add search", "feat(APP-42):"),
            ("fix: handle a timeout", "fix:"),
            ("refactor(core/api)!:  remove v1: use v2", "refactor(core/api)!:"),
            ("FEAT!: change defaults", "FEAT!:"),
            ("Note: check settings", ""),
            ("Update docs: fix: typo", ""),
            ("fix(): missing scope", ""),
            ("feat:missing space", ""),
            ("chore: ", "")
        ] {
            let card = ActivityCard(repository: "a/b", number: 1, title: title, pull: nil, rows: [], archived: false)
            XCTAssertEqual(card.titleParts.prefix, expected, title)
            XCTAssertEqual(card.titleParts.prefix + card.titleParts.summary, title)
        }
    }

    func testGroupingIsScopedToPullKindAndActor() {
        let cards = ActivityCard.build(events: [
            event(4, "Sam", .comment), event(2, "sam", .comment), event(1, "sam", .approval),
            event(3, "other", .comment), event(5, "Sam", .comment, repo: "c/d"),
            event(6, "Sam", .mention, number: 2)
        ], lists: [:])
        XCTAssertEqual(cards.map(\.id), ["a/b#2", "c/d#1", "a/b#1"])
        XCTAssertEqual(cards.last?.rows.map(\.id), ["4", "3", "1"])
        XCTAssertEqual(cards.last?.rows.first?.ids, ["2", "4"])
        XCTAssertEqual(cards.first?.role, "Mentioned")
    }

    func testAuthorIsDistinctFromTheReviewerAndHiddenForOwnPulls() {
        var list = PullList()
        var pull = PullRequest(id: "pr", number: 1, title: "Title", url: URL(string: "https://github.com")!,
                               state: "OPEN", isDraft: false, reviewDecision: nil, updatedAt: Date(),
                               roles: [.requested, .assignee], author: User(login: "alex"), viewerDidAuthor: false)
        let request = event(1, "sam", .request)
        list.update([pull], checkedAt: Date())
        let card = ActivityCard.build(events: [request], lists: ["a/b": list]).first
        XCTAssertEqual(card?.otherAuthor, "alex")
        XCTAssertEqual(card?.role, "Assignee · Reviewer")
        pull.viewerDidAuthor = true
        pull.roles = [.author, .assignee]
        list.update([pull], checkedAt: Date())
        XCTAssertNil(ActivityCard.build(events: [], lists: ["a/b": list]).first?.otherAuthor)
    }

    func testEventOnlyCardsUseThePullAuthorWhenKnown() {
        var mention = event(1, "sam", .mention)
        XCTAssertNil(ActivityCard.build(events: [mention], lists: [:]).first?.otherAuthor)
        mention.pullAuthor = "alex"
        XCTAssertEqual(ActivityCard.build(events: [mention], lists: [:]).first?.otherAuthor, "alex")
        var comment = event(2, "sam", .comment)
        comment.pullAuthor = "me"
        XCTAssertNil(ActivityCard.build(events: [comment], lists: [:]).first?.otherAuthor)
    }

    func testArchivedPullsLeaveEventsUntilRestored() {
        var list = PullList()
        list.update([PullRequest(id: "pr", number: 1, title: "Title", url: URL(string: "https://github.com")!,
                                 state: "MERGED", isDraft: false, reviewDecision: nil, updatedAt: Date())],
                    checkedAt: Date())
        func visible() -> [Int] {
            ActivityCard.build(events: [event(2, "sam", .comment), event(1, "sam", .mention, number: 2)],
                               lists: ["a/b": list]).filter(\.showsInEvents).map(\.number)
        }
        XCTAssertEqual(visible(), [1, 2])
        list.setArchived("pr", true)
        XCTAssertEqual(visible(), [2])
        list.setArchived("pr", false)
        XCTAssertEqual(visible(), [1, 2])
    }

    func testNewestEventWinsRegardlessOfMergeOrUpdateDate() {
        var list = PullList()
        let pulls = (1...4).map { number in
            PullRequest(id: String(number), number: number, title: "Title", url: URL(string: "https://github.com")!,
                        state: number == 1 ? "MERGED" : "OPEN", isDraft: false, reviewDecision: nil,
                        updatedAt: Date(timeIntervalSince1970: Double(number)), roles: [.requested])
        }
        list.update(pulls, checkedAt: Date())
        let cards = ActivityCard.build(events: [event(9, "A", .request), event(7, "B", .mention, number: 2)],
                                       lists: ["a/b": list])
        XCTAssertEqual(cards.map(\.number), [1, 2, 4, 3])
        XCTAssertEqual(cards.first?.role, "Reviewer")
    }
}
