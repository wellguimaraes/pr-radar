import XCTest
@testable import RadarCore

final class PullListTests: XCTestCase {
    func testLifecycle() throws {
        let now = Date()
        func pr(_ state: String) -> PullRequest {
            PullRequest(id: "a", number: 1, title: "Example", url: URL(string: "https://github.com")!,
                        state: state, isDraft: false, reviewDecision: "APPROVED", updatedAt: now,
                        roles: [.author, .assignee, .reviewed])
        }
        var list = PullList()
        list.update([pr("OPEN")], checkedAt: now)
        XCTAssertEqual(list.items.first?.status, "Approved")
        XCTAssertEqual(list.items.first?.roleLabel, "Author · Assignee")
        list.setArchived("a", true)
        XCTAssertTrue(list.archived.isEmpty)
        list.update([pr("MERGED")], checkedAt: now)
        XCTAssertEqual(list.items.first?.status, "Merged")
        list.setArchived("a", true)
        list = try JSONDecoder().decode(PullList.self, from: JSONEncoder().encode(list))
        list.update([], checkedAt: now)
        XCTAssertEqual(list.items.count, 1)
        XCTAssertTrue(list.archived.contains("a"))
        list.setArchived("a", false)
        XCTAssertTrue(list.archived.isEmpty)
    }

    func testRemovedReviewRequestDropsFromOpenList() {
        var list = PullList()
        let pr = PullRequest(id: "b", number: 2, title: "Example", url: URL(string: "https://github.com")!,
                             state: "OPEN", isDraft: true, reviewDecision: nil, updatedAt: Date(),
                             roles: [.requested, .reviewed])
        list.update([pr], checkedAt: Date())
        XCTAssertEqual(pr.status, "Draft")
        XCTAssertEqual(pr.roleLabel, "Review requested")
        list.update([], checkedAt: Date())
        XCTAssertTrue(list.items.isEmpty)
    }
}
