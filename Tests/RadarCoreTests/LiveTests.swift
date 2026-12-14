import XCTest
@testable import RadarCore

final class LiveTests: XCTestCase {
    func testReadGitHub() async throws {
        guard let input = ProcessInfo.processInfo.environment["RADAR_TEST_REPO"] else {
            throw XCTSkip("Set RADAR_TEST_REPO to run the live read-only test.")
        }
        let github = GitHub()
        let account = try await github.repositories()
        XCTAssertFalse(account.login.isEmpty)
        XCTAssertEqual(Set(account.names).count, account.names.count)
        XCTAssertTrue(account.names.allSatisfy { $0.split(separator: "/").count == 2 })
        print("Loaded \(account.names.count) repositories.")
        let repo = try await github.resolve(input)
        if ProcessInfo.processInfo.environment["RADAR_EXPECT_LISTED"] == "1" {
            XCTAssertTrue(account.names.contains(repo), "Missing repository from picker: \(repo)")
        }
        let pulls = try await github.pullRequests(repository: repo, previous: PullList())
        XCTAssertEqual(Set(pulls.map(\.id)).count, pulls.count)
        XCTAssertTrue(pulls.allSatisfy { !$0.roleLabel.isEmpty })
        print("Found \(pulls.count) distinct PRs, \(pulls.filter(\.merged).count) merged.")
        let events = try await github.scan(Watch(repository: repo, start: Date() - 10800))
        XCTAssertTrue(events.allSatisfy { $0.repository == repo && $0.url.host == "github.com" })
        var list = PullList()
        list.update(pulls, checkedAt: Date())
        let cards = ActivityCard.build(events: events, lists: [repo: list])
        let groups = PullStack.group(cards) { $0.pull != nil }
        XCTAssertEqual(groups.flatMap(\.cards).count, pulls.count)
        print("Stack sizes: \(groups.map { $0.cards.count }.filter { $0 > 1 })")
        print("Matched \(events.count) events in the last three hours.")
    }
}
