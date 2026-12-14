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
        let events = try await github.scan(Watch(repository: repo, start: Date() - 10800))
        XCTAssertTrue(events.allSatisfy { $0.repository == repo && $0.url.host == "github.com" })
        print("Matched \(events.count) events in the last three hours.")
    }
}
