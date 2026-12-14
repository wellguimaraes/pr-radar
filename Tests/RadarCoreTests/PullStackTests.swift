import XCTest
@testable import RadarCore

final class PullStackTests: XCTestCase {
    private func card(_ number: Int, base: String, head: String, repo: String = "org/repo",
                      fork: Bool = false, merged: Bool = false, oid: String? = nil) -> ActivityCard {
        let pull = PullRequest(id: "\(repo)-\(number)", number: number, title: "Example",
                               url: URL(string: "https://github.com")!, state: merged ? "MERGED" : "OPEN",
                               isDraft: false, reviewDecision: nil, updatedAt: Date(), baseRefName: base,
                               headRefName: head, baseRefOid: oid, headRefOid: "sha-\(number)",
                               isCrossRepository: fork, baseRepository: .init(defaultBranchRef: .init(name: "main")))
        return ActivityCard(repository: repo, number: number, title: pull.title, pull: pull, rows: [], archived: false)
    }

    private func stacks(_ cards: [ActivityCard], showing include: (ActivityCard) -> Bool = { _ in true }) -> [[Int]] {
        PullStack.group(cards, showing: include).map { $0.cards.map(\.number) }
    }

    func testOrdersByNewestVisibleActivityThenByDependency() {
        let cards = [card(2, base: "first", head: "middle"), card(4, base: "main", head: "other"),
                     card(1, base: "middle", head: "tip"), card(3, base: "main", head: "first")]
        XCTAssertEqual(stacks(cards), [[3, 2, 1], [4]])
        XCTAssertEqual(stacks(cards) { $0.number != 2 }, [[4], [3, 1]])
        XCTAssertEqual(stacks(cards) { $0.number == 1 }, [[1]])
        XCTAssertTrue(stacks(cards) { _ in false }.isEmpty)
    }

    func testDefaultBranchesForksAndUnrelatedRepositoriesStaySeparate() {
        let cards = [card(1, base: "main", head: "a"), card(2, base: "a", head: "b", repo: "other/repo"),
                     card(3, base: "release", head: "main"), card(4, base: "main", head: "fork", fork: true),
                     card(5, base: "fork", head: "c"), card(6, base: "A", head: "d")]
        XCTAssertEqual(stacks(cards), [[1], [2], [3], [4], [5], [6]])
    }

    func testMergedParentRequiresMatchingCommit() {
        let parent = card(1, base: "main", head: "feature", merged: true)
        let oldChild = card(2, base: "feature", head: "child", oid: "sha-1")
        let newChild = card(3, base: "feature", head: "other", oid: "new")
        XCTAssertEqual(stacks([oldChild, newChild, parent]), [[1, 2], [3]])
    }

    func testAmbiguousAndCyclicBranchesNeverHideOrRepeatCards() {
        XCTAssertEqual(stacks([card(1, base: "a", head: "b"), card(2, base: "b", head: "a")]), [[1], [2]])
        XCTAssertEqual(stacks([card(1, base: "main", head: "a"), card(2, base: "other", head: "a"),
                               card(3, base: "a", head: "b")]), [[1], [2], [3]])
    }

    func testEventOnlyCardsKeepTheirOwnRows() {
        let events = [1, 2].map { number in
            Activity(id: String(number), repository: "org/repo", number: number, title: "Example", actor: "sam",
                     date: Date(timeIntervalSince1970: Double(number)), url: URL(string: "https://github.com")!,
                     kind: .mention, baseBranch: number == 1 ? nil : "first", headBranch: number == 1 ? "first" : "tip")
        }
        let cards = ActivityCard.build(events: events, lists: [:])
        let grouped = PullStack.group(cards) { !$0.rows.isEmpty }
        XCTAssertEqual(grouped.count, 1)
        XCTAssertEqual(grouped.first?.cards.flatMap { $0.rows.map(\.id) }, ["1", "2"])
    }
}
