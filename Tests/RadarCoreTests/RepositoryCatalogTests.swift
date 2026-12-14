import XCTest
import RadarCore

final class RepositoryCatalogTests: XCTestCase {
    private let catalog = RepositoryCatalog(["Studio/Tools", "Studio-Team/web", "alice/site",
                                             "studio/tools", "Studio/api", "ALICE/Tools"])

    func testGroupsAndSortsByOwnerThenNameKeepingSavedIDs() {
        let groups = catalog.accounts(matching: "")
        XCTAssertEqual(catalog.names.count, 5)
        XCTAssertEqual(groups.map(\.owner), ["alice", "Studio", "Studio-Team"])
        XCTAssertEqual(groups.map(\.repositories), [
            ["alice/site", "ALICE/Tools"],
            ["Studio/api", "Studio/Tools"], ["Studio-Team/web"]
        ])
    }

    func testSearchMatchesFullNamesWithinSelection() {
        let selected: Set<String> = ["Studio/Tools", "alice/site"]
        XCTAssertEqual(catalog.accounts(matching: "studio/t", selected: selected).first?.repositories, ["Studio/Tools"])
        XCTAssertEqual(catalog.accounts(matching: "tools", selected: selected).map(\.id), ["studio"])
        XCTAssertTrue(catalog.accounts(matching: "api", selected: selected).isEmpty)
        XCTAssertTrue(catalog.accounts(matching: "", selected: []).isEmpty)
        XCTAssertEqual(catalog.accounts(matching: "tools").count, 2)
    }
}
