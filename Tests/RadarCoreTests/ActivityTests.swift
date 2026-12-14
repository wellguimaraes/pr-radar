import XCTest
@testable import RadarCore

final class ActivityTests: XCTestCase {
    func kind(_ content: Event.Content, mine: Bool = false, actor: String = "someone") -> Activity.Kind? {
        Event(id: "1", actor: actor, date: Date(), url: nil, content: content)
            .classify(viewer: "Me", author: mine ? "me" : "other")
    }

    func testOwnPR() {
        XCTAssertEqual(kind(.comment("hello"), mine: true), .comment)
        XCTAssertEqual(kind(.review("nice", approved: true), mine: true), .approval)
        XCTAssertEqual(kind(.review("fix", approved: false), mine: true), .comment)
        XCTAssertNil(kind(.review("", approved: false), mine: true))
        XCTAssertNil(kind(.comment("reply"), mine: true, actor: "ME"))
    }

    func testOthersPR() {
        XCTAssertEqual(kind(.comment("hi (@ME)!")), .mention)
        XCTAssertEqual(kind(.review("@me", approved: true)), .mention)
        XCTAssertNil(kind(.comment("@me-too @mesh foo@me.com @me/team")))
        XCTAssertNil(kind(.comment("@me"), actor: "me"))
        XCTAssertNil(kind(.request("other")))
        XCTAssertEqual(kind(.request("ME")), .request)
    }

    func testDistinctRequestsSurviveOverlappingScansAndRestart() throws {
        let start = Date(timeIntervalSince1970: 1000)
        var watch = Watch(repository: "a/b", start: start)
        func request(_ id: String, _ offset: Double) -> Activity {
            Activity(id: id, repository: watch.id, number: 1, title: "PR", actor: "other",
                     date: start.addingTimeInterval(offset), url: URL(string: "https://github.com")!, kind: .request)
        }
        let events = [request("old", -1), request("first", 10)]
        XCTAssertEqual(watch.accept(events, checkedAt: start + 60).map(\.id), ["first"])
        watch = try JSONDecoder().decode(Watch.self, from: JSONEncoder().encode(watch))
        let retry = events + [request("again", 20)]
        XCTAssertEqual(watch.accept(retry, checkedAt: start + 180).map(\.id), ["again"])
        XCTAssertTrue(watch.accept(retry, checkedAt: start + 200).isEmpty)
    }
}
