import XCTest
@testable import MarginCore

final class SelectionTests: XCTestCase {
    private func rows(_ spec: String) -> [SelectionRow] {
        // "a:x b:x c:y" is a, b in section x and c in section y.
        spec.split(separator: " ").map { part in
            let bits = part.split(separator: ":").map(String.init)
            return SelectionRow(bits[0], section: bits[1], parent: bits.count > 2 ? bits[2] : nil)
        }
    }

    func testNothingSelectedUntilAsked() {
        var selection = Selection(rows: rows("a:x b:x"))
        XCTAssertNil(selection.selected)
        selection.next()
        XCTAssertEqual(selection.selected, "a")
        selection = Selection(rows: rows("a:x b:x"))
        selection.previous()
        XCTAssertEqual(selection.selected, "b")
    }

    func testWrapsBothWays() {
        var selection = Selection(rows: rows("a:x b:x c:y"), selected: "c")
        selection.next()
        XCTAssertEqual(selection.selected, "a")
        selection.previous()
        XCTAssertEqual(selection.selected, "c")
    }

    func testStopsAtTheEndsWithoutWrap() {
        var selection = Selection(rows: rows("a:x b:x"), selected: "b", wraps: false)
        selection.next()
        XCTAssertEqual(selection.selected, "b")
        selection.first(); selection.previous()
        XCTAssertEqual(selection.selected, "a")
    }

    func testEmptyList() {
        var selection = Selection()
        selection.next(); selection.previous(); selection.nextSection(); selection.previousSection(); selection.first(); selection.last()
        XCTAssertNil(selection.selected)
        XCTAssertNil(selection.index)
        selection.select("ghost")
        XCTAssertNil(selection.selected)
    }

    func testSectionJumps() {
        var selection = Selection(rows: rows("a:x b:x c:y d:y e:z"), selected: "b")
        selection.nextSection()
        XCTAssertEqual(selection.selected, "c")
        selection.nextSection()
        XCTAssertEqual(selection.selected, "e")
        selection.nextSection()
        XCTAssertEqual(selection.selected, "a")
        selection.select("d")
        selection.previousSection()
        XCTAssertEqual(selection.selected, "a")
        selection.previousSection()
        XCTAssertEqual(selection.selected, "e")
        selection.clear(); selection.previousSection()
        XCTAssertEqual(selection.selected, "e")
        selection.clear(); selection.nextSection()
        XCTAssertEqual(selection.selected, "a")
    }

    func testDisappearingRowMovesToNextNeighbour() {
        var selection = Selection(rows: rows("a:x b:x c:x"), selected: "b")
        selection.update(rows("a:x c:x"))
        XCTAssertEqual(selection.selected, "c")
    }

    func testLastRowDisappearingMovesBack() {
        var selection = Selection(rows: rows("a:x b:x c:x"), selected: "c")
        selection.update(rows("a:x b:x"))
        XCTAssertEqual(selection.selected, "b")
    }

    func testEverythingGone() {
        var selection = Selection(rows: rows("a:x"), selected: "a")
        selection.update([])
        XCTAssertNil(selection.selected)
    }

    func testSurvivingRowKeepsSelectionWhenOthersMove() {
        var selection = Selection(rows: rows("a:x b:x c:x"), selected: "b")
        selection.update(rows("n:x c:x b:x a:x"))
        XCTAssertEqual(selection.selected, "b")
        XCTAssertEqual(selection.index, 2)
    }

    func testExpandedStepsAreRows() {
        var selection = Selection(rows: rows("t1:tasks t2:tasks"), selected: "t1")
        selection.update(rows("t1:tasks s1:tasks:t1 s2:tasks:t1 t2:tasks"))
        selection.next()
        XCTAssertEqual(selection.selected, "s1")
        selection.next(); selection.next()
        XCTAssertEqual(selection.selected, "t2")
    }

    func testCollapsingStepsSelectsTheTask() {
        var selection = Selection(rows: rows("t1:tasks s1:tasks:t1 s2:tasks:t1 t2:tasks"), selected: "s2")
        selection.update(rows("t1:tasks t2:tasks"))
        XCTAssertEqual(selection.selected, "t1")
    }

    func testFinishedTaskWithOpenStepsHandsOverToTheNextTask() {
        var selection = Selection(rows: rows("t1:tasks s1:tasks:t1 t2:tasks"), selected: "t1")
        selection.update(rows("t2:tasks"))
        XCTAssertEqual(selection.selected, "t2")
    }

    func testUnknownSelectionIsDropped() {
        let selection = Selection(rows: rows("a:x"), selected: "z")
        XCTAssertNil(selection.selected)
    }
}
